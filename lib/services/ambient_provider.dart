import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ambient_colors.dart';

/// Globaler Provider für die Ambientebeleuchtungs-Farben.
/// Themenübergreifend – wirkt sich auf jedes aktive Theme aus.
class AmbientProvider extends ChangeNotifier {
  static const String _prefsKeyPrimary = 'radiomat_ambient_primary';
  static const String _prefsKeyAccent = 'radiomat_ambient_accent';

  AmbientColors _colors = const AmbientColors();

  AmbientColors get colors => _colors;

  AmbientProvider() {
    _load();
  }

  /// Setzt die Hauptfarbe (Farbe 1).
  Future<void> setPrimary(Color color) async {
    _colors = _colors.copyWith(primary: color);
    await _save();
    notifyListeners();
  }

  /// Setzt die Akzentfarbe (Farbe 2).
  Future<void> setAccent(Color color) async {
    _colors = _colors.copyWith(accent: color);
    await _save();
    notifyListeners();
  }

  /// Setzt beide Farben gleichzeitig (z. B. für Presets).
  Future<void> setColors(AmbientColors colors) async {
    _colors = colors;
    await _save();
    notifyListeners();
  }

  /// Wendet ein Preset an.
  Future<void> applyPreset(AmbientPreset preset) async {
    _colors = AmbientColors(primary: preset.primary, accent: preset.accent);
    await _save();
    notifyListeners();
  }

  /// Importiert Farben aus Export-Daten.
  Future<void> importColors(AmbientColors colors) async {
    _colors = colors;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsKeyPrimary, _colors.primary.toARGB32());
      await prefs.setInt(_prefsKeyAccent, _colors.accent.toARGB32());
    } catch (e) {
      debugPrint('Ambient-Speicherfehler: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final primary = prefs.getInt(_prefsKeyPrimary);
      final accent = prefs.getInt(_prefsKeyAccent);
      if (primary != null || accent != null) {
        _colors = AmbientColors(
          primary: primary != null ? Color(primary) : _colors.primary,
          accent: accent != null ? Color(accent) : _colors.accent,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Ambient-Ladefehler: $e');
    }
  }
}
