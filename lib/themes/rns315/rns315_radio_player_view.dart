import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/radio_station.dart';
import '../../services/custom_stations_service.dart';
import '../../services/favorites_service.dart';
import '../../services/radio_player_service.dart';
import '../../services/settings_service.dart';
import '../../screens/player_bar.dart';
import '../mib2/mib2_pagination_dots.dart';
import '../player_actions.dart';
import 'rns315_arc_favorites.dart';
import 'rns315_arc_geometry.dart';
import 'rns315_bottom_bar.dart';

/// Hauptansicht (Radio-Player) im RNS-315-Stil.
///
/// Sechs Favoriten liegen halbkreisförmig um die zentrale Player-Anzeige.
/// Die drei Anzeigezeilen (Hauptzeile, Unterzeile 1, Unterzeile 2) werden
/// wie in allen Themes über die Einstellungen konfiguriert.
class Rns315RadioPlayerView extends StatefulWidget {
  final VoidCallback? onOpenStationList;
  final VoidCallback? onOpenSettings;

  /// Ob die schwebende Player-Leiste gerade sichtbar ist.
  final bool playerBarVisible;

  const Rns315RadioPlayerView({
    super.key,
    this.onOpenStationList,
    this.onOpenSettings,
    this.playerBarVisible = false,
  });

  @override
  State<Rns315RadioPlayerView> createState() => _Rns315RadioPlayerViewState();
}

