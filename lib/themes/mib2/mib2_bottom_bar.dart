import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';

/// Untere Navigationsleiste im MIB2-Stil.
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

    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        border: Border(
          top: BorderSide(
            color: ambient.colors.primary.withAlpha(128),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // Modus-Anzeige links
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Text(
              'DAB',
              style: TextStyle(
                color: ambient.colors.primary,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Spacer(),
          // Senderliste-Button
          _BottomBarButton(
            icon: Icons.list,
            label: 'Liste',
            color: ambient.colors.primary,
            onTap: onStationListTap,
          ),
          const SizedBox(width: 24),
          // Einstellungen-Button
          _BottomBarButton(
            icon: Icons.settings,
            label: '',
            color: ambient.colors.primary,
            onTap: onSettingsTap,
          ),
          const SizedBox(width: 16),
        ],
      ),
    );
  }
}

class _BottomBarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _BottomBarButton({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            if (label.isNotEmpty)
              Text(
                label,
                style: TextStyle(color: color, fontSize: 9),
              ),
          ],
        ),
      ),
    );
  }
}
