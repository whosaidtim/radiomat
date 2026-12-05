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
import 'rcd510_bottom_bar.dart';
import 'rcd510_favorites_grid.dart';

/// Hauptansicht (Radio-Player) im RCD-510-Stil.
///
/// Oben steht die zentrale Senderanzeige zwischen zwei Pfeiltasten. Darunter
/// liegen sechs Favoriten in zwei Reihen zu je drei breiten Kacheln, die nur
/// den Sendernamen zeigen. Die untere Leiste bildet die Funktionstasten des
/// Originals nach.
class Rcd510RadioPlayerView extends StatefulWidget {
  final VoidCallback? onOpenStationList;
  final VoidCallback? onOpenSettings;

  /// Ob die schwebende Player-Leiste gerade sichtbar ist.
  final bool playerBarVisible;

  const Rcd510RadioPlayerView({
    super.key,
    this.onOpenStationList,
    this.onOpenSettings,
    this.playerBarVisible = false,
  });

  @override
  State<Rcd510RadioPlayerView> createState() => _Rcd510RadioPlayerViewState();
}

class _Rcd510RadioPlayerViewState extends State<Rcd510RadioPlayerView> {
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
    final customStations = context.watch<CustomStationsService>();
    final settings = context.watch<SettingsService>();
    final pageCount = favorites.pages.length;

    final media = MediaQuery.of(context);
    final h =
        media.size.height - media.padding.vertical - media.viewInsets.vertical;
    final barHeight = (h * 0.09).clamp(46.0, 62.0);

    final currentStation = player.currentStation;

    String stationName;
    String artistText;
    String titleText;

    if (currentStation != null) {
      stationName = customStations.effectiveName(currentStation);
      if (player.errorMessage != null) {
        artistText = 'Stream nicht erreichbar';
        titleText = player.errorMessage!;
      } else {
        final textCase = settings.displayConfig.radioTextCase;
        artistText = formatRadioText(player.artist ?? '', textCase);
        titleText = formatRadioText(player.track ?? '', textCase);
      }
    } else {
      stationName = 'Kein Sender gewählt';
      artistText = 'Wähle einen Favoriten';
      titleText = 'oder öffne die Senderliste';
    }

    return ColoredBox(
      color: const Color(0xFF080808),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.35,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final areaW = constraints.maxWidth;
                  final areaH = constraints.maxHeight;
                  final outerPad = (areaW * 0.012).clamp(8.0, 20.0);
                  // 10 % Sicherheitszone zwischen Senderinfos und Favoriten
                  // sowie zwischen Favoriten und Pagination-Punkten.
                  final safeZone = areaH * 0.10;
                  final headerHeight = math.min(
                    (areaW * 0.14).clamp(84.0, 118.0),
                    areaH * 0.20,
                  );
                  const dotsHeight = 30.0;
                  // Punkte liegen dauerhaft über der schwebenden Player-Leiste.
                  // Konstant, damit Favoriten beim Start/Stopp nicht springen.
                  final barClearance = playerBarClearance(media);
                  final gridAreaHeight = math.max(
                    0.0,
                    areaH -
                        outerPad -
                        headerHeight -
                        safeZone * 2 -
                        dotsHeight -
                        barClearance,
                  );
                  // Die Pfeiltasten sind quadratisch und genau so hoch wie
                  // eine Favoriten-Kachel.
                  final arrowSize = math.max(
                    26.0,
                    Rcd510FavoritesGrid.tileHeightFor(
                      width: areaW - outerPad * 2,
                      height: gridAreaHeight,
                    ),
                  );

                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      outerPad,
                      outerPad,
                      outerPad,
                      0,
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: headerHeight,
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1100),
                              child: _Rcd510Header(
                                stationName: stationName,
                                artist: artistText,
                                title: titleText,
                                arrowSize: arrowSize,
                                onPrevious: () =>
                                    RadiomatPlayerActions.stepFavorite(
                                      context: context,
                                      pageController: _pageController,
                                      currentPage: _currentPage,
                                      direction: -1,
                                    ),
                                onNext: () =>
                                    RadiomatPlayerActions.stepFavorite(
                                      context: context,
                                      pageController: _pageController,
                                      currentPage: _currentPage,
                                      direction: 1,
                                    ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: safeZone),
                        Expanded(
                          child: GestureDetector(
                            // Wischen zwischen den Favoriten-Seiten; auf dem
                            // Desktop funktioniert so auch das Ziehen mit der
                            // Maus.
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
                                return Rcd510FavoritesGrid(
                                  pageIndex: pageIdx,
                                  activeSlotIndex: activeSlot,
                                  flashSlotIndex: _flashPage == pageIdx
                                      ? _flashSlot
                                      : null,
                                  customStations: customStations,
                                  onSlotTap: (slotIndex) {
                                    final slot = favorites
                                        .pages[pageIdx]
                                        .slots[slotIndex];
                                    if (slot.isEmpty) {
                                      widget.onOpenStationList?.call();
                                      return;
                                    }
                                    final station = slot.station!;
                                    final isCurrent =
                                        currentStation?.stationUuid ==
                                        station.stationUuid;
                                    // Erneutes Tippen auf den aktiven Sender
                                    // stoppt die Wiedergabe.
                                    if (isCurrent &&
                                        (player.isPlaying ||
                                            player.isBuffering)) {
                                      player.stop();
                                    } else {
                                      player.playStation(station);
                                    }
                                  },
                                  onSlotLongPress: (slotIndex) {
                                    final slot = favorites
                                        .pages[pageIdx]
                                        .slots[slotIndex];
                                    _handleSlotLongPress(
                                      pageIdx,
                                      slotIndex,
                                      slot.station,
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ),
                        SizedBox(height: safeZone),
                        SizedBox(
                          height: dotsHeight,
                          child: Center(
                            // Transform bewegt nur die Punkte, nicht das Raster.
                            child: AnimatedContainer(
                              duration: playerBarAnimationDuration,
                              curve: playerBarAnimationCurve,
                              transform: Matrix4.translationValues(
                                0,
                                widget.playerBarVisible ? 0 : barClearance,
                                0,
                              ),
                              child: Mib2PaginationDots(
                                pageCount: pageCount,
                                currentPage: _currentPage,
                                onDotTap: _goToPage,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: barClearance),
                      ],
                    ),
                  );
                },
              ),
            ),
            Rcd510BottomBar(
              height: barHeight,
              onStationListTap: widget.onOpenStationList,
              onSettingsTap: widget.onOpenSettings,
            ),
          ],
        ),
      ),
    );
  }
}

