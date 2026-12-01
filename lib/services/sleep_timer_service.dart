import 'dart:async';

import 'package:flutter/foundation.dart';

import 'notification_service.dart';
import 'radio_player_service.dart';

/// Eine feste Sleep-Timer-Voreinstellung.
class SleepTimerPreset {
  final int minutes;
  final String label;

  const SleepTimerPreset(this.minutes, this.label);
}

/// Voreinstellungen von 5 Minuten bis 24 Stunden.
const List<SleepTimerPreset> sleepTimerPresets = [
  SleepTimerPreset(5, '5 Minuten'),
  SleepTimerPreset(10, '10 Minuten'),
  SleepTimerPreset(15, '15 Minuten'),
  SleepTimerPreset(30, '30 Minuten'),
  SleepTimerPreset(60, '1 Stunde'),
  SleepTimerPreset(120, '2 Stunden'),
  SleepTimerPreset(180, '3 Stunden'),
  SleepTimerPreset(360, '6 Stunden'),
  SleepTimerPreset(720, '12 Stunden'),
  SleepTimerPreset(1440, '24 Stunden'),
];

/// Kürzester und längster erlaubter Zeitraum.
const Duration minSleepTimerDuration = Duration(seconds: 1);
const Duration maxSleepTimerDuration = Duration(hours: 24);

/// Reguläre Dauer des Ausblendens am Ende des Sleep-Timers.
const Duration sleepTimerFadeDuration = Duration(seconds: 30);

/// Formatiert eine Restzeit als `mm:ss` bzw. `h:mm:ss`.
String formatSleepDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}

