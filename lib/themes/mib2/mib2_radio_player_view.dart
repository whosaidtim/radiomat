import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/ambient_provider.dart';
import '../../services/favorites_service.dart';
import '../mib2/mib2_favorites_grid.dart';
import '../mib2/mib2_pagination_dots.dart';
import '../mib2/mib2_bottom_bar.dart';

/// Hauptansicht (Radio-Player) im MIB2-Stil.
/// Oben Sendername + Metadaten, Mitte Favoriten-PageView, unten Navigation.
class Mib2RadioPlayerView extends StatefulWidget {
  final VoidCallback? onOpenStationList;
  final VoidCallback? onOpenSettings;

  const Mib2RadioPlayerView({
    super.key,
    this.onOpenStationList,
    this.onOpenSettings,
  });

  @override
  State<Mib2RadioPlayerView> createState() => _Mib2RadioPlayerViewState();
}

class _Mib2RadioPlayerViewState extends State<Mib2RadioPlayerView> {
  late PageController _pageController;
  int _currentPage = 0;
  int? _activeSlotIndex;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final favorites = context.watch<FavoritesService>();
    final pageCount = favorites.pages.length;

    // Aktiver Sender (erster belegter Slot auf der aktuellen Seite)
    String activeName = 'Kein Sender';
    String activeMeta = '';
    if (_currentPage < favorites.pages.length) {
      final page = favorites.pages[_currentPage];
      final activeSlot = _activeSlotIndex != null &&
              _activeSlotIndex! < page.slots.length &&
              page.slots[_activeSlotIndex!].isNotEmpty
          ? page.slots[_activeSlotIndex!]
          : null;
      if (activeSlot != null && activeSlot.isNotEmpty) {
        activeName = activeSlot.station!.name;
        activeMeta = activeSlot.station!.tags.isNotEmpty
            ? activeSlot.station!.tags.split(',').take(3).join(', ')
            : activeSlot.station!.country;
      }
    }

    return Column(
      children: [
        // Oberer Bereich: Sendername + Metadaten
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              // Pfeil-Navigation + Sendername
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, size: 28),
                    color: Colors.white70,
                    onPressed: () {
                      if (_currentPage > 0) {
                        _pageController.previousPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      }
                    },
                  ),
                  Expanded(
                    child: Text(
                      activeName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right, size: 28),
                    color: Colors.white70,
                    onPressed: () {
                      if (_currentPage < pageCount - 1) {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      }
                    },
                  ),
                ],
              ),
              // Metadaten zweizeilig
              Text(
                activeMeta,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF999999),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Trennlinie in Farbe 1
        Container(
          height: 1,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          color: ambient.colors.primary.withAlpha(128),
        ),

        const SizedBox(height: 12),

        // Favoriten-PageView
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: pageCount,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
                _activeSlotIndex = null;
              });
            },
            itemBuilder: (context, pageIdx) {
              return Center(
                child: Mib2FavoritesGrid(
                  pageIndex: pageIdx,
                  activeSlotIndex:
                      pageIdx == _currentPage ? _activeSlotIndex : null,
                  onSlotTap: (slotIndex) {
                    setState(() {
                      _activeSlotIndex = slotIndex;
                    });
                  },
                  onSlotLongPress: (slotIndex) {
                    _showSlotContextMenu(context, pageIdx, slotIndex);
                  },
                ),
              );
            },
          ),
        ),

        // Pagination-Dots
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Mib2PaginationDots(
            pageCount: pageCount,
            currentPage: _currentPage,
            onDotTap: (index) {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
          ),
        ),

        // Trennlinie
        Container(
          height: 1,
          color: ambient.colors.primary.withAlpha(128),
        ),

        // Untere Navigationsleiste
        Mib2BottomBar(
          onStationListTap: widget.onOpenStationList,
          onSettingsTap: widget.onOpenSettings,
        ),
      ],
    );
  }

  void _showSlotContextMenu(
      BuildContext context, int pageIndex, int slotIndex) {
    final favorites = context.read<FavoritesService>();
    final page = favorites.pages[pageIndex];
    final slot = page.slots[slotIndex];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF222222),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (slot.isNotEmpty) ...[
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.red),
                  title: const Text('Favorit entfernen',
                      style: TextStyle(color: Colors.white)),
                  onTap: () {
                    favorites.removeFavorite(pageIndex, slotIndex);
                    Navigator.pop(ctx);
                  },
                ),
              ],
              ListTile(
                leading: const Icon(Icons.search, color: Colors.white70),
                title: const Text('Sender zuweisen…',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onOpenStationList?.call();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
