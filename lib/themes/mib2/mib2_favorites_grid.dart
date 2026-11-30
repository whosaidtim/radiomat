import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';
import "../../services/custom_stations_service.dart";
import '../../services/favorites_service.dart';
import '../../models/favorite_slot.dart';
import '../../models/favorites_page.dart';
import '../mib2/mib2_station_logo.dart';

/// Favoriten-Raster im MIB2-Stil: 6 Kacheln nebeneinander mit Senderlogo,
/// dynamisch skaliert über die volle Fensterbreite für Desktop, Tablet und Mobile.
class Mib2FavoritesGrid extends StatelessWidget {
  final int pageIndex;
  final int? activeSlotIndex;
  final int? flashSlotIndex;
  final void Function(int slotIndex)? onSlotTap;
  final void Function(int slotIndex)? onSlotLongPress;
  final CustomStationsService customStations;

  const Mib2FavoritesGrid({
    super.key,
    required this.pageIndex,
    this.activeSlotIndex,
    this.flashSlotIndex,
    this.onSlotTap,
    this.onSlotLongPress,
    required this.customStations,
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final horizontalPadding = (w * 0.025).clamp(8.0, 48.0);
        final gap = (w * 0.015).clamp(5.0, 28.0);

        final usableWidth = w - (horizontalPadding * 2) - (gap * 5);
        final maxTileByWidth = usableWidth / FavoritesPage.slotsPerPage;
        final labelSpace = (w * 0.028).clamp(26.0, 44.0);
        // Jede Kachel benötigt vertikal: Logo (tileSize) + Abstand + Beschriftung (Text).
        // fontSize ≈ tileSize*0.13, Abstand ≈ tileSize*0.06, zusammen ca. tileSize*1.22.
        // Mit Faktor 1.25 stellen wir sicher, dass die Kachel in die verfügbare Höhe passt.
        final maxTileByHeight =
            h.isFinite ? ((h - labelSpace) / 1.25).clamp(42.0, 280.0) : maxTileByWidth;

        final tileSize =
            math.min(maxTileByWidth, maxTileByHeight).clamp(42.0, 280.0);
        final fontSize = (tileSize * 0.13).clamp(10.0, 20.0);

        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(FavoritesPage.slotsPerPage, (i) {
                final slot = page.slots[i];
                final isActive = i == activeSlotIndex;
                final isFlashing = i == flashSlotIndex;
                return Padding(
                  padding: EdgeInsets.only(
                    right: i < FavoritesPage.slotsPerPage - 1 ? gap : 0,
                  ),
                  child: _FavoriteSlotTile(
                    slot: slot,
                    tileSize: tileSize,
                    fontSize: fontSize,
                    isActive: isActive,
                    isFlashing: isFlashing,
                    primaryColor: ambient.colors.primary,
                    onTap: () => onSlotTap?.call(i),
                    onLongPress: () => onSlotLongPress?.call(i),
                    customStations: customStations,
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}

class _FavoriteSlotTile extends StatelessWidget {
  final FavoriteSlot slot;
  final double tileSize;
  final double fontSize;
  final bool isActive;
  final bool isFlashing;
  final Color primaryColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final CustomStationsService customStations;

  const _FavoriteSlotTile({
    required this.slot,
    required this.tileSize,
    required this.fontSize,
    required this.isActive,
    required this.isFlashing,
    required this.primaryColor,
    this.onTap,
    this.onLongPress,
    required this.customStations,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor =
        (isFlashing || isActive) ? primaryColor : Colors.grey.shade800;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: SizedBox(
        width: tileSize,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: tileSize,
              height: tileSize,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: borderColor,
                    width: (isActive || isFlashing) ? 3.0 : 1.0,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  color: isFlashing
                      ? primaryColor.withAlpha(70)
                      : const Color(0xFF2A2A2A),
                  boxShadow: (isActive || isFlashing)
                      ? [
                          BoxShadow(
                            color: primaryColor.withAlpha(95),
                            blurRadius: 12,
                          ),
                        ]
                      : null,
                ),
                child: slot.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Mib2StationLogo(
                          cacheKey: slot.station!.stationUuid,
                          faviconUrl:
                              customStations.effectiveFavicon(slot.station!),
                          homepageUrl: slot.station!.homepage,
                          streamUrl: slot.station!.urlResolved,
                          customLogoBase64:
                              customStations.effectiveLogo(slot.station!),
                          size: tileSize,
                        ),
                      )
                    : Center(
                        child: Icon(
                          Icons.add_rounded,
                          color: Colors.grey.shade700,
                          size: tileSize * 0.36,
                        ),
                      ),
              ),
            ),
            SizedBox(height: (tileSize * 0.06).clamp(4.0, 10.0)),
            Text(
              slot.isNotEmpty
                  ? customStations.effectiveName(slot.station!)
                  : 'Frei',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: slot.isEmpty
                    ? Colors.grey.shade600
                    : isActive
                        ? Colors.white
                        : const Color(0xFFCCCCCC),
                fontSize: fontSize,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
