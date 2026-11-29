import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';
import '../../services/favorites_service.dart';
import '../../models/favorite_slot.dart';
import '../../models/favorites_page.dart';
import '../mib2/mib2_station_logo.dart';

/// Favoriten-Raster im MIB2-Stil: 6 Kacheln nebeneinander mit Senderlogo,
/// proportional skaliert für Desktop und Mobile.
class Mib2FavoritesGrid extends StatelessWidget {
  final int pageIndex;
  final int? activeSlotIndex;
  final int? flashSlotIndex;
  final void Function(int slotIndex)? onSlotTap;
  final void Function(int slotIndex)? onSlotLongPress;
  final void Function(int slotIndex)? onSlotClear;

  const Mib2FavoritesGrid({
    super.key,
    required this.pageIndex,
    this.activeSlotIndex,
    this.flashSlotIndex,
    this.onSlotTap,
    this.onSlotLongPress,
    this.onSlotClear,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final favorites = context.watch<FavoritesService>();

    if (pageIndex >= favorites.pages.length) {
      return const SizedBox.shrink();
    }

    final page = favorites.pages[pageIndex];

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.clamp(280.0, 1140.0);
        final isLarge = maxWidth >= 700;
        final horizontalPadding = isLarge ? 28.0 : 8.0;
        final gap = isLarge ? 14.0 : 6.0;
        final usableWidth = maxWidth - (horizontalPadding * 2) - (gap * 5);
        final tileSize = (usableWidth / FavoritesPage.slotsPerPage)
            .clamp(46.0, 148.0);
        final fontSize = (tileSize * 0.13).clamp(10.0, 14.5);

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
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
                      accentColor: ambient.colors.accent,
                      onTap: () => onSlotTap?.call(i),
                      onLongPress: () => onSlotLongPress?.call(i),
                      onClear: slot.isNotEmpty ? () => onSlotClear?.call(i) : null,
                    ),
                  );
                }),
              ),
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
  final Color accentColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onClear;

  const _FavoriteSlotTile({
    required this.slot,
    required this.tileSize,
    required this.fontSize,
    required this.isActive,
    required this.isFlashing,
    required this.primaryColor,
    required this.accentColor,
    this.onTap,
    this.onLongPress,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isFlashing
        ? primaryColor
        : isActive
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
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: tileSize,
              height: tileSize,
              decoration: BoxDecoration(
                border: Border.all(
                  color: borderColor,
                  width: (isActive || isFlashing) ? 2.8 : 1.0,
                ),
                borderRadius: BorderRadius.circular(6),
                color: isFlashing
                    ? primaryColor.withAlpha(70)
                    : const Color(0xFF2A2A2A),
                boxShadow: (isActive || isFlashing)
                    ? [
                        BoxShadow(
                          color: primaryColor.withAlpha(90),
                          blurRadius: 10,
                        ),
                      ]
                    : null,
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: slot.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Mib2StationLogo(
                              faviconUrl: slot.station!.favicon,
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
                  if (slot.isNotEmpty && onClear != null)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: onClear,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: Colors.black.withAlpha(150),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close,
                            size: (tileSize * 0.16).clamp(11.0, 16.0),
                            color: Colors.white70,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              slot.isNotEmpty ? slot.station!.name : 'Frei',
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
