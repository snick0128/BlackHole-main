import 'package:soul/CustomWidgets/copy_clipboard.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:flutter/material.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatefulWidget {
  @override
  _AboutScreenState createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String? appVersion;

  @override
  void initState() {
    main();
    super.initState();
  }

  Future<void> main() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    setState(() {
      appVersion = packageInfo.version;
    });
  }

  @override
  Widget build(BuildContext context) {
    return GradientContainer(
      child: Stack(
        children: [
          SizedBox(
            width: MediaQuery.of(context).size.width,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white70, // Set your border color here
                  width: 2.0, // Set the border width
                ),
              ),
              child: const Image(
                fit: BoxFit.fill,
                image: AssetImage(
                  'assets/logoImg.png',
                ),
              ),
            ),
          ),
          const GradientContainer(
            child: null,
            opacity: true,
          ),
          Scaffold(
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: Text(
                AppLocalizations.of(context)!.about,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
              centerTitle: true,
            ),
            backgroundColor: Colors.transparent,
            body: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    const SizedBox(
                      height: 20,
                    ),
                    Card(
                      elevation: 15,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(100.0),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: const SizedBox(
                        width: 150,
                        child: Image(image: AssetImage('assets/logoImg.png')),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      AppLocalizations.of(context)!.appTitle,
                      style: const TextStyle(
                          fontSize: 35,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
                    Text(
                      'v$appVersion',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
                Column(
                  children: [
                    // TextButton(
                    //   style: TextButton.styleFrom(
                    //     backgroundColor: Colors.transparent,
                    //     foregroundColor: Colors.transparent,
                    //   ),
                    //   onPressed: () {
                    //     launchUrl(
                    //       Uri.parse(
                    //         'https://www.instagram.com/soul.1music/profilecard/?igsh=MTgzM3kxMHBlMHA1dw==',
                    //       ),
                    //       mode: LaunchMode.externalApplication,
                    //     );
                    //   },
                    //   child: SizedBox(
                    //     width: MediaQuery.of(context).size.width / 2,
                    //     child: const Image(
                    //       image: AssetImage('assets/black-button.png'),
                    //     ),
                    //   ),
                    // ),
                    // Text(
                    //   AppLocalizations.of(context)!.or,
                    //   textAlign: TextAlign.center,
                    //   style: const TextStyle(fontSize: 12, color: Colors.white),
                    // ),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.transparent,
                      ),
                      onPressed: () {
                        const String upiUrl =
                            'https://www.instagram.com/soul.1music/profilecard/?igsh=MTgzM3kxMHBlMHA1dw==';
                        launchUrl(
                          Uri.parse(upiUrl),
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      onLongPress: () {
                        copyToClipboard(
                          context: context,
                          text: 'soul.1music',
                          displayText: AppLocalizations.of(
                            context,
                          )!
                              .upiCopied,
                        );
                      },
                      child: SizedBox(
                        width: 50,
                        child: Image(
                          image: AssetImage(
                            Theme.of(context).brightness == Brightness.dark
                                ? 'assets/instagram (1).png'
                                : 'assets/instagram (1).png',
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 10,
                    ),
                    Text(
                      AppLocalizations.of(context)!.sponsor,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(5, 30, 5, 20),
                  child: Center(
                    child: Text(
                      AppLocalizations.of(context)!.madeBy,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                      textAlign: TextAlign.center,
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
}
