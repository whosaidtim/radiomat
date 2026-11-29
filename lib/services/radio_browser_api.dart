import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/radio_station.dart';

/// Service für die Kommunikation mit der radio-browser.info API.
class RadioBrowserApi {
  static const String _baseUrl = 'https://de1.api.radio-browser.info/json';
  static const String _userAgent = 'Radiomat/1.0.0 (Flutter)';

  static Map<String, String> get _headers => {
        'User-Agent': _userAgent,
        'Content-Type': 'application/json',
      };

  /// Sender nach Name suchen.
  static Future<List<RadioStation>> searchByName(String name,
      {int limit = 100}) async {
    final uri = Uri.parse('$_baseUrl/stations/byname/$name')
        .replace(queryParameters: {
      'limit': '$limit',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Sender nach Land laden.
  static Future<List<RadioStation>> getByCountry(String country,
      {int limit = 200}) async {
    final uri = Uri.parse(
            '$_baseUrl/stations/bycountry/${Uri.encodeComponent(country)}')
        .replace(queryParameters: {
      'limit': '$limit',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Sender nach State/Bundesland laden.
  static Future<List<RadioStation>> getByState(String state,
      {int limit = 200}) async {
    final uri = Uri.parse(
            '$_baseUrl/stations/bystate/${Uri.encodeComponent(state)}')
        .replace(queryParameters: {
      'limit': '$limit',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Sender nach Tag/Genre laden.
  static Future<List<RadioStation>> getByTag(String tag,
      {int limit = 200}) async {
    final uri =
        Uri.parse('$_baseUrl/stations/bytag/${Uri.encodeComponent(tag)}')
            .replace(queryParameters: {
      'limit': '$limit',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Top-Sender global laden.
  static Future<List<RadioStation>> getTopStations({int limit = 100}) async {
    final uri =
        Uri.parse('$_baseUrl/stations/topvote/$limit').replace(queryParameters: {
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Verfügbare Länder laden.
  static Future<List<Map<String, dynamic>>> getCountries() async {
    final uri = Uri.parse('$_baseUrl/countries')
        .replace(queryParameters: {'order': 'name'});
    final response = await http.get(uri, headers: _headers);
    if (response.statusCode == 200) {
      final list = json.decode(response.body) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    }
    return [];
  }

  /// Verfügbare Tags laden.
  static Future<List<Map<String, dynamic>>> getTags(
      {int limit = 50}) async {
    final uri = Uri.parse('$_baseUrl/tags').replace(queryParameters: {
      'order': 'stationcount',
      'reverse': 'true',
      'limit': '$limit',
    });
    final response = await http.get(uri, headers: _headers);
    if (response.statusCode == 200) {
      final list = json.decode(response.body) as List<dynamic>;
      return list.cast<Map<String, dynamic>>();
    }
    return [];
  }

  static Future<List<RadioStation>> _fetchStations(Uri uri) async {
    try {
      final response = await http.get(uri, headers: _headers);
      if (response.statusCode == 200) {
        final list = json.decode(response.body) as List<dynamic>;
        return list
            .map((e) => RadioStation.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('RadioBrowserApi Fehler: $e');
    }
    return [];
  }
}
