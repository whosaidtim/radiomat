import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/notification_service.dart';
import '../services/radio_player_service.dart';
import '../services/settings_service.dart';
import '../themes/mib2/mib2_notification.dart';
import '../themes/mib2/mib2_radio_player_view.dart';
import '../themes/mib2/mib2_station_list_view.dart';
import '../themes/mib2/mib2_settings_view.dart';
import '../themes/rcd510/rcd510_radio_player_view.dart';
import '../themes/rns315/rns315_radio_player_view.dart';

/// Hauptscreen mit Navigation zwischen Player, Senderliste und Einstellungen.
/// Verwendet einen IndexedStack für flüssige Übergänge.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentView = 0; // 0=Player, 1=StationList, 2=Settings

  /// Die untere Leiste ist zunächst eingeklappt (nur Icons) und wird bei
  /// Mausbewegung oder Eingaben animiert vergrößert.
  bool _bottomBarExpanded = false;
  Timer? _bottomBarCollapseTimer;

  /// Beobachtet den Player, um Stream-Abbrüche als rote Benachrichtigung
  /// anzuzeigen.
  RadioPlayerService? _player;
  String? _lastStreamError;

  static const Duration _collapseDelay = Duration(seconds: 3);

  void _activateBottomBar() {
    if (!_bottomBarExpanded) {
      setState(() => _bottomBarExpanded = true);
    }
    _bottomBarCollapseTimer?.cancel();
    _bottomBarCollapseTimer = Timer(_collapseDelay, () {
      if (mounted) {
        setState(() => _bottomBarExpanded = false);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final player = context.read<RadioPlayerService>();
    if (!identical(player, _player)) {
      _player?.removeListener(_handlePlayerChanged);
      _player = player;
      _player!.addListener(_handlePlayerChanged);
    }
  }

  void _handlePlayerChanged() {
    final player = _player;
    if (player == null || !mounted) return;
    final error = player.errorMessage;
    if (error == null) {
      _lastStreamError = null;
      return;
    }
    if (error == _lastStreamError) return;
    _lastStreamError = error;
    final station = player.currentStation;
    context.read<NotificationService>().show(
      'Stream nicht erreichbar',
      detail: station != null
          ? '„${station.name}“ kann gerade nicht abgespielt werden.'
          : 'Die Wiedergabe wurde unterbrochen.',
      type: RadiomatNotificationType.error,
    );
  }

  @override
  void dispose() {
    _bottomBarCollapseTimer?.cancel();
    _player?.removeListener(_handlePlayerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeThemeId = context.watch<SettingsService>().activeThemeId;

    // Pointer-/Mausaktivität im gesamten Fenster lässt die Leiste aufklappen.
    // Nach 3 Sekunden ohne Aktivität fährt sie wieder auf die reine
    // Icon-Darstellung zurück.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _activateBottomBar(),
      onPointerMove: (_) => _activateBottomBar(),
      child: MouseRegion(
        onHover: (_) => _activateBottomBar(),
        child: Scaffold(
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                IndexedStack(
                  index: _currentView,
                  children: [
                    // 0: Radio Player – je nach aktivem Theme.
                    KeyedSubtree(
                      key: ValueKey('player-$activeThemeId'),
                      child: activeThemeId == 'rns315'
                          ? Rns315RadioPlayerView(
                              onOpenStationList: () =>
                                  setState(() => _currentView = 1),
                              onOpenSettings: () =>
                                  setState(() => _currentView = 2),
                            )
                          : activeThemeId == 'rcd510'
                          ? Rcd510RadioPlayerView(
                              onOpenStationList: () =>
                                  setState(() => _currentView = 1),
                              onOpenSettings: () =>
                                  setState(() => _currentView = 2),
                            )
                          : Mib2RadioPlayerView(
                              bottomBarExpanded: _bottomBarExpanded,
                              onOpenStationList: () =>
                                  setState(() => _currentView = 1),
                              onOpenSettings: () =>
                                  setState(() => _currentView = 2),
                            ),
                    ),
                    // 1: Senderliste
                    Mib2StationListView(
                      onBack: () => setState(() => _currentView = 0),
                      onOpenSettings: () => setState(() => _currentView = 2),
                    ),
                    // 2: Einstellungen
                    Mib2SettingsView(
                      onBack: () => setState(() => _currentView = 0),
                    ),
                  ],
                ),
                // Benachrichtigungen schweben über allen Ansichten und
                // stapeln sich unten rechts in der Ecke.
                const Positioned.fill(child: Mib2NotificationHost()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
