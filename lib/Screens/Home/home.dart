import 'dart:ui' as ui;
import 'dart:io' if (dart.library.html) 'package:soul/Helpers/platform_stub.dart';
import 'dart:math';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:soul/CustomWidgets/custom_physics.dart';
import 'package:soul/CustomWidgets/floating_bottom_bar.dart';
import 'package:soul/CustomWidgets/gradient_containers.dart';
import 'package:soul/CustomWidgets/miniplayer.dart';
import 'package:soul/CustomWidgets/snackbar.dart';
import 'package:soul/CustomWidgets/textinput_dialog.dart';
import 'package:soul/CustomWidgets/a2hs_sheet.dart';
import 'package:soul/Helpers/a2hs_helper.dart';
import 'package:soul/Helpers/backup_restore.dart';
import 'package:soul/Helpers/downloads_checker.dart';
import 'package:soul/Helpers/extensions.dart';
import 'package:soul/Helpers/supabase.dart';
import 'package:soul/Screens/Home/saavn.dart';
import 'package:soul/Screens/Common/song_list.dart';
import 'package:soul/Screens/Library/library.dart';
import 'package:soul/Screens/LocalMusic/downed_songs.dart';
import 'package:soul/Screens/Search/search.dart';
import 'package:soul/Screens/Settings/setting.dart';
import 'package:soul/Screens/Top%20Charts/top.dart';
import 'package:soul/Screens/YouTube/youtube_home.dart';
import 'package:soul/Services/ext_storage_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:soul/generated/app_localizations.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_design_icons_flutter/material_design_icons_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:salomon_bottom_bar/salomon_bottom_bar.dart';
import 'package:soul/Screens/Profile/profile.dart';
import 'package:url_launcher/url_launcher.dart';

class HomePage extends StatefulWidget {
  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final ValueNotifier<int> _selectedIndex = ValueNotifier<int>(0);
  final ValueNotifier<String> _selectedMood = ValueNotifier<String>('For You');
  bool checked = false;
  String? appVersion;
  String name =
      Hive.box('settings').get('name', defaultValue: 'Guest') as String;
  bool checkUpdate =
      Hive.box('settings').get('checkUpdate', defaultValue: false) as bool;
  bool autoBackup =
      Hive.box('settings').get('autoBackup', defaultValue: false) as bool;
  DateTime? backButtonPressTime;

  bool isPopupPresented = false;

