import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/ambient_provider.dart';
import "../../services/custom_stations_service.dart";
import '../../services/favorites_service.dart';
import '../../models/favorite_slot.dart';
import '../../models/favorites_page.dart';
import '../mib2/mib2_station_logo.dart';

/// Favoriten-Raster im MIB2-Stil: im Querformat sechs Kacheln nebeneinander,
/// im Hochformat zwei Reihen mit je drei Kacheln untereinander. Skaliert
/// dynamisch über die volle Fensterbreite und -höhe für Desktop, Tablet und Mobile.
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
        // Immer sichtbarer Abstand zur Kopfzeile bzw. zu den Punkten – auch
        // wenn bei aktiver Player-Leiste wenig Höhe übrig bleibt.
        final verticalPadding = (h * 0.03).clamp(10.0, 20.0);

        // Querformat/Desktop: eine Reihe mit sechs Kacheln. Hochformat:
        // zwei Reihen mit je drei Kacheln untereinander.
        final bool portrait = h.isFinite && h > w;
        final int columns = portrait ? 3 : FavoritesPage.slotsPerPage;
        final int rows = (FavoritesPage.slotsPerPage / columns).ceil();

        final usableWidth = w - (horizontalPadding * 2) - (gap * (columns - 1));
        final maxTileByWidth = usableWidth / columns;
        // Jede Zeile benötigt vertikal: Logo + Abstand + Beschriftung.
        // Schriftgröße und Abstand haben Mindestwerte (10 px / 4 px); bei
        // kleinen Kacheln ist der Faktor daher größer als die Faustregel 1.25.
        // Die Kachel wird passend zur verfügbaren Zeilenhöhe iterativ verkleinert.
        double fontSizeFor(double size) => (size * 0.13).clamp(10.0, 20.0);
        double rowHeightFor(double size) =>
            size + (size * 0.06).clamp(4.0, 10.0) + fontSizeFor(size) * 1.7;

        var maxTileByHeight = maxTileByWidth;
        if (h.isFinite) {
          final usableHeight = math.max(0.0, h - verticalPadding * 2);
          final availablePerRow = (usableHeight - gap * (rows - 1)) / rows;
          for (var i = 0; i < 4; i++) {
            final rowHeight = rowHeightFor(maxTileByHeight);
            if (rowHeight <= availablePerRow) break;
            maxTileByHeight = math.max(
              0.0,
              maxTileByHeight * availablePerRow / rowHeight,
            );
          }
        }

        final tileSize = math
            .min(maxTileByWidth, maxTileByHeight)
            .clamp(36.0, 280.0);
        final fontSize = fontSizeFor(tileSize);

        return Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var row = 0; row < rows; row++) ...[
                  if (row > 0) SizedBox(height: gap),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(columns, (col) {
                      final index = row * columns + col;
                      if (index >= FavoritesPage.slotsPerPage) {
                        return SizedBox(width: tileSize);
                      }
                      final slot = page.slots[index];
                      return Padding(
                        padding: EdgeInsets.only(
                          right: col < columns - 1 ? gap : 0,
                        ),
                        child: _FavoriteSlotTile(
                          slot: slot,
                          tileSize: tileSize,
                          fontSize: fontSize,
                          isActive: index == activeSlotIndex,
                          isFlashing: index == flashSlotIndex,
                          primaryColor: ambient.colors.primary,
                          onTap: () => onSlotTap?.call(index),
                          onLongPress: () => onSlotLongPress?.call(index),
                          customStations: customStations,
                        ),
                      );
                    }),
                  ),
                ],
              ],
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
    final borderColor = (isFlashing || isActive)
        ? primaryColor
        : Colors.grey.shade800;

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
                          faviconUrl: customStations.effectiveFavicon(
                            slot.station!,
                          ),
                          homepageUrl: slot.station!.homepage,
                          streamUrl: slot.station!.urlResolved,
                          customLogoBase64: customStations.effectiveLogo(
                            slot.station!,
                          ),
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
