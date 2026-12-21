import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'library.dart';
import 'screens.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(appSystemUiStyle);
  final library = MovieLibrary(await SharedPreferences.getInstance());
  runApp(MovieBoxApp(library: library));
  unawaited(library.backfillThumbnails());
}

class MovieBoxApp extends StatefulWidget {
  final MovieLibrary library;
  const MovieBoxApp({super.key, required this.library});
  @override
  State<MovieBoxApp> createState() => _MovieBoxAppState();
}

class _MovieBoxAppState extends State<MovieBoxApp> with WidgetsBindingObserver {
  late MovieApi api = MovieApi(
    baseUrl: widget.library.server,
    token: widget.library.token,
  );
  int tab = 0;
  final messengerKey = GlobalKey<ScaffoldMessengerState>();

  Future<void> restoreDownloads() async {
    try {
      await widget.library.initializeDownloads();
    } catch (error) {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        messengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('Could not restore downloads: $error'),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => unawaited(restoreDownloads()),
            ),
          ),
        );
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(restoreDownloads());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(restoreDownloads());
      unawaited(widget.library.backfillThumbnails());
    }
  }

  void updated() {
    api.close();
    setState(
      () => api = MovieApi(
        baseUrl: widget.library.server,
        token: widget.library.token,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: appSystemUiStyle,
      child: MaterialApp(
        scaffoldMessengerKey: messengerKey,
        title: 'MovieBox',
        debugShowCheckedModeBanner: false,
        theme: buildMovieBoxTheme(),
        home: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final pages = IndexedStack(
              index: tab,
              children: [
                TickerMode(
                  enabled: tab == 0,
                  child: HomeScreen(api: api, library: widget.library),
                ),
                TickerMode(
                  enabled: tab == 1,
                  child: BookmarksScreen(api: api, library: widget.library),
                ),
                TickerMode(
                  enabled: tab == 2,
                  child: SearchScreen(
                    api: api,
                    library: widget.library,
                    active: tab == 2,
                  ),
                ),
                TickerMode(
                  enabled: tab == 3,
                  child: LibraryScreen(api: api, library: widget.library),
                ),
                TickerMode(
                  enabled: tab == 4,
                  child: SettingsScreen(
                    api: api,
                    library: widget.library,
                    onSaved: updated,
                  ),
                ),
              ],
            );
            return Scaffold(
              extendBody: !wide,
              body: SafeArea(
                bottom: wide,
                child: wide
                    ? Row(
                        children: [
                          Container(
                            decoration: const BoxDecoration(
                              color: AppColors.surface,
                              border: Border(
                                right: BorderSide(color: AppColors.border),
                              ),
                            ),
                            child: NavigationRail(
                              selectedIndex: tab,
                              onDestinationSelected: (index) =>
                                  setState(() => tab = index),
                              extended: constraints.maxWidth >= 1200,
                              scrollable: true,
                              labelType: constraints.maxWidth >= 1200
                                  ? NavigationRailLabelType.none
                                  : NavigationRailLabelType.all,
                              leading: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  16,
                                  12,
                                  20,
                                ),
                                child: constraints.maxWidth >= 1200
                                    ? const MovieBoxWordmark()
                                    : Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          borderRadius: AppRadii.smAll,
                                          gradient: const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              AppColors.accentBright,
                                              AppColors.accent,
                                            ],
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          color: AppColors.onAccent,
                                          size: 22,
                                        ),
                                      ),
                              ),
                              destinations: const [
                                NavigationRailDestination(
                                  icon: Icon(Icons.home_outlined),
                                  selectedIcon: Icon(Icons.home_rounded),
                                  label: Text('Home'),
                                ),
                                NavigationRailDestination(
                                  icon: Icon(Icons.bookmark_border_rounded),
                                  selectedIcon: Icon(Icons.bookmark_rounded),
                                  label: Text('Library'),
                                ),
                                NavigationRailDestination(
                                  icon: Icon(Icons.search_rounded),
                                  selectedIcon: Icon(Icons.search_rounded),
                                  label: Text('Search'),
                                ),
                                NavigationRailDestination(
                                  icon: Icon(Icons.download_outlined),
                                  selectedIcon: Icon(Icons.download_rounded),
                                  label: Text('Downloads'),
                                ),
                                NavigationRailDestination(
                                  icon: Icon(Icons.settings_outlined),
                                  selectedIcon: Icon(Icons.settings_rounded),
                                  label: Text('Settings'),
                                ),
                              ],
                            ),
                          ),
                          Expanded(child: pages),
                        ],
                      )
                    : pages,
              ),
              bottomNavigationBar: wide
                  ? null
                  : SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xF011131A),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: NavigationBar(
                              selectedIndex: tab,
                              onDestinationSelected: (index) =>
                                  setState(() => tab = index),
                              destinations: const [
                                NavigationDestination(
                                  icon: Icon(Icons.home_outlined),
                                  selectedIcon: Icon(Icons.home_rounded),
                                  label: 'Home',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.bookmark_border_rounded),
                                  selectedIcon: Icon(Icons.bookmark_rounded),
                                  label: 'Library',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.search_rounded),
                                  selectedIcon: Icon(Icons.search_rounded),
                                  label: 'Search',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.download_outlined),
                                  selectedIcon: Icon(Icons.download_rounded),
                                  label: 'Downloads',
                                ),
                                NavigationDestination(
                                  icon: Icon(Icons.settings_outlined),
                                  selectedIcon: Icon(Icons.settings_rounded),
                                  label: 'Settings',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            );
          },
        ),
        routes: {
          '/settings': (_) => SettingsScreen(
            api: api,
            library: widget.library,
            onSaved: updated,
            standalone: true,
          ),
        },
      ),
    );
  }
}
