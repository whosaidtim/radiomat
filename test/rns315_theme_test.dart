import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/favorites_service.dart';
import 'package:radiomat/services/logo_cache_service.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/settings_service.dart';
import 'package:radiomat/themes/mib2/mib2_pagination_dots.dart';
import 'package:radiomat/themes/mib2/mib2_station_logo.dart';
import 'package:radiomat/themes/rns315/rns315_arc_favorites.dart';
import 'package:radiomat/themes/rns315/rns315_arc_geometry.dart';
import 'package:radiomat/themes/rns315/rns315_radio_player_view.dart';
import 'package:radiomat/themes/rns315/rns315_bottom_bar.dart';
import 'package:radiomat/themes/rns315/rns315_theme.dart';
import 'package:radiomat/themes/theme_registry.dart';

/// 1x1 transparentes PNG als eingebettetes Senderlogo (kein Netzwerkzugriff).
const String _tinyLogoBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Theme-Registry kennt MIB2 und RNS 315', () {
    expect(ThemeRegistry.ids, containsAll(<String>['mib2', 'rns315']));
    expect(ThemeRegistry.get('mib2')!.displayName, 'Discover Media / MIB 2');
    expect(ThemeRegistry.get('rns315')!.displayName, 'RNS 315 / RCD 315');
    expect(ThemeRegistry.resolve('rns315'), isA<Rns315Theme>());
    // Unbekannte IDs fallen auf das Standard-Theme zurück.
    expect(ThemeRegistry.resolve('unbekannt').id, 'mib2');
  });

  test('Theme-Auswahl wird gespeichert', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(settings.activeThemeId, 'mib2');

    await settings.setActiveTheme('rns315');
    expect(settings.activeThemeId, 'rns315');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('radiomat_active_theme_id'), 'rns315');

    // Ein neuer Service lädt die gespeicherte Auswahl wieder.
    final restored = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(restored.activeThemeId, 'rns315');
    settings.dispose();
    restored.dispose();
  });

  Future<FavoritesService> pumpArc(
    WidgetTester tester,
    Size size, {
    RadioStation? stationOnFirstSlot,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final favorites = FavoritesService();
    final customStations = CustomStationsService();
    final metrics = Rns315ArcMetrics.compute(
      width: size.width,
      height: size.height,
    );
    final geometry = Rns315ArcGeometry(
      diameter: metrics.diameter,
      radiusX: metrics.radiusX,
      radiusY: metrics.radiusY,
      angles: metrics.angles,
      center: Offset(size.width / 2, size.height * 0.7),
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider.value(value: favorites),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: size.width,
              height: size.height,
              child: Rns315ArcFavorites(
                pageIndex: 0,
                customStations: customStations,
                geometry: geometry,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    if (stationOnFirstSlot != null) {
      await favorites.setFavorite(0, 0, stationOnFirstSlot);
      await tester.pump(const Duration(milliseconds: 300));
    }
    return favorites;
  }

  test('Bogen wird im Hochformat nicht übermäßig gestreckt', () {
    final metrics = Rns315ArcMetrics.compute(width: 380, height: 760);
    expect(metrics.radiusY / metrics.radiusX, lessThanOrEqualTo(1.7));
    expect(metrics.diameter, greaterThan(36));
  });

  test('Textbereich hält 10 px Abstand zu den unteren Kreisen', () {
    final metrics = Rns315ArcMetrics.compute(width: 380, height: 760);
    final inset = metrics.displayInsetFor(380);
    final bottomInner =
        metrics.radiusX * math.cos(metrics.angles.last) - metrics.diameter / 2;
    // Rechte Textkante = linke Innenkante des rechten unteren Kreises
    // minus 10 px Sicherheitsabstand.
    expect(380 / 2 - inset, closeTo(bottomInner - 10, 0.001));
  });

  test('Favoriten sind gleichmäßig entlang des Bogens verteilt', () {
    final metrics = Rns315ArcMetrics.compute(width: 380, height: 760);
    final geometry = Rns315ArcGeometry(
      diameter: metrics.diameter,
      radiusX: metrics.radiusX,
      radiusY: metrics.radiusY,
      angles: metrics.angles,
      center: Offset.zero,
    );
    final centers = [
      for (var i = 0; i < Rns315ArcMetrics.slotCount; i++)
        geometry.centerOfSlot(i),
    ];
    final chords = [
      for (var i = 0; i < centers.length - 1; i++)
        (centers[i + 1] - centers[i]).distance,
    ];
    final average = chords.reduce((a, b) => a + b) / chords.length;
    for (final chord in chords) {
      expect((chord - average).abs() / average, lessThan(0.12));
    }
  });

  test('Bogen-Geometrie bleibt bei allen Fenstergrößen gültig', () {
    for (var width = 80.0; width <= 2000; width += 21) {
      for (var height = 80.0; height <= 1400; height += 27) {
        final metrics = Rns315ArcMetrics.compute(width: width, height: height);
        final reason = '${width.round()} x ${height.round()}';
        expect(metrics.angles, hasLength(6), reason: reason);
        for (final angle in metrics.angles) {
          expect(angle.isFinite, isTrue, reason: reason);
          expect(
            angle,
            inInclusiveRange(
              Rns315ArcMetrics.endAngle,
              Rns315ArcMetrics.startAngle,
            ),
            reason: reason,
          );
        }
        expect(metrics.bandHeight.isFinite, isTrue, reason: reason);
        expect(metrics.bandHeight, greaterThan(0), reason: reason);
      }
    }
  });

  testWidgets('Player übersteht das Verkleinern des Fensters', (tester) async {
    MediaKit.ensureInitialized();
    tester.view.physicalSize = const Size(900, 620);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => FavoritesService()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => LogoCacheService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => RadioPlayerService()),
        ],
        child: const MaterialApp(home: Scaffold(body: Rns315RadioPlayerView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    const sizes = [
      Size(600, 300),
      Size(400, 240),
      Size(260, 500),
      Size(180, 320),
      Size(140, 140),
      Size(900, 280),
      Size(320, 200),
    ];
    for (final size in sizes) {
      tester.view.physicalSize = size;
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.takeException(), isNull, reason: 'Größe $size');
    }
  });

  testWidgets('Lange Sendernamen umbrechen mit maximal drei Zeilen', (
    tester,
  ) async {
    MediaKit.ensureInitialized();
    tester.view.physicalSize = const Size(380, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final player = RadioPlayerService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => FavoritesService()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => LogoCacheService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider.value(value: player),
        ],
        child: const MaterialApp(home: Scaffold(body: Rns315RadioPlayerView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    const longName =
        'MDR JUMP – Im Osten zu Hause und immer dein Sender mit sehr langem Namen';
    await player.playStation(
      const RadioStation(
        stationUuid: 'long-name',
        name: longName,
        urlResolved: '',
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final finder = find.text(longName);
    expect(finder, findsOneWidget);
    final text = tester.widget<Text>(finder);
    expect(text.maxLines, 3);
    expect(text.textAlign, TextAlign.center);
    // Der Text läuft über mehrere Zeilen statt in die Kreise hinein.
    expect(tester.getSize(finder).height, greaterThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Leere Plätze zeigen die Nummern auf einem Halbkreis', (
    tester,
  ) async {
    await pumpArc(tester, const Size(420, 720));
    expect(tester.takeException(), isNull);

    final centers = <int, Offset>{};
    for (var slot = 1; slot <= 6; slot++) {
      final finder = find.text('$slot');
      expect(finder, findsOneWidget, reason: 'Platz $slot fehlt');
      centers[slot] = tester.getCenter(finder);
    }

    // Platz 1 und 2 liegen links, 5 und 6 rechts.
    expect(centers[1]!.dx, lessThan(centers[2]!.dx));
    expect(centers[2]!.dx, lessThan(centers[3]!.dx));
    expect(centers[4]!.dx, lessThan(centers[5]!.dx));
    expect(centers[5]!.dx, lessThan(centers[6]!.dx));

    // Die mittleren Plätze liegen am höchsten, die äußeren am tiefsten.
    expect(centers[3]!.dy, lessThan(centers[2]!.dy));
    expect(centers[2]!.dy, lessThan(centers[1]!.dy));
    expect(centers[4]!.dy, lessThan(centers[5]!.dy));
    expect(centers[5]!.dy, lessThan(centers[6]!.dy));
    expect(centers[1]!.dy, closeTo(centers[6]!.dy, 1.5));
    expect(centers[3]!.dy, closeTo(centers[4]!.dy, 1.5));

    // Symmetrie um die Fenstermitte.
    final middle = 420 / 2;
    expect(centers[1]!.dx, closeTo(middle - (centers[6]!.dx - middle), 1.5));
  });

  testWidgets('Belegte Plätze zeigen das Logo statt der Nummer', (
    tester,
  ) async {
    await pumpArc(
      tester,
      const Size(420, 720),
      stationOnFirstSlot: const RadioStation(
        stationUuid: 'logo-test',
        name: 'Logo Test',
        urlResolved: 'https://example.com/stream',
        customLogoBase64: _tinyLogoBase64,
      ),
    );
    expect(tester.takeException(), isNull);

    expect(find.text('1'), findsNothing);
    expect(find.byType(Mib2StationLogo), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('Untere Leiste zeigt Beschriftungen ohne Icons', (tester) async {
    tester.view.physicalSize = const Size(900, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var stationListTapped = 0;
    var settingsTapped = 0;

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AmbientProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Spacer(),
                Rns315BottomBar(
                  height: 64,
                  onStationListTap: () => stationListTapped++,
                  onSettingsTap: () => settingsTapped++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Senderliste'), findsOneWidget);
    expect(find.text('Webradio'), findsOneWidget);
    expect(find.text('Setup'), findsOneWidget);
    expect(find.byType(Icon), findsNothing);

    await tester.tap(find.text('Senderliste'));
    await tester.tap(find.text('Setup'));
    expect(stationListTapped, 1);
    expect(settingsTapped, 1);
  });

  testWidgets('Senderliste und Setup teilen sich das Button-Design', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AmbientProvider(),
        child: const MaterialApp(
          home: Scaffold(
            body: Column(children: [Spacer(), Rns315BottomBar(height: 64)]),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final buttons = tester
        .widgetList<AnimatedContainer>(
          find.descendant(
            of: find.byType(Rns315BottomBar),
            matching: find.byType(AnimatedContainer),
          ),
        )
        .toList();
    expect(buttons, hasLength(2));
    for (final button in buttons) {
      final decoration = button.decoration! as BoxDecoration;
      expect(decoration.color, const Color(0xFF1A1A1A));
      expect(decoration.borderRadius, BorderRadius.circular(9));
    }
  });

  testWidgets('Wischen und Seitenpunkte wechseln die Favoriten-Seite', (
    tester,
  ) async {
    MediaKit.ensureInitialized();
    tester.view.physicalSize = const Size(900, 620);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final favorites = FavoritesService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider.value(value: favorites),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => LogoCacheService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => RadioPlayerService()),
        ],
        child: const MaterialApp(home: Scaffold(body: Rns315RadioPlayerView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    Color dotColor(int index) {
      final dots = tester
          .widgetList<AnimatedContainer>(
            find.descendant(
              of: find.byType(Mib2PaginationDots),
              matching: find.byType(AnimatedContainer),
            ),
          )
          .toList();
      return (dots[index].decoration! as BoxDecoration).color!;
    }

    const active = Color(0xFF0078D7);
    expect(dotColor(0), active);

    // Wischen nach links wechselt auf die zweite Seite.
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(dotColor(1), active);
    expect(dotColor(0), isNot(active));

    // Tippen auf den dritten Seitenpunkt springt zurück.
    final dots = find.descendant(
      of: find.byType(Mib2PaginationDots),
      matching: find.byType(AnimatedContainer),
    );
    await tester.tap(dots.at(2));
    await tester.pumpAndSettle();
    expect(dotColor(2), active);
  });

  testWidgets('Untere Leiste läuft bei großer Schrift nicht über', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(300, 220);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AmbientProvider(),
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(300, 220),
              textScaler: TextScaler.linear(3),
            ),
            child: const Scaffold(
              body: Column(children: [Spacer(), Rns315BottomBar(height: 60)]),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });
}
