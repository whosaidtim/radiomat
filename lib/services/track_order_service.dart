import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Ergebnis der Zerlegung eines ICY-`StreamTitle`.
///
/// [left] und [right] sind die beiden Hälften vor bzw. nach dem Trennzeichen,
/// [artist] und [track] die daraus abgeleitete Zuordnung. Bei einem Titel ohne
/// Trennzeichen bleibt [left] leer und der ganze Text landet in [track].
class ParsedStreamTitle {
  final String? left;
  final String? right;
  final String? artist;
  final String? track;

  const ParsedStreamTitle({this.left, this.right, this.artist, this.track});

  bool get hasTwoParts => left != null && right != null;
}

/// Zerlegt einen `StreamTitle` anhand der üblichen Separatoren.
///
/// Mit [titleFirst] wird festgelegt, ob links der Titel oder der Interpret
/// steht. Ohne Angabe gilt die übliche Reihenfolge „Interpret - Titel“;
/// [ParsedStreamTitle.left] und [ParsedStreamTitle.right] bleiben trotzdem
/// erhalten, damit die Reihenfolge später erkannt und korrigiert werden kann.
ParsedStreamTitle parseStreamTitle(String streamTitle, {bool? titleFirst}) {
  final cleaned = streamTitle.trim();
  const separators = [' - ', ' – ', '|', ' / '];
  for (final separator in separators) {
    final index = cleaned.indexOf(separator);
    if (index > 0 && index < cleaned.length - separator.length) {
      final left = cleaned.substring(0, index).trim();
      final right = cleaned.substring(index + separator.length).trim();
      if (left.isEmpty || right.isEmpty) continue;
      final titleLeft = titleFirst ?? false;
      return ParsedStreamTitle(
        left: left,
        right: right,
        artist: titleLeft ? right : left,
        track: titleLeft ? left : right,
      );
    }
  }
  return ParsedStreamTitle(track: cleaned.isEmpty ? null : cleaned);
}

/// Ermittelt und merkt sich, in welcher Reihenfolge ein Sender Titel und
/// Interpret im `StreamTitle` schickt – ohne sender-spezifische Sonderfälle.
///
/// Die Reihenfolge wird anhand der iTunes-Suche erkannt: Passt die linke
/// Hälfte auf den gefundenen Titel und die rechte auf den Interpreten, steht
/// der Titel vorn – und umgekehrt. Das Ergebnis wird pro Sender dauerhaft
/// gespeichert, damit die Suche nur einmal nötig ist.
class TrackOrderService {
  TrackOrderService({
    http.Client? client,
    Future<SharedPreferences> Function()? prefsLoader,
  }) : _client = client ?? http.Client(),
       _prefsLoader = prefsLoader ?? SharedPreferences.getInstance;

  /// SharedPreferences-Schlüssel: JSON-Objekt `stationUuid -> titleFirst`.
  static const String prefsKey = 'radiomat_station_track_order';

  static const Duration _timeout = Duration(seconds: 6);

  final http.Client _client;
  final Future<SharedPreferences> Function() _prefsLoader;

  /// Bereits erkannte bzw. gespeicherte Reihenfolge pro Sender.
  final Map<String, bool> _stationOrders = {};

  /// Erkannte Reihenfolge pro Titelpaar (auch Fehlversuche, für die Sitzung).
  final Map<String, bool?> _pairCache = {};

  Future<void>? _loadFuture;

