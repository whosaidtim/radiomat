import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/services/custom_stations_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('mergeOverride kombiniert Custom-Name mit Original-Metadaten', () async {
    final service = CustomStationsService();
    const original = RadioStation(
      stationUuid: 'de123',
      name: 'Originalname',
      urlResolved: 'https://example.com/stream',
      homepage: 'https://example.com',
      country: 'Germany',
      state: 'Berlin',
      tags: 'pop,rock',
      codec: 'MP3',
      bitrate: 128,
    );
    const override = RadioStation(
      stationUuid: 'de123',
      name: 'Mein Custom Name',
      urlResolved: 'https://example.com/stream',
      customLogoBase64: 'logo-daten',
      isCustom: true,
    );

    await service.setOverride(override);
    final merged = service.mergeOverride(original);

    expect(merged.name, 'Mein Custom Name');
    expect(merged.customLogoBase64, 'logo-daten');
    expect(merged.homepage, 'https://example.com');
    expect(merged.country, 'Germany');
    expect(merged.state, 'Berlin');
    expect(merged.tags, 'pop,rock');
    expect(merged.codec, 'MP3');
    expect(merged.bitrate, 128);
  });

  test('mergeOverride liefert den Sender unverändert ohne Override', () {
    final service = CustomStationsService();
    const original = RadioStation(
      stationUuid: 'de456',
      name: 'Original',
      urlResolved: 'https://example.com/stream',
    );

    final merged = service.mergeOverride(original);
    expect(merged.name, 'Original');
    expect(merged.isCustom, isFalse);
  });
}
