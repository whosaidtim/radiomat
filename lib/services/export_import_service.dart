import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';

import '../models/radiomat_export.dart';
import '../models/ambient_colors.dart';
import '../models/favorites_page.dart';
import '../models/radio_station.dart';
import 'ambient_provider.dart';
import 'custom_stations_service.dart';
import 'favorites_service.dart';
import 'logo_cache_service.dart';
import 'settings_service.dart';
import 'file_writer_stub.dart' if (dart.library.io) 'file_writer_io.dart';
export 'file_writer_stub.dart'
    if (dart.library.io) 'file_writer_io.dart'
    show executableArguments;
import '../themes/theme_registry.dart';

/// Service für den Export und Import von .radiomat-Dateien.
class ExportImportService {
  /// Exportiert die aktuelle Konfiguration als .radiomat-JSON-String.
  static String exportToJson({
    required AmbientColors ambientColors,
    List<AmbientPreset> customPresets = const [],
    required List<FavoritesPage> favoritesPages,
    List<RadioStation> customStations = const [],
    List<RadioStation> stationOverrides = const [],
    Map<String, String> stationLogos = const {},
    String activeThemeId = 'mib2',
    Map<String, dynamic> settings = const {},
  }) {
    final export = RadiomatExport(
      ambientColors: ambientColors,
      customPresets: customPresets,
      favoritesPages: favoritesPages,
      customStations: customStations,
      stationOverrides: stationOverrides,
      stationLogos: stationLogos,
      activeThemeId: activeThemeId,
      settings: settings,
    );
    const encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(export.toJson());
  }

  /// Parst einen .radiomat-JSON-String.
  static RadiomatExport? parseImport(String jsonString) {
    try {
      final data = json.decode(jsonString) as Map<String, dynamic>;
      return RadiomatExport.fromJson(data);
    } catch (e) {
      debugPrint('Import-Fehler: $e');
      return null;
    }
  }

  /// Speichert die Exportdaten als .radiomat-Datei über den File-Picker.
  static Future<bool> exportToFile({
    required AmbientColors ambientColors,
    List<AmbientPreset> customPresets = const [],
    required List<FavoritesPage> favoritesPages,
    List<RadioStation> customStations = const [],
    List<RadioStation> stationOverrides = const [],
    Map<String, String> stationLogos = const {},
    String activeThemeId = 'mib2',
    Map<String, dynamic> settings = const {},
  }) async {
    final jsonStr = exportToJson(
      ambientColors: ambientColors,
      customPresets: customPresets,
      favoritesPages: favoritesPages,
      customStations: customStations,
      stationOverrides: stationOverrides,
      stationLogos: stationLogos,
      activeThemeId: activeThemeId,
      settings: settings,
    );
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));

    try {
      final result = await FilePicker.platform.saveFile(
        dialogTitle: 'Radiomat-Konfiguration exportieren',
        fileName: 'radiomat_config.radiomat',
        type: FileType.any,
        bytes: bytes,
      );
      if (result != null) {
        await writeFileBytes(result, bytes);
      }
      return result != null;
    } catch (e) {
      debugPrint('Export-Fehler: $e');
      return false;
    }
  }

  /// Lädt eine .radiomat-Datei über den File-Picker und gibt die
  /// geparsten Daten zurück.
  static Future<RadiomatExport?> importFromFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        dialogTitle: 'Radiomat-Konfiguration importieren',
        type: FileType.any,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final fileName = result.files.first.name;
        if (!fileName.toLowerCase().endsWith('.radiomat')) {
          debugPrint('Import-Fehler: Datei hat keine .radiomat-Endung');
          return null;
        }
        final bytes = result.files.first.bytes;
        if (bytes != null) {
          final jsonStr = utf8.decode(bytes);
          return parseImport(jsonStr);
        }
      }
    } catch (e) {
      debugPrint('Import-Fehler: $e');
    }
    return null;
  }

  /// Findet eine .radiomat-Datei in den Startargumenten (Linux-Handler).
  static String? backupPathFromArguments(List<String> args) {
    for (final arg in args) {
      if (arg.toLowerCase().endsWith('.radiomat')) return arg;
    }
    return null;
  }

  /// Lädt eine .radiomat-Datei von einem lokalen Pfad (z. B. per
  /// Intent geöffnet) und gibt die geparsten Daten zurück.
  static Future<RadiomatExport?> loadBackupFile(String path) async {
    final raw = await readTextFile(path);
    if (raw == null || raw.trim().isEmpty) return null;
    return parseImport(raw);
  }

  /// Wendet importierte Daten auf alle Services an.
  static Future<void> applyImport(
    RadiomatExport data,
    AmbientProvider ambientProvider,
    FavoritesService favoritesService, {
    CustomStationsService? customStationsService,
    LogoCacheService? logoCacheService,
    SettingsService? settingsService,
  }) async {
    await ambientProvider.importData(data.ambientColors, data.customPresets);
    await favoritesService.importPages(data.favoritesPages);
    if (customStationsService != null) {
      await customStationsService.importStations(data.customStations);
      await customStationsService.importOverrides(data.stationOverrides);
    }
    if (logoCacheService != null) {
      await logoCacheService.importLogos(data.stationLogos);
    }
    if (settingsService != null &&
        data.settings['displayConfig'] is Map<String, dynamic>) {
      await settingsService.importDisplayConfig(
        PlayerDisplayConfig.fromJson(
          data.settings['displayConfig'] as Map<String, dynamic>,
        ),
      );
    }
    if (settingsService != null) {
      final showBar = data.settings['showPlayerBar'];
      if (showBar is bool) {
        await settingsService.setShowPlayerBar(showBar);
      }
      final seconds = data.settings['sleepTimerSeconds'];
      final legacyMinutes = data.settings['sleepTimerMinutes'];
      if (seconds is int) {
        await settingsService.setSleepTimerSeconds(seconds);
      } else if (legacyMinutes is int) {
        // Alte Backups speicherten die Dauer in Minuten.
        await settingsService.setSleepTimerSeconds(legacyMinutes * 60);
      }
    }
    if (settingsService != null &&
        ThemeRegistry.get(data.activeThemeId) != null) {
      await settingsService.setActiveTheme(data.activeThemeId);
    }
  }
}
