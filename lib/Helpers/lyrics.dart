import 'dart:convert';
import 'package:audiotagger/audiotagger.dart';
import 'package:audiotagger/models/tag.dart';
import 'package:http/http.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/Helpers/web_helper.dart';

// ignore: avoid_classes_with_only_static_members
class Lyrics {
  static Future<String> getLyrics({
    required String id,
    required String title,
    required String artist,
    required bool saavnHas,
  }) async {
    try {
      if (saavnHas) {
        print('Trying Saavn...');
        final saavn = await getSaavnLyrics(id);
        if (saavn.isNotEmpty) return saavn;
      }

      print('Trying Lyrics.ovh...');
      final ovh = await getOvhLyrics(title: title, artist: artist);
      if (ovh.isNotEmpty) return ovh;

      print('Trying Musixmatch...');
      final musix = await getMusixMatchLyrics(title: title, artist: artist);
      if (musix.isNotEmpty) return musix;

      print('Trying Google Lyrics...');
      return await getGoogleLyrics(title: title, artist: artist);
    } catch (e, stack) {
      print('Lyrics fetch error: $e\n$stack');
      return '';
    }
  }

  static Future<String> getOvhLyrics({
    required String title,
    required String artist,
  }) async {
    try {
      final String cleanTitle = title.split(' (').first.split(' - ').first;
      final String urlString = 'https://api.lyrics.ovh/v1/$artist/$cleanTitle';
      final uri = Uri.parse(Uri.encodeFull(urlString));
      final proxiedUri = kIsWeb ? WebHelper.getProxiedUri(uri) : uri;
      
      final res = await get(proxiedUri).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final Map data = json.decode(res.body);
        return (data['lyrics'] ?? '').toString().trim();
      }
      return '';
    } catch (e) {
      print('getOvhLyrics error: $e');
      return '';
    }
  }

  static Future<String> getSaavnLyrics(String id) async {
    try {
      Uri lyricsUrl = Uri.https(
        'www.jiosaavn.com',
        '/api.php?__call=lyrics.getLyrics&lyrics_id=$id&ctx=web6dot0&api_version=4&_format=json',
      );
      
      if (kIsWeb) {
        lyricsUrl = WebHelper.getProxiedUri(lyricsUrl);
      }

      final Response res = kIsWeb 
        ? await get(lyricsUrl).timeout(const Duration(seconds: 10))
        : await get(lyricsUrl, headers: {
            'Accept': 'application/json',
          }).timeout(const Duration(seconds: 10));

      if (res.statusCode != 200 || res.body.isEmpty) return '';
      
      // Safety check for JSON content
      if (!res.body.contains('-->') && !res.body.startsWith('{')) return '';

      final List<String> rawLyrics = res.body.split('-->');
      if (rawLyrics.length < 2) return '';

      final fetchedLyrics = json.decode(rawLyrics[1]);
      return (fetchedLyrics['lyrics'] ?? '')
          .toString()
          .replaceAll('<br>', '\n');
    } catch (e) {
      print('getSaavnLyrics error: $e');
      return '';
    }
  }

  static Future<String> getGoogleLyrics({
    required String title,
    required String artist,
  }) async {
    const String baseUrl =
        'https://www.google.com/search?client=safari&rls=en&ie=UTF-8&oe=UTF-8&q=';
    const String delimiter1 =
        '</div></div></div></div><div class="hwc"><div class="BNeawe tAd8D AP7Wnd"><div><div class="BNeawe tAd8D AP7Wnd">';
    const String delimiter2 =
        '</div></div></div></div></div><div><span class="hwc"><div class="BNeawe uEec3 AP7Wnd">';

    Future<String> fetchAndParse(String query) async {
      try {
        final uri = Uri.parse(Uri.encodeFull('$baseUrl$query'));
        final proxiedUri = kIsWeb ? WebHelper.getProxiedUri(uri) : uri;
        final res = await get(proxiedUri).timeout(const Duration(seconds: 10));
        String html = res.body;

        if (!html.contains(delimiter1) || !html.contains(delimiter2)) {
          return '';
        }

        final firstSplit = html.split(delimiter1);
        if (firstSplit.length < 2) return '';

        final secondSplit = firstSplit[1].split(delimiter2);
        if (secondSplit.isEmpty) return '';

        final lyrics = secondSplit.first;
        if (lyrics.contains('<meta charset="UTF-8">')) return '';

        return lyrics.trim();
      } catch (e) {
        return '';
      }
    }

    String result = await fetchAndParse('$title by $artist lyrics');
    if (result.isEmpty) {
      result = await fetchAndParse('$title by $artist song lyrics');
    }
    if (result.isEmpty) {
      result = await fetchAndParse('${title.split("-").first} by $artist lyrics');
    }

    return result;
  }

  static Future<String> getOffLyrics(String path) async {
    try {
      final Audiotagger tagger = Audiotagger();
      final Tag? tags = await tagger.readTags(path: path);
      return tags?.lyrics ?? '';
    } catch (e) {
      print('getOffLyrics error: $e');
      return '';
    }
  }

  static Future<String> getLyricsLink(String song, String artist) async {
    try {
      const String authority = 'www.musixmatch.com';
      final String path = '/search/$song $artist';
      final Uri uri = Uri.https(authority, path);
      final proxiedUri = kIsWeb ? WebHelper.getProxiedUri(uri) : uri;
      final Response res = await get(proxiedUri)
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return '';
      final match = RegExp(r'href=\"(\/lyrics\/.*?)\"').firstMatch(res.body);
      return match == null ? '' : match[1]!;
    } catch (e) {
      print('getLyricsLink error: $e');
      return '';
    }
  }

  static Future<String> scrapLink(String unencodedPath) async {
    try {
      const String authority = 'www.musixmatch.com';
      final Uri uri = Uri.https(authority, unencodedPath);
      final proxiedUri = kIsWeb ? WebHelper.getProxiedUri(uri) : uri;
      final Response res =
          await get(proxiedUri).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200 || res.body.isEmpty) return '';

      final List<String?> lyrics = RegExp(
        r'<span class=\"lyrics__content__ok\">(.*?)<\/span>',
        dotAll: true,
      ).allMatches(res.body).map((m) => m[1]).toList();

      return lyrics.isEmpty ? '' : lyrics.join('\n');
    } catch (e) {
      print('scrapLink error: $e');
      return '';
    }
  }

  static Future<String> getMusixMatchLyrics({
    required String title,
    required String artist,
  }) async {
    try {
      final String link = await getLyricsLink(title, artist);
      if (link.isEmpty) return '';
      return await scrapLink(link);
    } catch (e) {
      print('getMusixMatchLyrics error: $e');
      return '';
    }
  }
}
