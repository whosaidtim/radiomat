import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/themes/mib2/mib2_custom_station_dialog.dart';

void main() {
  testWidgets('Bearbeiten übernimmt Custom-Namen und behält Metadaten', (
    tester,
  ) async {
    RadioStation? result;
    const existing = RadioStation(
      stationUuid: 'de123',
      name: 'Mein Custom Name',
      urlResolved: 'https://example.com/stream',
      homepage: 'https://example.com',
      country: 'Germany',
      state: 'Berlin',
      tags: 'pop,rock',
      codec: 'MP3',
      bitrate: 128,
      isCustom: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showCustomStationDialog(
                  context,
                  accentColor: Colors.blue,
                  existing: existing,
                );
              },
              child: const Text('öffnen'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('öffnen'));
    await tester.pumpAndSettle();

    expect(find.text('Mein Custom Name'), findsOneWidget);

    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.name, 'Mein Custom Name');
    expect(result!.stationUuid, 'de123');
    expect(result!.homepage, 'https://example.com');
    expect(result!.country, 'Germany');
    expect(result!.state, 'Berlin');
    expect(result!.tags, 'pop,rock');
    expect(result!.codec, 'MP3');
    expect(result!.bitrate, 128);
  });
}
