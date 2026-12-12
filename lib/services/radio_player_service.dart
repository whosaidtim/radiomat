import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:synchronized/synchronized.dart';

import '../models/radio_station.dart';
import 'icy_metadata_stub.dart' if (dart.library.io) 'icy_metadata_io.dart';
import 'track_order_service.dart';

/// Plattformübergreifender Audio-Player-Service auf Basis von `media_kit`
/// inklusive Live-Auswertung von ICY-Stream-Metadaten (`StreamTitle`).
class RadioPlayerService extends ChangeNotifier {
  late final Player _player;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<String>? _icySub;

  /// `open`, `stop`, `play`, `pause` und `setVolume` laufen über eine
  /// gemeinsame Sperre. UI, Android Auto und Sleep-Timer können sonst
  /// gleichzeitig native libmpv-Befehle auslösen – das kann den Player
  /// in einen inkonsistenten Zustand bringen und auf Android abstürzen.
  final Lock _commandLock = Lock();

  RadioStation? _currentStation;
  bool _isPlaying = false;
  bool _isBuffering = false;
  String? _errorMessage;
  String? _artist;
  String? _track;
  String? _rawStreamTitle;

  /// Erkennt und merkt sich, ob ein Sender Titel oder Interpret zuerst sendet.
  final TrackOrderService _trackOrder;
  final Set<String> _pendingOrderLookups = {};
  final Map<String, int> _orderLookupAttempts = {};

  /// Sender, deren Reihenfolge in dieser Sitzung bereits bestätigt wurde.
  final Set<String> _verifiedOrderStations = {};
  bool _disposed = false;

  /// Wie oft pro Sender und Sitzung versucht wird, die Reihenfolge zu
  /// erkennen (Sender mit exotischem Programm finden oft keinen Treffer).
  static const int _maxOrderLookupsPerStation = 8;

  RadioStation? get currentStation => _currentStation;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  String? get errorMessage => _errorMessage;
  String? get artist => _artist;
  String? get track => _track;
  String? get rawStreamTitle => _rawStreamTitle;
  bool get hasActiveStation => _currentStation != null;

  /// Lautstärke zwischen 0 und 1 (media_kit rechnet intern 0–100).
  double _volume = 1.0;
  double _lastAudibleVolume = 1.0;

  double get volume => _volume;

  /// Setzt die Lautstärke; wird vom Sleep-Timer für das Ausblenden genutzt.
  Future<void> setVolume(double volume) async {
    await _commandLock.synchronized(() async {
      if (_disposed) return;
      final value = volume < 0
          ? 0.0
          : volume > 1
          ? 1.0
          : volume;
      _volume = value;
      if (value > 0) _lastAudibleVolume = value;
      await _player.setVolume(value * 100);
    });
  }

  RadioPlayerService({TrackOrderService? trackOrder})
    : _trackOrder = trackOrder ?? TrackOrderService() {
    _player = Player();
    _playingSub = _player.stream.playing.listen((playing) {
      if (_isPlaying != playing) {
        _isPlaying = playing;
        notifyListeners();
      }
    });
    _bufferingSub = _player.stream.buffering.listen((buffering) {
      if (_isBuffering != buffering) {
        _isBuffering = buffering;
        notifyListeners();
      }
    });
    _errorSub = _player.stream.error.listen((error) {
      if (error.isNotEmpty) {
        _errorMessage = error;
        _isBuffering = false;
        notifyListeners();
      }
    });
  }

  /// Startet die Wiedergabe eines Senders sofort (unabhängig von Favoriten).
  Future<void> playStation(RadioStation station) =>
      _commandLock.synchronized(() => _playStationLocked(station));

  Future<void> _playStationLocked(RadioStation station) async {
    // Denselben Sender nicht erneut öffnen, während er läuft Android Auto
    // kann playFromMediaId mehrfach für die aktuelle Kachel kommen.
    if (_currentStation?.stationUuid == station.stationUuid &&
        _isPlaying &&
        !_isBuffering) {
      return;
    }
    // Nach einem Sleep-Timer kann die Lautstärke bei 0 liegen; der nächste
    // Sender soll wieder hörbar starten.
    if (_volume <= 0 && _lastAudibleVolume > 0) {
      // Direkt, ohne erneut die Sperre zu nehmen (wir sind bereits darin).
      _volume = _lastAudibleVolume;
      await _player.setVolume(_lastAudibleVolume * 100);
    }
    await _trackOrder.ensureLoaded();
    _currentStation = station;
    _errorMessage = null;
    _artist = null;
    _track = null;
    _rawStreamTitle = null;
    _isBuffering = true;
    notifyListeners();

    await _icySub?.cancel();
    _icySub = null;

    if (station.urlResolved.isEmpty) {
      _errorMessage = 'Keine Stream-URL verfügbar';
      _isBuffering = false;
      notifyListeners();
      return;
    }

    try {
      await _player.open(Media(station.urlResolved), play: true);
      _startIcyListener(station.urlResolved);
    } catch (e) {
      _errorMessage = 'Wiedergabe fehlgeschlagen: $e';
      _isBuffering = false;
      notifyListeners();
    }
  }

