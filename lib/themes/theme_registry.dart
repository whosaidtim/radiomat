import 'radiomat_theme.dart';
import 'mib2/mib2_theme.dart';

/// Registry für alle verfügbaren Themes.
/// Neue Themes werden hier registriert.
class ThemeRegistry {
  static final Map<String, RadiomatTheme> _themes = {};

  static void _ensureInitialized() {
    if (_themes.isEmpty) {
      register(Mib2Theme());
    }
  }

  /// Registriert ein Theme.
  static void register(RadiomatTheme theme) {
    _themes[theme.id] = theme;
  }

  /// Gibt ein Theme anhand der ID zurück.
  static RadiomatTheme? get(String id) {
    _ensureInitialized();
    return _themes[id];
  }

  /// Standard-Theme.
  static RadiomatTheme get defaultTheme {
    _ensureInitialized();
    return _themes['mib2']!;
  }

  /// Alle verfügbaren Themes.
  static List<RadiomatTheme> get all {
    _ensureInitialized();
    return _themes.values.toList();
  }

  /// Alle Theme-IDs.
  static List<String> get ids {
    _ensureInitialized();
    return _themes.keys.toList();
  }
}
