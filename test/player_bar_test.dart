import 'package:flutter_test/flutter_test.dart';

import 'package:radiomat/screens/player_bar.dart';
import 'package:radiomat/services/settings_service.dart';

void main() {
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
}