  void _startIcyListener(String url) {
    _icySub = watchIcyStreamTitle(url).listen(_handleStreamTitle);
  }

  Future<void>? _handleStreamTitle(String streamTitle) {
    if (_disposed) return null;
    _rawStreamTitle = streamTitle;
    final pending = _applyStreamTitle(streamTitle);
    notifyListeners();
    return pending;
  }

  /// Ordnet die beiden Hälften des `StreamTitle` zu. Ist die Reihenfolge des
  /// Senders noch unbekannt, läuft parallel eine Erkennung und die Anzeige
  /// wird korrigiert, sobald sie vorliegt.
  Future<void>? _applyStreamTitle(String streamTitle) {
    final station = _currentStation;
    final stationUuid = station?.stationUuid ?? '';
    final knownOrder = stationUuid.isEmpty
        ? null
        : _trackOrder.orderFor(stationUuid);

    final parsed = parseStreamTitle(streamTitle, titleFirst: knownOrder);
    _artist = parsed.artist;
    _track = parsed.track;

    if (!parsed.hasTwoParts || stationUuid.isEmpty) return null;

    // Unbekannte Reihenfolge erkennen; eine gespeicherte Reihenfolge einmal
    // pro Sitzung gegenprüfen, damit falsch gelernte Werte sich selbst
    // korrigieren.
    final needsLookup =
        knownOrder == null || !_verifiedOrderStations.contains(stationUuid);
    if (!needsLookup) return null;

    final attempts = _orderLookupAttempts[stationUuid] ?? 0;
    if (attempts >= _maxOrderLookupsPerStation) return null;
    if (!_pendingOrderLookups.add(stationUuid)) return null;
    _orderLookupAttempts[stationUuid] = attempts + 1;

    return _resolveTrackOrder(
      stationUuid: stationUuid,
      streamTitle: streamTitle,
      left: parsed.left!,
      right: parsed.right!,
    );
  }

  Future<void> _resolveTrackOrder({
    required String stationUuid,
    required String streamTitle,
    required String left,
    required String right,
  }) async {
    try {
      final titleFirst = await _trackOrder.resolveOrder(left, right);
      if (titleFirst == null || _disposed) return;
      _verifiedOrderStations.add(stationUuid);
      if (_trackOrder.orderFor(stationUuid) != titleFirst) {
        await _trackOrder.remember(stationUuid, titleFirst: titleFirst);
      }
      if (_disposed) return;
      // Nur korrigieren, wenn inzwischen derselbe Sender und Titel läuft.
      if (_rawStreamTitle != streamTitle) return;
      if (_currentStation?.stationUuid != stationUuid) return;

      final parsed = parseStreamTitle(streamTitle, titleFirst: titleFirst);
      if (parsed.artist == _artist && parsed.track == _track) return;
      _artist = parsed.artist;
      _track = parsed.track;
      notifyListeners();
    } finally {
      _pendingOrderLookups.remove(stationUuid);
    }
  }

  /// Testhilfe: speist einen `StreamTitle` ein, ohne einen echten Stream zu
  /// öffnen, und wartet eine eventuelle Reihenfolge-Erkennung ab.
  @visibleForTesting
  Future<void> debugHandleStreamTitle(String streamTitle) async {
    await _handleStreamTitle(streamTitle);
  }

  /// Pausiert oder setzt die Wiedergabe fort.
  /// Nimmt die Wiedergabe eines bereits geladenen Senders wieder auf, ohne
  /// den Stream neu zu öffnen (z. B. nach Audio-Fokus-Unterbrechungen).
  Future<void> resume() => _commandLock.synchronized(() async {
    if (_disposed || _currentStation == null || _isPlaying) return;
    await _player.play();
  });

  Future<void> togglePlayPause() => _commandLock.synchronized(() async {
    if (_currentStation == null) return;
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play();
    }
  });

  /// Stoppt die Wiedergabe vollständig.
  Future<void> stop() => _commandLock.synchronized(() async {
    await _icySub?.cancel();
    _icySub = null;
    await _player.stop();
    _currentStation = null;
    _errorMessage = null;
    _isPlaying = false;
    _isBuffering = false;
    _artist = null;
    _track = null;
    _rawStreamTitle = null;
    notifyListeners();
  });

  @override
  void dispose() {
    _disposed = true;
    _trackOrder.dispose();
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _errorSub?.cancel();
    _icySub?.cancel();
    // Erst disposed, wenn keine native Operation mehr läuft.
    unawaited(_commandLock.synchronized(() async {
      _player.dispose();
    }));
    super.dispose();
  }
}
