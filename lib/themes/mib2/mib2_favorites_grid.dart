import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';
import '../../services/favorites_service.dart';
import '../../models/favorite_slot.dart';
import '../../models/favorites_page.dart';
import '../mib2/mib2_station_logo.dart';

/// Favoriten-Raster im MIB2-Stil: 6 Kacheln nebeneinander mit Senderlogo
/// und Rahmen in Ambientebeleuchtungs-Farbe 1 um den aktiven Slot.
class Mib2FavoritesGrid extends StatelessWidget {
  final int pageIndex;
  final int? activeSlotIndex;
  final void Function(int slotIndex)? onSlotTap;
  final void Function(int slotIndex)? onSlotLongPress;

  const Mib2FavoritesGrid({
    super.key,
    required this.pageIndex,
    this.activeSlotIndex,
    this.onSlotTap,
    this.onSlotLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final favorites = context.watch<FavoritesService>();

    if (pageIndex >= favorites.pages.length) {
      return const SizedBox.shrink();
    }

    final page = favorites.pages[pageIndex];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(FavoritesPage.slotsPerPage, (i) {
          final slot = page.slots[i];
          final isActive = i == activeSlotIndex;
          return Expanded(
            child: _FavoriteSlotTile(
              slot: slot,
              isActive: isActive,
              primaryColor: ambient.colors.primary,
              accentColor: ambient.colors.accent,
              onTap: () => onSlotTap?.call(i),
              onLongPress: () => onSlotLongPress?.call(i),
            ),
          );
        }),
      ),
    );
  }
}

class _FavoriteSlotTile extends StatelessWidget {
  final FavoriteSlot slot;
  final bool isActive;
  final Color primaryColor;
  final Color accentColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const _FavoriteSlotTile({
    required this.slot,
    required this.isActive,
    required this.primaryColor,
    required this.accentColor,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Logo-Container mit optionalem Rahmen
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                border: Border.all(
                  color: isActive ? primaryColor : Colors.grey.shade800,
                  width: isActive ? 2.5 : 1.0,
                ),
                borderRadius: BorderRadius.circular(4),
                color: const Color(0xFF2A2A2A),
              ),
              child: slot.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: Mib2StationLogo(
                        faviconUrl: slot.station!.favicon,
                        size: 60,
                      ),
                    )
                  : Icon(
                      Icons.radio,
                      color: Colors.grey.shade700,
                      size: 28,
                    ),
            ),
            const SizedBox(height: 4),
            // Sendername
            SizedBox(
              width: 64,
              child: Text(
                slot.isNotEmpty ? slot.station!.name : '',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isActive
                      ? Colors.white
                      : const Color(0xFFBBBBBB),
                  fontSize: 10,
                  fontWeight:
                      isActive ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
