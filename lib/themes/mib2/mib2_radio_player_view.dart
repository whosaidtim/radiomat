import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/ambient_provider.dart';
import '../../services/custom_stations_service.dart';
import '../../services/favorites_service.dart';
import '../../services/radio_player_service.dart';
import '../../services/settings_service.dart';
import '../../screens/player_bar.dart';
import '../player_actions.dart';
import 'mib2_bottom_bar.dart';
import 'mib2_favorites_grid.dart';
import 'mib2_pagination_dots.dart';

/// Hauptansicht (Radio-Player) im MIB2-Stil.
/// Dynamische Vollbild-Skalierung + frei konfigurierbare Header-Anzeigefelder.
class Mib2RadioPlayerView extends StatefulWidget {
  final VoidCallback? onOpenStationList;
  final VoidCallback? onOpenSettings;
  final bool bottomBarExpanded;

  /// Ob die schwebende Player-Leiste gerade sichtbar ist. Die Punkte gleiten
  /// mit derselben Animation mit, ohne das Raster zu verändern.
  final bool playerBarVisible;

  const Mib2RadioPlayerView({
    super.key,
    this.onOpenStationList,
    this.onOpenSettings,
    this.bottomBarExpanded = false,
    this.playerBarVisible = false,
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
        mainText = RadiomatPlayerActions.resolveField(
          displayConfig.mainLine,
          currentStation,
          player,
          customStations,
          textCase: displayConfig.radioTextCase,
        );
        sub1Text = RadiomatPlayerActions.resolveField(
          displayConfig.subLine1,
          currentStation,
          player,
          customStations,
          textCase: displayConfig.radioTextCase,
        );
        sub2Text = RadiomatPlayerActions.resolveField(
          displayConfig.subLine2,
          currentStation,
          player,
          customStations,
          textCase: displayConfig.radioTextCase,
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
                    onPressed: () => RadiomatPlayerActions.stepFavorite(
                      context: context,
                      pageController: _pageController,
                      currentPage: _currentPage,
                      direction: -1,
                    ),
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
                    onPressed: () => RadiomatPlayerActions.stepFavorite(
                      context: context,
                      pageController: _pageController,
                      currentPage: _currentPage,
                      direction: 1,
                    ),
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
                final activeSlot = RadiomatPlayerActions.findActiveSlotOnPage(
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
                        final saved =
                            await RadiomatPlayerActions.saveCurrentToSlot(
                              context,
                              pageIdx,
                              slotIndex,
                            );
                        if (saved && mounted) {
                          _flashTimer?.cancel();
                          setState(() {
                            _flashPage = pageIdx;
                            _flashSlot = slotIndex;
                          });
                          _flashTimer = Timer(
                            const Duration(milliseconds: 600),
                            () {
                              if (mounted) {
                                setState(() {
                                  _flashPage = null;
                                  _flashSlot = null;
                                });
                              }
                            },
                          );
                        }
                      } else {
                        await RadiomatPlayerActions.showSlotLongPressDialog(
                          context,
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

        // Pagination-Dots – dauerhaft über der schwebenden Player-Leiste.
        // Die Reserve ist konstant, damit beim Start/Stopp nichts springt.
        Padding(
          padding: EdgeInsets.only(
            bottom: (h * 0.012).clamp(6.0, 16.0) + playerBarClearance(media),
          ),
          // Der Transform bewegt nur die Punkte – das Raster bleibt fest.
          child: AnimatedContainer(
            duration: playerBarAnimationDuration,
            curve: playerBarAnimationCurve,
            transform: Matrix4.translationValues(
              0,
              widget.playerBarVisible ? 0 : playerBarClearance(media),
              0,
            ),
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
