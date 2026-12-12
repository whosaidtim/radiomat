import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/screens/player_bar.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/settings_service.dart';

const _station = RadioStation(
  stationUuid: 'energy-1',
  name: 'ENERGY',
  urlResolved: 'https://example.com/stream',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Schreibweise wird im Sender-JSON mitgeführt', () {
    final station = _station.copyWith(radioTextCase: RadioTextCase.upper);
    final decoded = RadioStation.fromJson(station.toJson());
    expect(decoded.radioTextCase, RadioTextCase.upper);
    expect(
      RadioStation.fromJson(_station.toJson()).radioTextCase,
      isNull,
    );
  });

  test('Unbekannte Schreibweise bedeutet "nicht gesetzt"', () {
    expect(parseRadioTextCase('upper'), RadioTextCase.upper);
    expect(parseRadioTextCase(' unbekannt '), isNull);
    expect(radioTextCaseLabel(null), 'Global (aus Setup)');
  });

  test('Sender-Override hat Vorrang vor der globalen Einstellung', () async {
    final service = CustomStationsService();
    await service.ensureLoaded();
    await service.setOverride(
      _station.copyWith(radioTextCase: RadioTextCase.title),
    );

    expect(
      service.radioTextCaseFor(_station, RadioTextCase.upper),
      RadioTextCase.title,
    );
    expect(service.effectiveRadioTextCase(_station), RadioTextCase.title);
  });

  test('Ohne Override gilt die globale Einstellung', () async {
    final service = CustomStationsService();
    await service.ensureLoaded();
    expect(
      service.radioTextCaseFor(_station, RadioTextCase.upper),
      RadioTextCase.upper,
    );
  });

  test('mergeOverride behält die Schreibweise', () async {
    final service = CustomStationsService();
    await service.ensureLoaded();
    await service.setOverride(
      _station.copyWith(radioTextCase: RadioTextCase.title),
    );
    expect(
      service.mergeOverride(_station).radioTextCase,
      RadioTextCase.title,
    );
  });

  test('Eigener Sender kann die Schreibweise selbst festlegen', () async {
    final service = CustomStationsService();
    await service.ensureLoaded();
    await service.addStation(
      _station.copyWith(radioTextCase: RadioTextCase.original),
    );
    expect(
      service.radioTextCaseFor(_station, RadioTextCase.upper),
      RadioTextCase.original,
    );
  });

  test('Player-Leiste nutzt die aufgelöste Schreibweise', () {
    const config = PlayerDisplayConfig(
      mainLine: PlayerDisplayField.artist,
      subLine1: PlayerDisplayField.title,
      subLine2: PlayerDisplayField.none,
    );
    final lines = playerBarLines(
      config: config,
      stationName: 'ENERGY',
      track: 'find me',
      artist: 'tiffany aris',
      textCase: RadioTextCase.title,
    );
    expect(lines.first, 'Tiffany Aris');
    expect(lines.second, 'Find Me • ENERGY');
  });

  test('Globale Einstellung bleibt unverändert "Original"', () async {
    final settings = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(settings.displayConfig.radioTextCase, RadioTextCase.original);
  });
}