/// Zentrale Senderanzeige: Sendername, Interpret und Titel untereinander,
/// links und rechts davon die Pfeiltasten zum Durchschalten der Favoriten.
class _Rcd510Header extends StatelessWidget {
  final String stationName;
  final String artist;
  final String title;
  final double arrowSize;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _Rcd510Header({
    required this.stationName,
    required this.artist,
    required this.title,
    required this.arrowSize,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final iconSize = (arrowSize * 0.55).clamp(16.0, 30.0);
        final stationSize = (height * 0.26).clamp(14.0, 26.0);
        final artistSize = (height * 0.17).clamp(10.0, 17.0);
        final titleSize = (height * 0.15).clamp(9.0, 15.0);
        final gapBig = (height * 0.03).clamp(1.0, 5.0);
        final gapSmall = (height * 0.02).clamp(1.0, 4.0);
        // Die Linien enden 10 px vor den Pfeiltasten.
        final ruleInset = arrowSize + 10;
        final textInset = ruleInset + 8;

        return Stack(
          children: [
            // Feste Positionen: unabhängig davon, ob Interpret/Titel
            // vorhanden sind, bleiben die Linien oben und unten stehen.
            Positioned(
              left: ruleInset,
              right: ruleInset,
              top: 0,
              child: const _RcdHeaderRule(),
            ),
            Positioned(
              left: ruleInset,
              right: ruleInset,
              bottom: 0,
              child: const _RcdHeaderRule(),
            ),
            Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: textInset),
                child: LayoutBuilder(
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: box.maxWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            stationName,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: stationSize,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                          if (artist.isNotEmpty) ...[
                            SizedBox(height: gapBig),
                            Text(
                              artist,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: artistSize,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          if (title.isNotEmpty) ...[
                            SizedBox(height: gapSmall),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withAlpha(180),
                                fontSize: titleSize,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: arrowSize,
                height: arrowSize,
                child: _RcdArrowButton(
                  icon: Icons.chevron_left_rounded,
                  iconSize: iconSize,
                  onTap: onPrevious,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: arrowSize,
                height: arrowSize,
                child: _RcdArrowButton(
                  icon: Icons.chevron_right_rounded,
                  iconSize: iconSize,
                  onTap: onNext,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Dünne Trennlinie über und unter der Senderanzeige – unabhängig von der
/// Ambientefarbe immer in einem hellen Grau.
class _RcdHeaderRule extends StatelessWidget {
  const _RcdHeaderRule();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1.2,
      decoration: BoxDecoration(
        color: const Color(0xFFBFBFBF).withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}

class _RcdArrowButton extends StatefulWidget {
  final IconData icon;
  final double iconSize;
  final VoidCallback? onTap;

  const _RcdArrowButton({
    required this.icon,
    required this.iconSize,
    required this.onTap,
  });

  @override
  State<_RcdArrowButton> createState() => _RcdArrowButtonState();
}

class _RcdArrowButtonState extends State<_RcdArrowButton> {
  bool _hovering = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final accent = _hovering || _pressed;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: _pressed
                ? const Color(0xFF2B2B2B)
                : _hovering
                ? const Color(0xFF232323)
                : const Color(0xFF161616),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: accent ? Colors.white : rcd510FrameColor,
              width: 1.2,
            ),
          ),
          child: Center(
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