class _Rns315RadioPlayerViewState extends State<Rns315RadioPlayerView> {
  late final PageController _pageController;
  int _currentPage = 0;
  int? _flashPage;
  int? _flashSlot;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _pageController = PageController()..addListener(_handlePageScroll);
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _pageController
      ..removeListener(_handlePageScroll)
      ..dispose();
    super.dispose();
  }

  void _handlePageScroll() {
    final page = _pageController.page?.round();
    if (page != null && page != _currentPage) {
      setState(() => _currentPage = page);
    }
  }

  void _flash(int pageIdx, int slotIndex) {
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
  }

  Future<void> _handleSlotLongPress(
    int pageIdx,
    int slotIndex,
    RadioStation? station,
  ) async {
    if (station == null) {
      final saved = await RadiomatPlayerActions.saveCurrentToSlot(
        context,
        pageIdx,
        slotIndex,
      );
      if (saved && mounted) {
        _flash(pageIdx, slotIndex);
      }
    } else {
      await RadiomatPlayerActions.showSlotLongPressDialog(
        context,
        pageIdx,
        slotIndex,
        station,
      );
    }
  }

  void _goToPage(int page) {
    if (page < 0) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final favorites = context.watch<FavoritesService>();
    final player = context.watch<RadioPlayerService>();
    final displayConfig = context.watch<SettingsService>().displayConfig;
    final customStations = context.watch<CustomStationsService>();
    final pageCount = favorites.pages.length;

    final media = MediaQuery.of(context);
    final h =
        media.size.height - media.padding.vertical - media.viewInsets.vertical;
    final barHeight = (h * 0.105).clamp(50.0, 82.0);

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
      sub1Text = 'Wähle einen Favoriten';
      sub2Text = 'oder öffne die Senderliste';
    }

    return ColoredBox(
      color: const Color(0xFF080808),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final areaW = constraints.maxWidth;
                final areaH = constraints.maxHeight;
                final mainSize = (areaW * 0.034).clamp(20.0, 42.0);
                final sub1Size = (areaW * 0.021).clamp(13.0, 24.0);
                final sub2Size = (areaW * 0.018).clamp(11.0, 20.0);

                final metrics = Rns315ArcMetrics.compute(
                  width: areaW,
                  height: areaH,
                );

                // Der Bogen wird oberhalb der Seitenpunkte zentriert. So
                // entsteht oben und unten ein gleichmäßiger Rand, statt dass
                // der Bogen oben klebt und unten eine große Lücke bleibt.
                // Die Punkte liegen dauerhaft über der schwebenden Player-
                // Leiste; die Reserve ist konstant (nichts springt).
                final dotsZone = 32.0 + playerBarClearance(media);
                final stageTop = math.max(
                  6.0,
                  (areaH - dotsZone - metrics.bandHeight) / 2,
                );
                final geometry = Rns315ArcGeometry(
                  diameter: metrics.diameter,
                  radiusX: metrics.radiusX,
                  radiusY: metrics.radiusY,
                  angles: metrics.angles,
                  center: Offset(
                    areaW / 2,
                    stageTop +
                        metrics.radiusY * metrics.maxSin +
                        metrics.diameter / 2,
                  ),
                );

                final displayTop =
                    stageTop +
                    metrics.sideBottomOffset +
                    (areaH * 0.012).clamp(4.0, 14.0);
                // Lange Sender-/Titeltexte dürfen nicht in die unteren
                // Favoriten-Kreise laufen: mindestens 10 px Abstand zu
                // deren Innenkante, zusätzlich die bisherige Breitenbegrenzung.
                final displayInset = math.min(
                  areaW * 0.45,
                  math.max(
                    math.max(areaW * 0.20, (areaW - 760) / 2),
                    metrics.displayInsetFor(areaW),
                  ),
                );

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    GestureDetector(
                      // Auf dem Desktop ist das Maus-Ziehen von Scrollables
                      // standardmäßig deaktiviert; diese Geste erlaubt das
                      // Wischen zwischen den Seiten auch mit der Maus.
                      onHorizontalDragEnd: (details) {
                        final velocity = details.primaryVelocity ?? 0;
                        if (velocity > 150 && _currentPage > 0) {
                          _goToPage(_currentPage - 1);
                        } else if (velocity < -150 &&
                            _currentPage < pageCount - 1) {
                          _goToPage(_currentPage + 1);
                        }
                      },
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: pageCount,
                        physics: const PageScrollPhysics(),
                        onPageChanged: (index) {
                          setState(() => _currentPage = index);
                        },
                        itemBuilder: (context, pageIdx) {
                          final activeSlot =
                              RadiomatPlayerActions.findActiveSlotOnPage(
                                favorites,
                                pageIdx,
                                currentStation,
                              );
                          return Rns315ArcFavorites(
                            pageIndex: pageIdx,
                            activeSlotIndex: activeSlot,
                            flashSlotIndex: _flashPage == pageIdx
                                ? _flashSlot
                                : null,
                            onSlotTap: (slotIndex) {
                              final slot =
                                  favorites.pages[pageIdx].slots[slotIndex];
                              if (slot.isEmpty) {
                                widget.onOpenStationList?.call();
                                return;
                              }
                              final station = slot.station!;
                              final isCurrent =
                                  player.currentStation?.stationUuid ==
                                  station.stationUuid;
                              // Erneutes Tippen auf den aktiven Sender stoppt
                              // die Wiedergabe; ein weiterer Tipp startet ihn.
                              if (isCurrent &&
                                  (player.isPlaying || player.isBuffering)) {
                                player.stop();
                              } else {
                                player.playStation(station);
                              }
                            },
                            onSlotLongPress: (slotIndex) {
                              final slot =
                                  favorites.pages[pageIdx].slots[slotIndex];
                              _handleSlotLongPress(
                                pageIdx,
                                slotIndex,
                                slot.station,
                              );
                            },
                            customStations: customStations,
                            geometry: geometry,
                          );
                        },
                      ),
                    ),

                    // Zentrale Player-Anzeige zwischen den Favoriten-Kreisen.
                    Positioned(
                      left: displayInset,
                      right: displayInset,
                      top: displayTop,
                      child: IgnorePointer(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              mainText,
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: mainSize,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.3,
                              ),
                            ),
                            if (displayConfig.subLine1 !=
                                PlayerDisplayField.none) ...[
                              SizedBox(
                                height: (areaH * 0.008).clamp(2.0, 10.0),
                              ),
                              Text(
                                sub1Text,
                                textAlign: TextAlign.center,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: sub1Size,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (displayConfig.subLine2 !=
                                PlayerDisplayField.none) ...[
                              SizedBox(height: (areaH * 0.005).clamp(2.0, 8.0)),
                              Text(
                                sub2Text,
                                textAlign: TextAlign.center,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: const Color(0xFFA8A8A8),
                                  fontSize: sub2Size,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // Seiten-Indikatoren wie im Discover Media am unteren Rand.
                    AnimatedPositioned(
                      duration: playerBarAnimationDuration,
                      curve: playerBarAnimationCurve,
                      left: 0,
                      right: 0,
                      bottom: widget.playerBarVisible
                          ? playerBarClearance(media)
                          : 0,
                      child: Mib2PaginationDots(
                        pageCount: pageCount,
                        currentPage: _currentPage,
                        onDotTap: _goToPage,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          Rns315BottomBar(
            height: barHeight,
            onStationListTap: widget.onOpenStationList,
            onSettingsTap: widget.onOpenSettings,
          ),
        ],
      ),
    );
  }
}
