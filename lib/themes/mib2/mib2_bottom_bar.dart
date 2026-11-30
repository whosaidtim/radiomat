import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';
import '../../services/radio_player_service.dart';

/// Untere Navigationsleiste im MIB2-Stil mit dynamischer Vollbild-Skalierung.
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
    final media = MediaQuery.of(context);
    final size = media.size;
    // Die untere Navigationsleiste darf nicht in die System-Navigationsleiste
    // (padding.bottom) oder die Tastatur (viewInsets.bottom) hineinragen.
    final bottomInsets = media.padding.bottom + media.viewInsets.bottom;
    final barHeight =
        ((size.height - bottomInsets) * 0.105).clamp(58.0, 92.0);
    final horizontalPadding = (size.width * 0.025).clamp(12.0, 44.0);
    final iconSize = (barHeight * 0.37).clamp(22.0, 34.0);
    final labelSize = (barHeight * 0.17).clamp(10.0, 14.0);
    final primary = ambient.colors.primary;
    final accent = ambient.colors.accent;

    return Container(
      height: barHeight,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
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
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'DAB+',
                style: TextStyle(
                  color: primary,
                  fontSize: (barHeight * 0.25).clamp(14.0, 20.0),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              if (player.hasActiveStation) ...[
                SizedBox(width: (size.width * 0.01).clamp(8.0, 16.0)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                      fontSize: (barHeight * 0.16).clamp(10.0, 13.0),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const Spacer(),
          if (player.hasActiveStation) ...[
            if (player.isBuffering)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: SizedBox(
                  width: iconSize * 0.8,
                  height: iconSize * 0.8,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: accent,
                  ),
                ),
              ),
            _BottomBarButton(
              icon: player.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              label: player.isPlaying ? 'Pause' : 'Play',
              color: primary,
              iconSize: iconSize,
              labelSize: labelSize,
              onTap: player.togglePlayPause,
            ),
            SizedBox(width: (size.width * 0.012).clamp(6.0, 18.0)),
            _BottomBarButton(
              icon: Icons.stop_rounded,
              label: 'Stop',
              color: Colors.grey.shade400,
              iconSize: iconSize,
              labelSize: labelSize,
              onTap: player.stop,
            ),
            const Spacer(),
          ],
          _BottomBarButton(
            icon: Icons.list_rounded,
            label: 'Senderliste',
            color: primary,
            iconSize: iconSize,
            labelSize: labelSize,
            onTap: onStationListTap,
          ),
          SizedBox(width: (size.width * 0.016).clamp(10.0, 24.0)),
          _BottomBarButton(
            icon: Icons.settings_rounded,
            label: 'Setup',
            color: primary,
            iconSize: iconSize,
            labelSize: labelSize,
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
  final double iconSize;
  final double labelSize;
  final VoidCallback? onTap;

  const _BottomBarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconSize,
    required this.labelSize,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: iconSize),
            if (label.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: labelSize,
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
