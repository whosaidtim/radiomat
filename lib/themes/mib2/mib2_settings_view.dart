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
import '../../services/settings_service.dart';
import 'mib2_custom_station_dialog.dart';
import 'mib2_station_logo.dart';

/// Helle, leicht eingefärbte Bedienflächen im Stil der Fahrzeug-Einstellungen.
const Color _tileBase = Color(0xFFF3F1ED);
const Color _tileInk = Color(0xFF151515);
const BorderRadius _tileRadius = BorderRadius.all(Radius.circular(6));

/// Mischt einen Hauch der Akzentfarbe in die helle Grundfläche.
Color _setupSurface(Color accent, {int tint = 14}) {
  return Color.alphaBlend(accent.withAlpha(tint), _tileBase);
}

/// Einzelne Einstellungs-Seite innerhalb des Setups.
enum _SettingsPage { root, colors, display, customStations, favorites, backup }

extension on _SettingsPage {
  String get title {
    switch (this) {
      case _SettingsPage.root:
        return 'Einstellungen';
      case _SettingsPage.colors:
        return 'Farben';
      case _SettingsPage.display:
        return 'Anzeigereihenfolge';
      case _SettingsPage.customStations:
        return 'Eigene Sender';
      case _SettingsPage.favorites:
        return 'Favoriten-Seiten';
      case _SettingsPage.backup:
        return 'Backup';
    }
  }
}

/// Einstellungsbereich im MIB2-Stil: zweispaltige Kachel-Übersicht wie im
/// Fahrzeug-Display, Unterseiten mit Pfad-Navigation ("Einstellungen › …").
class Mib2SettingsView extends StatefulWidget {
  final VoidCallback? onBack;

  const Mib2SettingsView({super.key, this.onBack});

  @override
  State<Mib2SettingsView> createState() => _Mib2SettingsViewState();
}

class _Mib2SettingsViewState extends State<Mib2SettingsView> {
  _SettingsPage _page = _SettingsPage.root;

  void _openPage(_SettingsPage page) {
    if (_page == page) return;
    setState(() => _page = page);
  }

