import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:convert';
import 'dart:developer';
import 'package:soul/Helpers/web_utils.dart';
import 'package:http/http.dart' as http;

import 'package:soul/Helpers/config.dart';
import 'package:soul/Helpers/route_handler.dart';
import 'package:soul/Screens/About/about.dart';
import 'package:soul/Screens/Home/home.dart';
import 'package:soul/Helpers/a2hs_helper.dart';
import 'package:soul/Screens/Library/downloads.dart';
import 'package:soul/Screens/Library/nowplaying.dart';
import 'package:soul/Screens/Library/playlists.dart';
import 'package:soul/Screens/Library/recent.dart';
import 'package:soul/Screens/Player/audioplayer.dart';
import 'package:soul/Screens/Settings/setting.dart';
import 'package:soul/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:soul/Screens/initial.dart';

// Platform-specific imports - use stub for web
import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'package:audio_service/audio_service.dart';
import 'package:soul/Services/audio_service.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:path_provider/path_provider.dart' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';

const String APP_VERSION = '2024.02.10.01';

Future<void> _checkWebUpdate() async {
  if (!kIsWeb) return;
  
  // Skip check on local development to avoid infinite loops
  final String hostname = WebUtils.hostname;
  if (hostname == 'localhost' || hostname == '127.0.0.1') {
    log('Local development detected ($hostname). Skipping web update check.');
    return;
  }

  try {
    // Fetch version.json with no-cache headers
    final response = await http.get(
      Uri.parse('/version.json?v=${DateTime.now().millisecondsSinceEpoch}'),
      headers: {
        'Cache-Control': 'no-cache, no-store, must-revalidate',
        'Pragma': 'no-cache',
        'Expires': '0',
      },
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> data = jsonDecode(response.body);
      final String? serverVersion = data['version'];
      
      if (serverVersion != null && serverVersion != APP_VERSION) {
        log('New version detected ($serverVersion). Current: $APP_VERSION. Triggering hard reload...');
        // Perform hard reload using JS
        WebUtils.hardReload();
      }
    }
  } catch (e) {
    log('Failed to check for web update: $e');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  if (kIsWeb) {
    await _checkWebUpdate();
    await Hive.initFlutter();
  } else {
    await Hive.initFlutter(Platform.isWindows || Platform.isLinux || Platform.isMacOS ? 'Soul' : null);
  }
  
  // ONLY open settings box first to register theme
  await openHiveBox('settings');
  GetIt.I.registerSingleton<MyTheme>(MyTheme());

  // For Web and Deep links: Ensure essential services are ready
  // before running the app.
  if (kIsWeb) {
    print('Web detected, initializing services in main()...');
    await openHiveBox('downloads');
    await openHiveBox('Favorite Songs');
    await openHiveBox('cache', limit: true);
    await startService();
    print('All services initialized in main()');
  }

  runApp(MyApp()); 
}

Future<void> setOptimalDisplayMode() async {
  final List<DisplayMode> supported = await FlutterDisplayMode.supported;
  final DisplayMode active = await FlutterDisplayMode.active;

  final List<DisplayMode> sameResolution = supported
      .where((DisplayMode m) => m.width == active.width && m.height == active.height)
      .toList()
    ..sort((DisplayMode a, DisplayMode b) => b.refreshRate.compareTo(a.refreshRate));

  final DisplayMode mostOptimalMode = sameResolution.isNotEmpty ? sameResolution.first : active;
  await FlutterDisplayMode.setPreferredMode(mostOptimalMode);
}

Future<void> startService() async {
  if (GetIt.I.isRegistered<AudioPlayerHandler>()) {
    print('Audio service already registered');
    return;
  }
  print('Initializing audio service...');
  final AudioPlayerHandler audioHandler = await AudioService.init(
    builder: () => AudioPlayerHandlerImpl(),
    config: AudioServiceConfig(
      androidNotificationChannelId: 'com.shadow.blackhole.channel.audio',
      androidNotificationChannelName: 'Soul',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'drawable/ic_stat_music_note',
      androidShowNotificationBadge: true,
      notificationColor: Colors.grey[900],
    ),
  );
  GetIt.I.registerSingleton<AudioPlayerHandler>(audioHandler);
  print('Audio service registered successfully');
}

Future<void> openHiveBox(String boxName, {bool limit = false}) async {
  final box = await Hive.openBox(boxName).onError((error, stackTrace) async {
    if (!kIsWeb) {
      try {
        final Directory dir = await getApplicationDocumentsDirectory();
        final String dirPath = dir.path;
        var dbFile = File('$dirPath/$boxName.hive');
        if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
          dbFile = File('$dirPath/Soul/$boxName.hive');
        }
      } catch (e) {
        // Ignore file system errors on web
      }
    }
    print('Failed to open $boxName Box: $error'); 
    throw 'Failed to open $boxName Box\nError: $error';
  });

  if (limit && box.length > 500) {
    box.clear();
  }
}

