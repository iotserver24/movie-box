import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movie_box_app/api.dart';
import 'package:movie_box_app/library.dart';
import 'package:movie_box_app/model.dart';
import 'package:movie_box_app/notices.dart';
import 'package:movie_box_app/screens.dart';
import 'package:movie_box_app/theme.dart';
import 'package:movie_box_app/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('AMOLED design tokens match cinematic palette', () {
    final theme = buildMovieBoxTheme();
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, const Color(0xFF08090D));
    expect(theme.colorScheme.surface, const Color(0xFF11131A));
    expect(theme.colorScheme.primary, AppColors.accent);
  });

  testWidgets('Recent searches persist, replay, delete, and clear', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final library = MovieLibrary(prefs);
    addTearDown(library.dispose);
    final api = MovieApi(
      baseUrl: 'https://example.test',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/popular')) {
          return http.Response(jsonEncode(['Dune']), 200);
        }
        return http.Response(
          jsonEncode({'items': [], 'next_page': null}),
          200,
        );
      }),
    );
    addTearDown(api.close);

    await library.recordSearch('Inception');
    await library.recordSearch('Interstellar');
    expect(MovieLibrary(prefs).recentSearches, ['Interstellar', 'Inception']);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildMovieBoxTheme(),
        home: Scaffold(body: SearchScreen(api: api, library: library)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Recent Searches'), findsOneWidget);
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.text('Inception'), findsOneWidget);
    expect(find.text('Popular Searches'), findsOneWidget);
    expect(find.text('Dune'), findsOneWidget);

    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(library.recentSearches, isEmpty);
    expect(find.text('Recent Searches'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Library bookmarks support kind filtering and quick removal undo', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final library = MovieLibrary(await SharedPreferences.getInstance());
    addTearDown(library.dispose);
    final movie = MovieTitle.fromJson({
      'id': '1',
      'detail_path': 'movie-one',
      'kind': 'movie',
      'title': 'Alpha Movie',
      'rating': '8.4',
      'has_resource': true,
    });
    final series = MovieTitle.fromJson({
      'id': '2',
      'detail_path': 'series-one',
      'kind': 'series',
      'title': 'Beta Series',
      'has_resource': true,
    });
    await library.toggleBookmark(movie);
    await library.toggleBookmark(series);
    final api = MovieApi(
      baseUrl: 'https://example.test',
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildMovieBoxTheme(),
        home: Scaffold(body: BookmarksScreen(api: api, library: library)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alpha Movie'), findsOneWidget);
    expect(find.text('Beta Series'), findsOneWidget);
    expect(find.text('8.4'), findsOneWidget);

    await tester.tap(find.text('Movies'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha Movie'), findsOneWidget);
    expect(find.text('Beta Series'), findsNothing);

    await tester.tap(find.byTooltip('Remove bookmark'));
    await tester.pumpAndSettle();
    expect(library.bookmarks.containsKey('movie-one'), isFalse);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(library.bookmarks.containsKey('movie-one'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Credits retains R3AP3R Editz and modified-edition attribution', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMovieBoxTheme(),
        home: const CreditsScreen(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Movie Box by R3AP3R Editz'), findsOneWidget);
    expect(
      find.textContaining('Based on Movie Box by R3AP3R Editz'),
      findsOneWidget,
    );
    expect(find.text(projectUrl), findsOneWidget);
  });

  testWidgets('Settings opens Privacy sheet and resets subtitle style', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final library = MovieLibrary(await SharedPreferences.getInstance());
    addTearDown(library.dispose);
    await library.saveCaptionStyle(place: 'top', opacity: 0.4, size: 28);
    final api = MovieApi(
      baseUrl: 'https://example.test',
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildMovieBoxTheme(),
        home: Scaffold(
          body: SettingsScreen(api: api, library: library, onSaved: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final listScrollable = find
        .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
      find.text('Reset'),
      180,
      scrollable: listScrollable,
    );
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(library.captionPlace, 'bottom');
    expect(library.captionSize, 18);
    expect(library.captionOpacity, 0.75);

    await tester.scrollUntilVisible(
      find.text('Privacy'),
      180,
      scrollable: listScrollable,
    );
    await tester.tap(find.text('Privacy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No advertising SDKs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ShimmerBox stops ticking when reduced motion is enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildMovieBoxTheme(),
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(child: ShimmerBox(width: 120, height: 180)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });
}
