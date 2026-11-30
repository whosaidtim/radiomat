import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import '../models/radio_station.dart';
import 'icy_metadata_stub.dart'
    if (dart.library.io) 'icy_metadata_io.dart';

/// Plattformübergreifender Audio-Player-Service auf Basis von `media_kit`
/// inklusive Live-Auswertung von ICY-Stream-Metadaten (`StreamTitle`).
class RadioPlayerService extends ChangeNotifier {
  late final Player _player;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<bool>? _bufferingSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<String>? _icySub;

  RadioStation? _currentStation;
  bool _isPlaying = false;
  bool _isBuffering = false;
  String? _errorMessage;
  String? _artist;
  String? _track;
  String? _rawStreamTitle;

  RadioStation? get currentStation => _currentStation;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  String? get errorMessage => _errorMessage;
  String? get artist => _artist;
  String? get track => _track;
  String? get rawStreamTitle => _rawStreamTitle;
  bool get hasActiveStation => _currentStation != null;

  RadioPlayerService() {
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
  Future<void> playStation(RadioStation station) async {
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
    _icySub = watchIcyStreamTitle(url).listen((streamTitle) {
      _rawStreamTitle = streamTitle;
      _parseStreamTitle(streamTitle);
      notifyListeners();
    });
  }

  void _parseStreamTitle(String streamTitle) {
    final cleaned = streamTitle.trim();
    const separators = [' - ', ' – ', '|', ' / '];
    for (final sep in separators) {
      final idx = cleaned.indexOf(sep);
      if (idx > 0 && idx < cleaned.length - sep.length) {
        final left = cleaned.substring(0, idx).trim();
        final right = cleaned.substring(idx + sep.length).trim();
        if (left.isNotEmpty && right.isNotEmpty) {
          _artist = left;
          _track = right;
          return;
        }
      }
    }
    _artist = null;
    _track = cleaned;
  }

  /// Pausiert oder setzt die Wiedergabe fort.
  Future<void> togglePlayPause() async {
    if (_currentStation == null) return;
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  /// Stoppt die Wiedergabe vollständig.
  Future<void> stop() async {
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
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _bufferingSub?.cancel();
    _errorSub?.cancel();
    _icySub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
