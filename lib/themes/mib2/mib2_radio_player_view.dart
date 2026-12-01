import "../../services/custom_stations_service.dart";
import "mib2_custom_station_dialog.dart";

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/radio_station.dart';
import '../../services/ambient_provider.dart';
import '../../services/favorites_service.dart';
import '../../services/notification_service.dart';
import '../../services/radio_player_service.dart';
import '../../services/settings_service.dart';
import '../mib2/mib2_favorites_grid.dart';
import '../mib2/mib2_pagination_dots.dart';
import '../mib2/mib2_bottom_bar.dart';

/// Hauptansicht (Radio-Player) im MIB2-Stil.
/// Dynamische Vollbild-Skalierung + frei konfigurierbare Header-Anzeigefelder.
class Mib2RadioPlayerView extends StatefulWidget {
  final VoidCallback? onOpenStationList;
  final VoidCallback? onOpenSettings;
  final bool bottomBarExpanded;

  const Mib2RadioPlayerView({
    super.key,
    this.onOpenStationList,
    this.onOpenSettings,
    this.bottomBarExpanded = false,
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

  Future<void> _saveCurrentToSlot(int pageIdx, int slotIndex) async {
    final player = context.read<RadioPlayerService>();
    final favorites = context.read<FavoritesService>();
    final station = player.currentStation;

    if (station == null) {
      if (mounted) {
        context.read<NotificationService>().show(
          'Kein Sender aktiv',
          detail: 'Starte zuerst einen Sender aus der Liste, um ihn per Long-Press zu speichern.',
          type: RadiomatNotificationType.warning,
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
      context.read<NotificationService>().show(
        '„${station.name}“ gespeichert',
        detail: 'Seite ${pageIdx + 1} · Platz ${slotIndex + 1}',
        type: RadiomatNotificationType.success,
      );
    }
  }

  /// Dialog beim Long-Press auf einen bereits belegten Favoriten-Slot.
  /// Bietet „Überschreiben“ (aktuellen Sender speichern) oder „Löschen“.
  Future<void> _showSlotLongPressDialog(
    int pageIdx,
    int slotIndex,
    RadioStation station,
  ) async {
    final ambient = context.read<AmbientProvider>();
    final customStations = context.read<CustomStationsService>();
    final favorites = context.read<FavoritesService>();
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: Text(
          '„${customStations.effectiveName(station)}“',
          style: const TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Was möchtest du mit diesem Favoriten tun?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'edit'),
            child: Text(
              'Bearbeiten',
              style: TextStyle(
                color: ambient.colors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: Text(
              'Löschen',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'overwrite'),
            child: Text(
              'Überschreiben',
              style: TextStyle(
                color: ambient.colors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (action == 'edit') {
      // Beim erneuten Bearbeiten immer den aktuellen Stand verwenden:
      // Eigene Sender werden direkt aktualisiert, API-Sender als Override
      // gespeichert – jeweils mit allen zuvor gesetzten Custom-Werten.
      final ownStation = customStations.getCustomStation(station.stationUuid);
      final base = ownStation ?? customStations.mergeOverride(station);
      final result = await showCustomStationDialog(
        context,
        accentColor: ambient.colors.primary,
        existing: base,
      );
      if (result != null) {
        if (ownStation != null) {
          await customStations.updateStation(result);
        } else {
          await customStations.setOverride(result);
        }
        if (mounted) {
          context.read<NotificationService>().show(
            ownStation != null
                ? 'Sender aktualisiert'
                : 'Überschreibung gespeichert',
            detail: '„${result.name}“',
            type: RadiomatNotificationType.success,
          );
        }
      }
    } else if (action == 'delete') {
      final stationName = customStations.effectiveName(station);
      await favorites.removeFavorite(pageIdx, slotIndex);
      if (mounted) {
        context.read<NotificationService>().show(
          'Favorit gelöscht',
          detail: '„$stationName“',
          type: RadiomatNotificationType.success,
        );
      }
    } else if (action == 'overwrite') {
      await _saveCurrentToSlot(pageIdx, slotIndex);
    }
  }

  /// Löst das gewünschte Anzeige-Feld strikt nach Nutzerwahl auf.
  /// Wenn für Titel/Interpret noch keine ICY-Daten vorliegen, rutscht NICHT das Land nach.
  String _resolveField(
    PlayerDisplayField field,
    RadioStation station,
    RadioPlayerService player,
    CustomStationsService customStations,
  ) {
    switch (field) {
      case PlayerDisplayField.stationName:
        return customStations.effectiveName(station);
      case PlayerDisplayField.title:
        return player.track ?? '';
      case PlayerDisplayField.artist:
        return player.artist ?? '';
      case PlayerDisplayField.country:
        return [
          station.country,
          station.state,
        ].where((s) => s.isNotEmpty).join(' · ');
      case PlayerDisplayField.none:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final favorites = context.watch<FavoritesService>();
    final player = context.watch<RadioPlayerService>();
    final displayConfig = context.watch<SettingsService>().displayConfig;
    final customStations = context.watch<CustomStationsService>();
    final pageCount = favorites.pages.length;

    final media = MediaQuery.of(context);
    final size = media.size;
    final w = size.width;
    // Verfügbare Höhe ohne System-Einsätze (Status-/Navigationsleiste) und
    // ohne Tastatur-Einsätze, damit nichts am unteren Rand überläuft.
    final h = size.height - media.padding.vertical - media.viewInsets.vertical;

    final headerHPad = (w * 0.025).clamp(10.0, 48.0);
    final headerTopPad = (h * 0.022).clamp(10.0, 32.0);
    final mainFontSize = (w * 0.024).clamp(21.0, 40.0);
    final sub1FontSize = (w * 0.015).clamp(14.0, 24.0);
    final sub2FontSize = (w * 0.0135).clamp(12.5, 20.0);
    final arrowSize = (w * 0.028).clamp(28.0, 48.0);

    final currentStation = player.currentStation;

    String mainText;
    String sub1Text;
    String sub2Text;

    if (currentStation != null) {
      if (player.errorMessage != null) {
        mainText = customStations.effectiveName(currentStation);
        sub1Text = 'Stream nicht erreichbar';
        sub2Text = '';
      } else {
        mainText = _resolveField(
          displayConfig.mainLine,
          currentStation,
          player,
          customStations,
        );
        sub1Text = _resolveField(
          displayConfig.subLine1,
          currentStation,
          player,
          customStations,
        );
        sub2Text = _resolveField(
          displayConfig.subLine2,
          currentStation,
          player,
          customStations,
        );
      }
    } else {
      mainText = 'Kein Sender gewählt';
      sub1Text = 'Wähle einen Favoriten oder öffne die Senderliste';
      sub2Text =
          'Tipp: Laufenden Sender per Long-Press auf einer Kachel speichern';
    }

    return Column(
      children: [
        // Oberer Bereich: dynamisch skalierter Header mit konfigurierbaren Feldern
        Padding(
          padding: EdgeInsets.fromLTRB(headerHPad, headerTopPad, headerHPad, 0),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.chevron_left_rounded, size: arrowSize),
                    color: Colors.white70,
                    tooltip: 'Vorheriger Sender',
                    onPressed: () => _stepFavorite(-1),
                  ),
                  Expanded(
                    child: Text(
                      mainText,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: mainFontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.chevron_right_rounded, size: arrowSize),
                    color: Colors.white70,
                    tooltip: 'Nächster Sender',
                    onPressed: () => _stepFavorite(1),
                  ),
                ],
              ),
              if (displayConfig.subLine1 != PlayerDisplayField.none) ...[
                SizedBox(height: (h * 0.006).clamp(3.0, 10.0)),
                Text(
                  sub1Text,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: sub1FontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (displayConfig.subLine2 != PlayerDisplayField.none) ...[
                SizedBox(height: (h * 0.004).clamp(2.0, 8.0)),
                Text(
                  sub2Text,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF999999),
                    fontSize: sub2FontSize,
                  ),
                ),
              ],
            ],
          ),
        ),

        SizedBox(height: (h * 0.018).clamp(10.0, 24.0)),

        // Trennlinie in Farbe 1 über die gesamte Breite
        Container(
          height: 1.5,
          margin: EdgeInsets.symmetric(horizontal: headerHPad),
          color: ambient.colors.primary.withAlpha(140),
        ),

        // Favoriten-PageView (volle Breite & Höhe genutzt, wischbar)
        Expanded(
          child: GestureDetector(
            onHorizontalDragEnd: (details) {
              // Wischen nach links/rets zwischen den Favoriten-Seiten
              if (details.primaryVelocity! > 150 && _currentPage > 0) {
                _pageController.previousPage(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeInOut,
                );
              } else if (details.primaryVelocity! < -150 &&
                  _currentPage < pageCount - 1) {
                _pageController.nextPage(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeInOut,
                );
              }
            },
            child: PageView.builder(
              controller: _pageController,
              itemCount: pageCount,
              physics: const PageScrollPhysics(),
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
                final customStations = context.read<CustomStationsService>();
                return Center(
                  child: Mib2FavoritesGrid(
                    pageIndex: pageIdx,
                    activeSlotIndex: activeSlot,
                    flashSlotIndex: _flashPage == pageIdx ? _flashSlot : null,
                    onSlotTap: (slotIndex) {
                      final slot = favorites.pages[pageIdx].slots[slotIndex];
                      if (slot.isNotEmpty) {
                        final station = slot.station!;
                        final isCurrent =
                            player.currentStation?.stationUuid ==
                            station.stationUuid;
                        // Erneutes Tippen auf die aktive Kachel stoppt die
                        // Wiedergabe; nach dem Stop startet ein weiterer Tipp
                        // den Sender wieder.
                        if (isCurrent &&
                            (player.isPlaying || player.isBuffering)) {
                          player.stop();
                        } else {
                          player.playStation(station);
                        }
                      } else {
                        widget.onOpenStationList?.call();
                      }
                    },
                    onSlotLongPress: (slotIndex) async {
                      final slot = favorites.pages[pageIdx].slots[slotIndex];
                      if (slot.isEmpty) {
                        await _saveCurrentToSlot(pageIdx, slotIndex);
                      } else {
                        await _showSlotLongPressDialog(
                          pageIdx,
                          slotIndex,
                          slot.station!,
                        );
                      }
                    },
                    customStations: customStations,
                  ),
                );
              },
            ),
          ),
        ),

        // Pagination-Dots
        Padding(
          padding: EdgeInsets.only(bottom: (h * 0.012).clamp(6.0, 16.0)),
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
          expanded: widget.bottomBarExpanded,
          onStationListTap: widget.onOpenStationList,
          onSettingsTap: widget.onOpenSettings,
        ),
      ],
    );
  }
}
