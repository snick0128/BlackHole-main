import 'dart:ui';
import 'package:soul/CustomWidgets/collage.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:soul/CustomWidgets/miniplayer.dart';
import 'package:soul/CustomWidgets/snackbar.dart';
import 'package:soul/CustomWidgets/textinput_dialog.dart';
import 'package:soul/Helpers/import_export_playlist.dart';
import 'package:soul/Screens/Library/import.dart';
import 'package:soul/Screens/Library/liked.dart';
import 'package:soul/Screens/Search/search.dart';
import 'package:flutter/material.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';

class PlaylistScreen extends StatefulWidget {
  @override
  _PlaylistScreenState createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  final Box settingsBox = Hive.box('settings');
  final List playlistNames =
      Hive.box('settings').get('playlistNames')?.toList() as List? ??
          ['Favorite Songs'];
  Map playlistDetails =
      Hive.box('settings').get('playlistDetails', defaultValue: {}) as Map;
  @override
  Widget build(BuildContext context) {
    if (!playlistNames.contains('Favorite Songs')) {
      playlistNames.insert(0, 'Favorite Songs');
      settingsBox.put('playlistNames', playlistNames);
    }

    return GradientContainer(
      child: Column(
        children: [
          Expanded(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(
                title: Text(
                  AppLocalizations.of(context)!.playlists,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: Colors.white,
                  ),
                ),
                centerTitle: true,
                backgroundColor: Colors.transparent,
                elevation: 0,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.search_rounded),
                    tooltip: AppLocalizations.of(context)!.search,
                    onPressed: () {
                      SearchPage.open(context, autofocus: true);
                    },
                  ),
                ],
              ),
              body: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      title: Text(
                        AppLocalizations.of(context)!.createPlaylist,
                        style: const TextStyle(
                          color: Colors.white,
                        ),
                      ),
                      leading: SizedBox.square(
                        dimension: 50,
                        child: Center(
                          child: Icon(
                            Icons.add_rounded,
                            color: Theme.of(context).iconTheme.color,
                          ),
                        ),
                      ),
                      onTap: () async {
                        await showTextInputDialog(
                          context: context,
                          title:
                              AppLocalizations.of(context)!.createNewPlaylist,
                          initialText: '',
                          keyboardType: TextInputType.name,
                          onSubmitted: (String value) async {
                            final RegExp avoid = RegExp(r'[\.\\\*\:\"\?#/;\|]');
                            value.replaceAll(avoid, '').replaceAll('  ', ' ');
                            if (value.trim() == '') {
                              value = 'Playlist ${playlistNames.length}';
                            }
                            while (playlistNames.contains(value) ||
                                await Hive.boxExists(value)) {
                              // ignore: use_string_buffers
                              value = '$value (1)';
                            }
                            playlistNames.add(value);
                            settingsBox.put('playlistNames', playlistNames);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      title: Text(
                        AppLocalizations.of(context)!.importPlaylist,
                        style: TextStyle(
                          color: Colors.white,
                        ),
                      ),
                      leading: SizedBox.square(
                        dimension: 50,
                        child: Center(
                          child: Icon(
                            MdiIcons.import,
                            color: Theme.of(context).iconTheme.color,
                          ),
                        ),
                      ),
                      onTap: () async {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ImportPlaylist(),
                          ),
                        );
                      },
                    ),
                    if (playlistNames.length > 1)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        title: Text(
                          AppLocalizations.of(context)!.mergePlaylists,
                          style: TextStyle(color: Colors.white),
                        ),
                        leading: SizedBox.square(
                          dimension: 50,
                          child: Center(
                            child: Icon(
                              Icons.merge_type_rounded,
                              color: Theme.of(context).iconTheme.color,
                            ),
                          ),
                        ),
                        onTap: () async {
                          final List<int> checked = [];
                          showDialog(
                            context: context,
                            builder: (BuildContext context) {
                              return StatefulBuilder(
                                builder: (
                                  BuildContext context,
                                  StateSetter setStt,
                                ) {
                                  return BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                                    child: AlertDialog(
                                      backgroundColor: Theme.of(context).brightness == Brightness.dark
                                          ? Colors.grey[900]!.withOpacity(0.8)
                                          : Colors.white.withOpacity(0.9),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20.0),
                                        side: BorderSide(
                                          color: Theme.of(context).colorScheme.secondary.withOpacity(0.4),
                                          width: 1.5,
                                        ),
                                      ),
                                      contentPadding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                                      content: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            AppLocalizations.of(context)!.mergePlaylists,
                                            style: TextStyle(
                                              color: Theme.of(context).colorScheme.secondary,
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: 600,
                                            child: ListView.builder(
                                              shrinkWrap: true,
                                              physics: const BouncingScrollPhysics(),
                                              padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                                              itemCount: playlistNames.length,
                                              itemBuilder: (context, index) {
                                                final String name =
                                                    playlistNames[index].toString();
                                                final String showName =
                                                    playlistDetails.containsKey(name)
                                                        ? playlistDetails[name]
                                                                    ['name']
                                                                ?.toString() ??
                                                            name
                                                        : name;
                                                return CheckboxListTile(
                                                  activeColor: Theme.of(context)
                                                      .colorScheme
                                                      .secondary,
                                                  checkColor: Theme.of(context)
                                                              .colorScheme
                                                              .secondary ==
                                                          Colors.white
                                                      ? Colors.black
                                                      : null,
                                                  value: checked.contains(index),
                                                  onChanged: (value) {
                                                    if (value ?? false) {
                                                      checked.add(index);
                                                    } else {
                                                      checked.remove(index);
                                                    }
                                                    setStt(() {});
                                                  },
                                                  title: Text(
                                                    showName,
                                                    style: TextStyle(
                                                      color: Colors.white,
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                  subtitle: playlistDetails[name] ==
                                                              null ||
                                                          playlistDetails[name]
                                                                  ['count'] ==
                                                              null ||
                                                          playlistDetails[name]
                                                                  ['count'] ==
                                                              0
                                                      ? null
                                                      : Text(
                                                          '${playlistDetails[name]['count']} ${AppLocalizations.of(context)!.songs}',
                                                          style: TextStyle(
                                                            color: Colors.white70,
                                                          ),
                                                        ),
                                                  secondary: (playlistDetails[
                                                                  name] ==
                                                              null ||
                                                          playlistDetails[name]
                                                                  ['imagesList'] ==
                                                              null ||
                                                          (playlistDetails[name]
                                                                      ['imagesList']
                                                                  as List)
                                                              .isEmpty)
                                                      ? Card(
                                                          elevation: 5,
                                                          color: Colors.transparent,
                                                          shape:
                                                              RoundedRectangleBorder(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                              7.0,
                                                            ),
                                                          ),
                                                          clipBehavior:
                                                              Clip.antiAlias,
                                                          child: SizedBox(
                                                            height: 50,
                                                            width: 50,
                                                            child: name ==
                                                                    'Favorite Songs'
                                                                ? const Image(
                                                                    image: AssetImage(
                                                                      'assets/cover.jpg',
                                                                    ),
                                                                  )
                                                                : const Image(
                                                                    image: AssetImage(
                                                                      'assets/album.png',
                                                                    ),
                                                                  ),
                                                          ),
                                                        )
                                                      : Collage(
                                                          imageList:
                                                              playlistDetails[name]
                                                                      ['imagesList']
                                                                  as List,
                                                          showGrid: true,
                                                          placeholderImage:
                                                              'assets/cover.jpg',
                                                        ),
                                                );
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                      actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                                      actions: [
                                        TextButton(
                                          onPressed: () {
                                            Navigator.pop(context);
                                          },
                                          child: Text(
                                            AppLocalizations.of(context)!.cancel,
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Theme.of(context).colorScheme.secondary,
                                            foregroundColor: Theme.of(context).colorScheme.secondary.computeLuminance() > 0.5
                                                ? Colors.black
                                                : Colors.white,
                                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            elevation: 0,
                                          ),
                                          onPressed: () async {
                                            try {
                                              final List<String>
                                                  playlistsToMerge = checked
                                                      .map(
                                                        (int e) =>
                                                            playlistNames[e]
                                                                .toString(),
                                                      )
                                                      .toList();
                                              if (playlistsToMerge
                                                  .contains('Favorite Songs')) {
                                                playlistsToMerge
                                                    .remove('Favorite Songs');
                                                playlistsToMerge.insert(
                                                  0,
                                                  'Favorite Songs',
                                                );
                                              }
                                              if (playlistsToMerge.length > 1) {
                                                final finalMap = {};
                                                for (final String playlistName
                                                    in playlistsToMerge
                                                        .sublist(1)) {
                                                  try {
                                                    final Box playlistBox =
                                                        await Hive.openBox(
                                                      playlistName,
                                                    );
                                                    final Map songsMap =
                                                        playlistBox.toMap();
                                                    finalMap.addAll(songsMap);
                                                    await playlistDetails
                                                        .remove(playlistName);
                                                    playlistNames
                                                        .remove(playlistName);
                                                    await playlistBox
                                                        .deleteFromDisk();
                                                  } catch (e) {
                                                    ShowSnackBar().showSnackBar(
                                                      context,
                                                      'Error merging $playlistName: $e',
                                                    );
                                                  }
                                                }
                                                final Box finalPlaylistBox =
                                                    await Hive.openBox(
                                                  playlistsToMerge.first,
                                                );
                                                finalPlaylistBox.putAll(finalMap);

                                                await settingsBox.put(
                                                  'playlistDetails',
                                                  playlistDetails,
                                                );

                                                await settingsBox.put(
                                                  'playlistNames',
                                                  playlistNames,
                                                );
                                              }
                                            } catch (e) {
                                              ShowSnackBar().showSnackBar(
                                                context,
                                                'Error: $e',
                                              );
                                            }
                                            Navigator.pop(context);
                                          },
                                          child: Text(
                                            AppLocalizations.of(context)!.ok,
                                            style: const TextStyle(fontWeight: FontWeight.bold),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                    ValueListenableBuilder(
                      valueListenable: settingsBox.listenable(),
                      builder: (
                        BuildContext context,
                        Box box,
                        Widget? child,
                      ) {
                        final List playlistNamesValue = box.get(
                              'playlistNames',
                              defaultValue: ['Favorite Songs'],
                            )?.toList() as List? ??
                            ['Favorite Songs'];
                        return ListView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          shrinkWrap: true,
                          itemCount: playlistNamesValue.length,
                          itemBuilder: (context, index) {
                            final String name =
                                playlistNamesValue[index].toString();
                            final String showName = playlistDetails
                                    .containsKey(name)
                                ? playlistDetails[name]['name']?.toString() ??
                                    name
                                : name;
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              leading: (playlistDetails[name] == null ||
                                      playlistDetails[name]['imagesList'] ==
                                          null ||
                                      (playlistDetails[name]['imagesList']
                                              as List)
                                          .isEmpty)
                                  ? Card(
                                      elevation: 5,
                                      color: Colors.transparent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(7.0),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: SizedBox(
                                        height: 50,
                                        width: 50,
                                        child: name == 'Favorite Songs'
                                            ? const Image(
                                                image: AssetImage(
                                                  'assets/cover.jpg',
                                                ),
                                              )
                                            : const Image(
                                                image: AssetImage(
                                                  'assets/album.png',
                                                ),
                                              ),
                                      ),
                                    )
                                  : Collage(
                                      imageList: playlistDetails[name]
                                          ['imagesList'] as List,
                                      showGrid: true,
                                      placeholderImage: 'assets/cover.jpg',
                                    ),
                                title: Text(
                                  showName,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: playlistDetails[name] == null ||
                                        playlistDetails[name]['count'] == null ||
                                        playlistDetails[name]['count'] == 0
                                    ? null
                                    : Text(
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: Colors.white),
                                        '${playlistDetails[name]['count']} ${AppLocalizations.of(context)!.songs}',
                                      ),
                              trailing: PopupMenuButton(
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  color: Theme.of(context).iconTheme.color,
                                ),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(15.0),
                                  ),
                                ),
                                onSelected: (int? value) async {
                                  if (value == 1) {
                                    exportPlaylist(
                                      context,
                                      name,
                                      playlistDetails.containsKey(name)
                                          ? playlistDetails[name]['name']
                                                  ?.toString() ??
                                              name
                                          : name,
                                    );
                                  }
                                  if (value == 2) {
                                    sharePlaylist(
                                      context,
                                      name,
                                      playlistDetails.containsKey(name)
                                          ? playlistDetails[name]['name']
                                                  ?.toString() ??
                                              name
                                          : name,
                                    );
                                  }
                                  if (value == 0) {
                                    ShowSnackBar().showSnackBar(
                                      context,
                                      '${AppLocalizations.of(context)!.deleted} $showName',
                                    );
                                    playlistDetails.remove(name);
                                    await settingsBox.put(
                                      'playlistDetails',
                                      playlistDetails,
                                    );
                                    await playlistNames.removeAt(index);
                                    await settingsBox.put(
                                      'playlistNames',
                                      playlistNames,
                                    );
                                    await Hive.openBox(name);
                                    await Hive.box(name).deleteFromDisk();
                                  }
                                  if (value == 3) {
                                    await showTextInputDialog(
                                      context: context,
                                      title: AppLocalizations.of(context)!.rename,
                                      initialText: showName,
                                      keyboardType: TextInputType.name,
                                      onSubmitted: (value) async {
                                        playlistDetails[name] == null
                                            ? playlistDetails.addAll({
                                                name: {'name': value.trim()}
                                              })
                                            : playlistDetails[name].addAll({
                                                'name': value.trim()
                                              });

                                        await settingsBox.put(
                                          'playlistDetails',
                                          playlistDetails,
                                        );
                                        Navigator.pop(context);
                                      },
                                    );
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (name != 'Favorite Songs')
                                    PopupMenuItem(
                                      value: 3,
                                      child: Row(
                                        children: [
                                             Icon(
                                           Icons.edit_rounded,
                                           color: Theme.of(context).iconTheme.color,
                                         ),
                                           SizedBox(width: 10.0),
                                          Text(
                                            AppLocalizations.of(context)!
                                                .rename,
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (name != 'Favorite Songs')
                                    PopupMenuItem(
                                      value: 0,
                                      child: Row(
                                        children: [
                                             Icon(
                                           Icons.delete_rounded,
                                           color: Theme.of(context).iconTheme.color,
                                         ),
                                           SizedBox(width: 10.0),
                                          Text(
                                            AppLocalizations.of(context)!
                                                .delete,
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  PopupMenuItem(
                                    value: 1,
                                    child: Row(
                                      children: [
                                         Icon(
                                           MdiIcons.export,
                                           color: Theme.of(context).iconTheme.color,
                                         ),
                                        const SizedBox(width: 10.0),
                                        Text(
                                          AppLocalizations.of(context)!.export,
                                          style: TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 2,
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.share_rounded,
                                          color: Theme.of(context).iconTheme.color,
                                        ),
                                        const SizedBox(width: 10.0),
                                        Text(
                                          AppLocalizations.of(context)!.share,
                                          style: TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              onTap: () async {
                                await Hive.openBox(name);
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => LikedSongs(
                                      playlistName: name,
                                      showName:
                                          playlistDetails.containsKey(name)
                                              ? playlistDetails[name]['name']
                                                      ?.toString() ??
                                                  name
                                              : name,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    )
                  ],
                ),
              ),
            ),
          ),
          const MiniPlayer(),
        ],
      ),
    );
  }
}
