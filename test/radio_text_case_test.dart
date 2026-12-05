import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/screens/player_bar.dart';
import 'package:radiomat/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('formatRadioText', () {
    test('Original lässt den Text vollständig unverändert', () {
      expect(
        formatRadioText('tiffany aris / find me', RadioTextCase.original),
        'tiffany aris / find me',
      );
    });

    test('Capslock schreibt alles groß', () {
      expect(
        formatRadioText('Tiffany Aris\nFind me', RadioTextCase.upper),
        'TIFFANY ARIS\nFIND ME',
      );
    });

    test('First-Letter-Capslock schreibt jedes Wort groß', () {
      expect(
        formatRadioText('Tiffany Aris / Find me', RadioTextCase.title),
        'Tiffany Aris / Find Me',
      );
      expect(formatRadioText('find me', RadioTextCase.title), 'Find Me');
    });

    test('First-Letter-Capslock berücksichtigt Satzzeichen und Leerzeichen', () {
      expect(
        formatRadioText('(find me)  don\'t stop', RadioTextCase.title),
        '(Find Me)  Don\'t Stop',
      );
    });
  });

  group('PlayerDisplayConfig', () {
    test('Schreibweise wird im JSON mitgeführt', () {
      const config = PlayerDisplayConfig(radioTextCase: RadioTextCase.upper);
      final json = config.toJson();
      expect(json['radioTextCase'], 'upper');
      expect(
        PlayerDisplayConfig.fromJson(json).radioTextCase,
        RadioTextCase.upper,
      );
    });

    test('Fehlende oder unbekannte Werte bedeuten Original', () {
      expect(
        PlayerDisplayConfig.fromJson(<String, dynamic>{}).radioTextCase,
        RadioTextCase.original,
      );
      expect(
        PlayerDisplayConfig.fromJson(<String, dynamic>{
          'radioTextCase': 'unknown',
        }).radioTextCase,
        RadioTextCase.original,
      );
    });

    test('copyWith ändert nur die Schreibweise', () {
      const config = PlayerDisplayConfig(
        mainLine: PlayerDisplayField.artist,
        subLine1: PlayerDisplayField.title,
      );
      final changed = config.copyWith(radioTextCase: RadioTextCase.title);
      expect(changed.mainLine, PlayerDisplayField.artist);
      expect(changed.subLine1, PlayerDisplayField.title);
      expect(changed.radioTextCase, RadioTextCase.title);
    });
  });

  test('Player-Leiste wendet die Schreibweise auf Titel und Interpret an', () {
    final lines = playerBarLines(
      config: const PlayerDisplayConfig(radioTextCase: RadioTextCase.title),
      stationName: 'N-JOY',
      track: 'find me',
      artist: 'tiffany aris',
    );
    expect(lines.first, 'Find Me');
    expect(lines.second, 'Tiffany Aris • N-JOY');
  });

  test('Gewählte Schreibweise wird dauerhaft gespeichert', () async {
    final settings = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await settings.setRadioTextCase(RadioTextCase.title);

    final reloaded = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(reloaded.displayConfig.radioTextCase, RadioTextCase.title);
  });
}
