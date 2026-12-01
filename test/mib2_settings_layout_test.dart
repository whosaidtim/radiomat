import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/favorites_service.dart';
import 'package:radiomat/services/notification_service.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/settings_service.dart';
import 'package:radiomat/services/sleep_timer_service.dart';
import 'package:radiomat/themes/mib2/mib2_settings_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpSettings(
    WidgetTester tester,
    Size size, {
    FavoritesService? favorites,
    SettingsService? settings,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider.value(value: settings ?? SettingsService()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider.value(value: favorites ?? FavoritesService()),
          ChangeNotifierProvider(create: (_) => RadioPlayerService()),
          Provider<NotificationService>(
            create: (_) => NotificationService(),
            dispose: (_, service) => service.dispose(),
          ),
          ChangeNotifierProvider(
            create: (context) => SleepTimerService(
              player: context.read<RadioPlayerService>(),
              notifications: context.read<NotificationService>(),
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: Mib2SettingsView())),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> openCategory(WidgetTester tester, String label) async {
    final finder = find.text(label);
    // Auf sehr schmalen Bildschirmen liegt die Kategorie ggf. unterhalb des
    // sichtbaren Bereichs der Übersichtsliste.
    if (finder.evaluate().isEmpty) {
      // Zurück an den Listenanfang und dann gezielt nach unten suchen.
      final scrollable = find.byType(Scrollable).first;
      await tester.drag(scrollable, const Offset(0, 600));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.scrollUntilVisible(finder, 160, scrollable: scrollable);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.tap(finder.first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: '$label überläuft');
  }

  Future<void> setWheel(WidgetTester tester, int column, int value) async {
    final wheel = tester.widget<ListWheelScrollView>(
      find.byType(ListWheelScrollView).at(column),
    );
    (wheel.controller! as FixedExtentScrollController).jumpToItem(value);
    await tester.pump(const Duration(milliseconds: 150));
  }

  Future<void> backToCategories(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Einstellungen'), findsOneWidget);
  }

  testWidgets('Setup zeigt auf schmalem Bildschirm zuerst die Kategorien', (
    tester,
  ) async {
    await pumpSettings(tester, const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Farben'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Anzeigereihenfolge'), findsOneWidget);
    expect(find.text('Sleep-Timer'), findsOneWidget);
    expect(find.text('Eigene Sender'), findsOneWidget);
    expect(find.text('Favoriten-Seiten'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Backup'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Backup'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 800));
    await tester.pump(const Duration(milliseconds: 300));

    // Erst das Antippen öffnet die eigentliche Seite.
    expect(find.text('Ambientebeleuchtung'), findsNothing);
    await openCategory(tester, 'Theme');
    expect(find.text('Cockpit-Theme'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Farben');
    expect(find.text('Ambientebeleuchtung'), findsOneWidget);

    await backToCategories(tester);
    await openCategory(tester, 'Anzeigereihenfolge');
    expect(find.text('Player-Anzeige'), findsOneWidget);

    await backToCategories(tester);
    await tester.scrollUntilVisible(
      find.text('Backup'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Backup'), findsOneWidget);
  });

  testWidgets('Setup passt auf Desktop', (tester) async {
    await pumpSettings(tester, const Size(1440, 900));
    expect(tester.takeException(), isNull);

    // Linke Kategorie-Leiste mit Gruppen-Überschriften.
    expect(find.text('DARSTELLUNG'), findsOneWidget);
    expect(find.text('INHALTE'), findsOneWidget);
    expect(find.text('SICHERUNG'), findsOneWidget);

    await tester.tap(find.text('Favoriten-Seiten').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Seite entfernen'), findsOneWidget);
    expect(find.text('Seite hinzufügen'), findsOneWidget);
    expect(find.text('Alle Favoriten löschen'), findsOneWidget);

    await tester.tap(find.text('Eigene Sender').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Sender hinzufügen'), findsOneWidget);

    await tester.tap(find.text('Backup').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Exportieren'), findsOneWidget);
    expect(find.text('Importieren'), findsOneWidget);
  });

  testWidgets('Löschbestätigung fragt nach und lässt sich abbrechen', (
    tester,
  ) async {
    final favorites = FavoritesService();
    await pumpSettings(tester, const Size(360, 640), favorites: favorites);
    await favorites.setFavorite(
      0,
      0,
      const RadioStation(
        stationUuid: 'test',
        name: 'Testradio',
        urlResolved: 'https://example.com/stream',
      ),
    );
    await tester.pump();

    await openCategory(tester, 'Favoriten-Seiten');
    expect(find.text('Alle Favoriten löschen'), findsOneWidget);

    await tester.tap(find.text('Alle Favoriten löschen'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);
    expect(find.text('Bist du sicher?'), findsOneWidget);
    expect(find.text('Ja, ich bin sicher!'), findsOneWidget);
    expect(find.text('Nein, abbrechen!'), findsOneWidget);

    await tester.tap(find.text('Nein, abbrechen!'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Bist du sicher?'), findsNothing);
    expect(favorites.pages.first.slots.first.isNotEmpty, isTrue);
  });

  testWidgets('Alle Unterseiten passen auf sehr schmalen Bildschirm', (
    tester,
  ) async {
    await pumpSettings(tester, const Size(320, 568));
    expect(tester.takeException(), isNull);

    await openCategory(tester, 'Eigene Sender');
    expect(find.text('Sender hinzufügen'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Favoriten-Seiten');
    expect(find.text('Seite hinzufügen'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Backup');
    expect(find.text('Exportieren'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Anzeigereihenfolge');
    expect(find.text('Player-Anzeige'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Sleep-Timer');
    expect(find.text('5 Minuten'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Theme');
    expect(find.text('Cockpit-Theme'), findsOneWidget);
    await backToCategories(tester);

    await openCategory(tester, 'Farben');
    expect(find.text('Ambientebeleuchtung'), findsOneWidget);
  });
  testWidgets('Setup-Hintergrund bleibt theme-übergreifend identisch', (
    tester,
  ) async {
    final settings = SettingsService();
    await pumpSettings(tester, const Size(480, 720), settings: settings);

    ColoredBox background() =>
        tester.widget<ColoredBox>(find.byKey(const Key('settings-background')));
    expect(background().color, const Color(0xFF1A1A1A));

    await settings.setActiveTheme('rns315');
    await tester.pump(const Duration(milliseconds: 300));
    expect(background().color, const Color(0xFF1A1A1A));

    settings.dispose();
  });

  testWidgets('Themes bleiben vor der vollen Breite untereinander', (
    tester,
  ) async {
    await pumpSettings(tester, const Size(1100, 900));
    await tester.tap(find.text('Theme').first);
    await tester.pump(const Duration(milliseconds: 500));

    final images = find.byType(Image);
    expect(images, findsAtLeastNWidgets(2));
    final first = tester.getTopLeft(images.at(0));
    final second = tester.getTopLeft(images.at(1));
    expect(first.dx, closeTo(second.dx, 1));
    expect(second.dy, greaterThan(first.dy + 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Themes stehen auf breiten Fenstern nebeneinander', (
    tester,
  ) async {
    await pumpSettings(tester, const Size(1440, 900));
    await tester.tap(find.text('Theme').first);
    await tester.pump(const Duration(milliseconds: 500));

    final images = find.byType(Image);
    expect(images, findsAtLeastNWidgets(2));
    final first = tester.getTopLeft(images.at(0));
    final second = tester.getTopLeft(images.at(1));
    expect(second.dx, greaterThan(first.dx + 100));
    expect((first.dy - second.dy).abs(), lessThan(80));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Themes stehen auf schmalen Fenstern in voller Breite', (
    tester,
  ) async {
    await pumpSettings(tester, const Size(360, 640));
    await openCategory(tester, 'Theme');

    final images = find.byType(Image);
    expect(images, findsAtLeastNWidgets(2));
    final first = tester.getTopLeft(images.at(0));
    final second = tester.getTopLeft(images.at(1));
    expect(first.dx, closeTo(second.dx, 1));
    expect(second.dy, greaterThan(first.dy + 100));
    // Die Kachel ist so breit wie die übrigen Einstellungsflächen
    // (Fensterbreite minus Seitenabstand).
    expect(tester.getSize(images.first).width, closeTo(336, 1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Theme lässt sich im Setup auf RNS 315 umschalten', (
    tester,
  ) async {
    final settings = SettingsService();
    await pumpSettings(tester, const Size(360, 640), settings: settings);

    await openCategory(tester, 'Theme');
    expect(find.text('Cockpit-Theme'), findsOneWidget);
    expect(find.text('Discover Media'), findsOneWidget);
    expect(find.text('RCD 315 / RNS 315'), findsOneWidget);

    // Die oberen Theme-Kacheln zeigen ihren Screenshot.
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(
      images.map((image) => (image.image as AssetImage).assetName).toList(),
      containsAll(<String>['assets/theme-mib2.png', 'assets/theme-rns315.png']),
    );

    await tester.tap(find.text('RCD 315 / RNS 315'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(settings.activeThemeId, 'rns315');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('radiomat_active_theme_id'), 'rns315');

    // Die dritte Kachel liegt weiter unten und zeigt ebenfalls einen
    // Screenshot.
    await tester.scrollUntilVisible(
      find.text('RCD 510 / RNS 510'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 300));
    final lowerImages = tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => (image.image as AssetImage).assetName)
        .toList();
    expect(lowerImages, contains('assets/theme-rcd510.png'));

    settings.dispose();
  });

  testWidgets('Sleep-Timer bietet Presets, eigene Zeit und Abbruch', (
    tester,
  ) async {
    await pumpSettings(tester, const Size(1000, 700));
    final timer = Provider.of<SleepTimerService>(
      tester.element(find.byType(Mib2SettingsView)),
      listen: false,
    );

    await openCategory(tester, 'Sleep-Timer');
    expect(find.text('5 Minuten'), findsOneWidget);
    expect(find.text('30 Minuten'), findsOneWidget);
    expect(find.text('1 Stunde'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('24 Stunden'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('24 Stunden'), findsOneWidget);

    await tester.tap(find.text('10 Minuten'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(timer.isActive, isTrue);
    expect(timer.totalDuration, const Duration(minutes: 10));
    expect(find.text('Sleep-Timer abbrechen'), findsOneWidget);

    await tester.tap(find.text('Sleep-Timer abbrechen'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(timer.isActive, isFalse);
    expect(find.text('Eigene Zeit starten'), findsOneWidget);

    // Eigener Zeitraum über die Zahlentrommeln: 1:30:00.
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
    await setWheel(tester, 0, 1);
    await setWheel(tester, 1, 30);
    await tester.tap(find.text('Eigene Zeit starten'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(timer.isActive, isTrue);
    expect(timer.totalDuration, const Duration(minutes: 90));

    await tester.tap(find.text('Sleep-Timer abbrechen'));
    await tester.pump(const Duration(milliseconds: 300));

    // 24 Stunden setzen Minuten und Sekunden automatisch auf 0.
    await setWheel(tester, 1, 30);
    await setWheel(tester, 2, 30);
    await setWheel(tester, 0, 24);
    await tester.tap(find.text('Eigene Zeit starten'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(timer.isActive, isTrue);
    expect(timer.totalDuration, const Duration(hours: 24));

    await tester.tap(find.text('Sleep-Timer abbrechen'));
    await tester.pump(const Duration(milliseconds: 300));

    // Kürzester Zeitraum: eine Sekunde.
    await setWheel(tester, 0, 0);
    await setWheel(tester, 1, 0);
    await setWheel(tester, 2, 1);
    await tester.tap(find.text('Eigene Zeit starten'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(timer.isActive, isTrue);
    expect(timer.totalDuration, const Duration(seconds: 1));

    await tester.tap(find.text('Sleep-Timer abbrechen'));
    await tester.pump(const Duration(milliseconds: 300));
  });
}