  void _handleBack() {
    if (_page == _SettingsPage.root) {
      widget.onBack?.call();
    } else {
      setState(() => _page = _SettingsPage.root);
    }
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

    return Column(
      children: [
        _buildHeader(context, ambient.colors.primary),
        Expanded(
          child: AnimatedSwitcher(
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
                    begin: const Offset(0.035, 0),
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
              child: _buildCurrentPage(
                context,
                ambient,
                settings,
                customStations,
                favorites,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, Color primary) {
    final bool isRoot = _page == _SettingsPage.root;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isRoot)
                        const Text(
                          'Einstellungen',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      else ...[
                        _BreadcrumbLink(
                          label: 'Einstellungen',
                          color: primary,
                          onTap: () => _openPage(_SettingsPage.root),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            '›',
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 20,
                              height: 1,
                            ),
                          ),
                        ),
                        Text(
                          _page.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: isRoot
                    ? 'Zurück zum Player'
                    : 'Zurück zu Einstellungen',
                child: _PressableSurface(
                  onTap: _handleBack,
                  accentColor: primary,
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

  Widget _buildCurrentPage(
    BuildContext context,
    AmbientProvider ambient,
    SettingsService settings,
    CustomStationsService customStations,
    FavoritesService favorites,
  ) {
    switch (_page) {
      case _SettingsPage.root:
        return _buildRootPage(
          context,
          ambient,
          settings,
          customStations,
          favorites,
        );
      case _SettingsPage.colors:
        return _buildColorsPage(context, ambient);
      case _SettingsPage.display:
        return _buildDisplayPage(context, ambient, settings);
      case _SettingsPage.customStations:
        return _buildCustomStationsPage(context, ambient, customStations);
      case _SettingsPage.favorites:
        return _buildFavoritesPage(context, ambient, favorites);
      case _SettingsPage.backup:
        return _buildBackupPage(context, ambient);
    }
  }

  // ---------------------------------------------------------------------------
  // Übersicht (zweispaltig)
  // ---------------------------------------------------------------------------

  Widget _buildRootPage(
    BuildContext context,
    AmbientProvider ambient,
    SettingsService settings,
    CustomStationsService customStations,
    FavoritesService favorites,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool compact = constraints.maxWidth < 640;
        final double gap = compact ? 8 : 10;
        final double tileHeight = compact ? 52 : 64;
        final double horizontal = constraints.maxWidth < 600 ? 12 : 16;
        final Color primary = ambient.colors.primary;
        final int customCount =
            customStations.stations.length + customStations.overrides.length;

        Widget menuTile({
          required String label,
          String? subtitle,
          Widget? trailing,
          required VoidCallback onTap,
        }) {
          return _PressableSurface(
            onTap: onTap,
            accentColor: primary,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 16,
              vertical: compact ? 6 : 8,
            ),
            borderRadius: _tileRadius,
            child: SizedBox(
              height: tileHeight,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _tileInk,
                            fontSize: compact ? 14 : 19,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.black.withAlpha(120),
                              fontSize: compact ? 10 : 12,
                              height: 1.2,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!compact && trailing != null) ...[
                    const SizedBox(width: 8),
                    trailing,
                  ],
                  if (!compact) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: Colors.black38,
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        TextStyle valueStyle() => TextStyle(
          color: Colors.black.withAlpha(110),
          fontSize: compact ? 11 : 13,
          fontWeight: FontWeight.w500,
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            compact ? 12 : 16,
            horizontal,
            24,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: menuTile(
                      label: 'Farben',
                      trailing: _ColorDots(
                        primary: ambient.colors.primary,
                        accent: ambient.colors.accent,
                      ),
                      onTap: () => _openPage(_SettingsPage.colors),
                    ),
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: menuTile(
                      label: 'Anzeigereihenfolge',
                      subtitle:
                          '${settings.displayConfig.mainLine.label} · '
                          '${settings.displayConfig.subLine1.label} · '
                          '${settings.displayConfig.subLine2.label}',
                      onTap: () => _openPage(_SettingsPage.display),
                    ),
                  ),
                ],
              ),
              SizedBox(height: gap),
              Row(
                children: [
                  Expanded(
                    child: menuTile(
                      label: 'Eigene Sender',
                      trailing: Text(
                        customCount == 0 ? 'Keine' : '$customCount Sender',
                        style: valueStyle(),
                      ),
                      onTap: () => _openPage(_SettingsPage.customStations),
                    ),
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: menuTile(
                      label: 'Favoriten-Seiten',
                      trailing: Text(
                        '${favorites.pageCount} Seiten',
                        style: valueStyle(),
                      ),
                      onTap: () => _openPage(_SettingsPage.favorites),
                    ),
                  ),
                ],
              ),
              SizedBox(height: gap),
              menuTile(
                label: 'Backup',
                trailing: Text('Import / Export', style: valueStyle()),
                onTap: () => _openPage(_SettingsPage.backup),
              ),
            ],
          ),
        );
      },
    );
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
          accentColor: colors.primary,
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
          accentColor: colors.primary,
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
          accentColor: colors.primary,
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
                accentColor: colors.primary,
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
                  accentColor: colors.primary,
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
          accentColor: ambient.colors.primary,
        ),
        const SizedBox(height: 8),
        _DisplaySettingTile(
          label: 'Unterzeile 1 (fett)',
          value: cfg.subLine1,
          onChanged: settings.setSubLine1,
          accentColor: ambient.colors.primary,
        ),
        const SizedBox(height: 8),
        _DisplaySettingTile(
          label: 'Unterzeile 2 (dezent)',
          value: cfg.subLine2,
          onChanged: settings.setSubLine2,
          accentColor: ambient.colors.primary,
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
          accentColor: primary,
          onTap: () async {
            final created = await showCustomStationDialog(
              context,
              accentColor: primary,
            );
            if (created != null) {
              await customService.addStation(created);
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
              primary: primary,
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
                }
              },
              onDelete: () => entry.$2
                  ? customService.removeOverride(entry.$1.stationUuid)
                  : customService.removeStation(entry.$1.stationUuid),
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
                    accentColor: primary,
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
                    accentColor: primary,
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
                                color: Colors.black.withAlpha(110),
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
                    accentColor: primary,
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
          iconColor: Colors.red.shade700,
          labelColor: Colors.red.shade700,
          accentColor: primary,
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
                accentColor: primary,
                height: 46,
                onTap: () => _export(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionTile(
                label: 'Importieren',
                icon: Icons.download_rounded,
                accentColor: primary,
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
      settings: {'displayConfig': settings.displayConfig.toJson()},
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Konfiguration erfolgreich exportiert'
                : 'Export abgebrochen',
          ),
        ),
      );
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
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Konfiguration erfolgreich importiert'),
            ),
          );
        }
      } catch (e) {
        debugPrint('Import-Anwendungsfehler: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Import fehlgeschlagen: $e'),
              backgroundColor: Colors.redAccent,
              duration: const Duration(seconds: 4),
            ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Alle Favoriten gelöscht'),
            duration: Duration(seconds: 2),
          ),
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

