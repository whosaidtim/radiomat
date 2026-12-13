import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:radiomat/models/ambient_colors.dart';
import 'package:radiomat/models/favorite_slot.dart';
import 'package:radiomat/models/favorites_page.dart';
import 'package:radiomat/models/radio_station.dart';
import 'package:radiomat/models/radiomat_export.dart';
import 'package:radiomat/services/export_import_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmpDir;

  setUp(() {
    tmpDir = Directory.systemTemp.createTempSync('radiomat_backup_test_');
  });

  tearDown(() {
    tmpDir.deleteSync(recursive: true);
  });

  test('loadBackupFile liest eine gültige .radiomat-Datei', () async {
    final export = RadiomatExport(
      ambientColors: AmbientColors(),
      favoritesPages: [
        FavoritesPage(slots: [
          FavoriteSlot(
            station: RadioStation(
              stationUuid: 'test-1',
              name: 'Test Sender',
              urlResolved: 'https://example.com/stream',
            ),
          ),
        ]),
      ],
    );
    final file = File('${tmpDir.path}/backup.radiomat')
      ..writeAsStringSync(ExportImportService.exportToJson(
        ambientColors: export.ambientColors,
        favoritesPages: export.favoritesPages,
      ));

    final loaded = await ExportImportService.loadBackupFile(file.path);
    expect(loaded, isNotNull);
    expect(loaded!.schemaVersion, RadiomatExport.currentSchemaVersion);
    expect(loaded.favoritesPages, hasLength(1));
    expect(
      loaded.favoritesPages.single.slots.first.station?.name,
      'Test Sender',
    );
  });

  test('backupPathFromArguments findet .radiomat-Argumente', () {
    expect(
      ExportImportService.backupPathFromArguments([
        '/home/user/Downloads/backup.radiomat',
      ]),
      '/home/user/Downloads/backup.radiomat',
    );
    expect(
      ExportImportService.backupPathFromArguments(['--flag', 'x.RADIOMAT']),
      'x.RADIOMAT',
    );
    expect(ExportImportService.backupPathFromArguments([]), isNull);
    expect(
      ExportImportService.backupPathFromArguments(['song.mp3', '--verbose']),
      isNull,
    );
  });

  test('loadBackupFile gibt null bei ungültigen Dateien', () async {
    final invalid = File('${tmpDir.path}/kaputt.radiomat')
      ..writeAsStringSync('das ist kein JSON');
    expect(await ExportImportService.loadBackupFile(invalid.path), isNull);
    expect(
      await ExportImportService.loadBackupFile('${tmpDir.path}/fehlt.radiomat'),
      isNull,
    );
  });
}