  /// Lädt die gespeicherten Sender-Reihenfolgen (einmalig).
  Future<void> ensureLoaded() => _loadFuture ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await _prefsLoader();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      decoded.forEach((key, value) {
        if (key is String && value is bool) {
          _stationOrders[key] = value;
        }
      });
    } catch (_) {
      // Ohne gespeicherte Reihenfolge wird sie einfach neu erkannt.
    }
  }

  /// `true` = Titel steht links, `false` = Interpret steht links,
  /// `null` = für diesen Sender noch nicht erkannt.
  bool? orderFor(String stationUuid) => _stationOrders[stationUuid];

  /// Fragt die iTunes-Suche, welche Hälfte der Titel ist.
  ///
  /// Liefert `null`, wenn kein eindeutiger Treffer gefunden wurde (z. B.
  /// offline oder bei Titeln, die dort nicht gelistet sind).
  Future<bool?> resolveOrder(String left, String right) async {
    final key = '${_normalize(left)}\u0000${_normalize(right)}';
    if (_pairCache.containsKey(key)) return _pairCache[key];

    bool? result;
    try {
      result = await _lookupITunes(left, right);
    } catch (_) {
      result = null;
    }
    _pairCache[key] = result;
    return result;
  }

  /// Speichert die erkannte Reihenfolge für einen Sender dauerhaft.
  Future<void> remember(String stationUuid, {required bool titleFirst}) async {
    _stationOrders[stationUuid] = titleFirst;
    try {
      final prefs = await _prefsLoader();
      await prefs.setString(prefsKey, jsonEncode(_stationOrders));
    } catch (_) {
      // In-Memory-Ergebnis bleibt trotzdem gültig.
    }
  }

  Future<bool?> _lookupITunes(String left, String right) async {
    final uri = Uri.https('itunes.apple.com', '/search', {
      'term': '$left $right',
      'media': 'music',
      'entity': 'song',
      'limit': '5',
    });
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) return null;

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) return null;
    final results = decoded['results'];
    if (results is! List) return null;

    for (final entry in results) {
      if (entry is! Map) continue;
      final trackName = entry['trackName'];
      final artistName = entry['artistName'];
      if (trackName is! String || artistName is! String) continue;

      final titleIsLeft =
          _matches(trackName, left) && _matches(artistName, right);
      final titleIsRight =
          _matches(trackName, right) && _matches(artistName, left);
      if (titleIsLeft == titleIsRight) continue;
      return titleIsLeft;
    }
    return null;
  }

  void dispose() {
    _client.close();
  }
}

/// Vereinheitlicht Titel/Interpret für den Vergleich mit der iTunes-Suche:
/// Kleinschreibung, ohne Klammerzusätze, Akzente/Umlaute und Apostrophe.
String _normalize(String value) {
  final text = value
      .toLowerCase()
      .replaceAll(RegExp(r'[\(\[\{].*?[\)\]\}]'), ' ')
      .replaceAll(RegExp(r"['\u2019`]"), '');
  final buffer = StringBuffer();
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_diacritics[char] ?? char);
  }
  return buffer.toString().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
}

/// Akzente und Umlaute, die Sender und iTunes unterschiedlich schreiben.
const Map<String, String> _diacritics = {
  'ä': 'a',
  'ö': 'o',
  'ü': 'u',
  'ß': 'ss',
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ã': 'a',
  'å': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ñ': 'n',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'õ': 'o',
  'ø': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ý': 'y',
  'ÿ': 'y',
  'æ': 'ae',
  'œ': 'oe',
};

/// Füllwörter und Aufzählungszeichen, die beim Vergleich nicht zählen
/// („Clean Bandit x Chlöe“ vs. „Clean Bandit, Chlöe & …“).
const Set<String> _joiners = {
  'the',
  'a',
  'an',
  'and',
  'und',
  'x',
  'feat',
  'ft',
  'featuring',
  'with',
  'vs',
  'pres',
};

Set<String> _tokens(String value) =>
    _normalize(value)
        .split(' ')
        .where((token) => token.isNotEmpty && !_joiners.contains(token))
        .toSet();

/// Prüft, ob zwei Angaben denselben Titel/Interpreten meinen.
///
/// Toleriert Zusätze wie „(Remastered 2011)“, abweichende Aufzählungen
/// („x“, „&“, „feat.“), Umlaute/Akzente und Schreibweisen des „The“.
bool _matches(String a, String b) {
  final x = _tokens(a);
  final y = _tokens(b);
  if (x.isEmpty || y.isEmpty) return false;

  final shorter = x.length <= y.length ? x : y;
  final longer = identical(shorter, x) ? y : x;
  if (shorter.length >= 2) return longer.containsAll(shorter);
  return shorter.single.length >= 4 && longer.contains(shorter.single);
}
