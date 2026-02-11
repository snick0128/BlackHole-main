import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:math' as math;
import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/Helpers/web_helper.dart';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:soul/APIs/api_selector.dart';
import 'package:soul/Helpers/mediaitem_converter.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:soul/Services/audio_handler_types.dart';
import 'package:hive/hive.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

class AudioPlayerHandlerImpl extends BaseAudioHandler
    with QueueHandler, SeekHandler
    implements AudioPlayerHandler {
  int? count;
  Timer? _sleepTimer;
  bool recommend = true;
  bool loadStart = true;
  bool useDown = true;
  AndroidEqualizerParameters? _equalizerParams;
  bool _isExtending = false;
  final Set<String> _recentIds = {};

  late AudioPlayer? _player;
  late String preferredQuality;
  late bool resetOnSkip;
  // late String? stationId = '';
  // late List<String> stationNames = [];
  // late String stationType = 'entity';
  // late bool cacheSong;
  final _equalizer = AndroidEqualizer();

  Box downloadsBox = Hive.box('downloads');

  final BehaviorSubject<List<MediaItem>> _recentSubject =
      BehaviorSubject.seeded(<MediaItem>[]);
  final _playlist = ConcatenatingAudioSource(children: []);
  @override
  final BehaviorSubject<double> volume = BehaviorSubject.seeded(1.0);
  @override
  final BehaviorSubject<double> speed = BehaviorSubject.seeded(1.0);
  final _mediaItemExpando = Expando<MediaItem>();

  Stream<List<IndexedAudioSource>> get _effectiveSequence => Rx.combineLatest3<
              List<IndexedAudioSource>?,
              List<int>?,
              bool,
              List<IndexedAudioSource>?>(_player!.sequenceStream,
          _player!.shuffleIndicesStream, _player!.shuffleModeEnabledStream,
          (sequence, shuffleIndices, shuffleModeEnabled) {
        if (sequence == null) return [];
        if (!shuffleModeEnabled) return sequence;
        if (shuffleIndices == null) return null;
        if (shuffleIndices.length != sequence.length) return null;
        return shuffleIndices.map((i) => sequence[i]).toList();
      }).whereType<List<IndexedAudioSource>>();

  int? getQueueIndex(
    int? currentIndex,
    List<int>? shuffleIndices, {
    bool shuffleModeEnabled = false,
  }) {
    final effectiveIndices = _player!.effectiveIndices ?? [];
    final shuffleIndicesInv = List.filled(effectiveIndices.length, 0);
    for (var i = 0; i < effectiveIndices.length; i++) {
      shuffleIndicesInv[effectiveIndices[i]] = i;
    }
    return (shuffleModeEnabled &&
            ((currentIndex ?? 0) < shuffleIndicesInv.length))
        ? shuffleIndicesInv[currentIndex ?? 0]
        : currentIndex;
  }

  final BehaviorSubject<List<MediaItem>> _relatedPoolSubject =
      BehaviorSubject.seeded(<MediaItem>[]);
  @override
  Stream<List<MediaItem>> get relatedPool => _relatedPoolSubject.stream;

  // Track the ID of the song for which we last generated recommendations
  String? _lastRecoId;

  // Persistence listener
  StreamSubscription? _queueSubscription;

  @override
  Stream<QueueState> get queueState =>
      Rx.combineLatest3<List<MediaItem>, PlaybackState, List<int>?, QueueState>(
        queue,
        playbackState,
        _player!.shuffleIndicesStream,
        (queue, playbackState, shuffleIndices) => QueueState(
          queue,
          playbackState.queueIndex,
          playbackState.shuffleMode == AudioServiceShuffleMode.all
              ? shuffleIndices
              : null,
          playbackState.repeatMode,
        ),
      ).where(
        (state) =>
            state.shuffleIndices == null ||
            state.queue.length == state.shuffleIndices!.length,
      );

  AudioPlayerHandlerImpl() {
    _init();
  }

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    await startService();

    speed.debounceTime(const Duration(milliseconds: 250)).listen((speed) {
      playbackState.add(playbackState.value.copyWith(speed: speed));
    });

    preferredQuality = Hive.box('settings')
        .get('streamingQuality', defaultValue: '96 kbps')
        .toString();
    resetOnSkip =
        Hive.box('settings').get('resetOnSkip', defaultValue: false) as bool;
    recommend =
        Hive.box('settings').get('autoplay', defaultValue: true) as bool;
    loadStart =
        Hive.box('settings').get('loadStart', defaultValue: true) as bool;

    // Persist queue on every change (debounced for efficiency)
    _queueSubscription = queue
        .debounceTime(const Duration(seconds: 1))
        .listen((q) {
      addLastQueue(q);
    });

    mediaItem.whereType<MediaItem>().listen((item) {
      if (count != null) {
        count = count! - 1;
        if (count! <= 0) {
          count = null;
          stop();
        }
      }

      if (item.artUri.toString().startsWith('http') &&
          item.genre != 'YouTube') {
        addRecentlyPlayed(item);
        _recentSubject.add([item]);
        _recentIds.add(item.id);
        if (_recentIds.length > 100) _recentIds.remove(_recentIds.first);
        
        // Trigger related engine for the new song
        _generateRelated(item);
        
        // Proactively check queue health
        _ensureQueueExtended();
      }
    });

    // Monitor position to trigger extension if we skip to near the end
    _player!.positionStream.listen((pos) {
      final total = _player!.duration;
      if (total != null && total.inSeconds > 0) {
        if (total.inSeconds - pos.inSeconds < 30) {
          _ensureQueueExtended();
        }
      }
    });

    Rx.combineLatest4<int?, List<MediaItem>, bool, List<int>?, MediaItem?>(
        _player!.currentIndexStream,
        queue,
        _player!.shuffleModeEnabledStream,
        _player!.shuffleIndicesStream,
        (index, queue, shuffleModeEnabled, shuffleIndices) {
      final queueIndex = getQueueIndex(
        index,
        shuffleIndices,
        shuffleModeEnabled: shuffleModeEnabled,
      );
      return (queueIndex != null && queueIndex < queue.length)
          ? queue[queueIndex]
          : null;
    }).whereType<MediaItem>().distinct().listen(mediaItem.add);

    _player!.playbackEventStream.listen(_broadcastState);
    _player!.shuffleModeEnabledStream
        .listen((enabled) => _broadcastState(_player!.playbackEvent));

    _player!.loopModeStream
        .listen((event) => _broadcastState(_player!.playbackEvent));

    _player!.processingStateStream.listen((state) async {
      if (state == ProcessingState.completed) {
        final currentQueue = queue.value;
        final currentIndex = _player!.currentIndex ?? 0;
        
        if (currentIndex < currentQueue.length - 1) {
          if (kIsWeb) {
            await skipToNext();
            play();
          }
        } else {
          if (recommend) {
            await _ensureQueueExtended(force: true);
            if (queue.value.length > currentQueue.length) {
              await skipToNext();
              play();
              return;
            }
          }
          stop();
          _player!.seek(Duration.zero, index: 0);
        }
      }
    });

    _effectiveSequence
        .map(
          (sequence) =>
              sequence.map((source) => _mediaItemExpando[source]!).toList(),
        )
        .pipe(queue);

    if (loadStart) {
      final List lastQueueList = await Hive.box('cache')
          .get('lastQueue', defaultValue: [])?.toList() as List;

      final List<MediaItem> lastQueue = lastQueueList
          .map((e) => MediaItemConverter.mapToMediaItem(e as Map))
          .toList();
      if (lastQueue.isEmpty) {
        await _player!.setAudioSource(_playlist, preload: false);
      } else {
        await _playlist.addAll(_itemsToSources(lastQueue));
        await _player!.setAudioSource(_playlist);
      }
    } else {
      await _player!.setAudioSource(_playlist, preload: false);
    }
  }

  /// RELATED ENGINE: Generates a pool of contextually aware recommendations
  Future<void> _generateRelated(MediaItem item) async {
    if (_lastRecoId == item.id) return;
    _lastRecoId = item.id;

    try {
      final List<MediaItem> newRelated = [];
      final Set<String> seenIds = _relatedPoolSubject.value.map((e) => e.id).toSet();
      seenIds.addAll(queue.value.map((e) => e.id));

      // Strategy: 50% vibe (getReco), 30% same artist, 15% same album, 5% discovery
      
      // 1. Vibe (getReco) - 50%
      final List vibeReco = await SaavnAPI().getReco(item.id);
      newRelated.addAll(vibeReco
          .take(10)
          .map((e) => MediaItemConverter.mapToMediaItem(e as Map, addedByAutoplay: true))
          .where((e) => !seenIds.contains(e.id)));
      
      // 2. Artist top songs - 30%
      if (item.extras?['artist_token'] != null) {
        final Map artistRes = await SaavnAPI().getSongFromToken(item.extras!['artist_token'].toString(), 'artist', n: 6);
        final List artistSongs = artistRes['songs'] as List? ?? [];
        newRelated.addAll(artistSongs
            .map((e) => MediaItemConverter.mapToMediaItem(e as Map, addedByAutoplay: true))
            .where((e) => !seenIds.contains(e.id)));
      }

      // 3. Album songs - 15%
      if (item.extras?['album_id'] != null) {
        final Map albumRes = await SaavnAPI().fetchAlbumSongs(item.extras!['album_id'].toString());
        final List albumSongs = albumRes['songs'] as List? ?? [];
        newRelated.addAll(albumSongs
            .take(3)
            .map((e) => MediaItemConverter.mapToMediaItem(e as Map, addedByAutoplay: true))
            .where((e) => !seenIds.contains(e.id)));
      }

      // 4. Discovery (Top Searches / Trending) - 5%
      final List<String> topSearches = await SaavnAPI().getTopSearches();
      if (topSearches.isNotEmpty) {
        final String query = topSearches[math.Random().nextInt(topSearches.length)];
        final Map searchRes = await SaavnAPI().fetchSongSearchResults(searchQuery: query, count: 2);
        final List searchSongs = searchRes['songs'] as List? ?? [];
        newRelated.addAll(searchSongs
             .map((e) => MediaItemConverter.mapToMediaItem(e as Map, addedByAutoplay: true))
             .where((e) => !seenIds.contains(e.id)));
      }

      if (newRelated.isNotEmpty) {
        // Shuffle the new batch internally to maintain variety
        newRelated.shuffle();
        
        final List<MediaItem> currentPool = List.from(_relatedPoolSubject.value);
        currentPool.addAll(newRelated);
        
        // Use a Set to strictly maintain uniqueness across the whole pool
        final Set<String> poolIds = {};
        final List<MediaItem> uniquePool = [];
        for (var item in currentPool.reversed) {
          if (!poolIds.contains(item.id)) {
            uniquePool.insert(0, item);
            poolIds.add(item.id);
          }
        }
        
        // Maintain a healthy pool size (e.g., 50 items)
        if (uniquePool.length > 50) {
          uniquePool.removeRange(0, uniquePool.length - 50);
        }
        
        _relatedPoolSubject.add(uniquePool);
        log('Related Engine: Updated related pool. Total: ${uniquePool.length}');
      }
    } catch (e) {
      log('Related Engine Error: $e');
    }
  }

  AudioSource _itemToSource(MediaItem mediaItem) {
    AudioSource audioSource;
    final String url = mediaItem.extras?['url']?.toString() ?? '';
    final String artUri = mediaItem.artUri?.toString() ?? '';

    if (artUri.startsWith('file:')) {
      audioSource = AudioSource.uri(Uri.file(url));
    } else {
      if (downloadsBox.containsKey(mediaItem.id) && useDown) {
        audioSource = AudioSource.uri(
          Uri.file(
            (downloadsBox.get(mediaItem.id) as Map)['path'].toString(),
          ),
        );
      } else {
        if (url.isEmpty || url == 'null') {
          // Fallback for missing URL to prevent crash
          audioSource = AudioSource.uri(Uri.parse('about:blank'));
        } else {
          String urlString = url.replaceAll(
            '_96.',
            "_${preferredQuality.replaceAll(' kbps', '')}.",
          );
          Uri uri = Uri.parse(urlString);
          if (kIsWeb) {
            uri = WebHelper.getProxiedUri(uri);
          }
          audioSource = AudioSource.uri(uri);
        }
      }
    }

    _mediaItemExpando[audioSource] = mediaItem;
    return audioSource;
  }

  List<AudioSource> _itemsToSources(List<MediaItem> mediaItems) {
    preferredQuality = Hive.box('settings')
        .get('streamingQuality', defaultValue: '96 kbps')
        .toString();
    useDown = Hive.box('settings').get('useDown', defaultValue: true) as bool;
    return mediaItems.map(_itemToSource).toList();
  }

  @override
  Future<void> onTaskRemoved() async {
    final bool stopForegroundService = Hive.box('settings')
        .get('stopForegroundService', defaultValue: true) as bool;
    if (stopForegroundService) {
      await stop();
    }
    _queueSubscription?.cancel();
  }

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    switch (parentMediaId) {
      case AudioService.recentRootId:
        return _recentSubject.value;
      default:
        return queue.value;
    }
  }

  @override
  ValueStream<Map<String, dynamic>> subscribeToChildren(String parentMediaId) {
    switch (parentMediaId) {
      case AudioService.recentRootId:
        final stream = _recentSubject.map((_) => <String, dynamic>{});
        return _recentSubject.hasValue
            ? stream.shareValueSeeded(<String, dynamic>{})
            : stream.shareValue();
      default:
        return Stream.value(queue.value)
            .map((_) => <String, dynamic>{})
            .shareValue();
    }
  }

  Future<void> startService() async {
    final bool withPipeline =
        Hive.box('settings').get('supportEq', defaultValue: false) as bool;
    if (withPipeline && !kIsWeb && Platform.isAndroid) {
      final AudioPipeline pipeline = AudioPipeline(
        androidAudioEffects: [
          _equalizer,
        ],
      );
      _player = AudioPlayer(audioPipeline: pipeline);
    } else {
      _player = AudioPlayer();
    }
  }

  Future<void> addRecentlyPlayed(MediaItem mediaitem) async {
    List recentList = await Hive.box('cache')
        .get('recentSongs', defaultValue: [])?.toList() as List;

    final Map item = MediaItemConverter.mediaItemToMap(mediaitem);
    recentList.insert(0, item);

    final jsonList = recentList.map((item) => jsonEncode(item)).toList();
    final uniqueJsonList = jsonList.toSet().toList();
    recentList = uniqueJsonList.map((item) => jsonDecode(item)).toList();

    if (recentList.length > 30) {
      recentList = recentList.sublist(0, 30);
    }
    Hive.box('cache').put('recentSongs', recentList);
  }

  Future<void> addLastQueue(List<MediaItem> queue) async {
    final lastQueue =
        queue.map((item) => MediaItemConverter.mediaItemToMap(item)).toList();
    Hive.box('cache').put('lastQueue', lastQueue);
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) async {
    await _playlist.add(_itemToSource(mediaItem));
  }

  @override
  Future<void> addQueueItems(List<MediaItem> mediaItems) async {
    await _playlist.addAll(_itemsToSources(mediaItems));
  }

  @override
  Future<void> insertQueueItem(int index, MediaItem mediaItem) async {
    await _playlist.insert(index, _itemToSource(mediaItem));
  }

  @override
  Future<void> updateQueue(List<MediaItem> newQueue) async {
    if (newQueue.isEmpty) {
      await _playlist.clear();
      return;
    }
    
    // Web Stability: Instead of clear() which causes hangs/null errors on Web,
    // we use a more stable replacement strategy.
    final List<AudioSource> newSources = _itemsToSources(newQueue);
    final int oldLength = _playlist.length;
    
    await _playlist.addAll(newSources);
    if (oldLength > 0) {
      await _playlist.removeRange(0, oldLength);
    }
    
    addLastQueue(newQueue);
  }

  @override
  Future<void> updateMediaItem(MediaItem mediaItem) async {
    final index = queue.value.indexWhere((item) => item.id == mediaItem.id);
    if (index != -1) {
      _mediaItemExpando[_player!.sequence![index]] = mediaItem;
    }
  }

  @override
  Future<void> removeQueueItem(MediaItem mediaItem) async {
    final index = queue.value.indexOf(mediaItem);
    if (index != -1) {
      await _playlist.removeAt(index);
    }
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    await _playlist.removeAt(index);
  }

  @override
  Future<void> moveQueueItem(int oldIndex, int newIndex) async {
    final int? currentIndex = _player?.currentIndex;
    final String? currentId = mediaItem.value?.id;

    if (_player!.shuffleModeEnabled) {
      final List<MediaItem> currentView = List.from(queue.value);
      if (oldIndex < 0 || oldIndex >= currentView.length) return;
      
      final item = currentView.removeAt(oldIndex);
      final safeNewIndex = newIndex.clamp(0, currentView.length);
      currentView.insert(safeNewIndex, item);
      
      // Update data source with the new flattened order
      // Using the new stable updateQueue which prevents Web crashes
      await updateQueue(currentView);
      
      // Turn off shuffle mode to maintain the new authoritative order
      await setShuffleMode(AudioServiceShuffleMode.none);
      
      // Continuity: If we were playing a song, seek to its new position
      if (currentId != null) {
        final newPos = currentView.indexWhere((e) => e.id == currentId);
        if (newPos != -1 && newPos != _player?.currentIndex) {
          await _player?.seek(Duration.zero, index: newPos);
        }
      }
    } else {
      if (oldIndex < 0 || oldIndex >= _playlist.length) return;
      final safeNewIndex = newIndex.clamp(0, _playlist.length);
      
      await _playlist.move(oldIndex, safeNewIndex);
      
      // Continuity fix for non-shuffle mode:
      // If the current song was moved, seek to its new index to keep playing it.
      if (oldIndex == currentIndex && safeNewIndex != oldIndex) {
        await _player?.seek(Duration.zero, index: safeNewIndex);
      }
    }
  }

  @override
  Future<void> skipToNext() async {
    await _player!.seekToNext();
    if (kIsWeb) {
      play();
    }
  }

  @override
  Future<void> skipToPrevious() async {
    resetOnSkip =
        Hive.box('settings').get('resetOnSkip', defaultValue: false) as bool;
    if (resetOnSkip) {
      if ((_player?.position.inSeconds ?? 5) <= 5) {
        _player!.seekToPrevious();
      } else {
        _player!.seek(Duration.zero);
      }
    } else {
      _player!.seekToPrevious();
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= _playlist.children.length) return;

    _player!.seek(
      Duration.zero,
      index:
          _player!.shuffleModeEnabled ? _player!.shuffleIndices![index] : index,
    );
  }

  @override
  Future<void> play() => _player!.play();

  @override
  Future<void> pause() async {
    _player!.pause();
  }

  @override
  Future<void> seek(Duration position) => _player!.seek(position);

  @override
  Future<void> stop() async {
    await _player!.stop();
  }

  @override
  Future customAction(String name, [Map<String, dynamic>? extras]) {
    if (name == 'sleepTimer') {
      _sleepTimer?.cancel();
      if (extras?['time'] != null &&
          extras!['time'].runtimeType == int &&
          extras['time'] > 0 as bool) {
        _sleepTimer = Timer(Duration(minutes: extras['time'] as int), () {
          stop();
        });
      }
    }
    if (name == 'sleepCounter') {
      if (extras?['count'] != null &&
          extras!['count'].runtimeType == int &&
          extras['count'] > 0 as bool) {
        count = extras['count'] as int;
      }
    }

    if (name == 'setBandGain') {
      final bandIdx = extras!['band'] as int;
      final gain = extras['gain'] as double;
      _equalizerParams?.bands[bandIdx].setGain(gain);
    }

    if (name == 'setEqualizer') {
      _equalizer.setEnabled(extras!['value'] as bool);
    }

    if (name == 'getEqualizerParams') {
      return getEqParms();
    }
    return super.customAction(name, extras);
  }

  Future<Map> getEqParms() async {
    _equalizerParams ??= await _equalizer.parameters;
    final List<AndroidEqualizerBand> bands = _equalizerParams!.bands;
    final List<Map> bandList = bands
        .map(
          (e) => {
            'centerFrequency': e.centerFrequency,
            'gain': e.gain,
            'index': e.index
          },
        )
        .toList();

    return {
      'maxDecibels': _equalizerParams!.maxDecibels,
      'minDecibels': _equalizerParams!.minDecibels,
      'bands': bandList
    };
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode mode) async {
    final enabled = mode == AudioServiceShuffleMode.all;
    if (enabled) {
      await _player!.shuffle();
    }
    playbackState.add(playbackState.value.copyWith(shuffleMode: mode));
    await _player!.setShuffleModeEnabled(enabled);
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    playbackState.add(playbackState.value.copyWith(repeatMode: repeatMode));
    await _player!.setLoopMode(LoopMode.values[repeatMode.index]);
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed.add(speed);
    await _player!.setSpeed(speed);
  }

  @override
  Future<void> setVolume(double volume) async {
    this.volume.add(volume);
    await _player!.setVolume(volume);
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    switch (button) {
      case MediaButton.media:
        _handleMediaActionPressed();
        break;
      case MediaButton.next:
        await skipToNext();
        break;
      case MediaButton.previous:
        await skipToPrevious();
        break;
    }
  }

  late BehaviorSubject<int> _tappedMediaActionNumber;
  Timer? _timer;

  void _handleMediaActionPressed() {
    if (_timer == null) {
      _tappedMediaActionNumber = BehaviorSubject.seeded(1);
      _timer = Timer(const Duration(milliseconds: 800), () {
        final tappedNumber = _tappedMediaActionNumber.value;
        switch (tappedNumber) {
          case 1:
            if (playbackState.value.playing) {
              pause();
            } else {
              play();
            }
            break;
          case 2:
            skipToNext();
            break;
          case 3:
            skipToPrevious();
            break;
          default:
            break;
        }
        _tappedMediaActionNumber.close();
        _timer!.cancel();
        _timer = null;
      });
    } else {
      final current = _tappedMediaActionNumber.value;
      _tappedMediaActionNumber.add(current + 1);
    }
  }

  void _broadcastState(PlaybackEvent event) {
    final playing = _player!.playing;
    final queueIndex = getQueueIndex(
      event.currentIndex,
      _player!.shuffleIndices,
      shuffleModeEnabled: _player!.shuffleModeEnabled,
    );
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player!.processingState]!,
        playing: playing,
        updatePosition: _player!.position,
        bufferedPosition: _player!.bufferedPosition,
        speed: _player!.speed,
        queueIndex: queueIndex,
      ),
    );
  }

  /// CONTINUOUS PLAYBACK ENGINE: Auto-extends the queue from the Related Pool
  Future<void> _ensureQueueExtended({bool force = false}) async {
    if (!recommend || _isExtending) return;

    final List<MediaItem> currentQueue = queue.value;
    final int currentIndex = _player!.currentIndex ?? 0;
    
    // Threshold: Extend if less than 3 tracks remain or if forced (completed state)
    if (!force && (currentQueue.length - currentIndex > 3)) return;

    _isExtending = true;
    try {
      final List<MediaItem> pool = _relatedPoolSubject.value;
      if (pool.isEmpty) {
        // Fallback: If pool is empty, generate some immediately
        final MediaItem? currentItem = mediaItem.value;
        if (currentItem != null) await _generateRelated(currentItem);
      }

      final List<MediaItem> freshPool = _relatedPoolSubject.value;
      if (freshPool.isEmpty) return;

      // Filter out items already in queue
      final Set<String> queueIds = currentQueue.map((e) => e.id).toSet();
      final List<MediaItem> candidates = freshPool.where((item) => !queueIds.contains(item.id)).toList();

      if (candidates.isNotEmpty) {
        // Take up to 10 items from pool
        final int toTake = candidates.length > 10 ? 10 : candidates.length;
        final List<MediaItem> toAppend = candidates.take(toTake).toList();
        
        await addQueueItems(toAppend);
        log('Playback Engine: Auto-extended queue with ${toAppend.length} items from related pool.');
      }
    } catch (e) {
      log('Playback Engine Error: $e');
    } finally {
      _isExtending = false;
    }
  }
}
