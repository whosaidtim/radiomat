import 'dart:async';

/// Art einer Radiomat-Benachrichtigung. Bestimmt Icon und Farbe der
/// Benachrichtigung sowie der animierten Linie am unteren Rand.
enum RadiomatNotificationType { success, info, warning, error }

/// Eine einzelne Benachrichtigung im MIB2-Stil.
class RadiomatNotification {
  /// Hauptzeile, z. B. „Sender gespeichert“.
  final String message;

  /// Optionale Detailzeile, z. B. „Seite 1 · Platz 3“.
  final String? detail;

  final RadiomatNotificationType type;

  /// Anzeigedauer nach dem Einblenden.
  final Duration duration;

  const RadiomatNotification({
    required this.message,
    this.detail,
    required this.type,
    this.duration = const Duration(seconds: 4),
  });
}

/// Zentrale Schnittstelle für Benachrichtigungen. Widgets senden Nachrichten
/// über [show]; die [Mib2NotificationHost]-Overlay-Schicht zeigt sie an und
/// verwaltet die Warteschlange.
class NotificationService {
  final StreamController<RadiomatNotification> _controller =
      StreamController<RadiomatNotification>.broadcast();

  Stream<RadiomatNotification> get notifications => _controller.stream;

  void show(
    String message, {
    String? detail,
    RadiomatNotificationType type = RadiomatNotificationType.info,
    Duration duration = const Duration(seconds: 4),
  }) {
    if (_controller.isClosed) return;
    _controller.add(
      RadiomatNotification(
        message: message,
        detail: detail,
        type: type,
        duration: duration,
      ),
    );
  }

  void dispose() {
    _controller.close();
  }
}
