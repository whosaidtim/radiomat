import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/ambient_provider.dart';
import '../services/custom_stations_service.dart';
import '../services/radio_player_service.dart';
import '../services/settings_service.dart';
import '../themes/mib2/mib2_station_logo.dart';
import '../themes/player_actions.dart';

/// Stärkere Rundung der Leiste; das Cover folgt mit etwas kleinerem Radius.
const double _playerBarRadius = 16;
const double _coverRadius = 11;

/// Ringum gleicher Innenabstand – das Cover schließt links bündig ab.
const double _playerBarInset = 7;

/// Die beiden Textzeilen der Player-Leiste.
///
/// Titel und Interpret erscheinen in der Reihenfolge, die im Setup unter
/// „Player-Anzeige“ gewählt wurde (nur die Felder Titel/Interpret zählen).
/// Der Sendername steht an der Stelle der Qualitätsangabe („Lossless“) in der
/// Systemleiste: hinter dem zweiten Feld, getrennt durch einen Punkt.
({String first, String second}) playerBarLines({
  required PlayerDisplayConfig config,
  required String stationName,
  required String track,
  required String artist,
  RadioTextCase? textCase,
}) {
  final mode = textCase ?? config.radioTextCase;
  final values = <String>[];
  for (final field in [config.mainLine, config.subLine1, config.subLine2]) {
    if (field != PlayerDisplayField.title &&
        field != PlayerDisplayField.artist) {
      continue;
    }
    final raw = (field == PlayerDisplayField.title ? track : artist).trim();
    final value = formatRadioText(raw, mode);
    // Kein Land- oder Namens-Fallback, wenn ICY-Daten noch fehlen.
    if (value.isNotEmpty && !values.contains(value)) {
      values.add(value);
    }
  }

  if (values.isEmpty) return (first: stationName, second: '');
  if (values.length == 1) return (first: values.first, second: stationName);
  final second = values[1] == stationName
      ? stationName
      : '${values[1]} • $stationName';
  return (first: values.first, second: second);
}

/// Höhe der Player-Leiste. Der HomeScreen nutzt sie nur für die
/// Overlay-Positionierung über der Navigation; das Layout der Views ändert
/// sich beim Ein-/Ausblenden der Leiste nicht.
double playerBarHeight(MediaQueryData media) {
  final h =
      media.size.height - media.padding.vertical - media.viewInsets.vertical;
  final w = media.size.width;
  // Auf schmalen Displays (vor allem Hochformat) bestimmt die kürzere Seite
  // die Größe, damit die Leiste nicht überproportional wirkt.
  final shortSide = w < h ? w : h;
  return (shortSide * 0.14).clamp(46.0, 68.0);
}

/// Gemeinsamer Abstand der Leiste zur unteren Navigation sowie links und
/// rechts zum Fensterrand.
double playerBarMargin(MediaQueryData media) {
  return (media.size.width * 0.02).clamp(10.0, 20.0);
}

/// Animation der schwebenden Leiste. Pagination-Punkte nutzen exakt dieselben
/// Werte, damit beide zusammen gleiten.
const Duration playerBarAnimationDuration = Duration(milliseconds: 500);
const Curve playerBarAnimationCurve = Curves.easeInOutCubic;

/// Fester Freiraum über der Navigation für Inhalte, die von der schwebenden
/// Player-Leiste nicht verdeckt werden dürfen (z. B. Pagination-Punkte).
///
/// Bewusst unabhängig davon, ob ein Sender läuft: Eine dynamische Reserve
/// würde die Favoriten bei Start/Stopp verschieben. Der Abstand ist immer
/// vorhanden, auch wenn die Leiste gerade unsichtbar ist.
double playerBarClearance(MediaQueryData media) {
  return playerBarHeight(media) + playerBarMargin(media) + 6;
}

