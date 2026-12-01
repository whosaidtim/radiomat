import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/ambient_provider.dart';

/// Untere Leiste im RNS-315-Stil: links der Knopf „Senderliste“, mittig
/// „Webradio“ und rechts der Knopf „Setup“ – alle ohne Icons.
///
/// Beide Knöpfe nutzen dieselbe rechteckige Fläche mit 9 px Rundung.
class Rns315BottomBar extends StatelessWidget {
  final double height;
  final VoidCallback? onStationListTap;
  final VoidCallback? onSettingsTap;

  const Rns315BottomBar({
    super.key,
    required this.height,
    this.onStationListTap,
    this.onSettingsTap,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = (width * 0.018).clamp(8.0, 26.0);
    final labelSize = (height * 0.27).clamp(13.0, 20.0);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        decoration: BoxDecoration(
          color: const Color(0xFF0D0D0D),
          border: Border(
            top: BorderSide(
              color: ambient.colors.primary.withAlpha(120),
              width: 1.4,
            ),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final buttonWidth = (constraints.maxWidth * 0.27).clamp(
              86.0,
              240.0,
            );
            return Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: buttonWidth,
                    child: _RnsRectangleButton(
                      label: 'Senderliste',
                      height: height,
                      fontSize: labelSize,
                      onTap: onStationListTap,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: buttonWidth + 8),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Webradio',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: labelSize,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: buttonWidth,
                    child: _RnsRectangleButton(
                      label: 'Setup',
                      height: height,
                      fontSize: labelSize,
                      onTap: onSettingsTap,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Rechteckiger Knopf mit dünner Kontur und 9 px Rundung – wie die
/// Funktionstasten am unteren Rand klassischer VW-Radios.
class _RnsRectangleButton extends StatefulWidget {
  final String label;
  final double height;
  final double fontSize;
  final VoidCallback? onTap;

  const _RnsRectangleButton({
    required this.label,
    required this.height,
    required this.fontSize,
    this.onTap,
  });

  @override
  State<_RnsRectangleButton> createState() => _RnsRectangleButtonState();
}

class _RnsRectangleButtonState extends State<_RnsRectangleButton> {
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
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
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
          height: (widget.height * 0.58).clamp(30.0, 48.0),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: Colors.white.withAlpha(90)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              widget.label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: Colors.white,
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
