import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/radio_station.dart';

/// Datenmodell für ein Land von radio-browser.info.
class RadioCountry {
  final String name;
  final String isoCode;
  final int stationCount;

  const RadioCountry({
    required this.name,
    required this.isoCode,
    required this.stationCount,
  });

  factory RadioCountry.fromJson(Map<String, dynamic> json) {
    return RadioCountry(
      name: (json['name'] as String? ?? '').trim(),
      isoCode: (json['iso_3166_1'] as String? ?? '').trim(),
      stationCount: json['stationcount'] as int? ?? 0,
    );
  }
}

/// Datenmodell für ein Bundesland/eine Region von radio-browser.info.
class RadioState {
  final String name;
  final String countryCode;
  final int stationCount;

  const RadioState({
    required this.name,
    required this.countryCode,
    required this.stationCount,
  });

  factory RadioState.fromJson(Map<String, dynamic> json) {
    return RadioState(
      name: (json['name'] as String? ?? '').trim(),
      countryCode: (json['countrycode'] as String? ?? '').trim(),
      stationCount: json['stationcount'] as int? ?? 0,
    );
  }
}

/// Service für die Kommunikation mit der radio-browser.info API.
class RadioBrowserApi {
  static const String _baseUrl = 'https://de1.api.radio-browser.info/json';
  static const String _userAgent = 'Radiomat/1.1.0 (Flutter)';

  static Map<String, String> get _headers => {
        'User-Agent': _userAgent,
        'Content-Type': 'application/json',
      };

  /// Kontextbezogene Suche: global oder innerhalb von [tag], [country] bzw. [state].
  static Future<List<RadioStation>> searchStations(
    String query, {
    String? tag,
    String? country,
    String? state,
    int limit = 60,
    int offset = 0,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final params = <String, String>{
      'name': trimmed,
      'limit': '$limit',
      'offset': '$offset',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    };
    if (tag != null && tag.isNotEmpty) {
      params['tag'] = tag;
    }
    if (country != null && country.isNotEmpty) {
      params['countryExact'] = 'true';
      params['country'] = country;
    }
    if (state != null && state.isNotEmpty) {
      params['state'] = state;
    }

    final uri = Uri.parse('$_baseUrl/stations/search').replace(
      queryParameters: params,
    );
    return _fetchStations(uri);
  }

  /// Sender nach Land laden (mit Pagination über [offset] & [limit]).
  static Future<List<RadioStation>> getByCountry(
    String country, {
    int limit = 60,
    int offset = 0,
  }) async {
    final uri = Uri.parse(
            '$_baseUrl/stations/bycountryexact/${Uri.encodeComponent(country)}')
        .replace(queryParameters: {
      'limit': '$limit',
      'offset': '$offset',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Sender nach State/Bundesland laden.
  static Future<List<RadioStation>> getByState(
    String state, {
    int limit = 60,
    int offset = 0,
  }) async {
    final uri = Uri.parse(
            '$_baseUrl/stations/bystate/${Uri.encodeComponent(state)}')
        .replace(queryParameters: {
      'limit': '$limit',
      'offset': '$offset',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Sender nach Tag/Genre laden.
  static Future<List<RadioStation>> getByTag(
    String tag, {
    int limit = 60,
    int offset = 0,
  }) async {
    final uri =
        Uri.parse('$_baseUrl/stations/bytag/${Uri.encodeComponent(tag)}')
            .replace(queryParameters: {
      'limit': '$limit',
      'offset': '$offset',
      'order': 'votes',
      'reverse': 'true',
      'hidebroken': 'true',
    });
    return _fetchStations(uri);
  }

  /// Alle verfügbaren Länder von radio-browser.info laden.
  static Future<List<RadioCountry>> getCountries(
      {bool sortByCount = true}) async {
    try {
      final uri = Uri.parse('$_baseUrl/countries').replace(
        queryParameters: {
          'order': sortByCount ? 'stationcount' : 'name',
          if (sortByCount) 'reverse': 'true',
          'hidebroken': 'true',
        },
      );
      final response = await http.get(uri, headers: _headers).timeout(
        const Duration(seconds: 15),
      );
      if (response.statusCode == 200) {
        final body = response.body;
        if (body.isEmpty) return [];
        final dynamic decoded = json.decode(body);
        if (decoded is! List<dynamic>) return [];
        return decoded
            .map((e) => RadioCountry.fromJson(e as Map<String, dynamic>))
            .where((c) => c.name.isNotEmpty && c.stationCount > 0)
            .toList();
      }
    } on Exception catch (e) {
      debugPrint('RadioBrowserApi Länder-Fehler: $e');
    }
    return [];
  }

  /// Alle Regionen/Bundesländer inkl. Senderanzahl laden (für Sortierung).
  static Future<List<RadioState>> getStates({int limit = 100000}) async {
    try {
      final uri = Uri.parse('$_baseUrl/states').replace(
        queryParameters: {
          'hidebroken': 'true',
          'limit': '$limit',
        },
      );
      final response = await http.get(uri, headers: _headers).timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode == 200) {
        final body = response.body;
        if (body.isEmpty) return [];
        final dynamic decoded = json.decode(body);
        if (decoded is! List<dynamic>) return [];
        return decoded
            .map((e) => RadioState.fromJson(e as Map<String, dynamic>))
            .where((s) => s.name.isNotEmpty)
            .toList();
      }
    } on Exception catch (e) {
      debugPrint('RadioBrowserApi Regionen-Fehler: $e');
    }
    return [];
  }

  /// Senderanzahl je Tag/Genre (für die Sortierung der Kategorien).
  static Future<Map<String, int>> getTagCounts({int limit = 1000}) async {
    try {
      final uri = Uri.parse('$_baseUrl/tags').replace(
        queryParameters: {
          'order': 'stationcount',
          'reverse': 'true',
          'hidebroken': 'true',
          'limit': '$limit',
        },
      );
      final response = await http.get(uri, headers: _headers).timeout(
        const Duration(seconds: 20),
      );
      if (response.statusCode == 200) {
        final body = response.body;
        if (body.isEmpty) return {};
        final dynamic decoded = json.decode(body);
        if (decoded is! List<dynamic>) return {};
        final counts = <String, int>{};
        for (final entry in decoded) {
          if (entry is! Map<String, dynamic>) continue;
          final name = (entry['name'] as String? ?? '').trim().toLowerCase();
          final count = entry['stationcount'] as int? ?? 0;
          if (name.isNotEmpty) counts[name] = count;
        }
        return counts;
      }
    } on Exception catch (e) {
      debugPrint('RadioBrowserApi Tag-Fehler: $e');
    }
    return {};
  }

  static Future<List<RadioStation>> _fetchStations(Uri uri) async {
    try {
      final response = await http.get(uri, headers: _headers).timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw TimeoutException('API-Anfrage Zeitüberschreitung'),
      );
      if (response.statusCode == 200) {
        final body = response.body;
        if (body.isEmpty) return [];
        final dynamic decoded = json.decode(body);
        if (decoded is! List<dynamic>) return [];
        return decoded
            .map((e) => RadioStation.fromJson(e as Map<String, dynamic>))
            .where((s) => s.urlResolved.isNotEmpty)
            .toList();
      }
    } on Exception catch (e) {
      debugPrint('RadioBrowserApi Fehler: $e');
    }
    return [];
  }
}
