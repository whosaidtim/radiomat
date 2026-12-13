import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/radio_station.dart';
import '../models/radio_text_case.dart';

/// Verwaltet benutzerdefinierte Radiosender inklusive lokalem Persistieren.
///
/// Zusätzlich können vorhandene Sender (aus der radio-browser.info API)
/// überschrieben werden: Der Nutzer kann einen neuen Sendernamen und ein
/// eigenes Logo vergeben. Diese Überschreibungen werden pro [stationUuid]
/// gespeichert und haben beim Anzeigen Vorrang vor den API-Daten.
class CustomStationsService extends ChangeNotifier {
  static const String _prefsKey = 'radiomat_custom_stations';
  static const String _overridesKey = 'radiomat_station_overrides';

  List<RadioStation> _stations = [];

  List<RadioStation> get stations => List.unmodifiable(_stations);

  Map<String, RadioStation> _overrides = {};

  /// Alle gespeicherten Sender-Überschreibungen (für Export/Backup).
  List<RadioStation> get overrides => List.unmodifiable(_overrides.values);

  Future<void>? _loadFuture;

  CustomStationsService() {
    _loadFuture = _load();
  }

  /// Wartet, bis eigene Sender und Überschreibungen geladen sind.
  Future<void> ensureLoaded() => _loadFuture ?? Future.value();

  Future<void> addStation(RadioStation station) async {
    final custom = station.copyWith(isCustom: true);
    _stations.add(custom);
    await _save();
    notifyListeners();
  }

  Future<void> updateStation(RadioStation station) async {
    final idx = _stations.indexWhere(
      (s) => s.stationUuid == station.stationUuid,
    );
    if (idx >= 0) {
      _stations[idx] = station.copyWith(isCustom: true);
      await _save();
      notifyListeners();
    }
  }

  Future<void> removeStation(String stationUuid) async {
    _stations.removeWhere((s) => s.stationUuid == stationUuid);
    await _save();
    notifyListeners();
  }

  Future<void> importStations(List<RadioStation> imported) async {
    _stations = imported.map((s) => s.copyWith(isCustom: true)).toList();
    await _save();
    notifyListeners();
  }

  /// Gibt die überschriebene Version eines Senders zurück, falls vorhanden.
  RadioStation? getOverride(String stationUuid) => _overrides[stationUuid];

  /// Liefert einen eigenen Sender anhand seiner UUID, falls vorhanden.
  RadioStation? getCustomStation(String stationUuid) {
    for (final station in _stations) {
      if (station.stationUuid == stationUuid) {
        return station;
      }
    }
    return null;
  }

  /// Kombiniert die Originaldaten eines Senders mit einer gespeicherten
  /// Überschreibung. So bleiben Homepage, Land, Tags und weitere Metadaten
  /// erhalten – auch bei älteren Overrides, die diese Felder noch nicht
  /// gespeichert haben. Name und Logo der Überschreibung haben Vorrang.
  RadioStation mergeOverride(RadioStation original) {
    final override = _overrides[original.stationUuid];
    if (override == null) return original;
    return RadioStation(
      stationUuid: original.stationUuid,
      name: override.name.isNotEmpty ? override.name : original.name,
      urlResolved: override.urlResolved.isNotEmpty
          ? override.urlResolved
          : original.urlResolved,
      favicon: override.favicon.isNotEmpty
          ? override.favicon
          : original.favicon,
      homepage: override.homepage.isNotEmpty
          ? override.homepage
          : original.homepage,
      country: override.country.isNotEmpty
          ? override.country
          : original.country,
      state: override.state.isNotEmpty ? override.state : original.state,
      tags: override.tags.isNotEmpty ? override.tags : original.tags,
      votes: override.votes > 0 ? override.votes : original.votes,
      codec: override.codec.isNotEmpty ? override.codec : original.codec,
      bitrate: override.bitrate > 0 ? override.bitrate : original.bitrate,
      borderRadius: override.borderRadius != 0
          ? override.borderRadius
          : original.borderRadius,
      customLogoBase64: override.customLogoBase64.isNotEmpty
          ? override.customLogoBase64
          : original.customLogoBase64,
      isCustom: true,
      radioTextCase: override.radioTextCase ?? original.radioTextCase,
    );
  }

