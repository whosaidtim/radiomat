import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wählbare Felder für den Player-Header.
enum PlayerDisplayField {
  stationName,
  title,
  artist,
  country,
  none,
}

extension PlayerDisplayFieldLabel on PlayerDisplayField {
  String get label {
    switch (this) {
      case PlayerDisplayField.stationName:
        return 'Sendername';
      case PlayerDisplayField.title:
        return 'Titel';
      case PlayerDisplayField.artist:
        return 'Interpret';
      case PlayerDisplayField.country:
        return 'Land';
      case PlayerDisplayField.none:
        return 'Aus (Nichts anzeigen)';
    }
  }
}

/// Konfiguration der drei Anzeige-Zeilen im oberen Bereich des Players.
class PlayerDisplayConfig {
  final PlayerDisplayField mainLine;
  final PlayerDisplayField subLine1;
  final PlayerDisplayField subLine2;

  const PlayerDisplayConfig({
    this.mainLine = PlayerDisplayField.stationName,
    this.subLine1 = PlayerDisplayField.title,
    this.subLine2 = PlayerDisplayField.artist,
  });

  PlayerDisplayConfig copyWith({
    PlayerDisplayField? mainLine,
    PlayerDisplayField? subLine1,
    PlayerDisplayField? subLine2,
  }) {
    return PlayerDisplayConfig(
      mainLine: mainLine ?? this.mainLine,
      subLine1: subLine1 ?? this.subLine1,
      subLine2: subLine2 ?? this.subLine2,
    );
  }

  Map<String, dynamic> toJson() => {
        'mainLine': mainLine.name,
        'subLine1': subLine1.name,
        'subLine2': subLine2.name,
      };

  factory PlayerDisplayConfig.fromJson(Map<String, dynamic> json) {
    return PlayerDisplayConfig(
      mainLine: _parseField(
        json['mainLine'] as String?,
        PlayerDisplayField.stationName,
      ),
      subLine1: _parseField(
        json['subLine1'] as String?,
        PlayerDisplayField.title,
      ),
      subLine2: _parseField(
        json['subLine2'] as String?,
        PlayerDisplayField.artist,
      ),
    );
  }

  static PlayerDisplayField _parseField(
    String? name,
    PlayerDisplayField fallback,
  ) {
    if (name == null) return fallback;
    return PlayerDisplayField.values.firstWhere(
      (e) => e.name == name,
      orElse: () => fallback,
    );
  }
}

/// Verwaltet App-Einstellungen wie die konfigurierbare Player-Anzeige.
class SettingsService extends ChangeNotifier {
  static const String _prefsKeyDisplay = 'radiomat_player_display_config';

  PlayerDisplayConfig _displayConfig = const PlayerDisplayConfig();

  PlayerDisplayConfig get displayConfig => _displayConfig;

  SettingsService() {
    _load();
  }

  Future<void> setMainLine(PlayerDisplayField field) async {
    _displayConfig = _displayConfig.copyWith(mainLine: field);
    await _save();
    notifyListeners();
  }

  Future<void> setSubLine1(PlayerDisplayField field) async {
    _displayConfig = _displayConfig.copyWith(subLine1: field);
    await _save();
    notifyListeners();
  }

  Future<void> setSubLine2(PlayerDisplayField field) async {
    _displayConfig = _displayConfig.copyWith(subLine2: field);
    await _save();
    notifyListeners();
  }

  Future<void> importDisplayConfig(PlayerDisplayConfig config) async {
    _displayConfig = config;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKeyDisplay,
        json.encode(_displayConfig.toJson()),
      );
    } catch (e) {
      debugPrint('Settings-Speicherfehler: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyDisplay);
      if (raw != null) {
        _displayConfig = PlayerDisplayConfig.fromJson(
          json.decode(raw) as Map<String, dynamic>,
        );
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Settings-Ladefehler: $e');
    }
  }
}
