import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/screens/player_bar.dart';
import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/settings_service.dart';

class _ActivePlayer extends RadioPlayerService {
  static final station = RadioStation(
    stationUuid: 'test',
    name: 'MDR Jump',
    urlResolved: 'https://example.org/stream.mp3',
  );

  @override
  RadioStation? get currentStation => station;

  @override
  String? get track => 'Anruf im Verkehr';

  @override
  String? get artist => '';

  @override
  bool get isPlaying => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  const config = PlayerDisplayConfig(
    mainLine: PlayerDisplayField.stationName,
    subLine1: PlayerDisplayField.title,
    subLine2: PlayerDisplayField.artist,
  );

  test('Titel und Interpret stehen in der eingestellten Reihenfolge', () {
    final lines = playerBarLines(
      config: config,
      stationName: 'MDR Sputnik',
      track: 'Fliegen',
      artist: 'VICKY, GX488',
    );
    expect(lines.first, 'Fliegen');
    expect(lines.second, 'VICKY, GX488 • MDR Sputnik');
  });

  test('Vertauschte Reihenfolge wird übernommen', () {
    final lines = playerBarLines(
      config: const PlayerDisplayConfig(
        mainLine: PlayerDisplayField.artist,
        subLine1: PlayerDisplayField.title,
        subLine2: PlayerDisplayField.none,
      ),
      stationName: 'MDR Sputnik',
      track: 'Fliegen',
      artist: 'VICKY, GX488',
    );
    expect(lines.first, 'VICKY, GX488');
    expect(lines.second, 'Fliegen • MDR Sputnik');
  });

  test('Ohne ICY-Daten gibt es keinen Fallback in die zweite Zeile', () {
    final lines = playerBarLines(
      config: config,
      stationName: 'MDR Sputnik',
      track: '',
      artist: '',
    );
    expect(lines.first, 'MDR Sputnik');
    expect(lines.second, isEmpty);
  });

  test('Nur ein konfiguriertes Feld zeigt den Sendernamen in Zeile zwei', () {
    final lines = playerBarLines(
      config: const PlayerDisplayConfig(
        mainLine: PlayerDisplayField.title,
        subLine1: PlayerDisplayField.none,
        subLine2: PlayerDisplayField.none,
      ),
      stationName: 'MDR Sputnik',
      track: 'Fliegen',
      artist: 'VICKY, GX488',
    );
    expect(lines.first, 'Fliegen');
    expect(lines.second, 'MDR Sputnik');
  });

  Future<void> pumpBar(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => CustomStationsService()),
          ChangeNotifierProvider(create: (_) => SettingsService()),
          ChangeNotifierProvider<RadioPlayerService>(
            create: (_) => _ActivePlayer(),
          ),

        ],
        child: const MaterialApp(
          home: Scaffold(body: Center(child: PlayerBar())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('Schmales Hochformat zeigt die Leiste ohne Höhen-Overflow', (
    tester,
  ) async {
    await pumpBar(tester, const Size(320, 640));
    expect(tester.takeException(), isNull);
    expect(find.text('Anruf im Verkehr'), findsOneWidget);
    expect(find.text('MDR Jump'), findsOneWidget);
  });

  testWidgets('Querformat zeigt die Leiste ohne Höhen-Overflow', (
    tester,
  ) async {
    await pumpBar(tester, const Size(800, 360));
    expect(tester.takeException(), isNull);
  });
}
