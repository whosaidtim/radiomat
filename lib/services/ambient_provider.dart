import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/ambient_colors.dart';

/// Globaler Provider für die Ambientebeleuchtungs-Farben und Custom-Presets.
/// Themenübergreifend – wirkt sich auf jedes aktive Theme aus.
class AmbientProvider extends ChangeNotifier {
  static const String _prefsKeyPrimary = 'radiomat_ambient_primary';
  static const String _prefsKeyAccent = 'radiomat_ambient_accent';
  static const String _prefsKeyCustomPresets =
      'radiomat_ambient_custom_presets';

  AmbientColors _colors = const AmbientColors();
  List<AmbientPreset> _customPresets = [];

  AmbientColors get colors => _colors;
  List<AmbientPreset> get customPresets => List.unmodifiable(_customPresets);

  AmbientProvider() {
    _load();
  }

  /// Setzt die Hauptfarbe (Farbe 1).
  Future<void> setPrimary(Color color) async {
    _colors = _colors.copyWith(primary: color);
    await _saveColors();
    notifyListeners();
  }

  /// Setzt die Akzentfarbe (Farbe 2).
  Future<void> setAccent(Color color) async {
    _colors = _colors.copyWith(accent: color);
    await _saveColors();
    notifyListeners();
  }

  /// Setzt beide Farben gleichzeitig (z. B. für Presets).
  Future<void> setColors(AmbientColors colors) async {
    _colors = colors;
    await _saveColors();
    notifyListeners();
  }

  /// Wendet ein Preset an.
  Future<void> applyPreset(AmbientPreset preset) async {
    _colors = AmbientColors(primary: preset.primary, accent: preset.accent);
    await _saveColors();
    notifyListeners();
  }

  /// Speichert die aktuelle Farbkombination als benutzerdefiniertes Preset.
  Future<void> addCustomPreset(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final newPreset = AmbientPreset(
      name: trimmed,
      primary: _colors.primary,
      accent: _colors.accent,
      isCustom: true,
    );

    // Bestehendes Preset mit gleichem Namen ersetzen oder anhängen
    final existingIdx = _customPresets
        .indexWhere((p) => p.name.toLowerCase() == trimmed.toLowerCase());
    if (existingIdx >= 0) {
      _customPresets[existingIdx] = newPreset;
    } else {
      _customPresets.add(newPreset);
    }
    await _saveCustomPresets();
    notifyListeners();
  }

  /// Entfernt ein benutzerdefiniertes Preset.
  Future<void> removeCustomPreset(int index) async {
    if (index < 0 || index >= _customPresets.length) return;
    _customPresets.removeAt(index);
    await _saveCustomPresets();
    notifyListeners();
  }

  /// Importiert Farben und Custom-Presets aus Export-Daten.
  Future<void> importData(
    AmbientColors colors,
    List<AmbientPreset> customPresets,
  ) async {
    _colors = colors;
    _customPresets = List<AmbientPreset>.from(customPresets);
    await _saveColors();
    await _saveCustomPresets();
    notifyListeners();
  }

  Future<void> _saveColors() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefsKeyPrimary, _colors.primary.toARGB32());
      await prefs.setInt(_prefsKeyAccent, _colors.accent.toARGB32());
    } catch (e) {
      debugPrint('Ambient-Speicherfehler: $e');
    }
  }

  Future<void> _saveCustomPresets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded =
          json.encode(_customPresets.map((p) => p.toJson()).toList());
      await prefs.setString(_prefsKeyCustomPresets, encoded);
    } catch (e) {
      debugPrint('Custom-Preset-Speicherfehler: $e');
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
      }
      final rawPresets = prefs.getString(_prefsKeyCustomPresets);
      if (rawPresets != null) {
        final list = json.decode(rawPresets) as List<dynamic>;
        _customPresets = list
            .map((e) => AmbientPreset.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Ambient-Ladefehler: $e');
    }
  }
}