  /// Effektive Werten-Priorität überall gleich: Überschreibung >
  /// eigener Sender (aktuelle Liste) > übergebener Snapshot (z. B. in
  /// Favoriten gespeicherte Kopie). Nur so wirken Umbenennungen und
  /// Logo-Wechsel eines eigenen Senders auch in Favoriten und Android
  /// Auto – der Snapshot dort bleibt sonst beim alten Namen stehen.
  String effectiveName(RadioStation station) {
    final override = _overrides[station.stationUuid];
    if (override != null && override.name.isNotEmpty) {
      return override.name;
    }
    final own = getCustomStation(station.stationUuid);
    if (own != null && own.name.isNotEmpty) {
      return own.name;
    }
    return station.name;
  }

  /// Gibt das effektive Logo für einen Sender zurück (Override > eigener
  /// Sender > Snapshot).
  String effectiveLogo(RadioStation station) {
    final override = _overrides[station.stationUuid];
    if (override != null && override.customLogoBase64.isNotEmpty) {
      return override.customLogoBase64;
    }
    final own = getCustomStation(station.stationUuid);
    if (own != null && own.customLogoBase64.isNotEmpty) {
      return own.customLogoBase64;
    }
    return station.customLogoBase64;
  }

  /// Gibt das effektive favicon für einen Sender zurück (Override >
  /// eigener Sender > Snapshot).
  String effectiveFavicon(RadioStation station) {
    final override = _overrides[station.stationUuid];
    if (override != null && override.favicon.isNotEmpty) {
      return override.favicon;
    }
    final own = getCustomStation(station.stationUuid);
    if (own != null && own.favicon.isNotEmpty) {
      return own.favicon;
    }
    return station.favicon;
  }

  /// Gibt das effektive BorderRadius für einen Sender zurück (Override >
  /// eigener Sender > Snapshot).
  int effectiveBorderRadius(RadioStation station) {
    final override = _overrides[station.stationUuid];
    if (override != null) {
      return override.borderRadius;
    }
    return getCustomStation(station.stationUuid)?.borderRadius ??
        station.borderRadius;
  }

  /// Sender-spezifische Schreibweise: Überschreibung > eigener Sender >
  /// direkt am Sender gespeicherter Wert. `null` bedeutet „global".
  RadioTextCase? effectiveRadioTextCase(RadioStation station) {
    final override = _overrides[station.stationUuid];
    if (override != null) return override.radioTextCase;
    final own = getCustomStation(station.stationUuid);
    return own?.radioTextCase ?? station.radioTextCase;
  }

  /// Auflösung der Priorität: Sender-Override > globale Einstellung.
  RadioTextCase radioTextCaseFor(RadioStation station, RadioTextCase global) =>
      effectiveRadioTextCase(station) ?? global;

  /// Setzt eine Sender-Überschreibung (Name und/ oder Logo).
  Future<void> setOverride(RadioStation station) async {
    _overrides[station.stationUuid] = station.copyWith(isCustom: true);
    await _saveOverrides();
    notifyListeners();
  }

  /// Entfernt eine Sender-Überschreibung (kehrt zu den Original-Daten zurück).
  Future<void> removeOverride(String stationUuid) async {
    _overrides.remove(stationUuid);
    await _saveOverrides();
    notifyListeners();
  }

  Future<bool> importOverrides(List<RadioStation> importedOverrides) async {
    if (importedOverrides.isEmpty) return false;
    _overrides = {
      for (final s in importedOverrides)
        s.stationUuid: s.copyWith(isCustom: true),
    };
    await _saveOverrides();
    notifyListeners();
    return true;
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _stations.map((s) => s.toJson()).toList();
      await prefs.setString(_prefsKey, json.encode(data));
    } catch (e) {
      debugPrint('CustomStations-Speicherfehler: $e');
    }
  }

  Future<void> _saveOverrides() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _overrides.values.map((s) => s.toJson()).toList();
      await prefs.setString(_overridesKey, json.encode(data));
    } catch (e) {
      debugPrint('Station-Override-Speicherfehler: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null) {
        final list = json.decode(raw) as List<dynamic>;
        _stations = list
            .map(
              (e) =>
                  RadioStation.fromJson(e as Map<String, dynamic>)
                      .copyWith(isCustom: true),
            )
            .toList();
        notifyListeners();
      }
      final overridesRaw = prefs.getString(_overridesKey);
      if (overridesRaw != null) {
        final list = json.decode(overridesRaw) as List<dynamic>;
        _overrides = {};
        for (final e in list) {
          final s = RadioStation.fromJson(e as Map<String, dynamic>);
          _overrides[s.stationUuid] = s.copyWith(isCustom: true);
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('CustomStations-Ladefehler: $e');
    }
  }
}
