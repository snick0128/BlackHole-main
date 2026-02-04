import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:soul/CustomWidgets/copy_clipboard.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:soul/CustomWidgets/popup.dart';
import 'package:soul/CustomWidgets/snackbar.dart';
import 'package:soul/CustomWidgets/textinput_dialog.dart';
import 'package:soul/Helpers/backup_restore.dart';
import 'package:soul/Helpers/config.dart';
// import 'package:soul/Helpers/countrycodes.dart';
import 'package:soul/Helpers/picker.dart';
import 'package:soul/Helpers/supabase.dart';
import 'package:soul/Screens/Home/saavn.dart' as home_screen;
import 'package:soul/Screens/Settings/player_gradient.dart';
// import 'package:soul/Screens/Top Charts/top.dart' as top_screen;
import 'package:soul/Services/ext_storage_provider.dart';
import 'package:soul/main.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingPage extends StatefulWidget {
  final Function? callback;
  const SettingPage({this.callback});
  @override
  _SettingPageState createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  String? appVersion;
  final Box settingsBox = Hive.box('settings');
  final MyTheme currentTheme = GetIt.I<MyTheme>();
  String downloadPath = Hive.box('settings')
      .get('downloadPath', defaultValue: '/storage/emulated/0/Music') as String;
  String autoBackPath = Hive.box('settings').get(
    'autoBackPath',
    defaultValue: '/storage/emulated/0/BlackHole/Backups',
  ) as String;
  final ValueNotifier<bool> includeOrExclude = ValueNotifier<bool>(
    Hive.box('settings').get('includeOrExclude', defaultValue: false) as bool,
  );
  List includedExcludedPaths = Hive.box('settings')
      .get('includedExcludedPaths', defaultValue: []) as List;
  List blacklistedHomeSections = Hive.box('settings')
      .get('blacklistedHomeSections', defaultValue: []) as List;
  String streamingQuality = Hive.box('settings')
      .get('streamingQuality', defaultValue: '96 kbps') as String;
  String ytQuality =
      Hive.box('settings').get('ytQuality', defaultValue: 'Low') as String;
  String downloadQuality = Hive.box('settings')
      .get('downloadQuality', defaultValue: '320 kbps') as String;
  String ytDownloadQuality = Hive.box('settings')
      .get('ytDownloadQuality', defaultValue: 'High') as String;
  String lang =
      Hive.box('settings').get('lang', defaultValue: 'English') as String;
  String canvasColor =
      Hive.box('settings').get('canvasColor', defaultValue: 'Grey') as String;
  String cardColor =
      Hive.box('settings').get('cardColor', defaultValue: 'Grey900') as String;
  String theme =
      Hive.box('settings').get('theme', defaultValue: 'Default') as String;
  Map userThemes =
      Hive.box('settings').get('userThemes', defaultValue: {}) as Map;
  String region =
      Hive.box('settings').get('region', defaultValue: 'India') as String;
  bool useProxy =
      Hive.box('settings').get('useProxy', defaultValue: false) as bool;
  String themeColor =
      Hive.box('settings').get('themeColor', defaultValue: 'Teal') as String;
  int colorHue = Hive.box('settings').get('colorHue', defaultValue: 400) as int;
  int downFilename =
      Hive.box('settings').get('downFilename', defaultValue: 0) as int;
  List<String> languages = [
    'Hindi',
    'English',
    'Punjabi',
    'Tamil',
    'Telugu',
    'Marathi',
    'Gujarati',
    'Bengali',
    'Kannada',
    'Bhojpuri',
    'Malayalam',
    'Urdu',
    'Haryanvi',
    'Rajasthani',
    'Odia',
    'Assamese'
  ];
  List miniButtonsOrder = Hive.box('settings').get(
    'miniButtonsOrder',
    defaultValue: ['Like', 'Previous', 'Play/Pause', 'Next', 'Download'],
  ) as List;
  List preferredLanguage = Hive.box('settings')
      .get('preferredLanguage', defaultValue: ['Hindi'])?.toList() as List;
  List preferredMiniButtons = Hive.box('settings').get(
    'preferredMiniButtons',
    defaultValue: ['Like', 'Play/Pause', 'Next'],
  )?.toList() as List;

  @override
  void initState() {
    main();
    super.initState();
  }

  Future<void> main() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    appVersion = packageInfo.version;
    setState(
      () {},
    );
  }

  bool compareVersion(String latestVersion, String currentVersion) {
    bool update = false;
    final List<String> latestList = latestVersion.split('.');
    final List<String> currentList = currentVersion.split('.');

    for (int i = 0; i < latestList.length; i++) {
      try {
        if (int.parse(latestList[i]) > int.parse(currentList[i])) {
          update = true;
          break;
        }
      } catch (e) {
        break;
      }
    }

    return update;
  }

  @override
  Widget build(BuildContext context) {
    final List<String> userThemesList = <String>[
      'Default',
      ...userThemes.keys.map((theme) => theme as String),
      'Custom',
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            elevation: 0,
            stretch: true,
            pinned: true,
            backgroundColor: Theme.of(context).brightness == Brightness.light
                ? Theme.of(context).colorScheme.secondary
                : null,
            expandedHeight: MediaQuery.of(context).size.height / 4.5,
            flexibleSpace: FlexibleSpaceBar(
              centerTitle: true,
              background: ShaderMask(
                shaderCallback: (rect) {
                  return const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black, Colors.transparent],
                  ).createShader(Rect.fromLTRB(0, 0, rect.width, rect.height));
                },
                blendMode: BlendMode.dstIn,
                child: Center(
                  child: Text(
                    AppLocalizations.of(
                      context,
                    )!
                        .settings,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 80,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildListDelegate(
              [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    10.0,
                    10.0,
                    10.0,
                    10.0,
                  ),
                  child: GradientCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            10.0,
                            10.0,
                            10.0,
                            10.0,
                          ),
                          child: GradientCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    15,
                                    15,
                                    15,
                                    0,
                                  ),
                                  child: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .about,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondary,
                                    ),
                                  ),
                                ),
                                ListTile(
                                  title: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .version,
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .versionSub,
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                  onTap: () {
                                    ShowSnackBar().showSnackBar(
                                      context,
                                      AppLocalizations.of(
                                        context,
                                      )!
                                          .checkingUpdate,
                                      noAction: true,
                                    );

                                    // SupaBase().getUpdate().then(
                                    //   (Map value) async {
                                    //     if (compareVersion(
                                    //       value['LatestVersion'].toString(),
                                    //       appVersion!,
                                    //     )) {
                                    //       List? abis =
                                    //           await Hive.box('settings')
                                    //                   .get('supportedAbis')
                                    //               as List?;

                                    //       if (abis == null) {
                                    //         final DeviceInfoPlugin deviceInfo =
                                    //             DeviceInfoPlugin();
                                    //         final AndroidDeviceInfo
                                    //             androidDeviceInfo =
                                    //             await deviceInfo.androidInfo;
                                    //         abis =
                                    //             androidDeviceInfo.supportedAbis;
                                    //         await Hive.box('settings')
                                    //             .put('supportedAbis', abis);
                                    //       }
                                    //       ShowSnackBar().showSnackBar(
                                    //         context,
                                    //         AppLocalizations.of(context)!
                                    //             .updateAvailable,
                                    //         duration:
                                    //             const Duration(seconds: 15),
                                    //         action: SnackBarAction(
                                    //           textColor: Theme.of(context)
                                    //               .colorScheme
                                    //               .secondary,
                                    //           label:
                                    //               AppLocalizations.of(context)!
                                    //                   .update,
                                    //           onPressed: () {
                                    //             Navigator.pop(context);
                                    //             if (abis!
                                    //                 .contains('arm64-v8a')) {
                                    //               launchUrl(
                                    //                 Uri.parse(
                                    //                   value['arm64-v8a']
                                    //                       as String,
                                    //                 ),
                                    //                 mode: LaunchMode
                                    //                     .externalApplication,
                                    //               );
                                    //             } else {
                                    //               if (abis.contains(
                                    //                   'armeabi-v7a')) {
                                    //                 launchUrl(
                                    //                   Uri.parse(
                                    //                     value['armeabi-v7a']
                                    //                         as String,
                                    //                   ),
                                    //                   mode: LaunchMode
                                    //                       .externalApplication,
                                    //                 );
                                    //               } else {
                                    //                 launchUrl(
                                    //                   Uri.parse(
                                    //                     value['universal']
                                    //                         as String,
                                    //                   ),
                                    //                   mode: LaunchMode
                                    //                       .externalApplication,
                                    //                 );
                                    //               }
                                    //             }
                                    //           },
                                    //         ),
                                    //       );
                                    //     } else {
                                    //       ShowSnackBar().showSnackBar(
                                    //         context,
                                    //         AppLocalizations.of(
                                    //           context,
                                    //         )!
                                    //             .latest,
                                    //       );
                                    //     }
                                    //   },
                                    // );
                                  },
                                  trailing: Text(
                                    'v$appVersion',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  dense: true,
                                ),
                                ListTile(
                                  title: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .shareApp,
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .shareAppSub,
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                  onTap: () {
                                    Share.share(
                                      '${AppLocalizations.of(
                                        context,
                                      )!.shareAppText}: https://soulconection.netlify.app/',
                                    );
                                  },
                                  dense: true,
                                ),
                                // ListTile(
                                //   title: Text(
                                //     style: TextStyle(color: Colors.white),
                                //     AppLocalizations.of(
                                //       context,
                                //     )!
                                //         .likedWork,
                                //   ),
                                //   subtitle: Text(
                                //     style: TextStyle(color: Colors.white70),
                                //     AppLocalizations.of(
                                //       context,
                                //     )!
                                //         .buyCoffee,
                                //   ),
                                //   dense: true,
                                //   onTap: () {
                                //     launchUrl(
                                //       Uri.parse(
                                //         'https://www.buymeacoffee.com/waliullah.shuvo',
                                //       ),
                                //       mode: LaunchMode.externalApplication,
                                //     );
                                //   },
                                // ),
                                // ListTile(
                                //   title: Text(
                                //     style: TextStyle(color: Colors.white),
                                //     AppLocalizations.of(
                                //       context,
                                //     )!
                                //         .donateGpay,
                                //   ),
                                //   subtitle: Text(
                                //     style: TextStyle(color: Colors.white70),
                                //     AppLocalizations.of(
                                //       context,
                                //     )!
                                //         .donateGpaySub,
                                //   ),
                                //   dense: true,
                                //   isThreeLine: true,
                                //   onTap: () {
                                //     const String upiUrl =
                                //         'https://www.facebook.com/vs976?mibextid=rS40aB7S9Ucbxw6v';
                                //     launchUrl(
                                //       Uri.parse(upiUrl),
                                //       mode: LaunchMode.externalApplication,
                                //     );
                                //   },
                                //   onLongPress: () {
                                //     copyToClipboard(
                                //       context: context,
                                //       text:
                                //           'https://www.facebook.com/vs976?mibextid=rS40aB7S9Ucbxw6v',
                                //       displayText: AppLocalizations.of(
                                //         context,
                                //       )!
                                //           .upiCopied,
                                //     );
                                //   },
                                //   trailing: TextButton(
                                //     style: TextButton.styleFrom(
                                //       foregroundColor:
                                //           Theme.of(context).brightness ==
                                //                   Brightness.dark
                                //               ? Colors.white
                                //               : Colors.grey[700],
                                //     ),
                                //     onPressed: () {
                                //       copyToClipboard(
                                //         context: context,
                                //         text:
                                //             'https://www.facebook.com/vs976?mibextid=rS40aB7S9Ucbxw6v',
                                //         displayText: AppLocalizations.of(
                                //           context,
                                //         )!
                                //             .upiCopied,
                                //       );
                                //     },
                                //     child: Text(
                                //       AppLocalizations.of(
                                //         context,
                                //       )!
                                //           .copy,
                                //       style: const TextStyle(
                                //         fontWeight: FontWeight.w500,
                                //       ),
                                //     ),
                                //   ),
                                // ),
                                ListTile(
                                  title: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .contactUs,
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .contactUsSub,
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                  dense: true,
                                  onTap: () {
                                    launchUrl(
                                      Uri.parse(
                                        Uri.encodeFull(
                                          'https://mail.google.com/mail/?extsrc=mailto&url=mailto:'
                                          '?to=snick0128@gmail.com'
                                          '&subject=Regarding%20Soul%20Application', // Subject with URL encoding for spaces
                                        ),
                                      ),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                ),
                                ListTile(
                                  title: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .joinTg,
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .joinTgSub,
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                  onTap: () {
                                    launchUrl(
                                      Uri.parse(
                                        'https://t.me/soul_freemusic',
                                      ),
                                      mode: LaunchMode.externalApplication,
                                    );
                                  },
                                  dense: true,
                                ),
                                ListTile(
                                  title: Text(
                                    AppLocalizations.of(
                                      context,
                                    )!
                                        .moreInfo,
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  dense: true,
                                  onTap: () {
                                    Navigator.pushNamed(context, '/about');
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            15,
                            15,
                            15,
                            0,
                          ),
                          child: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .down,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                          ),
                        ),
                        ListTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downQuality,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downQualitySub,
                            style: TextStyle(color: Colors.white70),
                          ),
                          onTap: () {},
                          trailing: DropdownButton(
                            value: downloadQuality,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                            underline: const SizedBox(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setState(
                                  () {
                                    downloadQuality = newValue;
                                    Hive.box('settings')
                                        .put('downloadQuality', newValue);
                                  },
                                );
                              }
                            },
                            items: <String>['96 kbps', '160 kbps', '320 kbps']
                                .map<DropdownMenuItem<String>>((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(
                                  value,
                                ),
                              );
                            }).toList(),
                          ),
                          dense: true,
                        ),
                        ListTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .ytDownQuality,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .ytDownQualitySub,
                            style: TextStyle(color: Colors.white70),
                          ),
                          onTap: () {},
                          trailing: DropdownButton(
                            value: ytDownloadQuality,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                            underline: const SizedBox(),
                            onChanged: (String? newValue) {
                              if (newValue != null) {
                                setState(
                                  () {
                                    ytDownloadQuality = newValue;
                                    Hive.box('settings')
                                        .put('ytDownloadQuality', newValue);
                                  },
                                );
                              }
                            },
                            items: <String>['Low', 'High']
                                .map<DropdownMenuItem<String>>((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(
                                  value,
                                ),
                              );
                            }).toList(),
                          ),
                          dense: true,
                        ),
                        ListTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downLocation,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                              style: TextStyle(color: Colors.white70),
                              downloadPath),
                          trailing: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? Colors.white
                                  : Colors.grey[700],
                            ),
                            onPressed: kIsWeb ? null : () async {
                              downloadPath =
                                  await ExtStorageProvider.getExtStorage(
                                        dirName: 'Music',
                                      ) ??
                                      '/storage/emulated/0/Music';
                              Hive.box('settings')
                                  .put('downloadPath', downloadPath);
                              setState(
                                () {},
                              );
                            },
                            child: Text(
                              AppLocalizations.of(
                                context,
                              )!
                                  .reset,
                            ),
                          ),
                          onTap: () async {
                            // final String temp = await Picker.selectFolder(
                            //   context: context,
                            //   message: AppLocalizations.of(
                            //     context,
                            //   )!
                            //       .selectDownLocation,
                            // );
                            // if (temp.trim() != '') {
                            //   downloadPath = temp;
                            //   Hive.box('settings').put('downloadPath', temp);
                            //   setState(
                            //     () {},
                            //   );
                            // } else {
                            //   ShowSnackBar().showSnackBar(
                            //     context,
                            //     AppLocalizations.of(
                            //       context,
                            //     )!
                            //         .noFolderSelected,
                            //   );
                            // }
                          },
                          dense: true,
                        ),
                        ListTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downFilename,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downFilenameSub,
                            style: TextStyle(color: Colors.white70),
                          ),
                          dense: true,
                          onTap: () {
                            showModalBottomSheet(
                              isDismissible: true,
                              backgroundColor: Colors.transparent,
                              context: context,
                              builder: (BuildContext context) {
                                return BottomGradientContainer(
                                  borderRadius: BorderRadius.circular(
                                    20.0,
                                  ),
                                  child: ListView(
                                    physics: const BouncingScrollPhysics(),
                                    shrinkWrap: true,
                                    padding: const EdgeInsets.fromLTRB(
                                      0,
                                      10,
                                      0,
                                      10,
                                    ),
                                    children: [
                                      CheckboxListTile(
                                        activeColor: Theme.of(context)
                                            .colorScheme
                                            .secondary,
                                        title: Text(
                                          '${AppLocalizations.of(context)!.title} - ${AppLocalizations.of(context)!.artist}',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                        value: downFilename == 0,
                                        selected: downFilename == 0,
                                        onChanged: (bool? val) {
                                          if (val ?? false) {
                                            downFilename = 0;
                                            settingsBox.put('downFilename', 0);
                                            Navigator.pop(context);
                                          }
                                        },
                                      ),
                                      CheckboxListTile(
                                        activeColor: Theme.of(context)
                                            .colorScheme
                                            .secondary,
                                        title: Text(
                                          '${AppLocalizations.of(context)!.artist} - ${AppLocalizations.of(context)!.title}',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                        value: downFilename == 1,
                                        selected: downFilename == 1,
                                        onChanged: (val) {
                                          if (val ?? false) {
                                            downFilename = 1;
                                            settingsBox.put('downFilename', 1);
                                            Navigator.pop(context);
                                          }
                                        },
                                      ),
                                      CheckboxListTile(
                                        activeColor: Theme.of(context)
                                            .colorScheme
                                            .secondary,
                                        title: Text(
                                          AppLocalizations.of(context)!.title,
                                          style: TextStyle(color: Colors.white),
                                        ),
                                        value: downFilename == 2,
                                        selected: downFilename == 2,
                                        onChanged: (val) {
                                          if (val ?? false) {
                                            downFilename = 2;
                                            settingsBox.put('downFilename', 2);
                                            Navigator.pop(context);
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
                        ),
                        BoxSwitchTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .createAlbumFold,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .createAlbumFoldSub,
                            style: TextStyle(color: Colors.white70),
                          ),
                          keyName: 'createDownloadFolder',
                          isThreeLine: true,
                          defaultValue: false,
                        ),
                        BoxSwitchTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .createYtFold,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .createYtFoldSub,
                            style: TextStyle(color: Colors.white70),
                          ),
                          keyName: 'createYoutubeFolder',
                          isThreeLine: true,
                          defaultValue: false,
                        ),
                        BoxSwitchTile(
                          title: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downLyrics,
                            style: TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            AppLocalizations.of(
                              context,
                            )!
                                .downLyricsSub,
                            style: TextStyle(color: Colors.white70),
                          ),
                          keyName: 'downloadLyrics',
                          defaultValue: false,
                          isThreeLine: true,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    5,
                    30,
                    5,
                    20,
                  ),
                  child: Center(
                    child: Text(
                      AppLocalizations.of(
                        context,
                      )!
                          .madeBy,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white70),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void switchToCustomTheme() {
    const custom = 'Custom';
    if (theme != custom) {
      currentTheme.setInitialTheme(custom);
      setState(
        () {
          theme = custom;
        },
      );
    }
  }
}

class BoxSwitchTile extends StatelessWidget {
  const BoxSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.keyName,
    required this.defaultValue,
    this.isThreeLine,
    this.onChanged,
  });

  final Text title;
  final Text? subtitle;
  final String keyName;
  final bool defaultValue;
  final bool? isThreeLine;
  final Function(bool, Box box)? onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: Hive.box('settings').listenable(),
      builder: (BuildContext context, Box box, Widget? widget) {
        return SwitchListTile(
          activeColor: Theme.of(context).colorScheme.secondary,
          title: title,
          subtitle: subtitle,
          isThreeLine: isThreeLine ?? false,
          dense: true,
          value: box.get(keyName, defaultValue: defaultValue) as bool? ??
              defaultValue,
          onChanged: (val) {
            box.put(keyName, val);
            onChanged?.call(val, box);
          },
        );
      },
    );
  }
}
