import 'ambient_colors.dart';
import 'favorites_page.dart';
import 'radio_station.dart';

/// Komplettes Export-/Import-Format für .radiomat-Dateien.
class RadiomatExport {
  static const int currentSchemaVersion = 4;

  final int schemaVersion;
  final AmbientColors ambientColors;
  final List<AmbientPreset> customPresets;
  final List<FavoritesPage> favoritesPages;
  final List<RadioStation> customStations;
  /// Überschreibungen bestehender Sender (Name, Logo) pro stationUuid.
  final List<RadioStation> stationOverrides;
  /// Aufgelöste Senderlogos als Base64 pro stationUuid.
  final Map<String, String> stationLogos;
  final String activeThemeId;
  final Map<String, dynamic> settings;

  const RadiomatExport({
    this.schemaVersion = currentSchemaVersion,
    required this.ambientColors,
    this.customPresets = const [],
    required this.favoritesPages,
    this.customStations = const [],
    this.stationOverrides = const [],
    this.stationLogos = const {},
    this.activeThemeId = 'mib2',
    this.settings = const {},
  });

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'ambientColors': ambientColors.toJson(),
      'customPresets': customPresets.map((p) => p.toJson()).toList(),
      'favoritesPages': favoritesPages.map((p) => p.toJson()).toList(),
      'customStations': customStations.map((s) => s.toJson()).toList(),
      'stationOverrides': stationOverrides.map((s) => s.toJson()).toList(),
      'stationLogos': stationLogos,
      'activeThemeId': activeThemeId,
      'settings': settings,
    };
  }

  factory RadiomatExport.fromJson(Map<String, dynamic> json) {
    return RadiomatExport(
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      ambientColors: json['ambientColors'] != null
          ? AmbientColors.fromJson(
              json['ambientColors'] as Map<String, dynamic>)
          : const AmbientColors(),
      customPresets: (json['customPresets'] as List<dynamic>?)
              ?.map((p) => AmbientPreset.fromJson(p as Map<String, dynamic>))
              .toList() ??
          const [],
      favoritesPages: (json['favoritesPages'] as List<dynamic>?)
              ?.map((p) => FavoritesPage.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [FavoritesPage()],
      customStations: (json['customStations'] as List<dynamic>?)
              ?.map((s) => RadioStation.fromJson(s as Map<String, dynamic>)
                  .copyWith(isCustom: true))
              .toList() ??
          const [],
      stationOverrides: (json['stationOverrides'] as List<dynamic>?)
              ?.map((s) => RadioStation.fromJson(s as Map<String, dynamic>)
                  .copyWith(isCustom: true))
              .toList() ??
          const [],
      stationLogos: {
        if (json['stationLogos'] is Map<String, dynamic>)
          for (final entry
              in (json['stationLogos'] as Map<String, dynamic>).entries)
            if (entry.value is String &&
                (entry.value as String).isNotEmpty)
              entry.key: entry.value as String,
      },
      activeThemeId: json['activeThemeId'] as String? ?? 'mib2',
      settings: json['settings'] as Map<String, dynamic>? ?? {},
    );
  }
}
