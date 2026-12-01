import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/favorite_slot.dart';
import '../../models/favorites_page.dart';
import '../../services/ambient_provider.dart';
import '../../services/custom_stations_service.dart';
import '../../services/favorites_service.dart';
import '../mib2/mib2_station_logo.dart';
import 'rns315_arc_geometry.dart';

/// Favoriten im RNS-315-Stil: sechs kreisrunde Senderlogos, die auf einem
/// Halbkreis um die zentrale Player-Anzeige angeordnet sind.
///
/// Belegte Plätze zeigen das Senderlogo, leere Plätze die Platznummer.
/// Die Positionen kommen aus [Rns315ArcGeometry], damit Anzeige und Bogen
/// exakt dieselbe Geometrie verwenden.
class Rns315ArcFavorites extends StatelessWidget {
  final int pageIndex;
  final int? activeSlotIndex;
  final int? flashSlotIndex;
  final void Function(int slotIndex)? onSlotTap;
  final void Function(int slotIndex)? onSlotLongPress;
  final CustomStationsService customStations;
  final Rns315ArcGeometry geometry;

  const Rns315ArcFavorites({
    super.key,
    required this.pageIndex,
    this.activeSlotIndex,
    this.flashSlotIndex,
    this.onSlotTap,
    this.onSlotLongPress,
    required this.customStations,
    required this.geometry,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final favorites = context.watch<FavoritesService>();
    final customStations = this.customStations;

    if (pageIndex >= favorites.pages.length) {
      return const SizedBox.shrink();
    }

    final page = favorites.pages[pageIndex];
    final diameter = geometry.diameter;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _ArcRailPainter(
                geometry: geometry,
                color: ambient.colors.primary.withAlpha(70),
              ),
            ),
          ),
        ),
        for (var index = 0; index < FavoritesPage.slotsPerPage; index++)
          _nodeFor(
            index: index,
            slot: page.slots[index],
            diameter: diameter,
            primaryColor: ambient.colors.primary,
            customStations: customStations,
          ),
      ],
    );
  }

  Widget _nodeFor({
    required int index,
    required FavoriteSlot slot,
    required double diameter,
    required Color primaryColor,
    required CustomStationsService customStations,
  }) {
    final center = geometry.centerOfSlot(index);
    return Positioned(
      left: center.dx - diameter / 2,
      top: center.dy - diameter / 2,
      width: diameter,
      height: diameter,
      child: _RnsFavoriteNode(
        slot: slot,
        slotIndex: index,
        diameter: diameter,
        isActive: index == activeSlotIndex,
        isFlashing: index == flashSlotIndex,
        primaryColor: primaryColor,
        customStations: customStations,
        onTap: () => onSlotTap?.call(index),
        onLongPress: () => onSlotLongPress?.call(index),
      ),
    );
  }
}

class _RnsFavoriteNode extends StatelessWidget {
  final FavoriteSlot slot;
  final int slotIndex;
  final double diameter;
  final bool isActive;
  final bool isFlashing;
  final Color primaryColor;
  final CustomStationsService customStations;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _RnsFavoriteNode({
    required this.slot,
    required this.slotIndex,
    required this.diameter,
    required this.isActive,
    required this.isFlashing,
    required this.primaryColor,
    required this.customStations,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final hasStation = slot.isNotEmpty;
    final highlighted = isActive || isFlashing;
    final borderColor = highlighted
        ? primaryColor
        : Colors.white.withAlpha(hasStation ? 96 : 40);
    final logoSize = diameter * 0.82;

    return Semantics(
      button: true,
      label: hasStation
          ? customStations.effectiveName(slot.station!)
          : 'Leerer Favorit ${slotIndex + 1}',
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: EdgeInsets.all(diameter * 0.09),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isFlashing
                ? primaryColor.withAlpha(70)
                : const Color(0xFF141414),
            border: Border.all(
              color: borderColor,
              width: highlighted ? 2.4 : 1.4,
            ),
            boxShadow: highlighted
                ? [BoxShadow(color: primaryColor.withAlpha(90), blurRadius: 16)]
                : null,
          ),
          child: hasStation
              ? Center(
                  child: Mib2StationLogo(
                    cacheKey: slot.station!.stationUuid,
                    faviconUrl: customStations.effectiveFavicon(slot.station!),
                    homepageUrl: slot.station!.homepage,
                    streamUrl: slot.station!.urlResolved,
                    customLogoBase64: customStations.effectiveLogo(
                      slot.station!,
                    ),
                    size: logoSize,
                    borderRadius: 50,
                  ),
                )
              : Center(
                  child: Text(
                    '${slotIndex + 1}',
                    style: TextStyle(
                      color: Colors.white.withAlpha(160),
                      fontSize: diameter * 0.32,
                      fontWeight: FontWeight.w500,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Zeichnet die dezente Führungsschiene, auf der die Favoriten-Kreise liegen.
class _ArcRailPainter extends CustomPainter {
  final Rns315ArcGeometry geometry;
  final Color color;

  const _ArcRailPainter({required this.geometry, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCenter(
      center: geometry.center,
      width: geometry.radiusX * 2,
      height: geometry.radiusY * 2,
    );
    // Entspricht 20° bis 160° im mathematischen Winkelmaß (Bildschirm-Y
    // zeigt nach unten, daher negativer Startwinkel).
    canvas.drawArc(
      rect,
      -Rns315ArcMetrics.startAngle,
      Rns315ArcMetrics.startAngle - Rns315ArcMetrics.endAngle,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ArcRailPainter oldDelegate) {
    return oldDelegate.geometry.center != geometry.center ||
        oldDelegate.geometry.radiusX != geometry.radiusX ||
        oldDelegate.geometry.radiusY != geometry.radiusY ||
        oldDelegate.geometry.angles != geometry.angles ||
        oldDelegate.color != color;
  }
}
