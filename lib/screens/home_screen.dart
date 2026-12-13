import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/ambient_provider.dart';
import '../services/custom_stations_service.dart';
import '../services/export_import_service.dart';
import '../services/favorites_service.dart';
import '../services/logo_cache_service.dart';
import '../services/notification_service.dart';
import '../services/radio_player_service.dart';
import 'player_bar.dart';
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

  /// Kanal der MainActivity für per VIEW-Intent geöffnete .radiomat-Dateien.
  static const MethodChannel _backupChannel = MethodChannel(
    'de.whosaidtim.radiomat/backup_intent',
  );
  bool _backupDialogOpen = false;
  String? _lastBackupPath;

  @override
  void initState() {
    super.initState();
    _backupChannel.setMethodCallHandler((call) async {
      if (call.method == 'onOpenBackup') {
        final path = call.arguments as String?;
        if (path != null) unawaited(_offerBackupImport(path));
      }
      return null;
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _consumeInitialBackup(),
    );
  }

  Future<void> _consumeInitialBackup() async {
    // Linux: Datei wurde per Desktop-Handler als Argument übergeben.
    final fromArgs = ExportImportService.backupPathFromArguments(
      executableArguments(),
    );
    if (fromArgs != null) {
      unawaited(_offerBackupImport(fromArgs));
      return;
    }
    try {
      final path = await _backupChannel.invokeMethod<String>(
        'getInitialFilePath',
      );
      if (path != null) unawaited(_offerBackupImport(path));
    } on PlatformException {
      // Kein Intent vorhanden (normaler Start) – ignorieren.
    } on MissingPluginException {
      // Keine Android-Activity (Desktop) – ignorieren.
    }
  }

  /// Importiert eine per Intent/Argument geöffnete Backup-Datei automatisch.
  Future<void> _offerBackupImport(String path) async {
    if (!mounted || _backupDialogOpen || path == _lastBackupPath) return;
    _lastBackupPath = path;
    _backupDialogOpen = true;
    try {
      final data = await ExportImportService.loadBackupFile(path);
      if (!mounted) return;
      final notifications = context.read<NotificationService>();
      if (data == null) {
        notifications.show(
          'Keine gültige Radiomat-Datei',
          detail: 'Die Backup-Datei konnte nicht gelesen werden.',
          type: RadiomatNotificationType.error,
        );
        return;
      }
      final ambient = context.read<AmbientProvider>();
      final favoritesService = context.read<FavoritesService>();
      final customStations = context.read<CustomStationsService>();
      final logoCache = context.read<LogoCacheService>();
      final settings = context.read<SettingsService>();
      // Geöffnete Backup-Datei wird ohne Rückfrage importiert – genau
      // dafür wurde sie geöffnet („Öffnen mit Radiomat“).
      await ExportImportService.applyImport(
        data,
        ambient,
        favoritesService,
        customStationsService: customStations,
        logoCacheService: logoCache,
        settingsService: settings,
      );
      if (!mounted) return;
      notifications.show(
        'Backup importiert',
        detail: 'Favoriten und Einstellungen wurden übernommen.',
        type: RadiomatNotificationType.success,
      );
    } finally {
      _backupDialogOpen = false;
    }
  }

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
    _backupChannel.setMethodCallHandler(null);
    _bottomBarCollapseTimer?.cancel();
    _player?.removeListener(_handlePlayerChanged);
    super.dispose();
  }

  /// Höhe der theme-spezifischen Navigation, über der die Player-Leiste
  /// schwebt. Auf Senderliste und Setup gibt es keine Nav-Leiste.
  double _navHeight(String themeId, MediaQueryData media) {
    if (_currentView != 0) return 0;
    final bottomInsets = media.padding.bottom + media.viewInsets.bottom;
    final h =
        media.size.height - media.padding.vertical - media.viewInsets.vertical;
    switch (themeId) {
      case 'mib2':
        final expanded = ((media.size.height - bottomInsets) * 0.105).clamp(
          58.0,
          92.0,
        );
        final collapsed = (expanded * 0.70).clamp(44.0, 64.0);
        return _bottomBarExpanded ? expanded : collapsed;
      case 'rns315':
        return (h * 0.105).clamp(50.0, 82.0);
      case 'rcd510':
        return (h * 0.09).clamp(46.0, 62.0);
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final player = context.watch<RadioPlayerService>();
    final activeThemeId = settings.activeThemeId;
    final media = MediaQuery.of(context);

    // Die Leiste erscheint nur bei aktivem Sender und wenn sie im Setup
    // nicht deaktiviert wurde. Sie wird als Overlay über den Views gezeichnet
    // und verändert deren Layout nicht – sonst springen die Favoriten beim
    // Start/Stopp eines Senders hoch und runter.
    final barVisible = settings.showPlayerBar && player.currentStation != null;
    final margin = playerBarMargin(media);
    final navHeight = _navHeight(activeThemeId, media);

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
                              playerBarVisible: barVisible,
                              onOpenStationList: () =>
                                  setState(() => _currentView = 1),
                              onOpenSettings: () =>
                                  setState(() => _currentView = 2),
                            )
                          : activeThemeId == 'rcd510'
                          ? Rcd510RadioPlayerView(
                              playerBarVisible: barVisible,
                              onOpenStationList: () =>
                                  setState(() => _currentView = 1),
                              onOpenSettings: () =>
                                  setState(() => _currentView = 2),
                            )
                          : Mib2RadioPlayerView(
                              playerBarVisible: barVisible,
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
                // Appweite Player-Leiste direkt über der unteren Navigation.
                // Sie bleibt im Baum und gleitet samt Fade ein/aus, damit der
                // Übergang weich ist und kein Inhalt springt.
                AnimatedPositioned(
                  duration: playerBarAnimationDuration,
                  curve: playerBarAnimationCurve,
                  left: margin,
                  right: margin,
                  bottom: barVisible
                      ? (navHeight > 0 ? navHeight + margin : margin)
                      : -(playerBarHeight(media) + margin),
                  child: AnimatedOpacity(
                    duration: playerBarAnimationDuration,
                    curve: playerBarAnimationCurve,
                    opacity: barVisible ? 1 : 0,
                    child: IgnorePointer(
                      ignoring: !barVisible,
                      child: const PlayerBar(),
                    ),
                  ),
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