/// Appweite, dunkle Player-Leiste über der unteren Navigation.
///
/// Sie zeigt das Senderlogo, Titel/Interpret in der eingestellten Reihenfolge
/// und rechts Play/Pause sowie Vorheriger/Nächster. Die Leiste ist nur
/// sichtbar, solange ein Sender aktiv ist.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<RadioPlayerService>();
    final settings = context.watch<SettingsService>();
    final accent = context.watch<AmbientProvider>().colors.accent;
    final customStations = context.watch<CustomStationsService>();
    final station = player.currentStation;
    if (station == null) return const SizedBox.shrink();

    final name = customStations.effectiveName(station);
    final lines = playerBarLines(
      config: settings.displayConfig,
      stationName: name,
      track: player.track ?? '',
      artist: player.artist ?? '',
      textCase: customStations.radioTextCaseFor(
        station,
        settings.displayConfig.radioTextCase,
      ),
    );

    final media = MediaQuery.of(context);
    final barHeight = playerBarHeight(media);
    // Das Cover schließt links bündig ab: gleicher Abstand wie oben/unten.
    final logoSize = barHeight - _playerBarInset * 2;
    final controlSize = (barHeight * 0.62).clamp(28.0, 42.0);
    final controlGap = (media.size.width * 0.02).clamp(8.0, 16.0);
    // Die zwei Textzeilen müssen in die Innenhöhe passen – sonst meldet der
    // RenderFlex bei kleinen Leisten einen Überlauf.
    final contentHeight = barHeight - _playerBarInset * 2;
    final titleSize = math
        .min((barHeight * 0.26).clamp(12.0, 16.0), contentHeight * 0.34)
        .clamp(10.0, 16.0);
    final subtitleSize = math
        .min((barHeight * 0.21).clamp(10.0, 13.0), contentHeight * 0.26)
        .clamp(9.0, 13.0);
    final textGap = barHeight < 52 ? 0.0 : 2.0;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Semantics(
        container: true,
        label: 'Player: $name',
        child: Container(
          height: barHeight,
          padding: const EdgeInsets.all(_playerBarInset),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(_playerBarRadius),
            border: Border.all(color: Colors.white.withAlpha(24)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(120),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Mib2StationLogo(
                faviconUrl: customStations.effectiveFavicon(station),
                homepageUrl: station.homepage,
                streamUrl: station.urlResolved,
                customLogoBase64: customStations.effectiveLogo(station),
                size: logoSize,
                borderRadius: _coverRadius.toInt(),
                cacheKey: station.stationUuid,
              ),
              SizedBox(width: (media.size.width * 0.014).clamp(10.0, 16.0)),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lines.first,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (lines.second.isNotEmpty) ...[
                      SizedBox(height: textGap),
                      Text(
                        lines.second,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFA5A5AA),
                          fontSize: subtitleSize,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _PlayPauseButton(
                playing: player.isPlaying,
                size: controlSize,
                color: accent,
                onTap: () => player.togglePlayPause(),
              ),
              SizedBox(width: controlGap),
              _SkipButton(
                icon: Icons.skip_previous_rounded,
                tooltip: 'Vorheriger Sender',
                size: controlSize,
                onTap: () =>
                    RadiomatPlayerActions.stepStation(context, direction: -1),
              ),
              SizedBox(width: controlGap * 0.7),
              _SkipButton(
                icon: Icons.skip_next_rounded,
                tooltip: 'Nächster Sender',
                size: controlSize,
                onTap: () =>
                    RadiomatPlayerActions.stepStation(context, direction: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPauseButton extends StatelessWidget {
  final bool playing;
  final double size;
  final Color color;
  final VoidCallback onTap;

  const _PlayPauseButton({
    required this.playing,
    required this.size,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconColor = color.computeLuminance() > 0.45
        ? const Color(0xFF111111)
        : Colors.white;
    return Semantics(
      button: true,
      label: playing ? 'Pause' : 'Play',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size * 1.5,
          height: size,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(size / 2),
          ),
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: iconColor,
            size: size * 0.68,
          ),
        ),
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final double size;
  final VoidCallback onTap;

  const _SkipButton({
    required this.icon,
    required this.tooltip,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.12),
            child: Icon(icon, color: Colors.white, size: size * 0.72),
          ),
        ),
      ),
    );
  }
}
