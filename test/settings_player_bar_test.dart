import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/services/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Player-Leiste ist standardmäßig aktiv', () async {
    final settings = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(settings.showPlayerBar, isTrue);
  });

  test('Deaktivierung der Player-Leiste wird dauerhaft gespeichert', () async {
    final settings = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await settings.setShowPlayerBar(false);
    expect(settings.showPlayerBar, isFalse);

    final reloaded = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(reloaded.showPlayerBar, isFalse);
  });
}
