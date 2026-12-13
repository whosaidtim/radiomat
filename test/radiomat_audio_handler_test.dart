import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/favorites_service.dart';
import 'package:radiomat/services/logo_cache_service.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/settings_service.dart';
import 'package:radiomat/services/radiomat_audio_handler.dart';

/// Player-Double: protokolliert, welche Sender gestartet werden.
class _FakePlayer extends RadioPlayerService {
  _FakePlayer() : super(trackOrder: null);

  final List<RadioStation> played = [];
  RadioStation? _current;
  bool _playing = false;
  String? _artist;
  String? _track;
  String? _error;
  int resumeCalls = 0;

  @override
  RadioStation? get currentStation => _current;

  @override
  bool get isPlaying => _playing;

  @override
  bool get isBuffering => false;

  @override
  String? get artist => _artist;

  @override
  String? get track => _track;

  @override
  String? get errorMessage => _error;

  void setMetadata({String? artist, String? track, bool playing = true}) {
    _artist = artist;
    _track = track;
    _playing = playing;
    notifyListeners();
  }

  @override
  Future<void> playStation(RadioStation station) async {
    played.add(station);
    _current = station;
    _error = null;
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> togglePlayPause() async {
    _playing = !_playing;
    notifyListeners();
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> stop() async {
    _current = null;
    _playing = false;
    _artist = null;
    _track = null;
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  const a = RadioStation(stationUuid: 'a', name: 'N-JOY', urlResolved: 'url-a');
  const b = RadioStation(stationUuid: 'b', name: 'NDR 2', urlResolved: 'url-b');
  const c = RadioStation(
    stationUuid: 'c',
    name: 'ENERGY',
    urlResolved: 'url-c',
  );

  late _FakePlayer player;
  late FavoritesService favorites;
  late CustomStationsService customStations;
  late LogoCacheService logoCache;
  late SettingsService settings;
  late RadiomatAudioHandler handler;

  // Auf Linux implementiert audio_service_mpris notifyChildrenChanged nicht.
  // Die Handler-Tests müssen deshalb unter Linux-Plattform laufen, damit ein
  // versehentlicher Aufruf beim Start sofort auffällt.
  setUpAll(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
  });

  tearDownAll(() {
    debugDefaultTargetPlatformOverride = null;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    player = _FakePlayer();
    favorites = FavoritesService();
    customStations = CustomStationsService();
    logoCache = LogoCacheService();
    settings = SettingsService();
    // FavoritesService lädt asynchron; zuerst den Ladevorgang abschließen.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await favorites.setFavorite(0, 0, a);
    await favorites.setFavorite(0, 1, b);
    await favorites.setFavorite(0, 2, c);
    handler = RadiomatAudioHandler(
      player: player,
      favorites: favorites,
      customStations: customStations,
      logoCache: logoCache,
      settings: settings,
    );
  });

  tearDown(() {
    handler.disposeHandler();
    player.dispose();
    favorites.dispose();
    customStations.dispose();
    logoCache.dispose();
    settings.dispose();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 200));

  test(
    'Metadaten enthalten Sender, Titel, Interpret und Radiomat als Album',
    () async {
      // Interpret oben, Titel darunter – wie in den Einstellungen gewählt.
      await settings.setMainLine(PlayerDisplayField.artist);
      await settings.setSubLine1(PlayerDisplayField.title);
      await settings.setSubLine2(PlayerDisplayField.none);
      await player.playStation(a);
      player.setMetadata(artist: 'Alle Farben', track: 'Fading');
      await settle();

      final item = handler.mediaItem.value!;
      expect(item.id, '$mediaStationPrefix${a.stationUuid}');
      expect(item.title, 'Alle Farben');
      expect(item.artist, 'Fading');
      expect(item.album, 'N-JOY');
      expect(item.isLive, isTrue);
    },
  );

  test(
    'Miniplayer zeigt Titel und Interpret in der Setup-Reihenfolge',
    () async {
      await settings.setMainLine(PlayerDisplayField.artist);
      await settings.setSubLine1(PlayerDisplayField.title);
      await settings.setSubLine2(PlayerDisplayField.none);
      await player.playStation(a);
      player.setMetadata(artist: 'Clean Bandit', track: 'Solo');
      await settle();

      final item = handler.mediaItem.value!;
      expect(item.displayTitle, 'Clean Bandit');
      expect(item.displaySubtitle, 'Solo');
      expect(item.displayDescription, 'N-JOY');
    },
  );

  test('ohne ICY-Daten fällt der Titel auf den Sendernamen zurück', () async {
    await player.playStation(b);
    await settle();
    // Ohne ICY-Daten bleibt nur der Titel; der Interpret fällt auf den
    // Sendernamen zurück.
    expect(handler.mediaItem.value!.title, 'NDR 2');
    expect(handler.mediaItem.value!.artist, 'NDR 2');
  });

  test(
    'Änderung der Anzeigereihenfolge wirkt live auf System-Metadaten',
    () async {
      await player.playStation(a);
      player.setMetadata(artist: 'Alle Farben', track: 'Fading');
      await settle();
      // Standard (Sendername / Titel / Interpret): Titel groß, Interpret klein.
      expect(handler.mediaItem.value!.title, 'Fading');
      expect(handler.mediaItem.value!.artist, 'Alle Farben');

      await settings.setMainLine(PlayerDisplayField.artist);
      await settings.setSubLine1(PlayerDisplayField.title);
      await settings.setSubLine2(PlayerDisplayField.none);
      await settle();

      expect(handler.mediaItem.value!.title, 'Alle Farben');
      expect(handler.mediaItem.value!.artist, 'Fading');
    },
  );

  test('Genau drei Buttons: Prev, Pause, Next – ohne Stop-Button', () async {
    await player.playStation(a);
    expect(handler.playbackState.value.playing, isTrue);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.ready,
    );
    expect(
      handler.playbackState.value.controls,
      orderedEquals([
        MediaControl.skipToPrevious,
        MediaControl.pause,
        MediaControl.skipToNext,
      ]),
    );
    expect(
      handler.playbackState.value.systemActions,
      isNot(contains(MediaAction.stop)),
    );
  });

  test(
    'Pause-Button stoppt den Stream; Play startet denselben Sender erneut',
    () async {
      await player.playStation(a);
      await handler.pause();
      expect(player.currentStation, isNull);
      expect(handler.playbackState.value.controls, contains(MediaControl.play));

      await handler.play();
      expect(player.currentStation, a);
      expect(player.played, [a, a]);
      expect(
        handler.playbackState.value.controls,
        contains(MediaControl.pause),
      );
    },
  );

  test(
    'Play bei aktivem, pausiertem Sender nimmt denselben Stream wieder auf',
    () async {
      await player.playStation(a);
      player.setMetadata(
        artist: 'Alle Farben',
        track: 'Fading',
        playing: false,
      );
      await handler.play();
      expect(player.resumeCalls, 1);
      expect(player.currentStation, a);
      expect(player.played, hasLength(1)); // kein erneutes Öffnen des Streams
    },
  );

  test('skipToNext und skipToPrevious blättern durch die Favoriten', () async {
    await player.playStation(a);
    await handler.skipToNext();
    expect(player.currentStation, b);
    await handler.skipToNext();
    expect(player.currentStation, c);
    // Wrap-around
    await handler.skipToNext();
    expect(player.currentStation, a);
    await handler.skipToPrevious();
    expect(player.currentStation, c);
  });

  test('überschriebener Sendername wird in den Metadaten verwendet', () async {
    await customStations.setOverride(a.copyWith(name: 'Mein N-JOY'));
    await player.playStation(a);
    await settle();
    expect(handler.mediaItem.value!.album, 'Mein N-JOY');
  });

  test('Browse-Tree hat Favoriten, Länder und Kategorien', () async {
    final root = await handler.getChildren('root');
    expect(
      root.map((item) => item.id),
      orderedEquals([mediaRootFavorites, mediaRootBrowse]),
    );
    expect(root.every((item) => item.playable == false), isTrue);

    final browse = await handler.getChildren(mediaRootBrowse);
    expect(
      browse.map((item) => item.id),
      orderedEquals([mediaRootCountries, mediaRootCategories]),
    );

    final favs = await handler.getChildren(mediaRootFavorites);
    expect(
      favs.map((item) => item.title),
      containsAll(['N-JOY', 'NDR 2', 'ENERGY']),
    );
  });

  test('leere Suche liefert keine Ergebnisse', () async {
    expect(await handler.search(''), isEmpty);
    expect(await handler.search('   '), isEmpty);
  });

  test('Jeder Sender im Browse-Tree hat ein Artwork', () async {
    final favs = await handler.getChildren(mediaRootFavorites);
    expect(favs, hasLength(3));
    expect(favs.every((item) => item.artUri != null), isTrue);
  });

  test(
    'AA-Bibliothek zeigt Override-Name und eigenes Logo statt Favicon',
    () async {
      // path_provider mocken, damit fileUriFor die quadratische Logo-Datei
      // schreiben kann (Linux-Plattform der Tests → file://-URI).
      final tmp = Directory.systemTemp.createTempSync('radiomat_aa_test_');
      addTearDown(() => tmp.deleteSync(recursive: true));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => tmp.path,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding
            .instance
            .defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('plugins.flutter.io/path_provider'),
              null,
            ),
      );

      const tinyPng =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
      await customStations.setOverride(
        c.copyWith(
          name: 'Mein ENERGY',
          favicon: 'https://example.com/favicon.png',
          customLogoBase64: tinyPng,
        ),
      );
      await settle();

      final favs = await handler.getChildren(mediaRootFavorites);
      final item = favs.singleWhere(
        (entry) => entry.id == '$mediaStationPrefix${c.stationUuid}',
      );
      expect(item.title, 'Mein ENERGY');
      expect(item.album, 'Mein ENERGY');
      // Eigenes Logo (Datei) statt HTTP-Favicon.
      expect(item.artUri, isNotNull);
      expect(item.artUri!.scheme, 'file');
      expect(item.artUri!.path, endsWith('art_sq_c.png'));

      // Auch die Queue (Now-Playing-Nachfolger in AA) nutzt die Overrides.
      final queueTitles = handler.queue.value
          .map((entry) => entry.title)
          .toList();
      expect(queueTitles, contains('Mein ENERGY'));
    },
  );

  test(
    'Umbenennung eines eigenen Senders wirkt in Favoriten und AA-Bibliothek',
    () async {
      const d = RadioStation(
        stationUuid: 'd',
        name: 'Klassik Radio - Live',
        urlResolved: 'url-d',
        isCustom: true,
      );
      // Favorit speichert eine Kopie mit dem alten Namen.
      await favorites.setFavorite(0, 3, d);
      await customStations.addStation(d);
      // Später wird der eigene Sender umbenannt und bekommt ein Logo.
      await customStations.updateStation(
        d.copyWith(name: 'Klassik Radio', customLogoBase64: 'QUJD'),
      );

      // Der Snapshot im Favoriten darf den alten Namen nicht zeigen.
      expect(customStations.effectiveName(d), 'Klassik Radio');
      expect(customStations.effectiveLogo(d), 'QUJD');

      final favs = await handler.getChildren(mediaRootFavorites);
      final item = favs.singleWhere(
        (entry) => entry.id == '$mediaStationPrefix${d.stationUuid}',
      );
      expect(item.title, 'Klassik Radio');
    },
  );

  test('Nach Stopp folgt das Album einer Umbenennung', () async {
    await player.playStation(a);
    await settle();
    await handler.stop();
    await settle();
    expect(handler.mediaItem.value!.album, 'N-JOY');

    await customStations.setOverride(a.copyWith(name: 'Mein N-JOY'));
    await settle();

    expect(handler.mediaItem.value!.album, 'Mein N-JOY');
    expect(handler.mediaItem.value!.displayTitle, 'Mein N-JOY');
  });

  test('playFromMediaId startet den passenden Sender direkt', () async {
    await handler.playFromMediaId('$mediaStationPrefix${c.stationUuid}');
    expect(player.currentStation, c);
    expect(player.played, [c]);
  });

  test('Stopp behält den letzten Sender als Last State', () async {
    await player.playStation(a);
    await settle();
    await handler.stop();
    await settle();

    expect(player.currentStation, isNull);
    // Die Benachrichtigung zeigt weiter den Sender, nicht Radiomat/Webradio.
    expect(handler.mediaItem.value!.id, '${mediaStationPrefix}a');
    // Ohne laufenden Sender steht nur noch der Sendername oben.
    expect(handler.mediaItem.value!.displayTitle, 'N-JOY');
    expect(handler.mediaItem.value!.displaySubtitle, '');
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.ready,
    );
    expect(handler.playbackState.value.playing, isFalse);
  });
}
