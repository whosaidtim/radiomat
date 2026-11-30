import 'dart:async';

import 'package:flutter/material.dart';
import '../themes/mib2/mib2_radio_player_view.dart';
import '../themes/mib2/mib2_station_list_view.dart';
import '../themes/mib2/mib2_settings_view.dart';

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
  void dispose() {
    _bottomBarCollapseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
            child: IndexedStack(
              index: _currentView,
              children: [
                // 0: Radio Player
                Mib2RadioPlayerView(
                  bottomBarExpanded: _bottomBarExpanded,
                  onOpenStationList: () => setState(() => _currentView = 1),
                  onOpenSettings: () => setState(() => _currentView = 2),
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
          ),
        ),
      ),
    );
  }
}
