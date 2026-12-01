import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/track_order_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Simuliert die iTunes-Suche mit einer festen Trefferliste.
  http.Client itunesClient(
    List<Map<String, String>> results, {
    void Function(Uri url)? onRequest,
  }) {
    return MockClient((request) async {
      onRequest?.call(request.url);
      return http.Response(
        jsonEncode({'resultCount': results.length, 'results': results}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
  }

  group('StreamTitle zerlegen', () {
    test('trennt an allen unterstützten Trennzeichen', () {
      expect(parseStreamTitle('Interpret - Titel').artist, 'Interpret');
      expect(parseStreamTitle('Interpret - Titel').track, 'Titel');
      expect(parseStreamTitle('Interpret – Titel').artist, 'Interpret');
      expect(parseStreamTitle('INTERPRET|TITEL').track, 'TITEL');
      expect(parseStreamTitle('Interpret / Titel').artist, 'Interpret');
    });

    test('lässt Titel ohne Trennzeichen unangetastet', () {
      final parsed = parseStreamTitle('Nur ein Titel');
      expect(parsed.artist, isNull);
      expect(parsed.track, 'Nur ein Titel');
      expect(parsed.hasTwoParts, isFalse);
    });

    test('dreht die Zuordnung bei Titel-zuerst-Sendern', () {
      final parsed = parseStreamTitle(
        'drop dead - Olivia Rodrigo',
        titleFirst: true,
      );
      expect(parsed.artist, 'Olivia Rodrigo');
      expect(parsed.track, 'drop dead');
      expect(parsed.left, 'drop dead');
      expect(parsed.right, 'Olivia Rodrigo');
    });
  });

  group('Reihenfolge erkennen', () {
    test('erkennt Titel zuerst', () async {
      SharedPreferences.setMockInitialValues({});
      final service = TrackOrderService(
        client: itunesClient([
          {'trackName': 'drop dead', 'artistName': 'Olivia Rodrigo'},
        ]),
      );

      expect(await service.resolveOrder('drop dead', 'Olivia Rodrigo'), isTrue);

      service.dispose();
    });

    test('erkennt Interpret zuerst', () async {
      SharedPreferences.setMockInitialValues({});
      final service = TrackOrderService(
        client: itunesClient([
          {'trackName': 'drop dead', 'artistName': 'Olivia Rodrigo'},
        ]),
      );

      expect(
        await service.resolveOrder('Olivia Rodrigo', 'drop dead'),
        isFalse,
      );

      service.dispose();
    });

    test('erkennt Titel zuerst trotz Aufzählung mit x und &', () async {
      SharedPreferences.setMockInitialValues({});
      final service = TrackOrderService(
        client: itunesClient([
          {
            'trackName': 'Company',
            'artistName': 'Clean Bandit, Chlöe & OMAH LAY',
          },
        ]),
      );

      expect(
        await service.resolveOrder(
          'Company',
          'Clean Bandit x Chlöe x Omah Lay',
        ),
        isTrue,
      );

      service.dispose();
    });

    test('ignoriert Umlaute und Apostrophe beim Vergleich', () async {
      SharedPreferences.setMockInitialValues({});
      final service = TrackOrderService(
        client: itunesClient([
          {'trackName': "Sweet Child O' Mine", 'artistName': "Guns N' Roses"},
        ]),
      );

      // Titel zuerst: links steht der Song, rechts der Interpret.
      expect(
        await service.resolveOrder("Sweet Child O' Mine", 'Guns N Roses'),
        isTrue,
      );

      service.dispose();
    });

    test('liefert null ohne eindeutigen Treffer', () async {
      SharedPreferences.setMockInitialValues({});
      final service = TrackOrderService(
        client: itunesClient([
          {'trackName': 'Ganz anderer Titel', 'artistName': 'Anderer Künstler'},
        ]),
      );

      expect(await service.resolveOrder('drop dead', 'Olivia Rodrigo'), isNull);

      service.dispose();
    });

    test('fragt dieselbe Kombination nur einmal ab', () async {
      SharedPreferences.setMockInitialValues({});
      var requests = 0;
      final service = TrackOrderService(
        client: itunesClient([
          {'trackName': 'drop dead', 'artistName': 'Olivia Rodrigo'},
        ], onRequest: (_) => requests++),
      );

      await service.resolveOrder('drop dead', 'Olivia Rodrigo');
      await service.resolveOrder('drop dead', 'Olivia Rodrigo');

      expect(requests, 1);

      service.dispose();
    });

    test('merkt sich die Reihenfolge pro Sender dauerhaft', () async {
      SharedPreferences.setMockInitialValues({});
      final service = TrackOrderService(client: itunesClient(const []));

      await service.remember('de-njoy', titleFirst: true);
      expect(service.orderFor('de-njoy'), isTrue);

      // Ein neuer Service liest die gespeicherte Reihenfolge wieder ein.
      final reloaded = TrackOrderService(client: itunesClient(const []));
      await reloaded.ensureLoaded();
      expect(reloaded.orderFor('de-njoy'), isTrue);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TrackOrderService.prefsKey), contains('de-njoy'));

      service.dispose();
      reloaded.dispose();
    });
  });

  group('RadioPlayerService', () {
    const station = RadioStation(
      stationUuid: 'de-njoy',
      name: 'N-JOY',
      urlResolved: '',
    );

    test('korrigiert Titel und Interpret nach der Erkennung', () async {
      MediaKit.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final player = RadioPlayerService(
        trackOrder: TrackOrderService(
          client: itunesClient([
            {'trackName': 'drop dead', 'artistName': 'Olivia Rodrigo'},
          ]),
        ),
      );

      await player.playStation(station);
      await player.debugHandleStreamTitle('drop dead - Olivia Rodrigo');

      expect(player.artist, 'Olivia Rodrigo');
      expect(player.track, 'drop dead');

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TrackOrderService.prefsKey), contains('de-njoy'));

      player.dispose();
    });

    test('prüft die gespeicherte Reihenfolge einmal pro Sitzung', () async {
      MediaKit.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        TrackOrderService.prefsKey: jsonEncode({'de-njoy': true}),
      });
      var requests = 0;
      final player = RadioPlayerService(
        trackOrder: TrackOrderService(
          client: itunesClient([
            {'trackName': 'drop dead', 'artistName': 'Olivia Rodrigo'},
          ], onRequest: (_) => requests++),
        ),
      );

      await player.playStation(station);
      await player.debugHandleStreamTitle('drop dead - Olivia Rodrigo');

      expect(player.artist, 'Olivia Rodrigo');
      expect(player.track, 'drop dead');
      expect(requests, 1);

      // Weitere Titel nutzen die bestätigte Reihenfolge ohne neue Suche.
      await player.debugHandleStreamTitle(
        'Company - Clean Bandit x Chlöe x Omah Lay',
      );
      expect(requests, 1);

      player.dispose();
    });

    test('korrigiert eine falsch gespeicherte Reihenfolge', () async {
      MediaKit.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        TrackOrderService.prefsKey: jsonEncode({'de-njoy': true}),
      });
      final player = RadioPlayerService(
        trackOrder: TrackOrderService(
          client: itunesClient([
            {'trackName': 'drop dead', 'artistName': 'Olivia Rodrigo'},
          ]),
        ),
      );

      // Falsch gespeichert (Titel zuerst), der Sender sendet aber
      // „Interpret - Titel“.
      await player.playStation(station);
      await player.debugHandleStreamTitle('Olivia Rodrigo - drop dead');

      expect(player.artist, 'Olivia Rodrigo');
      expect(player.track, 'drop dead');

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(TrackOrderService.prefsKey),
        contains('"de-njoy":false'),
      );

      player.dispose();
    });
  });
}
