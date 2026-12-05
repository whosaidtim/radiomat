import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

import '../../models/ambient_colors.dart';
import '../../models/radio_station.dart';
import '../../services/ambient_provider.dart';
import '../../services/custom_stations_service.dart';
import '../../services/favorites_service.dart';
import '../../services/export_import_service.dart';
import '../../services/logo_cache_service.dart';
import '../../services/notification_service.dart';
import '../../services/settings_service.dart';
import '../../services/sleep_timer_service.dart';
import '../radiomat_theme.dart';
import '../theme_registry.dart';
import 'mib2_custom_station_dialog.dart';
import 'mib2_station_logo.dart';

/// Schlichte, dunkle Bedienflächen: nur leicht heller als der Hintergrund
/// (#1A1A1A), ohne Farbstich und ohne Rundung.
const Color _settingsBackground = Color(0xFF1A1A1A);
const Color _tileBase = Color(0xFF262626);

/// Maximale Breite des Einstellungsinhalts auf breiten Fenstern.
const double _settingsMaxWidth = 980;

/// Ab dieser Inhaltsbreite ist die volle Breite der übrigen
/// Einstellungsseiten erreicht (980 px minus 2 × 16 px Seitenrand).
const double _settingsFullContentWidth = _settingsMaxWidth - 32;
const Color _tileInk = Color(0xFFEDEDED);
const Color _tileInkSoft = Color(0xFFB4B4B4);
const BorderRadius _tileRadius = BorderRadius.all(Radius.circular(9));

/// Einzelne Kategorie innerhalb der Einstellungen.
enum _SettingsPage {
  colors,
  theme,
  display,
  sleepTimer,
  customStations,
  favorites,
  backup,
}

extension on _SettingsPage {
  String get title => switch (this) {
    _SettingsPage.colors => 'Farben',
    _SettingsPage.theme => 'Themes',
    _SettingsPage.display => 'Aussehen',
    _SettingsPage.sleepTimer => 'Sleep-Timer',
    _SettingsPage.customStations => 'Eigene Sender',
    _SettingsPage.favorites => 'Favoriten-Seiten',
    _SettingsPage.backup => 'Backup',
  };

  String get subtitle => switch (this) {
    _SettingsPage.colors => 'Ambientebeleuchtung, Presets & Color-Picker',
    _SettingsPage.theme => 'Cockpit-Oberfläche auswählen',
    _SettingsPage.display => 'Zeilen, Schreibweise & Player-Leiste',
    _SettingsPage.sleepTimer => 'Wiedergabe automatisch beenden',
    _SettingsPage.customStations => 'Anlegen, bearbeiten, löschen',
    _SettingsPage.favorites => 'Seitenanzahl & alle Favoriten löschen',
    _SettingsPage.backup => 'Export & Import als .radiomat',
  };

  String get group => switch (this) {
    _SettingsPage.colors ||
    _SettingsPage.theme ||
    _SettingsPage.display => 'Darstellung',
    _SettingsPage.sleepTimer => 'Wiedergabe',
    _SettingsPage.customStations || _SettingsPage.favorites => 'Inhalte',
    _SettingsPage.backup => 'Sicherung',
  };

  IconData get icon => switch (this) {
    _SettingsPage.colors => Icons.palette_outlined,
    _SettingsPage.theme => Icons.dashboard_customize_outlined,
    _SettingsPage.display => Icons.format_list_bulleted_rounded,
    _SettingsPage.sleepTimer => Icons.timer_outlined,
    _SettingsPage.customStations => Icons.radio_rounded,
    _SettingsPage.favorites => Icons.grid_view_rounded,
    _SettingsPage.backup => Icons.settings_backup_restore_rounded,
  };
}

/// Einstellungen im MIB2-Stil: dunkle Kategorie-Leiste am linken Rand,
/// rechts die jeweilige Seite mit den hellen Bedienflächen.
class Mib2SettingsView extends StatefulWidget {
  final VoidCallback? onBack;

  const Mib2SettingsView({super.key, this.onBack});

  @override
  State<Mib2SettingsView> createState() => _Mib2SettingsViewState();
}

class _Mib2SettingsViewState extends State<Mib2SettingsView> {
  _SettingsPage _page = _SettingsPage.colors;

  /// Auf schmalen Bildschirmen wird zuerst nur die Kategorie-Übersicht
  /// angezeigt; der Inhalt öffnet sich erst nach dem Antippen.
  bool _compactContentVisible = false;

  void _openPage(_SettingsPage page) {
    if (_page == page && _compactContentVisible) return;
    setState(() {
      _page = page;
      _compactContentVisible = true;
    });
  }

  bool _isCompact(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 720;

  void _handleBack(BuildContext context) {
    if (_isCompact(context) && _compactContentVisible) {
      setState(() => _compactContentVisible = false);
      return;
    }
    widget.onBack?.call();
  }

  EdgeInsets _pagePadding(BuildContext context) {
    final double horizontal = MediaQuery.sizeOf(context).width < 600 ? 12 : 16;
    return EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28);
  }

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();
    final settings = context.watch<SettingsService>();
    final customStations = context.watch<CustomStationsService>();
    final favorites = context.watch<FavoritesService>();
    // Nur lesen: die laufende Restzeit aktualisiert ausschließlich die
    // Sleep-Timer-Seite, nicht das gesamte Setup.
    final sleepTimer = context.read<SleepTimerService>();
    final Color primary = ambient.colors.primary;

