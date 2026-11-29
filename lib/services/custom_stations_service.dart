import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/radio_station.dart';

/// Verwaltet benutzerdefinierte Radiosender inklusive lokalem Persistieren.
class CustomStationsService extends ChangeNotifier {
  static const String _prefsKey = 'radiomat_custom_stations';

  List<RadioStation> _stations = [];

  List<RadioStation> get stations => List.unmodifiable(_stations);

  CustomStationsService() {
    _load();
  }

  Future<void> addStation(RadioStation station) async {
    final custom = station.copyWith(isCustom: true);
    _stations.add(custom);
    await _save();
    notifyListeners();
  }

  Future<void> updateStation(RadioStation station) async {
    final idx =
        _stations.indexWhere((s) => s.stationUuid == station.stationUuid);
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

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _stations.map((s) => s.toJson()).toList();
      await prefs.setString(_prefsKey, json.encode(data));
    } catch (e) {
      debugPrint('CustomStations-Speicherfehler: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null) {
        final list = json.decode(raw) as List<dynamic>;
        _stations = list
            .map((e) => RadioStation.fromJson(e as Map<String, dynamic>)
                .copyWith(isCustom: true))
            .toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('CustomStations-Ladefehler: $e');
    }
  }
}