  final GlobalKey<SaavnHomePageState> saavnHomeKey = GlobalKey<SaavnHomePageState>();
  final ScrollController _scrollController = ScrollController();
  final PageController _pageController = PageController();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      if (_selectedIndex.value == 0) {
        saavnHomeKey.currentState?.getHomePageData();
      }
    }
  }

  void callback() {
    setState(() {});
  }

  void _onItemTapped(int index) {
    _selectedIndex.value = index;
    _pageController.jumpToPage(
      index,
    );
  }

  Future<bool> handleWillPop(BuildContext context) async {
    final now = DateTime.now();
    final backButtonHasNotBeenPressedOrSnackBarHasBeenClosed =
        backButtonPressTime == null ||
            now.difference(backButtonPressTime!) > const Duration(seconds: 3);

    if (backButtonHasNotBeenPressedOrSnackBarHasBeenClosed) {
      backButtonPressTime = now;
      ShowSnackBar().showSnackBar(
        context,
        AppLocalizations.of(context)!.exitConfirm,
        duration: const Duration(seconds: 2),
        noAction: true,
      );
      return false;
    }
    return true;
  }

  static bool _a2hsShownInSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    downloadChecker();
    
    if (kIsWeb) {
      if (isStandaloneMode()) {
        Hive.box('settings').put('a2hs_installed', true);
      }
      Future.delayed(const Duration(seconds: 3), () {
        if (!mounted || _a2hsShownInSession) return;
        
        final Box settingsBox = Hive.box('settings');
        final bool dismissed = settingsBox.get('a2hs_dismissed', defaultValue: false) as bool;
        final bool installed = settingsBox.get('a2hs_installed', defaultValue: false) as bool;
        final int dismissTime = settingsBox.get('a2hs_dismiss_time', defaultValue: 0) as int;
        
        final bool shouldReshow = dismissed && 
            (DateTime.now().millisecondsSinceEpoch - dismissTime > 7 * 24 * 60 * 60 * 1000);

        if (!installed && (!dismissed || shouldReshow) && !isStandaloneMode()) {
            if (hasDeferredPrompt || (isIOSWeb() && !installed)) {
              _a2hsShownInSession = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) A2HSSheet.show(context);
              });
            }
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void downloadChecker() {
    // Basic setup preserved
    PackageInfo.fromPlatform().then((PackageInfo packageInfo) {
      appVersion = packageInfo.version;
      if (autoBackup) {
        final String autoBackPath = Hive.box('settings').get(
          'autoBackPath',
          defaultValue: '',
        ) as String;
        if (autoBackPath == '') {
          ExtStorageProvider.getExtStorage(
            dirName: 'Soul/Backups',
          ).then((value) {
            Hive.box('settings').put('autoBackPath', value);
          });
        }
      }
    });

    if (Hive.box('settings').get('proxyIp') == '103.47.67.134') {
      Hive.box('settings').delete('proxyIp');
    }
  }

  @override
  Widget build(BuildContext context) {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool rotated = MediaQuery.of(context).size.height < screenWidth;
    return GradientContainer(
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        drawer: null,
        body: WillPopScope(
          onWillPop: () => handleWillPop(context),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                if (rotated)
                  ValueListenableBuilder(
                    valueListenable: _selectedIndex,
                    builder:
                        (BuildContext context, int indexValue, Widget? child) {
                      return NavigationRail(
                        minWidth: 70.0,
                        groupAlignment: 0.0,
                        backgroundColor: Theme.of(context).cardColor,
                        selectedIndex: indexValue,
                        onDestinationSelected: (int index) {
                          _onItemTapped(index);
                        },
                        labelType: screenWidth > 1050
                            ? NavigationRailLabelType.selected
                            : NavigationRailLabelType.none,
                        selectedLabelTextStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                        unselectedLabelTextStyle: TextStyle(
                          color: Theme.of(context).iconTheme.color,
                        ),
                        selectedIconTheme: Theme.of(context).iconTheme.copyWith(
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                        unselectedIconTheme: Theme.of(context).iconTheme,
                        useIndicator: screenWidth < 1050,
                        indicatorColor: Theme.of(context)
                            .colorScheme
                            .secondary
                            .withOpacity(0.2),
                        destinations: [
                          NavigationRailDestination(
                            icon: const Icon(Icons.home_rounded),
                            label: Text(AppLocalizations.of(context)!.home),
                          ),
                          NavigationRailDestination(
                            icon: const Icon(Icons.search_rounded),
                            label: Text(AppLocalizations.of(context)!.search),
                          ),
                          NavigationRailDestination(
                            icon: const Icon(Icons.bookmark_outline_rounded),
                            selectedIcon: const Icon(Icons.bookmark_rounded),
                            label: Text(AppLocalizations.of(context)!.library),
                          ),
                        ],
                      );
                    },
                  ),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: PageView(
                          physics: const NeverScrollableScrollPhysics(),
                          onPageChanged: (indx) {
                            _selectedIndex.value = indx;
                          },
                          controller: _pageController,
                          children: [
                            RefreshIndicator(
                              onRefresh: () => saavnHomeKey.currentState?.getHomePageData() ?? Future.value(),
                              backgroundColor: Theme.of(context).cardColor,
                              color: Theme.of(context).colorScheme.secondary,
                              child: CustomScrollView(
                                physics: const BouncingScrollPhysics(),
                                controller: _scrollController,
                                slivers: [
                                  SliverPersistentHeader(
                                    delegate: HomeHeaderDelegate(
                                      context: context,
                                      moodChipBuilder: _moodChip,
                                      selectedMood: _selectedMood,
                                      onItemTapped: _onItemTapped,
                                    ),
                                    pinned: false,
                                    floating: true,
                                  ),
                                  SaavnHomePage(key: saavnHomeKey),
                                ],
                              ),
                            ),
                            SearchPage(
                              query: '',
                              fromHome: true,
                              onBack: () => _onItemTapped(0),
                            ),
                            LibraryPage(onSearch: () => _onItemTapped(1)),
                          ],
                        ),
                      ),
                      const MiniPlayer(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: rotated
            ? null
            : ValueListenableBuilder(
                valueListenable: _selectedIndex,
                builder:
                    (BuildContext context, int indexValue, Widget? child) {
                  return FloatingBottomBar(
                    currentIndex: indexValue,
                    onTap: (index) {
                      _onItemTapped(index);
                    },
                    items: [
                      FloatingBottomBarItem(
                        icon: Icons.home_rounded,
                        inactiveIcon: Icons.home_outlined,
                        title: AppLocalizations.of(context)!.home,
                      ),
                      FloatingBottomBarItem(
                        icon: Icons.search_rounded,
                        inactiveIcon: Icons.search_outlined,
                        title: AppLocalizations.of(context)!.search,
                      ),
                      FloatingBottomBarItem(
                        icon: Icons.bookmark_rounded,
                        inactiveIcon: Icons.bookmark_outline_rounded,
                        title: AppLocalizations.of(context)!.library,
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _moodChip(String label) {
    return ValueListenableBuilder(
      valueListenable: _selectedMood,
      builder: (context, currentMood, child) {
        const Color accentGreen = Color(0xFF2EF2C7);
        final bool isActive = currentMood == label;
        return Padding(
          padding: const EdgeInsets.only(right: 10),
          child: GestureDetector(
            onTap: () {
              if (_selectedMood.value == label) {
                _selectedMood.value = '';
                return;
              }
              _selectedMood.value = label;
              // Navigate to mood list
              final query = label.contains(' ') 
                ? label.substring(label.indexOf(' ') + 1)
                : label;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SongsListPage(
                    listItem: {
                      'title': label,
                      'type': 'mood',
                      'query': query,
                    },
                  ),
                ),
              );
            },
            child: Container(
              height: 33,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: isActive ? Colors.white : Colors.white.withOpacity(0.06),
                border: Border.all(
                  color: isActive ? Colors.white : Colors.white.withOpacity(0.1),
                  width: 1.0,
                ),
              ),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: isActive ? Colors.black : Colors.white.withOpacity(0.7),
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                    fontSize: 12,
                    letterSpacing: 0.0,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    );
  }
}

class HomeHeaderDelegate extends SliverPersistentHeaderDelegate {
  final BuildContext context;
  final Widget Function(String) moodChipBuilder;
  final ValueNotifier<String> selectedMood;
  final Function(int) onItemTapped;

  HomeHeaderDelegate({
    required this.context,
    required this.moodChipBuilder,
    required this.selectedMood,
    required this.onItemTapped,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final double topPadding = MediaQuery.of(context).padding.top;
    final bool isFloating = shrinkOffset > 0 || overlapsContent;

    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: isFloating ? 15 : 0,
          sigmaY: isFloating ? 15 : 0,
        ),
        child: Material(
          color: isFloating ? Colors.black.withOpacity(0.4) : Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: isFloating ? 2 : 0,
          child: Container(
            height: maxExtent,
            padding: EdgeInsets.only(top: topPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 5, 8, 0),
                  child: SizedBox(
                    height: kToolbarHeight,
                    child: Row(
                      children: [
                        const Text(
                          'Soul',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.search_rounded, color: Colors.white),
                          onPressed: () => onItemTapped(1),
                          tooltip: AppLocalizations.of(context)!.search,
                        ),
                        IconButton(
                          icon: const Icon(Icons.download_done_rounded, color: Colors.white),
                          onPressed: () {
                            Navigator.pushNamed(context, '/downloads');
                          },
                          tooltip: AppLocalizations.of(context)!.downs,
                        ),
                        IconButton(
                          icon: const Icon(Icons.account_circle_rounded, size: 30, color: Colors.white),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const ProfilePage(),
                              ),
                            );
                          },
                          tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
                        ),
                      ],
                    ),
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: selectedMood,
                  builder: (context, mood, _) {
                    return SizedBox(
                      height: 33,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          children: [
                            moodChipBuilder('For You'),
                            moodChipBuilder('Chill'),
                            moodChipBuilder('Focus'),
                            moodChipBuilder('Sleep'),
                            moodChipBuilder('Sad'),
                            moodChipBuilder('Workout'),
                            moodChipBuilder('Party'),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 15),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  double get maxExtent {
    final double topPadding = MediaQuery.of(context).padding.top;
    return topPadding + 5 + kToolbarHeight + 5 + 33 + 15;
  }

  @override
  double get minExtent => maxExtent;

  @override
  bool shouldRebuild(covariant HomeHeaderDelegate oldDelegate) => true;
}
