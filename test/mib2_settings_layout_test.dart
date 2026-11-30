import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/favorites_service.dart';
import 'package:radiomat/services/settings_service.dart';
import 'package:radiomat/themes/mib2/mib2_settings_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpSettings(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => FavoritesService()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: Mib2SettingsView()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Setup passt auf schmalen Bildschirm', (tester) async {
    await pumpSettings(tester, const Size(360, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Farben'), findsOneWidget);
    expect(find.text('Anzeigereihenfolge'), findsOneWidget);
    expect(find.text('Eigene Sender'), findsOneWidget);
    expect(find.text('Favoriten-Seiten'), findsOneWidget);
    expect(find.text('Backup'), findsOneWidget);

    await tester.tap(find.text('Farben'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Ambientebeleuchtung'), findsOneWidget);
    expect(find.text('Einstellungen'), findsOneWidget);

    await tester.tap(find.text('Einstellungen'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Anzeigereihenfolge'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Player-Anzeige'), findsOneWidget);
  });

  testWidgets('Setup passt auf Desktop', (tester) async {
    await pumpSettings(tester, const Size(1440, 900));
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Favoriten-Seiten'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Seitenanzahl'), findsOneWidget);
  });

  testWidgets('Alle Unterseiten passen auf sehr schmalen Bildschirm',
      (tester) async {
    await pumpSettings(tester, const Size(320, 568));
    expect(tester.takeException(), isNull);

    Future<void> open(String label) async {
      await tester.tap(find.text(label).first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: '$label überläuft');
    }

    Future<void> back() async {
      await tester.tap(find.text('Einstellungen').first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
    }

    await open('Eigene Sender');
    await back();
    await open('Favoriten-Seiten');
    await back();
    await open('Backup');
    await back();
    await open('Anzeigereihenfolge');
    await back();
    await open('Farben');
    expect(find.text('Ambientebeleuchtung'), findsOneWidget);
  });
}
