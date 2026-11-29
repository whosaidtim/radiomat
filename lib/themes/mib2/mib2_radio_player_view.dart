import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/radio_station.dart';
import '../../services/ambient_provider.dart';
import '../../services/favorites_service.dart';
import '../../services/radio_player_service.dart';
import '../mib2/mib2_favorites_grid.dart';
import '../mib2/mib2_pagination_dots.dart';
import '../mib2/mib2_bottom_bar.dart';

/// Hauptansicht (Radio-Player) im MIB2-Stil.
/// Oben Sendername + zweizeilige DAB+/ICY-Metadaten, Mitte Favoriten-PageView,
/// unten Pagination-Dots & Navigationsleiste.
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
  int? _flashPage;
  int? _flashSlot;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  /// Ermittelt, ob der aktuell laufende Sender auf der angezeigten Seite liegt.
  int? _findActiveSlotOnPage(
    FavoritesService favorites,
    int pageIdx,
    RadioStation? currentStation,
  ) {
    if (currentStation == null || pageIdx >= favorites.pages.length) {
      return null;
    }
    final slots = favorites.pages[pageIdx].slots;
    for (int i = 0; i < slots.length; i++) {
      if (slots[i].station?.stationUuid == currentStation.stationUuid) {
        return i;
      }
    }
    return null;
  }

  /// Schaltet per < oder > zum vorherigen bzw. nächsten belegten Favoriten-Slot.
  void _stepFavorite(int direction) {
    final favorites = context.read<FavoritesService>();
    final player = context.read<RadioPlayerService>();
    final pages = favorites.pages;

    final occupied = <({int page, int slot, RadioStation station})>[];
    for (int p = 0; p < pages.length; p++) {
      for (int s = 0; s < pages[p].slots.length; s++) {
        final st = pages[p].slots[s].station;
        if (st != null) {
          occupied.add((page: p, slot: s, station: st));
        }
      }
    }

    if (occupied.isEmpty) {
      // Fallback: Seiten durchblättern, falls noch keine Favoriten belegt sind
      final targetPage = (_currentPage + direction).clamp(0, pages.length - 1);
      if (targetPage != _currentPage) {
        _pageController.animateToPage(
          targetPage,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
        );
      }
      return;
    }

    final currentUuid = player.currentStation?.stationUuid;
    int currentIdx = occupied.indexWhere(
      (item) => item.station.stationUuid == currentUuid,
    );

    int nextIdx;
    if (currentIdx == -1) {
      nextIdx = direction > 0 ? 0 : occupied.length - 1;
    } else {
      nextIdx = (currentIdx + direction) % occupied.length;
      if (nextIdx < 0) nextIdx += occupied.length;
    }

    final target = occupied[nextIdx];
    if (target.page != _currentPage) {
      _pageController.animateToPage(
        target.page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
      );
    }
    player.playStation(target.station);
  }

  /// Speichert den aktuell laufenden Sender per Long-Press direkt auf dem Slot.
  Future<void> _saveCurrentToSlot(int pageIdx, int slotIndex) async {
    final player = context.read<RadioPlayerService>();
    final favorites = context.read<FavoritesService>();
    final ambient = context.read<AmbientProvider>();
    final station = player.currentStation;

    if (station == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
                'Starte zuerst einen Sender aus der Liste, um ihn per Long-Press zu speichern.'),
            backgroundColor: Colors.grey.shade800,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    await favorites.setFavorite(pageIdx, slotIndex, station);

    _flashTimer?.cancel();
    setState(() {
      _flashPage = pageIdx;
      _flashSlot = slotIndex;
    });
    _flashTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) {
        setState(() {
          _flashPage = null;
          _flashSlot = null;
        });
      }
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '„${station.name}“ auf Seite ${pageIdx + 1}, Platz ${slotIndex + 1} gespeichert',
          ),
          backgroundColor: ambient.colors.primary,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final favorites = context.watch<FavoritesService>();
    final player = context.watch<RadioPlayerService>();
    final pageCount = favorites.pages.length;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isLarge = screenWidth >= 700;

    final currentStation = player.currentStation;
    final stationName = currentStation?.name ?? 'Kein Sender gewählt';

    // Zweizeilige DAB+-Anzeige: Interpret (Zeile 1) + Songtitel / Info (Zeile 2)
    String line1 = '';
    String line2 = '';

    if (currentStation != null) {
      if (player.errorMessage != null) {
        line1 = 'Stream nicht erreichbar';
        line2 = currentStation.country.isNotEmpty
            ? currentStation.country
            : 'Bitte anderen Sender wählen';
      } else if (player.artist != null || player.track != null) {
        line1 = player.artist ?? currentStation.country;
        line2 = player.track ?? '';
      } else {
        line1 = [currentStation.country, currentStation.state]
            .where((s) => s.isNotEmpty)
            .join(' · ');
        if (currentStation.codec.isNotEmpty && currentStation.bitrate > 0) {
          line2 =
              '${currentStation.codec.toUpperCase()} · ${currentStation.bitrate} kbps';
        } else {
          line2 = player.isBuffering ? 'Verbinde Stream…' : 'Webradio Live-Stream';
        }
      }
    } else {
      line1 = 'Wähle einen Favoriten oder öffne die Senderliste';
      line2 = 'Tipp: Laufenden Sender per Long-Press auf einer Kachel speichern';
    }

    return Column(
      children: [
        // Oberer Bereich: Sendername + Pfeiltasten (< / >) + zweizeilige DAB+-Metadaten
        Padding(
          padding: EdgeInsets.fromLTRB(
            isLarge ? 32 : 12,
            isLarge ? 20 : 12,
            isLarge ? 32 : 12,
            0,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1140),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        size: isLarge ? 36 : 30,
                      ),
                      color: Colors.white70,
                      tooltip: 'Vorheriger Sender',
                      onPressed: () => _stepFavorite(-1),
                    ),
                    Expanded(
                      child: Text(
                        stationName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isLarge ? 28 : 22,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        size: isLarge ? 36 : 30,
                      ),
                      color: Colors.white70,
                      tooltip: 'Nächster Sender',
                      onPressed: () => _stepFavorite(1),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Zeile 1: Interpret / Artist (fett/hervorgehoben)
                Text(
                  line1,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: currentStation != null && player.artist != null
                        ? Colors.white
                        : const Color(0xFFCCCCCC),
                    fontSize: isLarge ? 16 : 14,
                    fontWeight: currentStation != null && player.artist != null
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                // Zeile 2: Songtitel / Sendungsinfo
                Text(
                  line2,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF999999),
                    fontSize: isLarge ? 15 : 13,
                  ),
                ),
              ],
            ),
          ),
        ),

        SizedBox(height: isLarge ? 18 : 12),

        // Trennlinie in Farbe 1
        Container(
          height: 1.5,
          margin: EdgeInsets.symmetric(horizontal: isLarge ? 28 : 16),
          color: ambient.colors.primary.withAlpha(140),
        ),

        // Favoriten-PageView
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: pageCount,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemBuilder: (context, pageIdx) {
              final activeSlot = _findActiveSlotOnPage(
                favorites,
                pageIdx,
                currentStation,
              );
              return Center(
                child: Mib2FavoritesGrid(
                  pageIndex: pageIdx,
                  activeSlotIndex: activeSlot,
                  flashSlotIndex: _flashPage == pageIdx ? _flashSlot : null,
                  onSlotTap: (slotIndex) {
                    final slot = favorites.pages[pageIdx].slots[slotIndex];
                    if (slot.isNotEmpty) {
                      player.playStation(slot.station!);
                    } else {
                      widget.onOpenStationList?.call();
                    }
                  },
                  onSlotLongPress: (slotIndex) =>
                      _saveCurrentToSlot(pageIdx, slotIndex),
                  onSlotClear: (slotIndex) =>
                      favorites.removeFavorite(pageIdx, slotIndex),
                ),
              );
            },
          ),
        ),

        // Pagination-Dots
        Padding(
          padding: EdgeInsets.only(bottom: isLarge ? 12 : 8),
          child: Mib2PaginationDots(
            pageCount: pageCount,
            currentPage: _currentPage,
            onDotTap: (index) {
              _pageController.animateToPage(
                index,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
              );
            },
          ),
        ),

        // Untere Navigationsleiste
        Mib2BottomBar(
          onStationListTap: widget.onOpenStationList,
          onSettingsTap: widget.onOpenSettings,
        ),
      ],
    );
  }
}
