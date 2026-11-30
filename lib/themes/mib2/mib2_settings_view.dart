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

/// Einstellungsseite mit Ambientebeleuchtungs-Farben, Presets,
/// Color-Picker und Export/Import.
class Mib2SettingsView extends StatelessWidget {
  final VoidCallback? onBack;

  const Mib2SettingsView({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    final ambient = context.watch<AmbientProvider>();

    return Column(
      children: [
        // Kopfzeile
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Einstellungen',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.arrow_back,
                    color: ambient.colors.primary),
                onPressed: onBack,
              ),
            ],
          ),
        ),
        Container(
          height: 2,
          color: ambient.colors.primary,
        ),

        // Inhalt
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Ambientebeleuchtung
              const Text(
                'Ambientebeleuchtung',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),

              // Farbe 1
              _ColorRow(
                label: 'Farbe 1 (Hauptfarbe)',
                color: ambient.colors.primary,
                onColorChanged: (c) => ambient.setPrimary(c),
              ),
              const SizedBox(height: 8),

              // Farbe 2
              _ColorRow(
                label: 'Farbe 2 (Akzentfarbe)',
                color: ambient.colors.accent,
                onColorChanged: (c) => ambient.setAccent(c),
              ),
              const SizedBox(height: 16),

              // Presets
              Row(
                children: [
                  const Text(
                    'Presets',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _showSavePresetDialog(context, ambient),
                    icon: Icon(Icons.add_rounded,
                        size: 18, color: ambient.colors.primary),
                    label: Text(
                      'Aktuelle Farben speichern',
                      style: TextStyle(
                        color: ambient.colors.primary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ambientPresets.map((preset) {
                  final isActive =
                      ambient.colors.primary.toARGB32() ==
                              preset.primary.toARGB32() &&
                          ambient.colors.accent.toARGB32() ==
                              preset.accent.toARGB32();
                  return _PresetChip(
                    preset: preset,
                    isActive: isActive,
                    onTap: () => ambient.applyPreset(preset),
                  );
                }).toList(),
              ),

              if (ambient.customPresets.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  'Eigene Presets',
                  style: TextStyle(
                    color: Colors.grey.shade400,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(ambient.customPresets.length, (idx) {
                    final preset = ambient.customPresets[idx];
                    final isActive =
                        ambient.colors.primary.toARGB32() ==
                                preset.primary.toARGB32() &&
                            ambient.colors.accent.toARGB32() ==
                                preset.accent.toARGB32();
                    return _PresetChip(
                      preset: preset,
                      isActive: isActive,
                      onTap: () => ambient.applyPreset(preset),
                      onDelete: () => ambient.removeCustomPreset(idx),
                    );
                  }),
                ),
              ],

              const SizedBox(height: 24),
              Divider(color: ambient.colors.primary.withAlpha(64)),
              const SizedBox(height: 16),

              // Player-Anzeige (frei konfigurierbare Header-Felder)
              const Text(
                'Player-Anzeige',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Consumer<SettingsService>(
                builder: (context, settings, _) {
                  final cfg = settings.displayConfig;
                  return Column(
                    children: [
                      _DisplayFieldRow(
                        label: 'Hauptzeile (groß)',
                        value: cfg.mainLine,
                        accentColor: ambient.colors.primary,
                        onChanged: settings.setMainLine,
                      ),
                      const SizedBox(height: 6),
                      _DisplayFieldRow(
                        label: 'Unterzeile 1 (fett)',
                        value: cfg.subLine1,
                        accentColor: ambient.colors.primary,
                        onChanged: settings.setSubLine1,
                      ),
                      const SizedBox(height: 6),
                      _DisplayFieldRow(
                        label: 'Unterzeile 2 (dezent)',
                        value: cfg.subLine2,
                        accentColor: ambient.colors.primary,
                        onChanged: settings.setSubLine2,
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),
              Divider(color: ambient.colors.primary.withAlpha(64)),
              const SizedBox(height: 16),

              // Eigene Sender verwalten
              Consumer<CustomStationsService>(
                builder: (context, customService, _) {
                  final entries = <(RadioStation, bool)>[
                    for (final station in customService.stations)
                      (station, false),
                    for (final station in customService.overrides)
                      (station, true),
                  ];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Eigene Sender',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () async {
                              final created = await showCustomStationDialog(
                                context,
                                accentColor: ambient.colors.primary,
                              );
                              if (created != null) {
                                await customService.addStation(created);
                              }
                            },
                            icon: Icon(Icons.add_rounded,
                                size: 18, color: ambient.colors.primary),
                            label: Text(
                              'Sender hinzufügen',
                              style: TextStyle(
                                color: ambient.colors.primary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (entries.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            'Noch keine eigenen Sender angelegt.',
                            style: TextStyle(
                              color: Colors.grey.shade500,
                              fontSize: 13,
                            ),
                          ),
                        )
                      else
                        ...entries.map((entry) {
                          final (station, isOverride) = entry;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: Mib2StationLogo(
                                cacheKey: station.stationUuid,
                                faviconUrl:
                                    customService.effectiveFavicon(station),
                                homepageUrl: station.homepage,
                                streamUrl: station.urlResolved,
                                customLogoBase64:
                                    customService.effectiveLogo(station),
                                size: 36,
                              ),
                            ),
                            title: Text(
                              customService.effectiveName(station),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 14),
                            ),
                            subtitle: Row(
                              children: [
                                if (isOverride) ...[
                                  Icon(Icons.tune_rounded,
                                      size: 12, color: ambient.colors.accent),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Modifizierter Sender',
                                    style: TextStyle(
                                      color: ambient.colors.accent,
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
                                        color: Colors.grey.shade500,
                                        fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined,
                                      color: Colors.white70, size: 18),
                                  onPressed: () async {
                                    final updated =
                                        await showCustomStationDialog(
                                      context,
                                      accentColor: ambient.colors.primary,
                                      existing: station,
                                    );
                                    if (updated != null) {
                                      if (isOverride) {
                                        await customService
                                            .setOverride(updated);
                                      } else {
                                        await customService
                                            .updateStation(updated);
                                      }
                                    }
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.redAccent, size: 18),
                                  tooltip: isOverride
                                      ? 'Überschreibung entfernen'
                                      : 'Löschen',
                                  onPressed: () => isOverride
                                      ? customService
                                          .removeOverride(station.stationUuid)
                                      : customService.removeStation(
                                          station.stationUuid),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),
              Divider(color: ambient.colors.primary.withAlpha(64)),
              const SizedBox(height: 16),

              // Favoriten-Seiten verwalten
              const Text(
                'Favoriten-Seiten',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Consumer<FavoritesService>(
                builder: (context, fav, _) {
                  final hasFavorites =
                      fav.pages.any((p) => p.slots.any((s) => s.isNotEmpty));
                  return Row(
                    children: [
                      Text(
                        '${fav.pageCount} Seiten',
                        style: const TextStyle(
                            color: Colors.white, fontSize: 14),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline,
                            color: Colors.red),
                        onPressed: fav.pageCount > 1
                            ? () => fav.removeLastPage()
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_forever,
                            color: Colors.redAccent),
                        tooltip: 'Alle Favoriten löschen',
                        onPressed: hasFavorites
                            ? () => _showClearFavoritesDialog(context, fav)
                            : null,
                      ),
                      IconButton(
                        icon: Icon(Icons.add_circle_outline,
                            color: ambient.colors.primary),
                        onPressed: fav.pageCount < FavoritesService.maxPages
                            ? () => fav.addPage()
                            : null,
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),
              Divider(color: ambient.colors.primary.withAlpha(64)),
              const SizedBox(height: 16),

              // Export / Import
              const Text(
                'Konfiguration',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Exportieren (.radiomat)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ambient.colors.primary,
                        side: BorderSide(color: ambient.colors.primary),
                      ),
                      onPressed: () => _export(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.download),
                      label: const Text('Importieren'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: ambient.colors.accent,
                        side: BorderSide(color: ambient.colors.accent),
                      ),
                      onPressed: () => _import(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showSavePresetDialog(
      BuildContext context, AmbientProvider ambient) async {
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
          content: Text(success
              ? 'Konfiguration erfolgreich exportiert'
              : 'Export abgebrochen'),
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

  /// Bestätigungsdialog zum Löschen aller Favoriten-Slots auf allen Seiten.
  /// (Ersetzt das frühere direkte Löschen über das „x“ auf den Kacheln.)
  Future<void> _showClearFavoritesDialog(
      BuildContext context, FavoritesService fav) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: const Text(
          'Alle Favoriten löschen',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Wirklich alle gespeicherten Favoriten auf allen Seiten löschen?\nDies lässt sich nicht rückgängig machen.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Löschen',
              style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  fontSize: 14),
            ),
          ),
        ],
      ),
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

class _DisplayFieldRow extends StatelessWidget {
  final String label;
  final PlayerDisplayField value;
  final Color accentColor;
  final ValueChanged<PlayerDisplayField> onChanged;

  const _DisplayFieldRow({
    required this.label,
    required this.value,
    required this.accentColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
        DropdownButton<PlayerDisplayField>(
          value: value,
          dropdownColor: const Color(0xFF2A2A2A),
          underline: Container(height: 1, color: accentColor.withAlpha(150)),
          style: const TextStyle(color: Colors.white, fontSize: 13),
          items: PlayerDisplayField.values.map((field) {
            return DropdownMenuItem(
              value: field,
              child: Text(field.label),
            );
          }).toList(),
          onChanged: (selected) {
            if (selected != null) onChanged(selected);
          },
        ),
      ],
    );
  }
}

class _ColorRow extends StatelessWidget {
  final String label;
  final Color color;
  final ValueChanged<Color> onColorChanged;

  const _ColorRow({
    required this.label,
    required this.color,
    required this.onColorChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: () => _showColorPicker(context),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white24),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
        // Hex-Anzeige
        Text(
          '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 12,
            fontFamily: 'monospace',
          ),
        ),
        IconButton(
          icon: const Icon(Icons.colorize, color: Colors.white54, size: 20),
          onPressed: () => _showColorPicker(context),
        ),
      ],
    );
  }

  void _showColorPicker(BuildContext context) {
    Color pickedColor = color;
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A2A2A),
          title: Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 16)),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: color,
              onColorChanged: (c) => pickedColor = c,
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
              onPressed: () {
                onColorChanged(pickedColor);
                Navigator.pop(ctx);
              },
              child: const Text('Übernehmen'),
            ),
          ],
        );
      },
    );
  }
}

class _PresetChip extends StatelessWidget {
  final AmbientPreset preset;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const _PresetChip({
    required this.preset,
    required this.isActive,
    required this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isActive
              ? preset.primary.withAlpha(50)
              : const Color(0xFF333333),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? preset.primary : Colors.grey.shade700,
            width: isActive ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: preset.primary,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: preset.accent,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              preset.name,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.grey.shade400,
                fontSize: 12,
              ),
            ),
            if (onDelete != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onDelete,
                child: Icon(
                  Icons.close_rounded,
                  size: 14,
                  color: Colors.grey.shade400,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
