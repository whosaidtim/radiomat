import 'radiomat_theme.dart';
import 'mib2/mib2_theme.dart';
import 'rcd510/rcd510_theme.dart';
import 'rns315/rns315_theme.dart';

/// Registry für alle verfügbaren Themes.
/// Neue Themes werden hier registriert.
class ThemeRegistry {
  static final Map<String, RadiomatTheme> _themes = {};

  static void _ensureInitialized() {
    if (_themes.isEmpty) {
      register(Mib2Theme());
      register(Rns315Theme());
      register(Rcd510Theme());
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

  /// Liefert das Theme zur ID oder das Standard-Theme, falls die ID
  /// unbekannt ist (z. B. nach einem Import aus einer neueren Version).
  static RadiomatTheme resolve(String? id) {
    _ensureInitialized();
    if (id == null) return defaultTheme;
    return _themes[id] ?? defaultTheme;
  }
}