    final Widget currentPage = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.03, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
      layoutBuilder: (currentChild, previousChildren) => Stack(
        fit: StackFit.expand,
        children: [...previousChildren, ?currentChild],
      ),
      child: KeyedSubtree(
        key: ValueKey(_page),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _settingsMaxWidth),
            child: _buildCurrentPage(
              context,
              ambient,
              settings,
              customStations,
              favorites,
              sleepTimer,
            ),
          ),
        ),
      ),
    );

    return ColoredBox(
      // Bewusst theme-unabhängig: das Setup sieht in jedem Cockpit gleich aus.
      key: const Key('settings-background'),
      color: _settingsBackground,
      child: Column(
        children: [
          _buildHeader(context, primary),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Auf schmalen Bildschirmen erscheint zuerst nur die
                // Kategorie-Übersicht; der Inhalt öffnet sich per Antippen.
                if (constraints.maxWidth < 720) {
                  return _compactContentVisible
                      ? currentPage
                      : _buildCompactOverview(context);
                }
                return Row(
                  children: [
                    SizedBox(width: 250, child: _buildSidebar(context)),
                    Expanded(child: currentPage),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, Color primary) {
    final bool showPageTitle = _isCompact(context) && _compactContentVisible;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 8),
          child: Row(
            children: [
              Icon(Icons.tune_rounded, size: 20, color: primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  showPageTitle ? _page.title : 'Einstellungen',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Tooltip(
                message: showPageTitle
                    ? 'Zurück zu den Kategorien'
                    : 'Zurück zum Player',
                child: _PressableSurface(
                  onTap: () => _handleBack(context),
                  padding: EdgeInsets.zero,
                  borderRadius: _tileRadius,
                  child: const SizedBox(
                    width: 40,
                    height: 40,
                    child: Icon(
                      Icons.arrow_back_rounded,
                      color: _tileInk,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Container(height: 2, color: primary),
      ],
    );
  }

  /// Kategorie-Leiste für breite Fenster: Gruppen-Überschriften mit den
  /// einzelnen Reitern; der aktive Reiter ist nur leicht aufgehellt.
  Widget _buildSidebar(BuildContext context) {
    final children = <Widget>[];
    String? group;
    for (final page in _SettingsPage.values) {
      if (page.group != group) {
        group = page.group;
        children.add(
          Padding(
            padding: EdgeInsets.fromLTRB(13, children.isEmpty ? 4 : 16, 10, 6),
            child: Text(
              group.toUpperCase(),
              style: TextStyle(
                color: Colors.white.withAlpha(110),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
        );
      }
      children.add(
        _SettingsNavItem(
          page: page,
          active: page == _page,
          onTap: () => _openPage(page),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1B1B1B),
        border: Border(
          right: BorderSide(color: Colors.white.withAlpha(28), width: 1),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 20),
        children: children,
      ),
    );
  }

  /// Kategorie-Übersicht für schmale Bildschirme: schlichte, eckige
  /// Flächen. Erst ein Antippen öffnet die jeweilige Seite.
  Widget _buildCompactOverview(BuildContext context) {
    final children = <Widget>[];
    String? group;
    for (final page in _SettingsPage.values) {
      if (page.group != group) {
        group = page.group;
        children.add(
          Padding(
            padding: EdgeInsets.fromLTRB(4, children.isEmpty ? 4 : 18, 4, 8),
            child: Text(
              group.toUpperCase(),
              style: TextStyle(
                color: Colors.white.withAlpha(110),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
        );
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _SettingsMenuTile(page: page, onTap: () => _openPage(page)),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: children,
    );
  }

  Widget _buildCurrentPage(
    BuildContext context,
    AmbientProvider ambient,
    SettingsService settings,
    CustomStationsService customStations,
    FavoritesService favorites,
    SleepTimerService sleepTimer,
  ) {
    return switch (_page) {
      _SettingsPage.colors => _buildColorsPage(context, ambient),
      _SettingsPage.theme => _buildThemePage(context, ambient, settings),
      _SettingsPage.display => _buildDisplayPage(context, ambient, settings),
      _SettingsPage.sleepTimer => _SleepTimerPage(
        ambient: ambient,
        settings: settings,
        timer: sleepTimer,
      ),
      _SettingsPage.customStations => _buildCustomStationsPage(
        context,
        ambient,
        customStations,
      ),
      _SettingsPage.favorites => _buildFavoritesPage(
        context,
        ambient,
        favorites,
      ),
      _SettingsPage.backup => _buildBackupPage(context, ambient),
    };
  }

  // ---------------------------------------------------------------------------
  // Farben
  // ---------------------------------------------------------------------------

  Widget _buildColorsPage(BuildContext context, AmbientProvider ambient) {
    final colors = ambient.colors;
    return ListView(
      padding: _pagePadding(context),
      children: [
        _SectionTitle('Ambientebeleuchtung', accentColor: colors.primary),
        const SizedBox(height: 6),
        const _Caption(
          'Farbe 1 steuert Hauptelemente, Farbe 2 Akzente und Highlights.',
        ),
        const SizedBox(height: 12),
        _ColorSettingTile(
          label: 'Farbe 1 (Hauptfarbe)',
          color: colors.primary,
          onTap: () => _pickColor(
            context,
            label: 'Farbe 1',
            initial: colors.primary,
            accentColor: colors.primary,
            onPicked: ambient.setPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _ColorSettingTile(
          label: 'Farbe 2 (Akzentfarbe)',
          color: colors.accent,
          onTap: () => _pickColor(
            context,
            label: 'Farbe 2',
            initial: colors.accent,
            accentColor: colors.primary,
            onPicked: ambient.setAccent,
          ),
        ),
        const SizedBox(height: 24),
        _SectionTitle('Presets', accentColor: colors.primary),
        const SizedBox(height: 10),
        _ActionTile(
          label: 'Aktuelle Farben als Preset speichern',
          icon: Icons.add_rounded,
          onTap: () => _showSavePresetDialog(context, ambient),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in ambientPresets)
              _PresetTile(
                preset: preset,
                isActive:
                    colors.primary.toARGB32() == preset.primary.toARGB32() &&
                    colors.accent.toARGB32() == preset.accent.toARGB32(),
                onTap: () => ambient.applyPreset(preset),
              ),
          ],
        ),
        if (ambient.customPresets.isNotEmpty) ...[
          const SizedBox(height: 20),
          const _Caption('Eigene Presets'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < ambient.customPresets.length; index++)
                _PresetTile(
                  preset: ambient.customPresets[index],
                  isActive:
                      colors.primary.toARGB32() ==
                          ambient.customPresets[index].primary.toARGB32() &&
                      colors.accent.toARGB32() ==
                          ambient.customPresets[index].accent.toARGB32(),
                  onTap: () =>
                      ambient.applyPreset(ambient.customPresets[index]),
                  onDelete: () => ambient.removeCustomPreset(index),
                ),
            ],
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Theme
  // ---------------------------------------------------------------------------

  Widget _buildThemePage(
    BuildContext context,
    AmbientProvider ambient,
    SettingsService settings,
  ) {
    final themes = ThemeRegistry.all;
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = _pagePadding(context);
        final availableWidth = constraints.maxWidth - padding.horizontal;
        // Erst wenn der Inhaltsbereich die volle Breite der übrigen
        // Einstellungsseiten erreicht hat, stehen die Themes nebeneinander.
        final sideBySide = availableWidth >= _settingsFullContentWidth - 8;

        final tiles = <Widget>[
          for (final theme in themes)
            _ThemeTile(
              theme: theme,
              isActive: theme.id == settings.activeThemeId,
              accentColor: ambient.colors.primary,
              onTap: () async {
                if (theme.id == settings.activeThemeId) return;
                await settings.setActiveTheme(theme.id);
                if (context.mounted) {
                  context.read<NotificationService>().show(
                    'Theme gewechselt',
                    detail: '„${theme.displayName}“',
                    type: RadiomatNotificationType.success,
                  );
                }
              },
            ),
        ];

        return ListView(
          padding: padding,
          children: [
            _SectionTitle('Cockpit-Theme', accentColor: ambient.colors.primary),
            const SizedBox(height: 6),
            const _Caption(
              'Wähle die Oberfläche für den Player. Senderliste, Setup und deine '
              'Favoriten bleiben beim Wechsel erhalten.',
            ),
            const SizedBox(height: 12),
            if (sideBySide)
              for (var index = 0; index < tiles.length; index += 2) ...[
                if (index > 0) const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: tiles[index]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: index + 1 < tiles.length
                          ? tiles[index + 1]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ]
            else
              for (var index = 0; index < tiles.length; index++) ...[
                if (index > 0) const SizedBox(height: 8),
                tiles[index],
              ],
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Anzeigereihenfolge
  // ---------------------------------------------------------------------------

  Widget _buildDisplayPage(
    BuildContext context,
    AmbientProvider ambient,
    SettingsService settings,
  ) {
    final cfg = settings.displayConfig;
    return ListView(
      padding: _pagePadding(context),
      children: [
        _SectionTitle('Player-Anzeige', accentColor: ambient.colors.primary),
        const SizedBox(height: 6),
        const _Caption(
          'Welche Inhalte erscheinen in den drei Zeilen über der Sender-Kachel?',
        ),
        const SizedBox(height: 12),
        _DisplaySettingTile(
          label: 'Hauptzeile (groß)',
          value: cfg.mainLine,
          onChanged: settings.setMainLine,
        ),
        const SizedBox(height: 8),
        _DisplaySettingTile(
          label: 'Unterzeile 1 (fett)',
          value: cfg.subLine1,
          onChanged: settings.setSubLine1,
        ),
        const SizedBox(height: 8),
        _DisplaySettingTile(
          label: 'Unterzeile 2 (dezent)',
          value: cfg.subLine2,
          onChanged: settings.setSubLine2,
        ),
        const SizedBox(height: 24),
        _SectionTitle('Radiotext', accentColor: ambient.colors.primary),
        const SizedBox(height: 6),
        const _Caption(
          'Schreibweise für Titel und Interpret in allen Anzeigen.',
        ),
        const SizedBox(height: 12),
        _RadioTextCaseTile(
          value: cfg.radioTextCase,
          onChanged: settings.setRadioTextCase,
        ),
        const SizedBox(height: 24),
        _SectionTitle('Player-Leiste', accentColor: ambient.colors.primary),
        const SizedBox(height: 6),
        const _Caption(
          'Untere Leiste mit Senderlogo und Wiedergabe-Steuerung.',
        ),
        const SizedBox(height: 8),
        Material(
          color: _tileBase,
          borderRadius: _tileRadius,
          child: SwitchListTile(
            value: settings.showPlayerBar,
            onChanged: settings.setShowPlayerBar,
            title: const Text(
              'Player-Leiste anzeigen',
              style: TextStyle(color: _tileInk),
            ),
            subtitle: const Text(
              'Nur sichtbar, wenn ein Sender aktiv ist',
              style: TextStyle(color: _tileInkSoft),
            ),
            tileColor: _tileBase,
            shape: const RoundedRectangleBorder(borderRadius: _tileRadius),
            activeColor: ambient.colors.accent,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Eigene Sender
  // ---------------------------------------------------------------------------

  Widget _buildCustomStationsPage(
    BuildContext context,
    AmbientProvider ambient,
    CustomStationsService customService,
  ) {
    final entries = <(RadioStation, bool)>[
      for (final station in customService.stations) (station, false),
      for (final station in customService.overrides) (station, true),
    ];
    final Color primary = ambient.colors.primary;

    return ListView(
      padding: _pagePadding(context),
      children: [
        _SectionTitle('Eigene Sender', accentColor: primary),
        const SizedBox(height: 6),
        const _Caption(
          'Eigene Sender und modifizierte Sender aus der Datenbank.',
        ),
        const SizedBox(height: 12),
        _ActionTile(
          label: 'Sender hinzufügen',
          icon: Icons.add_rounded,
          onTap: () async {
            final created = await showCustomStationDialog(
              context,
              accentColor: primary,
            );
            if (created != null) {
              await customService.addStation(created);
              if (context.mounted) {
                context.read<NotificationService>().show(
                  'Eigener Sender hinzugefügt',
                  detail: '„${created.name}“',
                  type: RadiomatNotificationType.success,
                );
              }
            }
          },
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          const _EmptyHint('Noch keine eigenen Sender angelegt.')
        else
          for (final entry in entries) ...[
            _StationTile(
              station: entry.$1,
              isOverride: entry.$2,
              customService: customService,
              accent: ambient.colors.accent,
              onEdit: () async {
                final updated = await showCustomStationDialog(
                  context,
                  accentColor: primary,
                  existing: entry.$1,
                );
                if (updated != null) {
                  if (entry.$2) {
                    await customService.setOverride(updated);
                  } else {
                    await customService.updateStation(updated);
                  }
                  if (context.mounted) {
                    context.read<NotificationService>().show(
                      entry.$2
                          ? 'Überschreibung gespeichert'
                          : 'Sender aktualisiert',
                      detail: '„${updated.name}“',
                      type: RadiomatNotificationType.success,
                    );
                  }
                }
              },
              onDelete: () async {
                final name = entry.$1.name;
                if (entry.$2) {
                  await customService.removeOverride(entry.$1.stationUuid);
                } else {
                  await customService.removeStation(entry.$1.stationUuid);
                }
                if (context.mounted) {
                  context.read<NotificationService>().show(
                    entry.$2 ? 'Überschreibung entfernt' : 'Sender gelöscht',
                    detail: '„$name“',
                    type: RadiomatNotificationType.success,
                  );
                }
              },
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Favoriten-Seiten
  // ---------------------------------------------------------------------------

  Widget _buildFavoritesPage(
    BuildContext context,
    AmbientProvider ambient,
    FavoritesService favorites,
  ) {
    final hasFavorites = favorites.pages.any(
      (page) => page.slots.any((slot) => slot.isNotEmpty),
    );
    final Color primary = ambient.colors.primary;

    return ListView(
      padding: _pagePadding(context),
      children: [
        _SectionTitle('Favoriten-Seiten', accentColor: primary),
        const SizedBox(height: 6),
        const _Caption(
          'Jede Seite bietet sechs Speicherplätze. Zwischen den Seiten lässt '
          'sich im Player wischen oder mit den Pfeiltasten blättern.',
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final bool narrow = constraints.maxWidth < 560;
            final double buttonHeight = narrow ? 54 : 40;
            final double controlHeight = buttonHeight + 20;
            return Row(
              children: [
                Expanded(
                  child: _ActionTile(
                    label: 'Seite entfernen',
                    icon: Icons.remove_rounded,
                    stacked: narrow,
                    height: buttonHeight,
                    onTap: favorites.pageCount > 1
                        ? favorites.removeLastPage
                        : null,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: narrow ? 68 : 96,
                  child: _StaticSurface(
                    padding: EdgeInsets.zero,
                    child: SizedBox(
                      height: controlHeight,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${favorites.pageCount} / '
                              '${FavoritesService.maxPages}',
                              style: TextStyle(
                                color: _tileInk,
                                fontSize: narrow ? 13 : 16,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              'Seiten',
                              style: TextStyle(
                                color: _tileInkSoft,
                                fontSize: narrow ? 9 : 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ActionTile(
                    label: 'Seite hinzufügen',
                    icon: Icons.add_rounded,
                    stacked: narrow,
                    height: buttonHeight,
                    onTap: favorites.pageCount < FavoritesService.maxPages
                        ? favorites.addPage
                        : null,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        _ActionTile(
          label: 'Alle Favoriten löschen',
          icon: Icons.delete_forever_rounded,
          iconColor: Colors.redAccent,
          labelColor: Colors.redAccent,
          onTap: hasFavorites
              ? () => _showClearFavoritesDialog(context, favorites)
              : null,
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Backup
  // ---------------------------------------------------------------------------

  Widget _buildBackupPage(BuildContext context, AmbientProvider ambient) {
    final Color primary = ambient.colors.primary;
    return ListView(
      padding: _pagePadding(context),
      children: [
        _SectionTitle('Backup', accentColor: primary),
        const SizedBox(height: 6),
        const _Caption(
          'Sichert Farben, Presets, Favoriten, eigene Sender, Logos und '
          'Einstellungen in einer .radiomat-Datei.',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _ActionTile(
                label: 'Exportieren',
                icon: Icons.upload_file_rounded,
                height: 46,
                onTap: () => _export(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionTile(
                label: 'Importieren',
                icon: Icons.download_rounded,
                height: 46,
                onTap: () => _import(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const _Caption(
          'Beim Import werden vorhandene Einstellungen mit den Daten aus der '
          'Datei überschrieben.',
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Aktionen
  // ---------------------------------------------------------------------------

  Future<void> _pickColor(
    BuildContext context, {
    required String label,
    required Color initial,
    required Color accentColor,
    required ValueChanged<Color> onPicked,
  }) async {
    Color picked = initial;
    final result = await showDialog<Color>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        content: SingleChildScrollView(
          child: ColorPicker(
            pickerColor: initial,
            onColorChanged: (c) => picked = c,
            enableAlpha: false,
            hexInputBar: true,
            labelTypes: const [],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, picked),
            child: Text('Übernehmen', style: TextStyle(color: accentColor)),
          ),
        ],
      ),
    );
    if (result != null) {
      onPicked(result);
    }
  }

  Future<void> _showSavePresetDialog(
    BuildContext context,
    AmbientProvider ambient,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF222222),
          title: const Text(
            'Eigenes Preset speichern',
            style: TextStyle(color: Colors.white),
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'z. B. Mein GTI, Nachtmodus…',
              hintStyle: TextStyle(color: Colors.grey.shade500),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: ambient.colors.primary),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: ambient.colors.primary, width: 2),
              ),
            ),
            onSubmitted: (val) => Navigator.pop(ctx, val),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Abbrechen'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: Text(
                'Speichern',
                style: TextStyle(color: ambient.colors.primary),
              ),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      await ambient.addCustomPreset(name);
    }
  }

  Future<void> _export(BuildContext context) async {
    final ambient = context.read<AmbientProvider>();
    final favorites = context.read<FavoritesService>();
    final customStations = context.read<CustomStationsService>();
    final logoCache = context.read<LogoCacheService>();
    final settings = context.read<SettingsService>();
    await logoCache.ensureLoaded();
    final success = await ExportImportService.exportToFile(
      ambientColors: ambient.colors,
      customPresets: ambient.customPresets,
      favoritesPages: favorites.pages,
      customStations: customStations.stations,
      stationOverrides: customStations.overrides,
      stationLogos: logoCache.logos,
      activeThemeId: settings.activeThemeId,
      settings: {
        'displayConfig': settings.displayConfig.toJson(),
        'sleepTimerSeconds': settings.sleepTimerSeconds,
        'showPlayerBar': settings.showPlayerBar,
      },
    );
    if (context.mounted) {
      final notifications = context.read<NotificationService>();
      if (success) {
        notifications.show(
          'Konfiguration exportiert',
          detail: 'Alle Einstellungen wurden gesichert.',
          type: RadiomatNotificationType.success,
        );
      } else {
        notifications.show(
          'Export abgebrochen',
          type: RadiomatNotificationType.info,
        );
      }
    }
  }

  Future<void> _import(BuildContext context) async {
    final data = await ExportImportService.importFromFile();
    if (data != null && context.mounted) {
      final ambient = context.read<AmbientProvider>();
      final favorites = context.read<FavoritesService>();
      final customStations = context.read<CustomStationsService>();
      final logoCache = context.read<LogoCacheService>();
      final settings = context.read<SettingsService>();
      try {
        await ExportImportService.applyImport(
          data,
          ambient,
          favorites,
          customStationsService: customStations,
          logoCacheService: logoCache,
          settingsService: settings,
        );
        if (context.mounted) {
          context.read<NotificationService>().show(
            'Konfiguration importiert',
            detail: 'Die Einstellungen wurden übernommen.',
            type: RadiomatNotificationType.success,
          );
        }
      } catch (e) {
        debugPrint('Import-Anwendungsfehler: $e');
        if (context.mounted) {
          context.read<NotificationService>().show(
            'Import fehlgeschlagen',
            detail: '$e',
            type: RadiomatNotificationType.error,
          );
        }
      }
    }
  }

  /// Bestätigen des Löschens aller Favoriten: bildschirmfüllender, rot
  /// pulsierender Warnhinweis mit klarer Ja/Nein-Entscheidung.
  Future<void> _showClearFavoritesDialog(
    BuildContext context,
    FavoritesService fav,
  ) async {
    final confirm = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Abbrechen',
      barrierColor: Colors.black.withAlpha(170),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, animation, secondaryAnimation) =>
          const _ClearFavoritesConfirmDialog(),
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
    if (confirm == true && context.mounted) {
      await fav.clearAllFavorites();
      if (context.mounted) {
        context.read<NotificationService>().show(
          'Alle Favoriten gelöscht',
          type: RadiomatNotificationType.success,
        );
      }
    }
  }
}

/// Bildschirmfüllender, rot pulsierender Bestätigungsdialog für das Löschen
/// aller Favoriten. Liefert `true` für „Ja, ich bin sicher!“.
class _ClearFavoritesConfirmDialog extends StatefulWidget {
  const _ClearFavoritesConfirmDialog();

  @override
  State<_ClearFavoritesConfirmDialog> createState() =>
      _ClearFavoritesConfirmDialogState();
}

class _ClearFavoritesConfirmDialogState
    extends State<_ClearFavoritesConfirmDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _buildButton({
    required String label,
    required Color background,
    required Color foreground,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: _tileRadius),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final double value = reduceMotion
            ? 0.45
            : Curves.easeInOut.transform(_pulse.value);
        final Color background = Color.lerp(
          const Color(0xFF1C0505),
          const Color(0xFFA51212),
          value,
        )!;

        return SizedBox.expand(
          child: Material(
            color: background,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: Colors.white,
                          size: 56,
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Bist du sicher?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Alle gespeicherten Favoriten auf allen Seiten werden '
                          'gelöscht. Das lässt sich nicht rückgängig machen.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 28),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final Widget confirmButton = _buildButton(
                              label: 'Ja, ich bin sicher!',
                              background: const Color(0xFFD32F2F),
                              foreground: Colors.white,
                              onPressed: () => Navigator.pop(context, true),
                            );
                            final Widget cancelButton = _buildButton(
                              label: 'Nein, abbrechen!',
                              background: const Color(0xFFE6E6E6),
                              foreground: Colors.black87,
                              onPressed: () => Navigator.pop(context, false),
                            );

                            if (constraints.maxWidth < 430) {
                              return Column(
                                children: [
                                  confirmButton,
                                  const SizedBox(height: 10),
                                  cancelButton,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: confirmButton),
                                const SizedBox(width: 12),
                                Expanded(child: cancelButton),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Wiederverwendbare Bausteine
// -----------------------------------------------------------------------------

/// Einzelner Reiter in der linken Kategorie-Leiste.
class _SettingsNavItem extends StatefulWidget {
  final _SettingsPage page;
  final bool active;
  final VoidCallback onTap;

  const _SettingsNavItem({
    required this.page,
    required this.active,
    required this.onTap,
  });

  @override
  State<_SettingsNavItem> createState() => _SettingsNavItemState();
}

class _SettingsNavItemState extends State<_SettingsNavItem> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final bool active = widget.active;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.only(bottom: 2),
          decoration: BoxDecoration(
            color: active
                ? const Color(0xFF2E2E2E)
                : _hovering
                ? const Color(0xFF242424)
                : Colors.transparent,
            borderRadius: _tileRadius,
          ),
          child: SizedBox(
            height: 42,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(
                  widget.page.icon,
                  size: 18,
                  color: active ? Colors.white : Colors.white.withAlpha(140),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.page.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active
                          ? Colors.white
                          : Colors.white.withAlpha(190),
                      fontSize: 13.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kategorie-Kachel in der Übersicht auf schmalen Bildschirmen:
/// schlichte, eckige Fläche in leichtem Grau mit Icon, Titel und Pfeil.
class _SettingsMenuTile extends StatefulWidget {
  final _SettingsPage page;
  final VoidCallback onTap;

  const _SettingsMenuTile({required this.page, required this.onTap});

  @override
  State<_SettingsMenuTile> createState() => _SettingsMenuTileState();
}

class _SettingsMenuTileState extends State<_SettingsMenuTile> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: _hovering ? const Color(0xFF2E2E2E) : _tileBase,
            borderRadius: _tileRadius,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(18),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  widget.page.icon,
                  size: 20,
                  color: Colors.white.withAlpha(210),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.page.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.page.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withAlpha(140),
                        fontSize: 11.5,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Colors.white.withAlpha(110),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Schlichte, flache Bedienfläche: leicht helleres Grau als der Hintergrund,
/// eckig, ohne Farbstich und ohne Leuchteffekte.
class _PressableSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  const _PressableSurface({
    required this.child,
    required this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = _tileRadius,
  });

  @override
  State<_PressableSurface> createState() => _PressableSurfaceState();
}

class _PressableSurfaceState extends State<_PressableSurface> {
  bool _hovering = false;
  bool _pressed = false;
  bool _tapPending = false;

  Future<void> _handleTap() async {
    if (widget.onTap == null || _tapPending) return;
    _tapPending = true;
    final callback = widget.onTap!;
    await Future<void>.delayed(const Duration(milliseconds: 80));
    if (!mounted) return;
    callback();
    _tapPending = false;
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    final Color surface = Color.alphaBlend(
      Colors.white.withAlpha(
        !enabled
            ? 0
            : _pressed
            ? 24
            : _hovering
            ? 12
            : 0,
      ),
      _tileBase,
    );

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) {
        if (enabled) setState(() => _hovering = true);
      },
      onExit: (_) {
        if (enabled) setState(() => _hovering = false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled ? _handleTap : null,
        child: AnimatedScale(
          scale: _pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: widget.borderRadius,
            ),
            child: Opacity(opacity: enabled ? 1 : 0.45, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Ruhige, flache Fläche ohne Interaktion (z. B. Werte-Zeilen).
class _StaticSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _StaticSurface({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: const BoxDecoration(
        color: _tileBase,
        borderRadius: _tileRadius,
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final Color accentColor;

  const _SectionTitle(this.text, {required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _Caption extends StatelessWidget {
  final String text;

  const _Caption(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(color: Colors.grey.shade500, fontSize: 12, height: 1.35),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;

  const _EmptyHint(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;
  final double size;

  const _ColorDot({required this.color, this.size = 12});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withAlpha(40)),
      ),
    );
  }
}

class _ColorSettingTile extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ColorSettingTile({
    required this.label,
    required this.color,
    required this.onTap,
  });

  String get _hex =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white.withAlpha(46)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _tileInk,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            _hex,
            style: TextStyle(
              color: _tileInkSoft,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.colorize_rounded, size: 18, color: Colors.white54),
        ],
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  final AmbientPreset preset;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _PresetTile({
    required this.preset,
    required this.isActive,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ColorDot(color: preset.primary, size: 13),
          const SizedBox(width: 3),
          _ColorDot(color: preset.accent, size: 9),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              preset.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _tileInk,
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          if (isActive) ...[
            const SizedBox(width: 5),
            const Icon(Icons.check_rounded, size: 14, color: _tileInk),
          ],
          if (onDelete != null) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onDelete,
              child: const Icon(
                Icons.close_rounded,
                size: 14,
                color: Colors.white54,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Auswahlkachel für ein Cockpit-Theme mit Name, Beschreibung und
/// Screenshot. Der Text ist zentriert, die Kachel bleibt so breit wie der
/// Screenshot und ist vollständig antippbar.
class _ThemeTile extends StatelessWidget {
  final RadiomatTheme theme;
  final bool isActive;
  final Color accentColor;
  final VoidCallback onTap;

  const _ThemeTile({
    required this.theme,
    required this.isActive,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final preview = theme.previewAssetPath;
    return _PressableSurface(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Auswahlzustand an der Stelle, an der zuvor das
                // Display-Symbol stand.
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(18),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    isActive
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 22,
                    color: isActive ? accentColor : Colors.white.withAlpha(140),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        theme.displayName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _tileInk,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        theme.description,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _tileInkSoft,
                          fontSize: 11.5,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                // Gegengewicht zum linken Symbol, damit der Text exakt in
                // der Kachelmitte sitzt.
                const SizedBox(width: 54),
              ],
            ),
          ),
          if (preview != null)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(9),
              ),
              child: AspectRatio(
                aspectRatio: 10 / 7,
                child: Image.asset(
                  preview,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Seite mit Voreinstellungen, eigener Zeit und der laufenden Restzeit.
class _SleepTimerPage extends StatefulWidget {
  final AmbientProvider ambient;
  final SettingsService settings;
  final SleepTimerService timer;

  const _SleepTimerPage({
    required this.ambient,
    required this.settings,
    required this.timer,
  });

  @override
  State<_SleepTimerPage> createState() => _SleepTimerPageState();
}

class _SleepTimerPageState extends State<_SleepTimerPage> {
  late final FixedExtentScrollController _hoursController;
  late final FixedExtentScrollController _minutesController;
  late final FixedExtentScrollController _secondsController;

  int _hours = 0;
  int _minutes = 0;
  int _seconds = 30;

  @override
  void initState() {
    super.initState();
    final saved = widget.settings.sleepTimerSeconds ?? 1800;
    _hours = saved ~/ 3600;
    _minutes = (saved ~/ 60) % 60;
    _seconds = saved % 60;
    _hoursController = FixedExtentScrollController(initialItem: _hours);
    _minutesController = FixedExtentScrollController(initialItem: _minutes);
    _secondsController = FixedExtentScrollController(initialItem: _seconds);
  }

  @override
  void dispose() {
    _hoursController.dispose();
    _minutesController.dispose();
    _secondsController.dispose();
    super.dispose();
  }

  void _onHoursChanged(int value) {
    setState(() => _hours = value);
    if (value == 24 && (_minutes != 0 || _seconds != 0)) {
      setState(() {
        _minutes = 0;
        _seconds = 0;
      });
      _minutesController.jumpToItem(0);
      _secondsController.jumpToItem(0);
    }
  }

  void _onMinutesChanged(int value) => setState(() => _minutes = value);

  void _onSecondsChanged(int value) => setState(() => _seconds = value);

  int get _totalSeconds {
    // Die Trommeln sind die authoritative Quelle – so greift der Start auch
    // dann auf den sichtbaren Wert zu, wenn ein Scroll-Update noch aussteht.
    var hours = _hoursController.selectedItem;
    var minutes = _minutesController.selectedItem;
    var seconds = _secondsController.selectedItem;
    if (hours >= 24) {
      minutes = 0;
      seconds = 0;
    }
    return hours * 3600 + minutes * 60 + seconds;
  }

  Future<void> _start(int seconds) async {
    await widget.settings.setSleepTimerSeconds(seconds);
    await widget.timer.start(Duration(seconds: seconds));
  }

  Future<void> _startCustom() async {
    final total = _totalSeconds;
    if (total < 1 || total > 86400) {
      if (mounted) {
        context.read<NotificationService>().show(
          'Ungültiger Zeitraum',
          detail: 'Bitte zwischen 1 Sekunde und 24 Stunden angeben.',
          type: RadiomatNotificationType.warning,
        );
      }
      return;
    }
    await _start(total);
  }

  Widget _presetTile(SleepTimerPreset preset, Color primary) {
    final selected = widget.settings.sleepTimerSeconds == preset.minutes * 60;
    return _PressableSurface(
      onTap: () => _start(preset.minutes * 60),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: SizedBox(
        width: 92,
        child: Row(
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 16,
              color: selected ? primary : _tileInkSoft,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                preset.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _tileInk,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  EdgeInsets get _padding {
    final double horizontal = MediaQuery.sizeOf(context).width < 600 ? 12 : 16;
    return EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28);
  }

  @override
  Widget build(BuildContext context) {
    final timer = context.watch<SleepTimerService>();
    final primary = widget.ambient.colors.primary;
    final accent = widget.ambient.colors.accent;
    final children = <Widget>[
      _SectionTitle('Sleep-Timer', accentColor: primary),
      const SizedBox(height: 6),
      const _Caption(
        'Am Ende wird die Wiedergabe leiser und bei 0 % gestoppt – bei '
        'kurzen Zeiträumen über die gesamte Laufzeit.',
      ),
      const SizedBox(height: 12),
    ];

    if (timer.isActive) {
      children.addAll([
        _StaticSurface(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Restzeit',
                style: TextStyle(color: _tileInkSoft, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Text(
                formatSleepDuration(timer.remaining),
                style: TextStyle(
                  color: primary,
                  fontSize: 34,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _ActionTile(
          label: timer.isFading
              ? 'Sleep-Timer abbrechen (Ausblenden läuft)'
              : 'Sleep-Timer abbrechen',
          icon: Icons.close_rounded,
          onTap: () => timer.cancel(),
        ),
      ]);
      return ListView(padding: _padding, children: children);
    }

    children.addAll([
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final preset in sleepTimerPresets) _presetTile(preset, primary),
        ],
      ),
      const SizedBox(height: 20),
      _SectionTitle('Eigener Zeitraum', accentColor: primary),
      const SizedBox(height: 6),
      const _Caption(
        'Flexible Steuerung von 1 Sekunde bis 24 Stunden. Bei 24 Std. '
        'bleiben Min. und Sek. automatisch auf 0.',
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: _WheelColumn(
              label: 'Std.',
              count: 25,
              controller: _hoursController,
              onChanged: _onHoursChanged,
              accent: accent,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 68,
            child: _WheelColumn(
              label: 'Min.',
              count: 60,
              controller: _minutesController,
              onChanged: _onMinutesChanged,
              accent: accent,
              enabled: _hours < 24,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 68,
            child: _WheelColumn(
              label: 'Sek.',
              count: 60,
              controller: _secondsController,
              onChanged: _onSecondsChanged,
              accent: accent,
              enabled: _hours < 24,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 228,
          child: _ActionTile(
            label: 'Eigene Zeit starten',
            icon: Icons.play_arrow_rounded,
            iconSize: 16,
            fontSize: 12,
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            onTap: _startCustom,
          ),
        ),
      ),
    ]);
    return ListView(padding: _padding, children: children);
  }
}

/// Eine Zahlentrommel des iOS-artigen Zeitraum-Pickers. Touch und Mausrad
/// nutzen beide die normale `Scrollable`-Mechanik von Flutter.
class _WheelColumn extends StatelessWidget {
  final String label;
  final int count;
  final FixedExtentScrollController controller;
  final ValueChanged<int> onChanged;
  final Color accent;
  final bool enabled;

  const _WheelColumn({
    required this.label,
    required this.count,
    required this.controller,
    required this.onChanged,
    required this.accent,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    const double itemExtent = 40;
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: _tileInkSoft,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: itemExtent * 3,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: accent.withAlpha(28),
                    borderRadius: _tileRadius,
                    border: Border.all(color: accent.withAlpha(170)),
                  ),
                ),
              ),
              ListWheelScrollView.useDelegate(
                controller: controller,
                itemExtent: itemExtent,
                diameterRatio: 1.5,
                perspective: 0.003,
                squeeze: 1.05,
                overAndUnderCenterOpacity: 0.45,
                physics: enabled
                    ? const FixedExtentScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                onSelectedItemChanged: enabled ? onChanged : null,
                childDelegate: ListWheelChildBuilderDelegate(
                  childCount: count,
                  builder: (context, index) {
                    if (index < 0 || index >= count) return null;
                    return Center(
                      child: Text(
                        index.toString().padLeft(2, '0'),
                        style: TextStyle(
                          color: enabled ? Colors.white : Colors.white38,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Auswahl der Schreibweise für Titel und Interpret.
class _RadioTextCaseTile extends StatelessWidget {
  final RadioTextCase value;
  final ValueChanged<RadioTextCase> onChanged;

  const _RadioTextCaseTile({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _StaticSurface(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            const Expanded(
              flex: 5,
              child: Text(
                'Schreibweise',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _tileInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Flexible(
              flex: 4,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<RadioTextCase>(
                  value: value,
                  isDense: true,
                  isExpanded: true,
                  dropdownColor: const Color(0xFF303030),
                  borderRadius: _tileRadius,
                  icon: const Icon(
                    Icons.arrow_drop_down_rounded,
                    color: Colors.white54,
                  ),
                  style: const TextStyle(
                    color: _tileInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  selectedItemBuilder: (context) => [
                    for (final mode in RadioTextCase.values)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          mode.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  items: [
                    for (final mode in RadioTextCase.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(
                          mode.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (selected) {
                    if (selected != null) onChanged(selected);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisplaySettingTile extends StatelessWidget {
  final String label;
  final PlayerDisplayField value;
  final ValueChanged<PlayerDisplayField> onChanged;

  const _DisplaySettingTile({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return _StaticSurface(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _tileInk,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Flexible(
              flex: 4,
              child: DropdownButtonHideUnderline(
                child: DropdownButton<PlayerDisplayField>(
                  value: value,
                  isDense: true,
                  isExpanded: true,
                  dropdownColor: const Color(0xFF303030),
                  borderRadius: _tileRadius,
                  icon: const Icon(
                    Icons.arrow_drop_down_rounded,
                    color: Colors.white54,
                  ),
                  style: const TextStyle(
                    color: _tileInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  selectedItemBuilder: (context) => [
                    for (final field in PlayerDisplayField.values)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          field.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  items: [
                    for (final field in PlayerDisplayField.values)
                      DropdownMenuItem(
                        value: field,
                        child: Text(
                          field.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (selected) {
                    if (selected != null) onChanged(selected);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? labelColor;
  final VoidCallback? onTap;
  final double height;
  final bool stacked;

  const _ActionTile({
    required this.label,
    this.icon,
    this.iconColor,
    this.labelColor,
    this.onTap,
    this.height = 40,
    this.stacked = false,
    this.fontSize,
    this.iconSize,
    this.padding,
  });

  final double? fontSize;
  final double? iconSize;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: SizedBox(
        height: height,
        child: stacked
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null)
                    Icon(icon, size: 19, color: iconColor ?? _tileInk),
                  if (icon != null) const SizedBox(height: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: labelColor ?? _tileInk,
                        fontSize: 11,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(
                      icon,
                      size: iconSize ?? 20,
                      color: iconColor ?? _tileInk,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: labelColor ?? _tileInk,
                        fontSize: fontSize ?? 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _StationTile extends StatelessWidget {
  final RadioStation station;
  final bool isOverride;
  final CustomStationsService customService;
  final Color accent;
  final Future<void> Function() onEdit;
  final VoidCallback onDelete;

  const _StationTile({
    required this.station,
    required this.isOverride,
    required this.customService,
    required this.accent,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: () => onEdit(),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Mib2StationLogo(
              cacheKey: station.stationUuid,
              faviconUrl: customService.effectiveFavicon(station),
              homepageUrl: station.homepage,
              streamUrl: station.urlResolved,
              customLogoBase64: customService.effectiveLogo(station),
              size: 40,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  customService.effectiveName(station),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _tileInk,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (isOverride) ...[
                      Icon(Icons.tune_rounded, size: 12, color: accent),
                      const SizedBox(width: 4),
                      Text(
                        'Modifizierter Sender',
                        style: TextStyle(
                          color: accent,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        station.urlResolved,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: _tileInkSoft, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Bearbeiten',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.edit_outlined,
              color: Colors.white54,
              size: 18,
            ),
            onPressed: () => onEdit(),
          ),
          IconButton(
            tooltip: isOverride ? 'Überschreibung entfernen' : 'Löschen',
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.delete_outline_rounded,
              color: Colors.redAccent,
              size: 18,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
