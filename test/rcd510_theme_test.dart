import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/favorites_service.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/settings_service.dart';
import 'package:radiomat/themes/mib2/mib2_pagination_dots.dart';
import 'package:radiomat/themes/rcd510/rcd510_favorites_grid.dart';
import 'package:radiomat/themes/rcd510/rcd510_radio_player_view.dart';
import 'package:radiomat/themes/rcd510/rcd510_theme.dart';
import 'package:radiomat/themes/theme_registry.dart';

/// Player mit festen Anzeigedaten, ohne echten Stream zu öffnen.
class _PreviewPlayer extends RadioPlayerService {
  @override
  final RadioStation? currentStation;

  @override
  final String? artist;

  @override
  final String? track;

  _PreviewPlayer({this.currentStation, this.artist, this.track});

  @override
  String? get errorMessage => null;

  @override
  bool get isPlaying => false;

  @override
  bool get isBuffering => false;
}

const RadioStation _nJoy = RadioStation(
  stationUuid: 'njoy',
  name: 'N-JOY',
  urlResolved: 'https://example.com/njoy',
);
const RadioStation _ndr2 = RadioStation(
  stationUuid: 'ndr2',
  name: 'NDR 2',
  urlResolved: 'https://example.com/ndr2',
);
const RadioStation _antenne = RadioStation(
  stationUuid: 'antenne',
  name: 'ANTENNE',
  urlResolved: 'https://example.com/antenne',
);
const RadioStation _hannover = RadioStation(
  stationUuid: 'hannover',
  name: 'HANNOVER',
  urlResolved: 'https://example.com/hannover',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  Future<FavoritesService> pumpPlayer(
    WidgetTester tester, {
    Size size = const Size(1200, 760),
    RadioPlayerService? player,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final favorites = FavoritesService();
    final customStations = CustomStationsService();
    final activePlayer =
        player ??
        _PreviewPlayer(
          currentStation: _nJoy,
          artist: 'Olivia Rodrigo',
          track: 'drop dead',
        );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider.value(value: favorites),
          ChangeNotifierProvider.value(value: customStations),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<RadioPlayerService>.value(value: activePlayer),
        ],
        child: const MaterialApp(home: Scaffold(body: Rcd510RadioPlayerView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    return favorites;
  }

  test('Theme-Registry kennt RCD 510', () {
    expect(ThemeRegistry.ids, contains('rcd510'));
    final theme = ThemeRegistry.get('rcd510')!;
    expect(theme, isA<Rcd510Theme>());
    expect(theme.displayName, 'RCD 510 / RNS 510');
  });

  testWidgets('Sechs Favoriten stehen in zwei Reihen zu je drei Kacheln', (
    tester,
  ) async {
    final favorites = await pumpPlayer(tester);
    await favorites.setFavorite(0, 0, _nJoy);
    await favorites.setFavorite(0, 1, _ndr2);
    await favorites.setFavorite(0, 2, _antenne);
    await favorites.setFavorite(0, 3, _hannover);
    await tester.pump(const Duration(milliseconds: 200));

    Finder inGrid(String name) => find.descendant(
      of: find.byType(Rcd510FavoritesGrid),
      matching: find.text(name),
    );

    expect(inGrid('N-JOY'), findsOneWidget);
    expect(inGrid('NDR 2'), findsOneWidget);
    expect(inGrid('ANTENNE'), findsOneWidget);
    expect(inGrid('HANNOVER'), findsOneWidget);

    final first = tester.getTopLeft(inGrid('N-JOY'));
    final second = tester.getTopLeft(inGrid('NDR 2'));
    final third = tester.getTopLeft(inGrid('ANTENNE'));
    final fourth = tester.getTopLeft(inGrid('HANNOVER'));

    // Drei Kacheln nebeneinander, die vierte beginnt eine neue Reihe.
    expect(first.dy, closeTo(second.dy, 1));
    expect(second.dy, closeTo(third.dy, 1));
    expect(fourth.dy, greaterThan(first.dy + 40));
    expect(first.dx, lessThan(second.dx));
    expect(second.dx, lessThan(third.dx));

    // Jede Kachel ist ein Querformat-Rechteck und höchstens ein Drittel
    // so hoch wie breit.
    final tile = tester.getRect(
      find
          .ancestor(
            of: inGrid('NDR 2'),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(tile.height, lessThanOrEqualTo(tile.width * 0.2 + 0.5));
    expect(tile.width, greaterThan(tile.height * 4.5));

    // Die Pfeiltasten sind quadratisch und genau so hoch wie die Kacheln.
    final arrow = tester.getSize(
      find
          .ancestor(
            of: find.byIcon(Icons.chevron_left_rounded),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    expect(arrow.width, closeTo(arrow.height, 0.5));
    expect(arrow.height, closeTo(tile.height, 1));

    // Aktiver Sender: weißer Rahmen, alle anderen #563B34.
    Border tileBorder(String name) {
      final container = tester.widget<AnimatedContainer>(
        find
            .ancestor(
              of: inGrid(name),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      return (container.decoration! as BoxDecoration).border! as Border;
    }

    expect(tileBorder('N-JOY').top.color, Colors.white);
    expect(tileBorder('NDR 2').top.color, const Color(0xFF563B34));

    // Keine Senderlogos im RCD-510-Theme.
    expect(
      find.descendant(
        of: find.byType(Rcd510RadioPlayerView),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
  });

  testWidgets('Auf Smartphones stehen zwei Favoriten je Reihe in drei Reihen', (
    tester,
  ) async {
    final favorites = await pumpPlayer(tester, size: const Size(400, 860));
    const extra = [
      RadioStation(stationUuid: 'g', name: 'ENERGY', urlResolved: 'x'),
      RadioStation(stationUuid: 'h', name: 'JAM FM', urlResolved: 'x'),
    ];
    final stations = [_nJoy, _ndr2, _antenne, _hannover, extra[0], extra[1]];
    for (var i = 0; i < stations.length; i++) {
      await favorites.setFavorite(0, i, stations[i]);
    }
    await tester.pump(const Duration(milliseconds: 300));

    Finder inGrid(String name) => find.descendant(
      of: find.byType(Rcd510FavoritesGrid),
      matching: find.text(name),
    );
    Rect tileRect(String name) => tester.getRect(
      find
          .ancestor(of: inGrid(name), matching: find.byType(AnimatedContainer))
          .first,
    );

    final a = tileRect('N-JOY');
    final b = tileRect('NDR 2');
    final c = tileRect('ANTENNE');
    final d = tileRect('HANNOVER');
    final e = tileRect('ENERGY');
    final f = tileRect('JAM FM');

    // Zwei Spalten, drei Reihen.
    expect(a.top, closeTo(b.top, 1));
    expect(a.left, lessThan(b.left));
    expect(c.top, greaterThan(a.top + 10));
    expect(c.left, closeTo(a.left, 1));
    expect(d.left, closeTo(b.left, 1));
    expect(e.top, greaterThan(c.top + 10));
    expect(f.left, closeTo(b.left, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Kopfzeile zeigt Sendername, Interpret und Titel mittig', (
    tester,
  ) async {
    await pumpPlayer(tester);

    expect(find.text('N-JOY'), findsOneWidget);
    expect(find.text('Olivia Rodrigo'), findsOneWidget);
    expect(find.text('drop dead'), findsOneWidget);

    final yStation = tester.getCenter(find.text('N-JOY')).dy;
    final yArtist = tester.getCenter(find.text('Olivia Rodrigo')).dy;
    final yTitle = tester.getCenter(find.text('drop dead')).dy;
    expect(yStation, lessThan(yArtist));
    expect(yArtist, lessThan(yTitle));

    // Die drei Zeilen sitzen zwischen den beiden Pfeiltasten in der Mitte.
    final stationCenter = tester.getCenter(find.text('N-JOY'));
    expect(stationCenter.dx, closeTo(600, 2));
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
  });

  testWidgets('Linien und Safe Zones bleiben unabhängig vom Text stabil', (
    tester,
  ) async {
    const size = Size(1200, 760);
    await pumpPlayer(tester, size: size);

    Finder rules() => find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.decoration is BoxDecoration &&
          (widget.decoration! as BoxDecoration).color ==
              const Color(0xFFBFBFBF).withValues(alpha: 0.65),
    );

    expect(rules(), findsNWidgets(2));
    final upperBefore = tester.getTopLeft(rules().at(0)).dy;
    final lowerBefore = tester.getTopLeft(rules().at(1)).dy;

    // Header ohne Interpret/Titel: die Linien bleiben exakt stehen.
    await tester.pumpWidget(const SizedBox.shrink());
    await pumpPlayer(
      tester,
      size: size,
      player: _PreviewPlayer(currentStation: _ndr2),
    );

    expect(tester.getTopLeft(rules().at(0)).dy, closeTo(upperBefore, 0.1));
    expect(tester.getTopLeft(rules().at(1)).dy, closeTo(lowerBefore, 0.1));
  });

  testWidgets('Favoriten halten die 10-%-Safe-Zones zu beiden Seiten ein', (
    tester,
  ) async {
    const size = Size(1200, 760);
    final favorites = await pumpPlayer(tester, size: size);
    await favorites.setFavorite(0, 0, _nJoy);
    await tester.pump(const Duration(milliseconds: 200));

    final tile = tester.getRect(
      find
          .ancestor(
            of: find.descendant(
              of: find.byType(Rcd510FavoritesGrid),
              matching: find.text('N-JOY'),
            ),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final headerBottom = tester.getBottomLeft(find.text('drop dead')).dy;
    final dotsTop = tester.getTopLeft(find.byType(Mib2PaginationDots)).dy;

    expect(tile.top - headerBottom, greaterThan(size.height * 0.09));
    expect(dotsTop - tile.bottom, greaterThan(size.height * 0.09));
  });

  testWidgets('Untere Leiste zeigt die fünf Funktionstasten', (tester) async {
    await pumpPlayer(tester);

    for (final label in [
      'Webradio',
      'Senderliste',
      'Speicher',
      'Extras',
      'Setup',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('Kopfzeile bleibt auch ohne Sender dreizeilig', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(380, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => FavoritesService()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<RadioPlayerService>(
            create: (_) => _PreviewPlayer(),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: Rcd510RadioPlayerView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Kein Sender gewählt'), findsOneWidget);
    expect(find.text('Wähle einen Favoriten'), findsOneWidget);
    expect(find.text('oder öffne die Senderliste'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dreizeilige Anzeige passt auch auf schmalen Bildschirmen', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(380, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => FavoritesService()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<RadioPlayerService>(
            create: (_) => _PreviewPlayer(
              currentStation: _nJoy,
              artist: 'Olivia Rodrigo',
              track: 'drop dead',
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: Rcd510RadioPlayerView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('N-JOY'), findsOneWidget);
    expect(find.text('Olivia Rodrigo'), findsOneWidget);
    expect(find.text('drop dead'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
