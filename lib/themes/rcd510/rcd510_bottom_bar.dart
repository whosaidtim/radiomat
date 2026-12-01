import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/ambient_provider.dart';

/// Untere Funktionstastenleiste im RCD-510-Stil.
///
/// Wie beim Original stehen fünf beschriftete Tasten nebeneinander:
/// „Webradio“, „Senderliste“, „Speicher“, „Extras“ und „Setup“.
/// „Senderliste“ öffnet die Senderauswahl, „Setup“ die Einstellungen.
/// „Webradio“, „Speicher“ und „Extras“ sind wie am Gerät ohne weitere
/// Funktion hinterlegt.
class Rcd510BottomBar extends StatelessWidget {
  final double height;
  final VoidCallback? onStationListTap;
  final VoidCallback? onSettingsTap;

  const Rcd510BottomBar({
    super.key,
    required this.height,
    this.onStationListTap,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = (width * 0.012).clamp(8.0, 20.0);
    final gap = (width * 0.006).clamp(5.0, 10.0);
    final labelSize = (height * 0.28).clamp(11.0, 18.0);

    final entries = <({String label, VoidCallback? onTap})>[
      (label: 'Webradio', onTap: null),
      (label: 'Senderliste', onTap: onStationListTap),
      (label: 'Speicher', onTap: null),
      (label: 'Extras', onTap: null),
      (label: 'Setup', onTap: onSettingsTap),
    ];

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: (height * 0.12).clamp(4.0, 8.0),
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF0D0D0D),
          border: Border(
            top: BorderSide(
              color: ambient.colors.primary.withAlpha(120),
              width: 1.4,
            ),
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Row(
              children: [
                for (var index = 0; index < entries.length; index++) ...[
                  if (index > 0) SizedBox(width: gap),
                  Expanded(
                    child: _RcdFunctionButton(
                      label: entries[index].label,
                      onTap: entries[index].onTap,
                      height: height,
                      fontSize: labelSize,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rechteckige Funktionstaste mit 9 px Rundung.
class _RcdFunctionButton extends StatefulWidget {
  final String label;
  final double height;
  final double fontSize;
  final VoidCallback? onTap;

  const _RcdFunctionButton({
    required this.label,
    required this.height,
    required this.fontSize,
    this.onTap,
  });

  @override
  State<_RcdFunctionButton> createState() => _RcdFunctionButtonState();
}

class _RcdFunctionButtonState extends State<_RcdFunctionButton> {
  bool _hovering = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final surface = _pressed
        ? const Color(0xFF333333)
        : _hovering
        ? const Color(0xFF262626)
        : const Color(0xFF1A1A1A);

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: Colors.white.withAlpha(enabled ? 90 : 40),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: enabled ? Colors.white : Colors.white54,
                fontSize: widget.fontSize,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
