import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wählbare Felder für den Player-Header.
enum PlayerDisplayField { stationName, title, artist, country, none }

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

/// Schreibweise für Radiotext (Titel und Interpret).
enum RadioTextCase { original, upper, title }

extension RadioTextCaseLabel on RadioTextCase {
  String get label => switch (this) {
    RadioTextCase.original => 'Original (unverändert)',
    RadioTextCase.upper => 'Caps-Lock',
    RadioTextCase.title => 'First-Letter-Capslock',
  };
}

bool _isLetter(String char) => char.toUpperCase() != char.toLowerCase();

String _capitalizeWords(String text) {
  return text.splitMapJoin(
    RegExp(r'\s+'),
    onNonMatch: (word) {
      if (word.isEmpty) return word;
      var index = 0;
      // Erstes Wortzeichen nach evtl. Satzzeichen groß schreiben.
      while (index < word.length && !_isLetter(word[index])) {
        index++;
      }
      if (index >= word.length) return word;
      return '${word.substring(0, index)}'
          '${word[index].toUpperCase()}'
          '${word.substring(index + 1)}';
    },
  );
}

/// Wendet die im Setup gewählte Schreibweise auf Titel/Interpret an.
/// `original` lässt den Text vollständig unverändert.
String formatRadioText(String text, RadioTextCase mode) {
  switch (mode) {
    case RadioTextCase.original:
      return text;
    case RadioTextCase.upper:
      return text.toUpperCase();
    case RadioTextCase.title:
      return _capitalizeWords(text);
  }
}

/// Konfiguration der drei Anzeige-Zeilen im oberen Bereich des Players.
class PlayerDisplayConfig {
  final PlayerDisplayField mainLine;
  final PlayerDisplayField subLine1;
  final PlayerDisplayField subLine2;
  final RadioTextCase radioTextCase;

  const PlayerDisplayConfig({
    this.mainLine = PlayerDisplayField.stationName,
    this.subLine1 = PlayerDisplayField.title,
    this.subLine2 = PlayerDisplayField.artist,
    this.radioTextCase = RadioTextCase.original,
  });

  PlayerDisplayConfig copyWith({
    PlayerDisplayField? mainLine,
    PlayerDisplayField? subLine1,
    PlayerDisplayField? subLine2,
    RadioTextCase? radioTextCase,
  }) {
    return PlayerDisplayConfig(
      mainLine: mainLine ?? this.mainLine,
      subLine1: subLine1 ?? this.subLine1,
      subLine2: subLine2 ?? this.subLine2,
      radioTextCase: radioTextCase ?? this.radioTextCase,
    );
  }

