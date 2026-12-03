import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import '../models/radio_station.dart';
import 'custom_stations_service.dart';
import 'favorites_service.dart';
import 'logo_cache_service.dart';
import 'radio_player_service.dart';
import 'settings_service.dart';

/// Wurzel-IDs des Android-Auto-Browse-Trees.
const String mediaRootFavorites = 'radiomat_root_favorites';
const String mediaRootCustom = 'radiomat_root_custom';

/// `audio_service` verwendet für die Root-Ebene die feste ID `root`.
const String mediaRootTop = 'root';

/// Präfix für die `mediaId` abspielbarer Sender (`station:<uuid>`).
const String mediaStationPrefix = 'station:';

/// Systemweite Mediensteuerung für Radiomat.
///
/// Der Handler spiegelt den bestehenden [RadioPlayerService] in
/// `audio_service`: Playback-State, Metadaten und Warteschlange werden an das
/// Betriebssystem gemeldet (Android MediaSession, Linux MPRIS, Desktop-/
/// Headset-Controls). Systembefehle werden zurück an den Player und die
/// gespeicherten Favoriten geleitet. Über `getChildren` stellt er außerdem
/// die Medienbibliothek für Android Auto bereit.
class RadiomatAudioHandler extends BaseAudioHandler {
  RadiomatAudioHandler({
    required this.player,
    required this.favorites,
    required this.customStations,
    required this.logoCache,
    required this.settings,
  }) {
    player.addListener(_onPlayerChanged);
    favorites.addListener(_onFavoritesChanged);
    customStations.addListener(_onFavoritesChanged);
    logoCache.addListener(_onFavoritesChanged);
    settings.addListener(_onSettingsChanged);
    _configureAudioSession();
    _publishState();
    unawaited(_publishMediaItem());
    unawaited(_publishQueue());
  }

  final RadioPlayerService player;
  final FavoritesService favorites;
  final CustomStationsService customStations;
  final LogoCacheService logoCache;
  final SettingsService settings;

  bool _disposed = false;

  /// `media_kit` fordert selbst keinen Android-Audio-Fokus an. Ohne aktive
  /// AudioSession bleibt Android Auto beim zuletzt fokussierten Player (z. B.
  /// Spotify), obwohl unser Stream läuft.
  AudioSession? _session;

  /// Verhindert, dass ein späteres asynchrones Artwork-Update ein
  /// zwischenzeitlich neueres Metadaten-Update überschreibt.
  int _metadataGeneration = 0;
  int _queueGeneration = 0;
  String? _lastMediaSignature;

  /// Letztes vollständiges MediaItem. Bleibt nach dem Stoppen erhalten, damit
  /// die System-Benachrichtigung weiter den Sender zeigt (Last State).
  MediaItem? _lastStationItem;

  /// `true`, wenn eine vorübergehende Unterbrechung (Anruf, Navi-Ansage)
  /// aktiv ist. Danach wird die Wiedergabe automatisch fortgesetzt.
  bool _pausedByInterruption = false;

  /// Letzte Senderliste in der Reihenfolge Favoriten-Seite/Slot.
  List<RadioStation> _orderedFavorites = [];

  /// Letzte Sender, die über das System gestartet wurden (für "Zuletzt gehört").
  final List<RadioStation> _recent = [];

