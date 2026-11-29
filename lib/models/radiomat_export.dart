import 'ambient_colors.dart';
import 'favorites_page.dart';

/// Komplettes Export-/Import-Format für .radiomat-Dateien.
class RadiomatExport {
  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final AmbientColors ambientColors;
  final List<FavoritesPage> favoritesPages;
  final String activeThemeId;
  final Map<String, dynamic> settings;

  const RadiomatExport({
    this.schemaVersion = currentSchemaVersion,
    required this.ambientColors,
    required this.favoritesPages,
    this.activeThemeId = 'mib2',
    this.settings = const {},
  });

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'ambientColors': ambientColors.toJson(),
      'favoritesPages': favoritesPages.map((p) => p.toJson()).toList(),
      'activeThemeId': activeThemeId,
      'settings': settings,
    };
  }

  factory RadiomatExport.fromJson(Map<String, dynamic> json) {
    return RadiomatExport(
      schemaVersion: json['schemaVersion'] as int? ?? currentSchemaVersion,
      ambientColors: json['ambientColors'] != null
          ? AmbientColors.fromJson(json['ambientColors'] as Map<String, dynamic>)
          : const AmbientColors(),
      favoritesPages: (json['favoritesPages'] as List<dynamic>?)
              ?.map((p) => FavoritesPage.fromJson(p as Map<String, dynamic>))
              .toList() ??
          [FavoritesPage()],
      activeThemeId: json['activeThemeId'] as String? ?? 'mib2',
      settings: json['settings'] as Map<String, dynamic>? ?? {},
    );
  }
}