/// Sleep-Timer mit sanftem Ausblenden und anschließendem Stream-Stopp.
///
/// Der Dienst läuft unabhängig von der sichtbaren Ansicht, damit die
/// Wiedergabe auch beim Wechsel zwischen Player, Senderliste und Setup oder
/// zwischen den Cockpit-Themes rechtzeitig endet. Die Lautstärke wird am Ende
/// linear auf 0 gesenkt; danach wird der Stream gestoppt und die ursprüngliche
/// Lautstärke für die nächste Wiedergabe wiederhergestellt. Bei Zeiträumen
/// unter 30 Sekunden verteilt sich das Ausblenden auf die gesamte Laufzeit,
/// bei einer Sekunde wird direkt auf 0 gesetzt.
class SleepTimerService extends ChangeNotifier {
  SleepTimerService({
    required this.player,
    this.notifications,
    this.fadeDuration = sleepTimerFadeDuration,
    this.tickInterval = const Duration(milliseconds: 250),
    this.minDuration = minSleepTimerDuration,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final RadioPlayerService player;
  final NotificationService? notifications;
  final Duration fadeDuration;
  final Duration tickInterval;
  final Duration minDuration;
  final DateTime Function() _clock;

  Timer? _tickTimer;
  DateTime? _endsAt;
  Duration _total = Duration.zero;
  Duration _fadeWindow = Duration.zero;
  Duration _step = Duration.zero;
  bool _directStop = false;
  double _baseVolume = 1.0;
  bool _fading = false;
  bool _disposed = false;

  /// Letzte sekunde, die an die Oberfläche gemeldet wurde. Restzeit und
  /// Fortschritt aktualisieren sich dadurch einmal pro Sekunde live.
  int _lastReportedSecond = -1;

  /// Erhöht bei jedem Start/Abbruch, damit ein laufendes Ausblenden nicht in
  /// einen neuen Zeitraum hineinwirkt.
  int _generation = 0;

  /// Alle Lautstärke-Änderungen laufen in einer Kette, damit der finale
  /// Stopp erst nach dem letzten Ausblendeschritt passiert.
  Future<void> _volumeChain = Future<void>.value();

  bool get isActive => _endsAt != null && !_disposed;
  bool get isFading => _fading && isActive;

  /// Zeitfenster, über das die Lautstärke bei der aktuellen Laufzeit gesenkt
  /// wird. Bei kurzen Zeiträumen ist das die gesamte Restzeit.
  Duration get fadeWindow => _fadeWindow;

  /// Bei einer Sekunde wird ohne Zwischenschritte direkt auf 0 gesetzt.
  bool get isDirectStop => _directStop && isActive;

  /// Verbleibende Zeit; bei inaktivem Timer `Duration.zero`.
  Duration get remaining {
    final endsAt = _endsAt;
    if (endsAt == null) return Duration.zero;
    final left = endsAt.difference(_clock());
    return left > Duration.zero ? left : Duration.zero;
  }

  Duration get totalDuration => isActive ? _total : Duration.zero;

  /// Anteil der noch verbleibenden Zeit zwischen 0 und 1.
  double get progressLeft {
    if (!isActive || _total.inMilliseconds <= 0) return 0;
    final left = remaining.inMilliseconds / _total.inMilliseconds;
    return left < 0
        ? 0
        : left > 1
        ? 1
        : left;
  }

  /// Startet oder erneuert den Sleep-Timer. Werte über 24 Stunden werden
  /// begrenzt, kürzere als [minDuration] abgelehnt.
  Future<void> start(Duration duration) async {
    if (_disposed) return;
    var requested = duration;
    if (requested > maxSleepTimerDuration) requested = maxSleepTimerDuration;
    if (requested < minDuration) return;

    final generation = ++_generation;
    _tickTimer?.cancel();

    final base = _endsAt != null ? _baseVolume : player.volume;
    _baseVolume = base > 0 ? base : 1.0;
    if (_fading) {
      await _setVolume(_baseVolume);
      if (generation != _generation) return;
    }

    _fading = false;
    _total = requested;
    _fadeWindow = fadeDuration > requested ? requested : fadeDuration;
    _directStop = requested <= const Duration(seconds: 1);
    // Kurze Zeiträume brauchen feinere Schritte, damit das Ausblenden
    // tatsächlich über die gesamte Laufzeit verteilt wird.
    _step = requested < fadeDuration && !_directStop
        ? Duration(milliseconds: _shortStepMillis(requested.inMilliseconds))
        : tickInterval;
    _endsAt = _clock().add(requested);
    _tickTimer = Timer.periodic(_step, (_) => _tick());
    _lastReportedSecond = requested.inSeconds;
    notifyListeners();
    notifications?.show(
      'Sleep-Timer gestartet',
      detail: 'Die Wiedergabe endet in ${formatSleepDuration(requested)}.',
      type: RadiomatNotificationType.info,
    );
  }

  static int _shortStepMillis(int totalMillis) {
    final step = (totalMillis / 40).round();
    if (step < 20) return 20;
    if (step > 250) return 250;
    return step;
  }

  /// Bricht einen laufenden Sleep-Timer ab und stellt die Lautstärke wieder
  /// her. Ein bereits gestoppter Stream wird dadurch nicht erneut gestartet.
  Future<void> cancel({bool showNotification = true}) async {
    if (_disposed || _endsAt == null) return;
    _generation++;
    _tickTimer?.cancel();
    _tickTimer = null;
    _endsAt = null;
    _total = Duration.zero;
    _fadeWindow = Duration.zero;
    _lastReportedSecond = -1;
    if (_fading) {
      await _setVolume(_baseVolume);
      _fading = false;
    }
    notifyListeners();
    if (showNotification) {
      notifications?.show(
        'Sleep-Timer abgebrochen',
        type: RadiomatNotificationType.info,
      );
    }
  }

  void _tick() {
    if (_disposed || _endsAt == null) return;
    final left = remaining;
    if (left <= Duration.zero) {
      unawaited(_finish());
      return;
    }
    // Aufrunden: die Anzeige bleibt bei 10 s, bis tatsächlich eine
    // Sekunde vergangen ist, und springt dann auf 9 s.
    final seconds = (left.inMilliseconds / 1000).ceil();
    if (seconds != _lastReportedSecond) {
      _lastReportedSecond = seconds;
      notifyListeners();
    }
    if (!_directStop && left <= _fadeWindow) {
      _fading = true;
      final fraction = (left.inMilliseconds / _fadeWindow.inMilliseconds).clamp(
        0.0,
        1.0,
      );
      unawaited(_setVolume(_baseVolume * fraction));
    }
  }

  Future<void> _setVolume(double volume) async {
    final value = volume.clamp(0.0, 1.0);
    _volumeChain = _volumeChain.then((_) async {
      try {
        await player.setVolume(value);
      } catch (e) {
        debugPrint('Sleep-Timer-Lautstärkefehler: $e');
      }
    });
    await _volumeChain;
  }

  Future<void> _finish() async {
    final generation = _generation;
    _tickTimer?.cancel();
    _tickTimer = null;

    await _volumeChain;
    if (generation != _generation || _disposed) return;
    await _setVolume(0);
    if (generation != _generation || _disposed) return;
    await player.stop();
    if (generation != _generation || _disposed) return;

    // Der Stream ist gestoppt; für die nächste Wiedergabe den alten Wert
    // wiederherstellen, damit der Sender nicht stumm bleibt.
    await _setVolume(_baseVolume);
    if (generation != _generation || _disposed) return;

    _endsAt = null;
    _total = Duration.zero;
    _fadeWindow = Duration.zero;
    _fading = false;
    _lastReportedSecond = -1;
    notifyListeners();
    notifications?.show(
      'Sleep-Timer beendet',
      detail: 'Die Wiedergabe wurde gestoppt.',
      type: RadiomatNotificationType.success,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _tickTimer?.cancel();
    _tickTimer = null;
    if (_fading) unawaited(_setVolume(_baseVolume));
    super.dispose();
  }
}
