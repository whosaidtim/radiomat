import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';
import '../../services/radio_player_service.dart';

/// Untere Navigationsleiste im MIB2-Stil mit Play/Pause/Stop-Steuerung,
/// Buffering-Indikator, Modus-Anzeige, Senderliste und Einstellungen.
class Mib2BottomBar extends StatelessWidget {
  final VoidCallback? onStationListTap;
  final VoidCallback? onSettingsTap;

  const Mib2BottomBar({
    super.key,
    this.onStationListTap,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final player = context.watch<RadioPlayerService>();
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isLarge = screenWidth >= 700;
    final barHeight = isLarge ? 68.0 : 60.0;
    final primary = ambient.colors.primary;
    final accent = ambient.colors.accent;

    return Container(
      height: barHeight,
      padding: EdgeInsets.symmetric(horizontal: isLarge ? 24 : 12),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        border: Border(
          top: BorderSide(
            color: primary.withAlpha(140),
            width: 1.5,
          ),
        ),
      ),
      child: Row(
        children: [
          // Modus-Anzeige links
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'DAB+',
                style: TextStyle(
                  color: primary,
                  fontSize: isLarge ? 16 : 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              if (player.hasActiveStation) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: (player.isBuffering
                            ? accent
                            : player.isPlaying
                                ? primary
                                : Colors.grey.shade700)
                        .withAlpha(45),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: player.isBuffering
                          ? accent
                          : player.isPlaying
                              ? primary
                              : Colors.grey.shade700,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    player.isBuffering
                        ? 'PUFFERT'
                        : player.isPlaying
                            ? 'LIVE'
                            : 'PAUSE',
                    style: TextStyle(
                      color: player.isBuffering
                          ? accent
                          : player.isPlaying
                              ? primary
                              : Colors.grey.shade400,
                      fontSize: isLarge ? 11 : 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const Spacer(),

          // Zentrale Audio-Steuerung: Play/Pause + Stop + Buffering
          if (player.hasActiveStation) ...[
            if (player.isBuffering)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SizedBox(
                  width: isLarge ? 22 : 18,
                  height: isLarge ? 22 : 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: accent,
                  ),
                ),
              ),
            _BottomBarButton(
              icon: player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              label: player.isPlaying ? 'Pause' : 'Play',
              color: primary,
              isLarge: isLarge,
              onTap: player.togglePlayPause,
            ),
            SizedBox(width: isLarge ? 12 : 6),
            _BottomBarButton(
              icon: Icons.stop_rounded,
              label: 'Stop',
              color: Colors.grey.shade400,
              isLarge: isLarge,
              onTap: player.stop,
            ),
            const Spacer(),
          ],

          // Senderliste-Button
          _BottomBarButton(
            icon: Icons.list_rounded,
            label: 'Senderliste',
            color: primary,
            isLarge: isLarge,
            onTap: onStationListTap,
          ),
          SizedBox(width: isLarge ? 20 : 12),

          // Einstellungen-Button
          _BottomBarButton(
            icon: Icons.settings_rounded,
            label: 'Setup',
            color: primary,
            isLarge: isLarge,
            onTap: onSettingsTap,
          ),
        ],
      ),
    );
  }
}

class _BottomBarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isLarge;
  final VoidCallback? onTap;

  const _BottomBarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.isLarge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isLarge ? 12 : 8,
          vertical: 6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: isLarge ? 26 : 23),
            if (label.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: isLarge ? 11 : 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