// Web-specific service initialization
Future<void> startServiceWeb() async {
  // For web, we use a simplified audio handler
  GetIt.I.registerSingleton<MyTheme>(MyTheme());
  print('Web audio service initialized');
}


class MyApp extends StatefulWidget {
  @override
  _MyAppState createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Locale _locale = const Locale('en', '');
  late StreamSubscription _intentDataStreamSubscription;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  void dispose() {
    _intentDataStreamSubscription.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    final String lang =
        Hive.box('settings').get('lang', defaultValue: 'English') as String;
    final Map<String, String> codes = {
      'Chinese': 'zh',
      'Czech': 'cs',
      'Dutch': 'nl',
      'English': 'en',
      'French': 'fr',
      'German': 'de',
      'Hebrew': 'he',
      'Hindi': 'hi',
      'Hungarian': 'hu',
      'Indonesian': 'id',
      'Italian': 'it',
      'Polish': 'pl',
      'Portuguese': 'pt',
      'Russian': 'ru',
      'Spanish': 'es',
      'Tamil': 'ta',
      'Turkish': 'tr',
      'Ukrainian': 'uk',
      'Urdu': 'ur',
    };
    _locale = Locale(codes[lang]!);

    AppTheme.currentTheme.addListener(() {
      setState(() {});
    });

    // Uncomment to enable sharing intent:
    // _intentDataStreamSubscription = ReceiveSharingIntent.getTextStream().listen(
    //   (String value) => handleSharedText(value, navigatorKey),
    //   onError: (err) {},
    // );
    // ReceiveSharingIntent.getInitialText().then((String? value) {
    //   if (value != null) handleSharedText(value, navigatorKey);
    // });
  }

  void setLocale(Locale value) {
    setState(() {
      _locale = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    return MaterialApp(
      title: 'Soul',
      restorationScopeId: 'Soul',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: AppTheme.lightTheme(context: context),
      darkTheme: AppTheme.darkTheme(context: context),
      locale: _locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('zh', ''),
        Locale('cs', ''),
        Locale('nl', ''),
        Locale('en', ''),
        Locale('fr', ''),
        Locale('de', ''),
        Locale('he', ''),
        Locale('hi', ''),
        Locale('hu', ''),
        Locale('id', ''),
        Locale('it', ''),
        Locale('pl', ''),
        Locale('pt', ''),
        Locale('ru', ''),
        Locale('es', ''),
        Locale('ta', ''),
        Locale('tr', ''),
        Locale('uk', ''),
        Locale('ur', ''),
      ],
      routes: {
        '/': (context) => const InitialScreen(),
        '/home': (context) => HomePage(),
        '/setting': (context) => const SettingPage(),
        '/about': (context) => AboutScreen(),
        '/playlists': (context) => PlaylistScreen(),
        '/nowplaying': (context) => NowPlaying(),
        '/recent': (context) => RecentlyPlayed(),
        '/downloads': (context) => const Downloads(),
      },
      navigatorKey: navigatorKey,
      onGenerateRoute: (RouteSettings settings) {
        return HandleRoute.handleRoute(settings.name);
      },
      builder: (context, child) {
        return GestureDetector(
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: child,
        );
      },
    );
  }
}
