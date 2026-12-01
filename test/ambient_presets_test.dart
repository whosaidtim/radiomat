import 'package:flutter_test/flutter_test.dart';

import 'package:radiomat/models/ambient_colors.dart';

void main() {
  test('Hersteller-CI-Farben sind als Presets vorhanden', () {
    const expected = <String, int>{
      'VW Dark Blue': 0xFF001E50,
      'VW Light Blue': 0xFF00B0F0,
      'Audi Progressive Red': 0xFFF50537,
      'Skoda Emerald': 0xFF0E3A2F,
      'Skoda Electric': 0xFF78FAAE,
      'SEAT Orange': 0xFFE95E1A,
      'SEAT Mint': 0xFFCCD3A9,
      'CUPRA Petrol': 0xFF003B49,
    };

    for (final entry in expected.entries) {
      final preset = ambientPresets.firstWhere(
        (preset) => preset.name == entry.key,
        orElse: () => throw StateError('Preset fehlt: ${entry.key}'),
      );
      expect(
        preset.primary.toARGB32(),
        entry.value,
        reason: 'Primärfarbe von ${entry.key}',
      );
      expect(preset.isCustom, isFalse);
    }
  });

  test('Presets sind alphabetisch sortiert', () {
    final names = ambientPresets.map((preset) => preset.name).toList();
    final sorted = [...names]..sort();
    expect(names, sorted);
  });

  test('Doppelte und unerwünschte Presets sind entfernt', () {
    final names = ambientPresets.map((preset) => preset.name).toList();
    expect(names, isNot(contains('VW Blau')));
    expect(names, isNot(contains('Warmweiß')));
  });
}
