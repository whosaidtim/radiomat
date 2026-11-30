import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/ambient_provider.dart';

const Duration _labelAnimationDuration = Duration(milliseconds: 450);

/// Untere Navigationsleiste im MIB2-Stil mit dynamischer Vollbild-Skalierung.
///
/// Die Leiste ist eingeklappt (nur Icons) und wächst animiert, sobald
/// [expanded] aktiviert wird. Dann werden zusätzlich die Beschriftungen
/// eingeblendet.
class Mib2BottomBar extends StatelessWidget {
  final bool expanded;
  final VoidCallback? onStationListTap;
  final VoidCallback? onSettingsTap;

  const Mib2BottomBar({
    super.key,
    this.expanded = false,
    this.onStationListTap,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final media = MediaQuery.of(context);
    final size = media.size;
    // Die untere Navigationsleiste darf nicht in die System-Navigationsleiste
    // (padding.bottom) oder die Tastatur (viewInsets.bottom) hineinragen.
    final bottomInsets = media.padding.bottom + media.viewInsets.bottom;
    final expandedHeight = ((size.height - bottomInsets) * 0.105).clamp(
      58.0,
      92.0,
    );
    final collapsedHeight = (expandedHeight * 0.70).clamp(44.0, 64.0);
    final horizontalPadding = (size.width * 0.025).clamp(12.0, 44.0);
    final buttonPadding = (size.width * 0.012).clamp(4.0, 10.0);
    final gap = (size.width * 0.008).clamp(4.0, 12.0);
    final iconSize = (expandedHeight * 0.37).clamp(22.0, 34.0);
    final labelSize = (expandedHeight * 0.20).clamp(12.0, 17.0);
    final primary = ambient.colors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOutCubic,
      height: expanded ? expandedHeight : collapsedHeight,
      clipBehavior: Clip.hardEdge,
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        border: Border(
          top: BorderSide(color: primary.withAlpha(140), width: 1.5),
        ),
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Row(
          children: [
            // Links: Band/Webradio (Dummy) und Senderliste. Bei sehr schmalen
            // Fenstern wird die Gruppe proportional verkleinert, statt
            // horizontal überzulaufen.
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _BandIndicator(
                      expanded: expanded,
                      labelSize: labelSize,
                      iconSize: iconSize,
                      horizontalPadding: buttonPadding,
                    ),
                    SizedBox(width: gap),
                    _BottomBarButton(
                      icon: Icons.list_rounded,
                      label: 'Senderliste',
                      color: Colors.white,
                      iconSize: iconSize,
                      labelSize: labelSize,
                      horizontalPadding: buttonPadding,
                      showLabel: expanded,
                      onTap: onStationListTap,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(width: gap),

            // Rechts: Setup
            _BottomBarButton(
              icon: Icons.settings_rounded,
              label: 'Setup',
              color: Colors.white,
              iconSize: iconSize,
              labelSize: labelSize,
              horizontalPadding: buttonPadding,
              showLabel: expanded,
              onTap: onSettingsTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _BandIndicator extends StatelessWidget {
  final bool expanded;
  final double labelSize;
  final double iconSize;
  final double horizontalPadding;

  const _BandIndicator({
    required this.expanded,
    required this.labelSize,
    required this.iconSize,
    required this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSize(
              duration: _labelAnimationDuration,
              curve: Curves.easeInOutCubic,
              alignment: Alignment.bottomCenter,
              child: expanded
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(
                        'Band',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: labelSize,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )
                  : const SizedBox(width: 0, height: 0),
            ),
            SizedBox(
              height: iconSize,
              child: Center(
                child: Text(
                  'Webradio',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: labelSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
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
  final double horizontalPadding;
  final bool showLabel;
  final VoidCallback? onTap;

  const _BottomBarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.iconSize,
    required this.labelSize,
    required this.horizontalPadding,
    required this.showLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 2,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedSize(
                duration: _labelAnimationDuration,
                curve: Curves.easeInOutCubic,
                alignment: Alignment.bottomCenter,
                child: showLabel
                    ? Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: color,
                            fontSize: labelSize,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      )
                    : const SizedBox(width: 0, height: 0),
              ),
              Icon(icon, color: color, size: iconSize),
            ],
          ),
        ),
      ),
    );
  }
}
