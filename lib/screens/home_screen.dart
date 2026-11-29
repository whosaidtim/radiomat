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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _currentView,
          children: [
            // 0: Radio Player
            Mib2RadioPlayerView(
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
    );
  }
}