  // ---------------------------------------------------------------------------
  // Initialisierung & Audio-Fokus
  // ---------------------------------------------------------------------------

  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      if (_disposed) return;
      _session = session;
      await session.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.allowBluetooth,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          // Musikstream mit voller Bandbreite – nicht Sprachkanal/Telefonie.
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          // Nicht nur ducken: bei temporärem Fokusverlust wirklich pausieren
          // und nach Rückgabe fortsetzen.
          androidWillPauseWhenDucked: true,
        ),
      );
      session.interruptionEventStream.listen(_onInterruption);
      session.becomingNoisyEventStream.listen((_) {
        // Kopfhörer getrennt: Wiedergabe pausieren, aber den Sender behalten.
        unawaited(_pauseForInterruption());
      });
    } catch (e) {
      debugPrint('Audio-Session-Konfiguration fehlgeschlagen: $e');
    }
  }

  void _onInterruption(AudioInterruptionEvent event) {
    if (event.begin) {
      if (player.isPlaying) {
        _pausedByInterruption = true;
        unawaited(_pauseForInterruption());
      }
    } else if (_pausedByInterruption) {
      _pausedByInterruption = false;
      // Nur fortsetzen, wenn der Sender noch aktiv ist.
      if (player.hasActiveStation) unawaited(_resumeAfterInterruption());
    }
  }

  // ---------------------------------------------------------------------------
  // Kopplung an den Player
  // ---------------------------------------------------------------------------

  void _onPlayerChanged() {
    if (_disposed) return;
    _publishState();
    unawaited(_publishMediaItem());
    _rememberCurrentStation();
  }

  void _onFavoritesChanged() {
    if (_disposed) return;
    unawaited(_publishQueue());
  }

  void _onSettingsChanged() {
    if (_disposed) return;
    // Die Anzeigereihenfolge kann sich jederzeit ändern.
    _lastMediaSignature = null;
    unawaited(_publishMediaItem());
  }

  /// Löst ein Anzeigefeld exakt wie die Player-Views auf (kein Land-Fallback,
  /// wenn Titel/Interpret noch keine ICY-Daten haben).
  String _resolveField(PlayerDisplayField field, RadioStation station) {
    switch (field) {
      case PlayerDisplayField.stationName:
        return customStations.effectiveName(station);
      case PlayerDisplayField.title:
        return player.track?.trim() ?? '';
      case PlayerDisplayField.artist:
        return player.artist?.trim() ?? '';
      case PlayerDisplayField.country:
        return [
          station.country,
          station.state,
        ].where((s) => s.isNotEmpty).join(' · ');
      case PlayerDisplayField.none:
        return '';
    }
  }

  /// Alle belegten Favoriten in der Reihenfolge Seite → Slot.
  List<RadioStation> _favoriteStations() => favorites.pages
      .expand((page) => page.slots)
      .where((slot) => slot.station != null)
      .map((slot) => slot.station!)
      .toList();

  void _rememberCurrentStation() {
    final station = player.currentStation;
    if (station == null) return;
    _recent.removeWhere((s) => s.stationUuid == station.stationUuid);
    _recent.insert(0, station);
    if (_recent.length > 10) _recent.removeRange(10, _recent.length);
  }

  /// Effektiver Name unter Berücksichtigung eigener Überschreibungen.
  String _effectiveName(RadioStation station) =>
      customStations.effectiveName(station);

  /// Schnelle Artwork-URI für Listen (Android Auto): nur HTTP-Favicons,
  /// damit das Öffnen eines Ordners keine Datei-Schreibvorgänge auslöst.
  Uri? _faviconUri(RadioStation station) {
    final favicon = customStations.effectiveFavicon(station).trim();
    return favicon.isEmpty ? null : Uri.tryParse(favicon);
  }

  /// Artwork-URI des aktuellen Senders: lokale Logo-Datei (kompakte
  /// `file://`-URI) oder HTTP-Favicon.
  ///
  /// Wichtig: Nie eine `data:`-URI mit dem kompletten Base64-Bild an das
  /// Betriebssystem schicken – das hängt MPRIS/D-Bus und die App auf.
  Future<Uri?> _artUri(RadioStation station) async {
    final override = customStations.effectiveLogo(station);
    Uri? uri;
    try {
      uri = await logoCache.fileUriFor(
        station.stationUuid,
        base64Override: override.isEmpty ? null : override,
      );
    } catch (e) {
      debugPrint('Logo-Datei nicht verfügbar: $e');
    }
    // Nie ohne Icon: zuerst Favicon, dann das App-Icon als letztes Fallback.
    return uri ?? _faviconUri(station) ?? await logoCache.fallbackArtUri();
  }

  /// MediaItem für die Warteschlange / den Browse-Tree.
  MediaItem _mediaItemFor(RadioStation station, {Uri? artUri}) {
    return MediaItem(
      id: '$mediaStationPrefix${station.stationUuid}',
      title: _effectiveName(station),
      album: _effectiveName(station),
      artist: _effectiveName(station),
      artUri: artUri ?? _faviconUri(station),
      playable: true,
      isLive: true,
      extras: <String, dynamic>{
        'stationUuid': station.stationUuid,
        'url': station.urlResolved,
      },
    );
  }

  Future<MediaItem> _fullMediaItemFor(RadioStation station) async {
    Uri? artUri;
    try {
      artUri = await _artUri(station);
    } catch (e) {
      debugPrint('Artwork nicht verfügbar: $e');
    }
    return _mediaItemFor(station, artUri: artUri);
  }

  Future<void> _publishMediaItem() async {
    final generation = ++_metadataGeneration;
    final station = player.currentStation;
    if (station == null) {
      // Nach dem Stoppen weiter den letzten Sender mit seinen Metadaten
      // anzeigen – genau wie im Player die zuletzt aktive Kachel. Erst wenn
      // noch nie ein Sender lief, erscheint der Radiomat-Platzhalter.
      final last = _lastStationItem;
      if (last != null) {
        _lastMediaSignature = 'last:$generation';
        // Kein Sender aktiv: nur noch den Sendernamen zeigen.
        final stationName = _recent.isNotEmpty
            ? _effectiveName(_recent.first)
            : (last.album ?? 'Radiomat');
        mediaItem.add(
          last.copyWith(
            title: stationName,
            artist: '',
            displayTitle: stationName,
            displaySubtitle: '',
            displayDescription: '',
          ),
        );
      } else {
        _lastMediaSignature = 'idle';
        // Kein `null`: das MPRIS-Plugin erwartet ein MediaItem mit Metadaten.
        mediaItem.add(
          const MediaItem(
            id: 'radiomat_idle',
            title: 'Radiomat',
            album: 'Radiomat',
            artist: 'Webradio',
            playable: false,
          ),
        );
      }
      return;
    }

    final name = _effectiveName(station);
    final cfg = settings.displayConfig;
    // System-Player haben genau zwei Textzeilen: Titel und Interpret. Wir
    // übernehmen die Reihenfolge aus dem Setup, betrachten dabei aber nur die
    // Felder Titel/Interpret. Der Sendername erscheint zusätzlich als Album,
    // damit alle drei Informationen sichtbar bleiben (z. B. Hauptzeile
    // Sendername, Zeile 2 Interpret, Zeile 3 Titel).
    final candidates = <String>[];
    for (final field in [cfg.mainLine, cfg.subLine1, cfg.subLine2]) {
      if (field != PlayerDisplayField.title &&
          field != PlayerDisplayField.artist) {
        continue;
      }
      final value = _resolveField(field, station);
      if (value.isNotEmpty) candidates.add(value);
    }
    final title = candidates.isNotEmpty ? candidates.first : name;
    final displayArtist = candidates.length > 1 ? candidates[1] : name;
    final signature =
        '${station.stationUuid}|${cfg.mainLine.name}|${cfg.subLine1.name}|${cfg.subLine2.name}|$title|$displayArtist|$name';
    if (signature == _lastMediaSignature) return;

    Uri? artUri;
    try {
      artUri = await _artUri(station);
    } catch (e) {
      debugPrint('Artwork nicht verfügbar: $e');
    }
    if (generation != _metadataGeneration || _disposed) return;
    _lastMediaSignature = signature;
    final item = _mediaItemFor(station).copyWith(
      title: title,
      artist: displayArtist,
      artUri: artUri,
      // Miniplayer: Titel/Interpret in der im Setup gewählten Reihenfolge.
      // Der Sendername steht nur im vollständigen Player als Album.
      displayTitle: title,
      displaySubtitle: displayArtist,
      displayDescription: name,
    );
    _lastStationItem = item;
    mediaItem.add(item);
  }

  Future<void> _publishQueue() async {
    final generation = ++_queueGeneration;
    _orderedFavorites = _favoriteStations();
    final items = await Future.wait(_orderedFavorites.map(_fullMediaItemFor));
    if (generation != _queueGeneration || _disposed) return;
    queue.add(items);
  }

  void _publishState() {
    final station = player.currentStation;
    final error = player.errorMessage;
    final processing = error != null
        ? AudioProcessingState.error
        : station == null && _lastStationItem != null
        ? AudioProcessingState.ready
        : station == null
        ? AudioProcessingState.idle
        : player.isBuffering
        ? AudioProcessingState.buffering
        : player.isPlaying
        ? AudioProcessingState.ready
        : AudioProcessingState.ready;

    // Genau drei native Buttons: Prev, Play/Pause, Next. `MediaControl.stop`
    // wird bewusst nicht verwendet – Android 13+ fügt dafür einen zusätzlichen
    // CustomAction-Button links ein. Der Pause-Button führt stattdessen die
    // Stopp-Aktion aus (siehe pause()).
    final controls = <MediaControl>[
      MediaControl.skipToPrevious,
      if (player.isPlaying) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
    ];

    playbackState.add(
      PlaybackState(
        controls: controls,
        androidCompactActionIndices: const [0, 1, 2],
        systemActions: const <MediaAction>{
          MediaAction.play,
          MediaAction.pause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        processingState: processing,
        playing: player.isPlaying,
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
        errorCode: error != null ? 1 : null,
        errorMessage: error,
        queueIndex: _indexOfStation(station),
      ),
    );
  }

  int? _indexOfStation(RadioStation? station) {
    if (station == null) return null;
    final index = _orderedFavorites.indexWhere(
      (s) => s.stationUuid == station.stationUuid,
    );
    return index >= 0 ? index : null;
  }

  // ---------------------------------------------------------------------------
  // System-Controls
  // ---------------------------------------------------------------------------

  Future<void> _ensureLibraryLoaded() async {
    await favorites.ensureLoaded();
    await customStations.ensureLoaded();
    await logoCache.ensureLoaded();
  }

  Future<void> _activateAudioSession() async {
    try {
      await _session?.setActive(true);
    } catch (e) {
      debugPrint('Audio-Session aktivieren fehlgeschlagen: $e');
    }
  }

  Future<void> _deactivateAudioSession() async {
    try {
      await _session?.setActive(false);
    } catch (e) {
      debugPrint('Audio-Session deaktivieren fehlgeschlagen: $e');
    }
  }

  @override
  Future<void> play() async {
    await _activateAudioSession();
    await _ensureLibraryLoaded();
    final station = player.currentStation;
    if (station == null) {
      // Nach dem Stopp den zuletzt gehörten Sender erneut starten – genau wie
      // ein zweiter Tipp auf die aktiv gewesene Kachel.
      if (_recent.isNotEmpty) {
        await player.playStation(_recent.first);
        return;
      }
      final items = _orderedFavorites;
      if (items.isEmpty) return;
      await player.playStation(items.first);
      return;
    }
    if (!player.isPlaying && !player.isBuffering) {
      await player.resume();
    }
  }

  /// Der System-Pause-Button stoppt den Stream und entfernt den Sender –
  /// identisch zum Antippen der aktiven Kachel. Danach zeigt die Oberfläche
  /// Play, womit derselbe Sender erneut gestartet wird.
  @override
  Future<void> pause() => stop();

  /// Echte Pause für Audio-Fokus-Unterbrechungen (Anruf, Navi, Kopfhörer).
  Future<void> _pauseForInterruption() async {
    if (player.isPlaying) await player.togglePlayPause();
  }

  Future<void> _resumeAfterInterruption() async {
    await player.resume();
  }

  @override
  Future<void> stop() async {
    _pausedByInterruption = false;
    await player.stop();
    await _deactivateAudioSession();
  }

  Future<void> _skip(int direction) async {
    await _activateAudioSession();
    await _ensureLibraryLoaded();
    final items = _favoriteStations();
    if (items.isEmpty) return;
    final current = player.currentStation;
    final index = current == null
        ? -1
        : items.indexWhere((s) => s.stationUuid == current.stationUuid);
    final next = (index + direction) % items.length;
    await player.playStation(items[next]);
  }

  @override
  Future<void> skipToNext() => _skip(1);

  @override
  Future<void> skipToPrevious() => _skip(-1);

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    if (mediaId.startsWith(mediaStationPrefix)) {
      final uuid = mediaId.substring(mediaStationPrefix.length);
      final station = _findStation(uuid);
      if (station != null) await player.playStation(station);
    }
  }

  RadioStation? _findStation(String uuid) {
    for (final station in _orderedFavorites) {
      if (station.stationUuid == uuid) return station;
    }
    for (final station in customStations.stations) {
      if (station.stationUuid == uuid) return station;
    }
    for (final station in _recent) {
      if (station.stationUuid == uuid) return station;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Android Auto Browse-Tree
  // ---------------------------------------------------------------------------

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    // Android Auto fragt die Bibliothek ggf. bevor die App sichtbar ist.
    await _ensureLibraryLoaded();
    if (parentMediaId == mediaRootTop) {
      return [
        MediaItem(
          id: mediaRootFavorites,
          title: 'Favoriten',
          album: 'Radiomat',
          playable: false,
        ),
        MediaItem(
          id: mediaRootCustom,
          title: 'Eigene Sender',
          album: 'Radiomat',
          playable: false,
        ),
      ];
    }
    if (parentMediaId == mediaRootFavorites) {
      return Future.wait(_favoriteStations().map(_fullMediaItemFor));
    }
    if (parentMediaId == mediaRootCustom) {
      return Future.wait(customStations.stations.map(_fullMediaItemFor));
    }
    return const <MediaItem>[];
  }

  @override
  Future<MediaItem?> getMediaItem(String mediaId) async {
    if (!mediaId.startsWith(mediaStationPrefix)) return null;
    final station = _findStation(mediaId.substring(mediaStationPrefix.length));
    return station == null ? null : _fullMediaItemFor(station);
  }

  void disposeHandler() {
    _disposed = true;
    player.removeListener(_onPlayerChanged);
    favorites.removeListener(_onFavoritesChanged);
    customStations.removeListener(_onFavoritesChanged);
    logoCache.removeListener(_onFavoritesChanged);
    settings.removeListener(_onSettingsChanged);
    playbackState.close();
    mediaItem.close();
    queue.close();
    queueTitle.close();
  }
}
