import 'package:flutter_test/flutter_test.dart';

import 'package:radiomat/services/auto_browse_labels.dart';

void main() {
  test('Sortier-IDs enthalten den Ziel-Ordner', () {
    final id = sortModeId(AutoSortMode.nameAsc, 'radiomat_root_countries');
    expect(sortModeFromId(id), AutoSortMode.nameAsc);
    expect(sortTargetFromId(id), 'radiomat_root_countries');
  });

  test('Kurzlabels für Sortierung sind vorhanden', () {
    for (final mode in AutoSortMode.values) {
      expect(sortModeShortLabel(mode), isNotEmpty);
      expect(sortModeLabel(mode), isNotEmpty);
    }
  });

  test('Länderübersetzung nutzt den ISO-Code', () {
    expect(autoCountryLabel('The Netherlands', 'NL'), isNotEmpty);
    expect(autoCountryLabel('Türkiye', 'TR'), isNotEmpty);
    expect(autoCountryLabel('Unbekannt', ''), 'Unbekannt');
  });

  test('Flaggen-Emoji aus ISO-Code', () {
    expect(autoFlagEmoji('DE'), '🇩🇪');
    expect(autoFlagEmoji('NL'), '🇳🇱');
    expect(autoFlagEmoji(''), '');
  });

  test('Kategorie-Fallback trennt Bindestriche', () {
    expect(autoTagLabel('some-new-tag'), 'Some New Tag');
  });
}