  Map<String, dynamic> toJson() => {
    'mainLine': mainLine.name,
    'subLine1': subLine1.name,
    'subLine2': subLine2.name,
    'radioTextCase': radioTextCase.name,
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
      radioTextCase: _parseTextCase(json['radioTextCase'] as String?),
    );
  }

  static RadioTextCase _parseTextCase(String? name) {
    if (name == null) return RadioTextCase.original;
    return RadioTextCase.values.firstWhere(
      (e) => e.name == name,
      orElse: () => RadioTextCase.original,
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

/// Verwaltet App-Einstellungen wie die konfigurierbare Player-Anzeige
/// und das aktive Cockpit-Theme.
class SettingsService extends ChangeNotifier {
  static const String _prefsKeyDisplay = 'radiomat_player_display_config';
  static const String _prefsKeyTheme = 'radiomat_active_theme_id';
  static const String _prefsKeySleepTimer = 'radiomat_sleep_timer_seconds';
  static const String _prefsKeyPlayerBar = 'radiomat_show_player_bar';
  static const String _legacyKeySleepTimerMinutes =
      'radiomat_sleep_timer_minutes';

  PlayerDisplayConfig _displayConfig = const PlayerDisplayConfig();

  PlayerDisplayConfig get displayConfig => _displayConfig;

  /// ID des aktiven Themes (z. B. `'mib2'` oder `'rns315'`).
  String _activeThemeId = 'mib2';

  String get activeThemeId => _activeThemeId;

  /// Zuletzt gewählte Sleep-Timer-Dauer in Sekunden (`null` = keine).
  int? _sleepTimerSeconds;

  int? get sleepTimerSeconds => _sleepTimerSeconds;

  /// Ob die untere Player-Leiste angezeigt wird.
  bool _showPlayerBar = true;

  bool get showPlayerBar => _showPlayerBar;

  SettingsService() {
    _load();
  }

  /// Wechselt das aktive Cockpit-Theme und speichert die Auswahl dauerhaft.
  Future<void> setActiveTheme(String id) async {
    if (id == _activeThemeId) return;
    _activeThemeId = id;
    await _saveTheme();
    notifyListeners();
  }

  /// Schaltet die Player-Leiste ein oder aus und speichert die Wahl.
  Future<void> setShowPlayerBar(bool value) async {
    if (value == _showPlayerBar) return;
    _showPlayerBar = value;
    await _savePlayerBar();
    notifyListeners();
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

  Future<void> setRadioTextCase(RadioTextCase mode) async {
    if (_displayConfig.radioTextCase == mode) return;
    _displayConfig = _displayConfig.copyWith(radioTextCase: mode);
    await _save();
    notifyListeners();
  }

  Future<void> importDisplayConfig(PlayerDisplayConfig config) async {
    _displayConfig = config;
    await _save();
    notifyListeners();
  }

  /// Merkt sich die gewählte Sleep-Timer-Dauer (1–86400 Sekunden).
  Future<void> setSleepTimerSeconds(int? seconds) async {
    int? value;
    if (seconds != null) {
      value = seconds < 1
          ? 1
          : seconds > 86400
          ? 86400
          : seconds;
    }
    if (value == _sleepTimerSeconds) return;
    _sleepTimerSeconds = value;
    await _saveSleepTimer();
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

  Future<void> _savePlayerBar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKeyPlayerBar, _showPlayerBar);
    } catch (e) {
      debugPrint('Player-Leiste speichern fehlgeschlagen: $e');
    }
  }

  Future<void> _saveTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKeyTheme, _activeThemeId);
    } catch (e) {
      debugPrint('Theme-Speicherfehler: $e');
    }
  }

  Future<void> _saveSleepTimer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_sleepTimerSeconds == null) {
        await prefs.remove(_prefsKeySleepTimer);
      } else {
        await prefs.setInt(_prefsKeySleepTimer, _sleepTimerSeconds!);
      }
    } catch (e) {
      debugPrint('Sleep-Timer-Speicherfehler: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final theme = prefs.getString(_prefsKeyTheme);
      if (theme != null && theme.isNotEmpty) {
        _activeThemeId = theme;
      }
      _showPlayerBar = prefs.getBool(_prefsKeyPlayerBar) ?? true;
      final raw = prefs.getString(_prefsKeyDisplay);
      if (raw != null) {
        _displayConfig = PlayerDisplayConfig.fromJson(
          json.decode(raw) as Map<String, dynamic>,
        );
      }
      final sleepSeconds = prefs.getInt(_prefsKeySleepTimer);
      if (sleepSeconds != null && sleepSeconds > 0) {
        _sleepTimerSeconds = sleepSeconds > 86400 ? 86400 : sleepSeconds;
      } else {
        // Alte Backups speicherten die Dauer in Minuten.
        final legacyMinutes = prefs.getInt(_legacyKeySleepTimerMinutes);
        if (legacyMinutes != null && legacyMinutes > 0) {
          _sleepTimerSeconds = legacyMinutes > 1440
              ? 86400
              : legacyMinutes * 60;
        }
      }
      if (theme != null || raw != null || sleepSeconds != null) {
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Settings-Ladefehler: $e');
    }
  }
}