/// Helle Bedienfläche mit Hover-, Druck- und Klick-Animation
/// (kurzes Einsinken, Farb-Flash und Akzentlinie am unteren Rand).
class _PressableSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color accentColor;
  final Color? borderColor;
  final double borderWidth;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  const _PressableSurface({
    required this.child,
    required this.onTap,
    required this.accentColor,
    this.borderColor,
    this.borderWidth = 1,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = _tileRadius,
  });

  @override
  State<_PressableSurface> createState() => _PressableSurfaceState();
}

class _PressableSurfaceState extends State<_PressableSurface>
    with SingleTickerProviderStateMixin {
  bool _hovering = false;
  bool _pressed = false;
  bool _tapPending = false;
  late final AnimationController _sweep;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.onTap == null || _tapPending) return;
    _tapPending = true;
    _sweep.forward(from: 0);
    final callback = widget.onTap!;
    await Future<void>.delayed(const Duration(milliseconds: 110));
    if (!mounted) return;
    callback();
    _tapPending = false;
    if (mounted) {
      _sweep.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    final int tint = !enabled
        ? 0
        : _pressed
        ? 52
        : _hovering
        ? 32
        : 18;
    final Color surface = Color.alphaBlend(
      widget.accentColor.withAlpha(tint),
      _tileBase,
    );
    final Color surfaceTop = Color.alphaBlend(
      Colors.white.withAlpha(
        !enabled
            ? 24
            : _pressed
            ? 30
            : 110,
      ),
      surface,
    );
    final Color border = !enabled
        ? Colors.transparent
        : widget.borderColor ??
              widget.accentColor.withAlpha(
                _pressed
                    ? 120
                    : _hovering
                    ? 70
                    : 34,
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
          scale: _pressed ? 0.972 : 1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [surfaceTop, surface],
              ),
              borderRadius: widget.borderRadius,
              border: Border.all(color: border, width: widget.borderWidth),
              boxShadow: _hovering && enabled
                  ? [
                      BoxShadow(
                        color: Colors.black.withAlpha(55),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                      BoxShadow(
                        color: widget.accentColor.withAlpha(34),
                        blurRadius: 18,
                      ),
                    ]
                  : const [],
            ),
            child: ClipRRect(
              borderRadius: widget.borderRadius,
              child: Stack(
                children: [
                  Padding(
                    padding: widget.padding,
                    child: Opacity(
                      opacity: enabled ? 1 : 0.45,
                      child: widget.child,
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: AnimatedBuilder(
                      animation: _sweep,
                      builder: (context, _) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: _sweep.value,
                          child: Container(color: widget.accentColor),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BreadcrumbLink extends StatefulWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _BreadcrumbLink({
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  State<_BreadcrumbLink> createState() => _BreadcrumbLinkState();
}

class _BreadcrumbLinkState extends State<_BreadcrumbLink>
    with SingleTickerProviderStateMixin {
  late final AnimationController _underline;

  @override
  void initState() {
    super.initState();
    _underline = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
  }

  @override
  void dispose() {
    _underline.dispose();
    super.dispose();
  }

  void _setHovering(bool hovering) {
    if (hovering) {
      _underline.forward();
    } else {
      _underline.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHovering(true),
      onExit: (_) => _setHovering(false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: IntrinsicWidth(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      color: widget.color,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 1,
                  child: AnimatedBuilder(
                    animation: _underline,
                    builder: (context, _) {
                      final value = Curves.easeOutCubic.transform(
                        _underline.value,
                      );
                      return Opacity(
                        opacity: value * 0.55,
                        child: Transform.scale(
                          scaleX: value,
                          alignment: Alignment.centerLeft,
                          child: ColoredBox(color: widget.color),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ruhige, leicht eingefärbte Fläche ohne Interaktion (z. B. Werte-Zeilen).
class _StaticSurface extends StatelessWidget {
  final Widget child;
  final Color accentColor;
  final EdgeInsetsGeometry padding;

  const _StaticSurface({
    required this.child,
    required this.accentColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final Color surface = _setupSurface(accentColor, tint: 16);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(Colors.white.withAlpha(110), surface),
            surface,
          ],
        ),
        borderRadius: _tileRadius,
        border: Border.all(color: accentColor.withAlpha(34)),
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
        Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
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
        border: Border.all(color: Colors.black.withAlpha(40)),
      ),
    );
  }
}

class _ColorDots extends StatelessWidget {
  final Color primary;
  final Color accent;

  const _ColorDots({required this.primary, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ColorDot(color: primary, size: 16),
        const SizedBox(width: 4),
        _ColorDot(color: accent, size: 12),
      ],
    );
  }
}

class _ColorSettingTile extends StatelessWidget {
  final String label;
  final Color color;
  final Color accentColor;
  final VoidCallback onTap;

  const _ColorSettingTile({
    required this.label,
    required this.color,
    required this.accentColor,
    required this.onTap,
  });

  String get _hex =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      accentColor: accentColor,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.black.withAlpha(46)),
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
              color: Colors.black.withAlpha(120),
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.colorize_rounded, size: 18, color: Colors.black45),
        ],
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  final AmbientPreset preset;
  final bool isActive;
  final Color accentColor;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _PresetTile({
    required this.preset,
    required this.isActive,
    required this.accentColor,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      accentColor: accentColor,
      borderColor: isActive ? accentColor : accentColor.withAlpha(40),
      borderWidth: 2,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ColorDot(color: preset.primary, size: 13),
          const SizedBox(width: 3),
          _ColorDot(color: preset.accent, size: 9),
          const SizedBox(width: 7),
          Text(
            preset.name,
            style: TextStyle(
              color: _tileInk,
              fontSize: 12,
              fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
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
                color: Colors.black45,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DisplaySettingTile extends StatelessWidget {
  final String label;
  final PlayerDisplayField value;
  final ValueChanged<PlayerDisplayField> onChanged;
  final Color accentColor;

  const _DisplaySettingTile({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return _StaticSurface(
      accentColor: accentColor,
      padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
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
                fontSize: 14,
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
                dropdownColor: _setupSurface(accentColor, tint: 10),
                borderRadius: BorderRadius.circular(6),
                icon: const Icon(
                  Icons.arrow_drop_down_rounded,
                  color: Colors.black54,
                ),
                style: const TextStyle(
                  color: _tileInk,
                  fontSize: 13,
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
    );
  }
}

class _ActionTile extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? labelColor;
  final VoidCallback? onTap;
  final Color accentColor;
  final double height;
  final bool stacked;

  const _ActionTile({
    required this.label,
    required this.accentColor,
    this.icon,
    this.iconColor,
    this.labelColor,
    this.onTap,
    this.height = 40,
    this.stacked = false,
  });

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: onTap,
      accentColor: accentColor,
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
                    Icon(icon, size: 20, color: iconColor ?? _tileInk),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: labelColor ?? _tileInk,
                        fontSize: 14,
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
  final Color primary;
  final Color accent;
  final Future<void> Function() onEdit;
  final VoidCallback onDelete;

  const _StationTile({
    required this.station,
    required this.isOverride,
    required this.customService,
    required this.primary,
    required this.accent,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return _PressableSurface(
      onTap: () => onEdit(),
      accentColor: primary,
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
                        style: TextStyle(
                          color: Colors.black.withAlpha(120),
                          fontSize: 11,
                        ),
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
              color: Colors.black54,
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
