import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

import '../models/radio_station.dart';
import 'auto_browse_labels.dart';
import 'custom_stations_service.dart';
import 'favorites_service.dart';
import 'image_loader_io.dart';
import 'logo_cache_service.dart';
import 'radio_browser_api.dart';
import 'radio_player_service.dart';
import 'settings_service.dart';

/// Wurzel-IDs des Android-Auto-Browse-Trees.
const String mediaRootFavorites = 'radiomat_root_favorites';
const String mediaRootBrowse = 'radiomat_root_browse';
const String mediaRootCountries = 'radiomat_root_countries';
const String mediaRootCategories = 'radiomat_root_categories';

/// Präfix für Länder- und Kategorie-Ordner.
const String mediaCountryPrefix = 'country:';
const String mediaTagPrefix = 'tag:';
const String mediaStatePrefix = 'state:';
const String mediaAllPrefix = 'all:';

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
    _announceBrowseRoot();
  }

  /// Android Auto muss die Browse-Wurzel einmalig ankündigen.
  /// `audio_service_mpris` (Linux) implementiert `notifyChildrenChanged`
  /// nicht und würde mit einer UnimplementedError den App-Start abbrechen.
  void _announceBrowseRoot() {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    unawaited(_notifyChildrenSafely());
  }

  Future<void> _notifyChildrenSafely([String parentId = mediaRootTop]) async {
    try {
      // ignore: deprecated_member_use
      await AudioServiceBackground.notifyChildrenChanged(parentId);
    } catch (e) {
      debugPrint('Browse-Änderung konnte nicht angekündigt werden: $e');
    }
  }

  /// Sender, deren Logo-Auflösung bereits im Hintergrund läuft.
  final Set<String> _logoResolutionsInFlight = {};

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

  /// Zwischenspeicher für die Browse-Welt (Länder, Kategorien, Sender).
  List<RadioCountry>? _countries;
  List<RadioState>? _states;
  Map<String, int>? _tagCounts;
  final Map<String, RadioStation> _browsedStations = {};

  /// Gewählte Sortierung der Android-Auto-Bibliothek.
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
    // Auch das Now-Playing-Item aktualisieren: Eine Umbenennung/ein
    // Logo-Wechsel muss sofort in Android Auto sichtbar werden, nicht
    // erst beim nächsten Senderwechsel.
    unawaited(_publishMediaItem());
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
    final textCase = customStations.radioTextCaseFor(
      station,
      settings.displayConfig.radioTextCase,
    );
    switch (field) {
      case PlayerDisplayField.stationName:
        return customStations.effectiveName(station);
      case PlayerDisplayField.title:
        return formatRadioText(
          player.track?.trim() ?? '',
          textCase,
        );
      case PlayerDisplayField.artist:
        return formatRadioText(
          player.artist?.trim() ?? '',
          textCase,
        );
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
    if (uri == null && override.isEmpty) {
      // Kein eigenes/cached Logo: Auflösung im Hintergrund anstoßen, damit
      // Android Auto beim nächsten Öffnen den echten Senderlogo zeigt
      // (nicht nur das oft winzige Favicon). Blockiert die Browse-Antwort
      // nicht.
      _resolveLogoInBackground(station);
    }
    // Nie ohne Icon: zuerst Favicon, dann das App-Icon als letztes Fallback.
    return uri ?? _faviconUri(station) ?? await logoCache.fallbackArtUri();
  }

  /// Löst das Logo eines nur in Android Auto sichtbaren Senders im
  /// Hintergrund auf (Resolver wie in der Senderliste) und aktualisiert
  /// danach Queue, Now-Playing und die betroffenen Browse-Ordner.
  void _resolveLogoInBackground(RadioStation station) {
    final uuid = station.stationUuid;
    if (uuid.isEmpty || _disposed) return;
    if (customStations.effectiveLogo(station).isNotEmpty) return;
    if (!_logoResolutionsInFlight.add(uuid)) return;
    unawaited(() async {
      try {
        await logoCache.ensureLoaded();
        if (_disposed) return;
        final bytes = await resolveStationLogo(
          cacheKey: uuid,
          faviconUrl: customStations.effectiveFavicon(station).trim(),
          homepageUrl: station.homepage,
          streamUrl: station.urlResolved,
        );
        if (bytes == null || _disposed) return;
        await logoCache.saveLogo(uuid, bytes);
        // Quadratische Datei schreiben, damit content:// sofort gilt.
        await logoCache.fileUriFor(uuid);
        if (_disposed) return;
        unawaited(_publishQueue());
        unawaited(_publishMediaItem());
        await _notifyParentsOf(station);
      } catch (e) {
        debugPrint('AA-Logo-Auflösung fehlgeschlagen: $e');
      } finally {
        _logoResolutionsInFlight.remove(uuid);
      }
    }());
  }

  /// Meldet Android Auto alle Browse-Ordner, in denen der Sender auftaucht.
  Future<void> _notifyParentsOf(RadioStation station) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final parents = <String>{
      mediaRootTop,
      mediaRootFavorites,
      if (station.country.trim().isNotEmpty)
        '$mediaCountryPrefix${station.country.trim()}',
      if (station.state.trim().isNotEmpty)
        '$mediaStatePrefix${station.state.trim()}',
      for (final tag in station.tagSet) '$mediaTagPrefix$tag',
    };
    for (final parentId in parents) {
      await _notifyChildrenSafely(parentId);
    }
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
            album: stationName,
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

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    debugPrint('AA_CUSTOM $name extras=$extras');
    return null;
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

  /// Task wurde aus den Recents entfernt: bewusst nichts tun. Der Dienst
  /// läuft mit `stopWithTask="false"` weiter und bleibt für Android Auto
  /// bindbar; ein Stop hier würde AA die Verbindung kappen.
  @override
  Future<void> onTaskRemoved() async {}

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
    final browsed = _browsedStations[uuid];
    if (browsed != null) return browsed;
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

  /// Browsbarer Ordner (kein direkt abspielbarer Sender).
  MediaItem _folderItem(
    String id,
    String title, {
    String? subtitle,
    Uri? artUri,
  }) {
    return MediaItem(
      id: id,
      title: title,
      displaySubtitle: subtitle,
      artUri: artUri,
      playable: false,
      extras: <String, dynamic>{
        AndroidContentStyle.browsableHintKey:
            AndroidContentStyle.listItemHintValue,
      },
    );
  }

  /// Merkt sich API-Sender, damit `playFromMediaId` sie später findet.
  Future<List<MediaItem>> _stationItems(List<RadioStation> stations) async {
    for (final station in stations) {
      if (station.stationUuid.isEmpty) continue;
      _browsedStations[station.stationUuid] = station;
    }
    // Nicht unbegrenzt wachsen lassen (Insertion-Order-Map).
    while (_browsedStations.length > 500) {
      _browsedStations.remove(_browsedStations.keys.first);
    }
    return Future.wait(stations.map(_fullMediaItemFor));
  }

  Future<List<RadioCountry>> _sortedCountries() async {
    _countries ??= await RadioBrowserApi.getCountries(sortByCount: true);
    final sorted = List<RadioCountry>.from(_countries!);
    sorted.sort((a, b) => b.stationCount.compareTo(a.stationCount));
    return sorted;
  }

  Future<List<MediaItem>> _folderItemsForCountries(
    List<RadioCountry> countries,
  ) async {
    return Future.wait(
      countries.take(60).map((country) async {
        final flag = await logoCache.flagUri(country.isoCode);
        return _folderItem(
          '$mediaCountryPrefix${country.name}',
          autoCountryLabel(country.name, country.isoCode),
          subtitle: '${country.stationCount} Sender',
          artUri: flag,
        );
      }),
    );
  }

  Future<List<MapEntry<String, int>>> _sortedTags() async {
    _tagCounts ??= await RadioBrowserApi.getTagCounts(limit: 200);
    final sorted = List<MapEntry<String, int>>.from(_tagCounts!.entries);
    sorted.sort(
      (a, b) =>
          autoTagLabel(a.key)
              .toLowerCase()
              .compareTo(autoTagLabel(b.key).toLowerCase()),
    );
    return sorted;
  }

  List<RadioStation> _sortedStationItems(List<RadioStation> stations) {
    final sorted = List<RadioStation>.from(stations);
    sorted.sort((a, b) => b.votes.compareTo(a.votes));
    return sorted;
  }

  /// Bundesländer/Staaten eines Landes inklusive "Alle Sender".
  Future<List<MediaItem>> _countryChildren(
    String country,
    String isoCode,
  ) async {
    final items = <MediaItem>[
      _folderItem('$mediaAllPrefix$country', 'Alle Sender'),
    ];
    if (isoCode.toUpperCase() == 'DE') {
      for (final state in _germanStates) {
        items.add(_folderItem('$mediaStatePrefix$state', state));
      }
      return items;
    }
    _states ??= await RadioBrowserApi.getStates();
    final states =
        _states!
            .where(
              (state) =>
                  state.countryCode.toUpperCase() == isoCode.toUpperCase(),
            )
            .toList()
          ..sort((a, b) => b.stationCount.compareTo(a.stationCount));
    for (final state in states.take(20)) {
      items.add(
        _folderItem(
          '$mediaStatePrefix${state.name}',
          state.name,
          subtitle: '${state.stationCount} Sender',
        ),
      );
    }
    return items;
  }

  static const List<String> _germanStates = [
    'Baden-Württemberg',
    'Bayern',
    'Berlin',
    'Brandenburg',
    'Bremen',
    'Hamburg',
    'Hessen',
    'Mecklenburg-Vorpommern',
    'Niedersachsen',
    'Nordrhein-Westfalen',
    'Rheinland-Pfalz',
    'Saarland',
    'Sachsen',
    'Sachsen-Anhalt',
    'Schleswig-Holstein',
    'Thüringen',
  ];

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    // Android Auto fragt die Bibliothek ggf. bevor die App sichtbar ist.
    await _ensureLibraryLoaded();
    const maxItems = 60;

    if (parentMediaId == mediaRootTop) {
      return [
        _folderItem(mediaRootFavorites, 'Favoriten'),
        _folderItem(mediaRootBrowse, 'Senderliste'),
      ];
    }

    if (parentMediaId == mediaRootFavorites) {
      return _stationItems(_favoriteStations());
    }

    if (parentMediaId == mediaRootBrowse) {
      return [
        _folderItem(mediaRootCountries, 'Sender nach Land'),
        _folderItem(mediaRootCategories, 'Sender nach Kategorie'),
      ];
    }

    if (parentMediaId == mediaRootCountries) {
      final countries = await _sortedCountries();
      return await _folderItemsForCountries(countries);
    }

    if (parentMediaId == mediaRootCategories) {
      final tags = await _sortedTags();
      return tags
          .take(maxItems)
          .map(
            (entry) => _folderItem(
              '$mediaTagPrefix${entry.key}',
              autoTagLabel(entry.key),
              subtitle: '${entry.value} Sender',
            ),
          )
          .toList();
    }

    if (parentMediaId.startsWith(mediaCountryPrefix)) {
      final country = parentMediaId.substring(mediaCountryPrefix.length);
      RadioCountry? match;
      for (final item in _countries ?? const <RadioCountry>[]) {
        if (item.name.toLowerCase() == country.toLowerCase()) {
          match = item;
          break;
        }
      }
      return _countryChildren(country, match?.isoCode ?? '');
    }

    if (parentMediaId.startsWith(mediaAllPrefix)) {
      final country = parentMediaId.substring(mediaAllPrefix.length);
      final stations = await RadioBrowserApi.getByCountry(
        country,
        limit: maxItems,
      );
      return _stationItems(_sortedStationItems(stations));
    }

    if (parentMediaId.startsWith(mediaStatePrefix)) {
      final state = parentMediaId.substring(mediaStatePrefix.length);
      final stations = await RadioBrowserApi.getByState(state, limit: maxItems);
      return _stationItems(_sortedStationItems(stations));
    }

    if (parentMediaId.startsWith(mediaTagPrefix)) {
      final tag = parentMediaId.substring(mediaTagPrefix.length);
      final stations = await RadioBrowserApi.getByTag(tag, limit: maxItems);
      return _stationItems(_sortedStationItems(stations));
    }

    return const <MediaItem>[];
  }

  /// Suche in Android Auto (Tastatur oder Sprach Eingabe des Systems).
  @override
  Future<List<MediaItem>> search(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const <MediaItem>[];

    // Android Auto kann den aktuellen Browse-Kontext in den Extras mitschicken.
    final contextId = extras?.values.whereType<String>().firstWhere(
      (value) =>
          value.startsWith(mediaCountryPrefix) ||
          value.startsWith(mediaTagPrefix) ||
          value.startsWith(mediaStatePrefix),
      orElse: () => '',
    );
    String? country;
    String? tag;
    String? state;
    if (contextId != null && contextId.startsWith(mediaCountryPrefix)) {
      country = contextId.substring(mediaCountryPrefix.length);
    } else if (contextId != null && contextId.startsWith(mediaTagPrefix)) {
      tag = contextId.substring(mediaTagPrefix.length);
    } else if (contextId != null && contextId.startsWith(mediaStatePrefix)) {
      state = contextId.substring(mediaStatePrefix.length);
    }

    final results = await RadioBrowserApi.searchStations(
      trimmed,
      country: country,
      tag: tag,
      state: state,
      limit: 60,
    );
    return _stationItems(results);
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
