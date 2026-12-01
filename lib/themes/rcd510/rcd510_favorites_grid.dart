import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/favorite_slot.dart';
import '../../models/favorites_page.dart';
import '../../services/custom_stations_service.dart';
import '../../services/favorites_service.dart';

/// Rahmenfarbe der nicht aktiven Favoriten und der Pfeiltasten.
const Color rcd510FrameColor = Color(0xFF563B34);

/// Favoriten im RCD-510-Stil: zwei Reihen mit je drei breiten Kacheln.
///
/// Die Kacheln zeigen ausschließlich Text – links die Platznummer und
/// daneben den ausgeschriebenen Sendernamen. Senderlogos werden bewusst
/// nicht verwendet.
class Rcd510FavoritesGrid extends StatelessWidget {
  final int pageIndex;
  final int? activeSlotIndex;
  final int? flashSlotIndex;
  final void Function(int slotIndex)? onSlotTap;
  final void Function(int slotIndex)? onSlotLongPress;
  final CustomStationsService customStations;

  const Rcd510FavoritesGrid({
    super.key,
    required this.pageIndex,
    this.activeSlotIndex,
    this.flashSlotIndex,
    this.onSlotTap,
    this.onSlotLongPress,
    required this.customStations,
  });

  /// Auf schmalen Fenstern (z. B. Smartphones) stehen zwei Favoriten pro
  /// Reihe in drei Reihen, sonst drei in zwei Reihen.
  static int columnsForWidth(double width) => width < 700 ? 2 : 3;

  /// Höhe einer Favoriten-Kachel bei gegebener Rasterfläche. Wird auch für
  /// die Pfeiltasten der Kopfzeile verwendet, damit beide exakt gleich hoch
  /// sind.
  static double tileHeightFor({required double width, required double height}) {
    final gridWidth = math.min(width, 1080.0);
    final columns = columnsForWidth(width);
    final rows = FavoritesPage.slotsPerPage ~/ columns;
    final gapX = (gridWidth * 0.008).clamp(6.0, 12.0);
    final gapY = (height * 0.02).clamp(6.0, 12.0);
    final tileWidth = (gridWidth - gapX * (columns - 1)) / columns;
    final availablePerRow = (height - gapY * (rows - 1)) / rows;
    return math.max(0.0, math.min(availablePerRow, tileWidth * 0.20));
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesService>();

    if (pageIndex >= favorites.pages.length) {
      return const SizedBox.shrink();
    }

    final page = favorites.pages[pageIndex];

    return LayoutBuilder(
      builder: (context, constraints) {
        // Auf großen Fenstern wachsen die Kacheln nicht endlos mit.
        final gridWidth = math.min(constraints.maxWidth, 1080.0);
        final columns = columnsForWidth(constraints.maxWidth);
        final rows = FavoritesPage.slotsPerPage ~/ columns;
        final gapX = (gridWidth * 0.008).clamp(6.0, 12.0);
        final gapY = (constraints.maxHeight * 0.02).clamp(6.0, 12.0);
        final tileHeight = tileHeightFor(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        );

        return Center(
          child: SizedBox(
            width: gridWidth,
            height: tileHeight * rows + gapY * (rows - 1),
            child: Column(
              children: [
                for (var row = 0; row < rows; row++) ...[
                  if (row > 0) SizedBox(height: gapY),
                  SizedBox(
                    height: tileHeight,
                    child: _row(
                      page: page,
                      start: row * columns,
                      count: columns,
                      gap: gapX,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row({
    required FavoritesPage page,
    required int start,
    required int count,
    required double gap,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: _RcdFavoriteTile(
              slot: page.slots[start + i],
              slotIndex: start + i,
              isActive: start + i == activeSlotIndex,
              isFlashing: start + i == flashSlotIndex,
              customStations: customStations,
              onTap: () => onSlotTap?.call(start + i),
              onLongPress: () => onSlotLongPress?.call(start + i),
            ),
          ),
        ],
      ],
    );
  }
}

class _RcdFavoriteTile extends StatefulWidget {
  final FavoriteSlot slot;
  final int slotIndex;
  final bool isActive;
  final bool isFlashing;
  final CustomStationsService customStations;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _RcdFavoriteTile({
    required this.slot,
    required this.slotIndex,
    required this.isActive,
    required this.isFlashing,
    required this.customStations,
    this.onTap,
    this.onLongPress,
  });

  @override
  State<_RcdFavoriteTile> createState() => _RcdFavoriteTileState();
}

class _RcdFavoriteTileState extends State<_RcdFavoriteTile> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final hasStation = widget.slot.isNotEmpty;
    final highlighted = widget.isActive || widget.isFlashing;
    final borderColor = highlighted ? Colors.white : rcd510FrameColor;

    return Semantics(
      button: true,
      label: hasStation
          ? widget.customStations.effectiveName(widget.slot.station!)
          : 'Leerer Favorit ${widget.slotIndex + 1}',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final nameSize = (constraints.maxHeight * 0.42).clamp(11.0, 22.0);
              final numberSize = (constraints.maxHeight * 0.34).clamp(
                10.0,
                18.0,
              );

              return AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                padding: EdgeInsets.symmetric(
                  horizontal: (constraints.maxWidth * 0.04).clamp(6.0, 22.0),
                  vertical: (constraints.maxHeight * 0.10).clamp(1.0, 8.0),
                ),
                decoration: BoxDecoration(
                  color: widget.isFlashing
                      ? Colors.white.withAlpha(40)
                      : _hovering
                      ? const Color(0xFF1F1F1F)
                      : const Color(0xFF151515),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: borderColor,
                    width: highlighted ? 2.0 : 1.2,
                  ),
                  boxShadow: widget.isActive
                      ? [
                          BoxShadow(
                            color: Colors.white.withAlpha(40),
                            blurRadius: 10,
                          ),
                        ]
                      : null,
                ),
                child: hasStation
                    ? Row(
                        children: [
                          Text(
                            '${widget.slotIndex + 1}',
                            style: TextStyle(
                              color: highlighted
                                  ? Colors.white
                                  : Colors.white.withAlpha(150),
                              fontSize: numberSize,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          SizedBox(
                            width: (constraints.maxWidth * 0.03).clamp(
                              8.0,
                              22.0,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              widget.customStations.effectiveName(
                                widget.slot.station!,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: nameSize,
                                fontWeight: FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ),
                          // Gegengewicht zur Nummer, damit der Name in der
                          // Kachelmitte steht.
                          SizedBox(width: numberSize * 1.1),
                        ],
                      )
                    : Center(
                        child: Text(
                          '${widget.slotIndex + 1}',
                          style: TextStyle(
                            color: Colors.white.withAlpha(_hovering ? 120 : 60),
                            fontSize: numberSize,
                            fontWeight: FontWeight.w500,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}
