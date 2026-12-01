import 'package:flutter_test/flutter_test.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/services/notification_service.dart';
import 'package:radiomat/services/radio_player_service.dart';
import 'package:radiomat/services/settings_service.dart';
import 'package:radiomat/services/sleep_timer_service.dart';

/// Testplayer, der Lautstärke und Stopp-Aufrufe protokolliert, ohne einen
/// echten Stream zu öffnen.
class _RecordingPlayer extends RadioPlayerService {
  double _volume = 1.0;

  final List<double> volumes = <double>[];
  int stopCalls = 0;

  @override
  double get volume => _volume;

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume;
    volumes.add(volume);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Voreinstellungen decken 5 Minuten bis 24 Stunden ab', () {
    expect(minSleepTimerDuration, const Duration(seconds: 1));
    expect(sleepTimerPresets.map((preset) => preset.minutes).toList(), const [
      5,
      10,
      15,
      30,
      60,
      120,
      180,
      360,
      720,
      1440,
    ]);
    expect(maxSleepTimerDuration, const Duration(hours: 24));
  });

  test('Restzeit wird als mm:ss bzw. h:mm:ss formatiert', () {
    expect(formatSleepDuration(const Duration(seconds: 65)), '01:05');
    expect(
      formatSleepDuration(const Duration(hours: 2, minutes: 3, seconds: 4)),
      '2:03:04',
    );
  });

  test('Zeitraum liegt zwischen einer Sekunde und 24 Stunden', () async {
    final player = _RecordingPlayer();
    final timer = SleepTimerService(player: player);
    await timer.start(const Duration(seconds: 1));
    expect(timer.totalDuration, const Duration(seconds: 1));
    await timer.cancel(showNotification: false);

    await timer.start(const Duration(hours: 30));
    expect(timer.totalDuration, const Duration(hours: 24));
    await timer.cancel(showNotification: false);
    timer.dispose();
  });

  test(
    'Ausblenden verteilt sich bei kurzen Zeiträumen auf die Laufzeit',
    () async {
      final timer = SleepTimerService(player: _RecordingPlayer());
      await timer.start(const Duration(seconds: 4));
      expect(timer.fadeWindow, const Duration(seconds: 4));
      expect(timer.isDirectStop, isFalse);

      await timer.start(const Duration(seconds: 2));
      expect(timer.fadeWindow, const Duration(seconds: 2));
      expect(timer.isDirectStop, isFalse);

      await timer.start(const Duration(seconds: 1));
      expect(timer.fadeWindow, const Duration(seconds: 1));
      expect(timer.isDirectStop, isTrue);

      await timer.start(const Duration(minutes: 5));
      expect(timer.fadeWindow, const Duration(seconds: 30));
      await timer.cancel(showNotification: false);
      timer.dispose();
    },
  );

  test('Bei einer Sekunde wird direkt auf 0 gesetzt', () async {
    final player = _RecordingPlayer();
    final timer = SleepTimerService(
      player: player,
      tickInterval: const Duration(milliseconds: 40),
    );
    await timer.start(const Duration(seconds: 1));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(player.volumes, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    expect(player.stopCalls, 1);
    expect(player.volumes, contains(0.0));
    timer.dispose();
  });

  test('Restzeit aktualisiert sich jede Sekunde', () async {
    var now = DateTime(2026);
    final timer = SleepTimerService(
      player: _RecordingPlayer(),
      clock: () => now,
      tickInterval: const Duration(milliseconds: 20),
    );
    var updates = 0;
    timer.addListener(() => updates++);
    await timer.start(const Duration(seconds: 10));
    expect(updates, 1);

    now = now.add(const Duration(milliseconds: 900));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(updates, 1, reason: 'innerhalb der ersten Sekunde kein Update');

    now = now.add(const Duration(milliseconds: 200));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(updates, 2);

    now = now.add(const Duration(seconds: 2));
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(updates, 3);

    await timer.cancel(showNotification: false);
    timer.dispose();
  });

  test('Lautstärke blendet aus und der Stream wird bei 0 gestoppt', () async {
    final player = _RecordingPlayer();
    final notifications = NotificationService();
    final messages = <String>[];
    final subscription = notifications.notifications.listen(
      (notification) => messages.add(notification.message),
    );
    final timer = SleepTimerService(
      player: player,
      notifications: notifications,
      fadeDuration: const Duration(milliseconds: 900),
      tickInterval: const Duration(milliseconds: 40),
      minDuration: Duration.zero,
    );

    await timer.start(const Duration(milliseconds: 1800));
    expect(timer.isActive, isTrue);

    // Mitten im Ausblenden: leiser, aber noch nicht gestoppt.
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    expect(player.volumes.isNotEmpty, isTrue);
    expect(player.volumes.last, lessThan(1.0));
    expect(player.volumes.last, greaterThan(0.0));
    expect(player.stopCalls, 0);
    expect(timer.isFading, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(player.stopCalls, 1);
    expect(timer.isActive, isFalse);
    expect(player.volumes, contains(0.0));
    // Nach dem Stopp wird die alte Lautstärke für den nächsten Sender
    // wiederhergestellt.
    expect(player.volume, closeTo(1.0, 0.001));
    expect(messages, contains('Sleep-Timer beendet'));

    await subscription.cancel();
    notifications.dispose();
    timer.dispose();
  });

  test('Abbruch stellt die Lautstärke wieder her und stoppt nicht', () async {
    final player = _RecordingPlayer();
    final notifications = NotificationService();
    final messages = <String>[];
    final subscription = notifications.notifications.listen(
      (notification) => messages.add(notification.message),
    );
    final timer = SleepTimerService(
      player: player,
      notifications: notifications,
      fadeDuration: const Duration(milliseconds: 900),
      tickInterval: const Duration(milliseconds: 40),
      minDuration: Duration.zero,
    );

    await timer.start(const Duration(milliseconds: 1800));
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    await timer.cancel();
    // Broadcast-Streams liefern die Meldung erst im nächsten Microtask.
    await Future<void>.delayed(Duration.zero);

    expect(timer.isActive, isFalse);
    expect(player.stopCalls, 0);
    expect(player.volume, closeTo(1.0, 0.001));
    expect(messages, contains('Sleep-Timer abgebrochen'));

    await subscription.cancel();
    notifications.dispose();
    timer.dispose();
  });

  test('Ausblenden beginnt bei der eingestellten Ausgangslautstärke', () async {
    final player = _RecordingPlayer();
    await player.setVolume(0.6);
    final timer = SleepTimerService(
      player: player,
      fadeDuration: const Duration(milliseconds: 900),
      tickInterval: const Duration(milliseconds: 40),
      minDuration: Duration.zero,
    );
    await timer.start(const Duration(milliseconds: 1800));
    await Future<void>.delayed(const Duration(milliseconds: 1000));

    expect(player.volumes.isNotEmpty, isTrue);
    expect(player.volumes.last, lessThan(0.6));
    expect(player.volumes.last, greaterThan(0.0));

    await Future<void>.delayed(const Duration(milliseconds: 1200));
    expect(player.volume, closeTo(0.6, 0.001));
    timer.dispose();
  });

  test(
    'Sleep-Timer-Dauer wird sekundengenau persistiert und begrenzt',
    () async {
      final settings = SettingsService();
      await settings.setSleepTimerSeconds(90000);
      expect(settings.sleepTimerSeconds, 86400);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('radiomat_sleep_timer_seconds'), 86400);

      final loaded = SettingsService();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(loaded.sleepTimerSeconds, 86400);

      await settings.setSleepTimerSeconds(1);
      expect(settings.sleepTimerSeconds, 1);
      await settings.setSleepTimerSeconds(null);
      final cleared = SettingsService();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(cleared.sleepTimerSeconds, isNull);

      settings.dispose();
      loaded.dispose();
      cleared.dispose();
    },
  );

  test('Alte Minuten-Einstellung wird als Sekunden gelesen', () async {
    SharedPreferences.setMockInitialValues({'radiomat_sleep_timer_minutes': 5});
    final settings = SettingsService();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(settings.sleepTimerSeconds, 300);
    settings.dispose();
  });
}
