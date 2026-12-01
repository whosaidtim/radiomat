import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/notification_service.dart';

extension on RadiomatNotificationType {
  /// Grundfarbe, die die gesamte Meldung füllt. Die Farben sind bewusst
  /// kräftig, damit weiße Schrift auch auf der leicht transparenten Fläche
  /// gut lesbar bleibt.
  Color get color => switch (this) {
    RadiomatNotificationType.success => const Color(0xFF4CAF50),
    RadiomatNotificationType.info => const Color(0xFF3E7CB1),
    RadiomatNotificationType.warning => const Color(0xFFC99522),
    RadiomatNotificationType.error => const Color(0xFFD64545),
  };

  IconData get icon => switch (this) {
    RadiomatNotificationType.success => Icons.check_rounded,
    RadiomatNotificationType.info => Icons.info_outline_rounded,
    RadiomatNotificationType.warning ||
    RadiomatNotificationType.error => Icons.priority_high_rounded,
  };
}

/// Eine aktive Benachrichtigung inklusive eindeutiger Kennung, damit die
/// Karten beim Stapeln stabil zugeordnet bleiben.
class _NoticeItem {
  final int id;
  final RadiomatNotification notification;

  const _NoticeItem(this.id, this.notification);
}

/// Overlay im MIB2-Stil: Benachrichtigungen gleiten seitlich von rechts
/// herein und stapeln sich unten rechts in der Ecke – die neueste Meldung
/// immer ganz unten, ältere rutschen nach oben.
///
/// Auf großen Bildschirmen sind höchstens [maxVisible] Meldungen sichtbar,
/// auf Smartphones und anderen kleinen Bildschirmen nur
/// [maxVisibleCompact]. Kommt eine weitere hinzu, verschwindet die älteste
/// am oberen Ende des Stapels.
class Mib2NotificationHost extends StatefulWidget {
  const Mib2NotificationHost({super.key});

  /// Maximale Anzahl gleichzeitig sichtbarer Benachrichtigungen auf großen
  /// Bildschirmen (Desktop, Tablet quer).
  static const int maxVisible = 5;

  /// Maximale Anzahl auf kleinen Bildschirmen (z. B. Smartphones).
  static const int maxVisibleCompact = 3;

  /// Ab dieser kürzeren Seitenlänge gilt der kompakte Stapel.
  static const double compactBreakpoint = 600;

  @override
  State<Mib2NotificationHost> createState() => _Mib2NotificationHostState();
}

class _Mib2NotificationHostState extends State<Mib2NotificationHost> {
  StreamSubscription<RadiomatNotification>? _subscription;

  /// Älteste Meldung zuerst – die neueste steht damit ganz unten im Stapel.
  final List<_NoticeItem> _active = [];
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    _subscription = context.read<NotificationService>().notifications.listen(
      _onNotification,
    );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  int _limitFor(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.shortestSide < Mib2NotificationHost.compactBreakpoint
        ? Mib2NotificationHost.maxVisibleCompact
        : Mib2NotificationHost.maxVisible;
  }

  void _onNotification(RadiomatNotification notification) {
    if (!mounted) return;
    final limit = _limitFor(context);
    setState(() {
      _active.add(_NoticeItem(_nextId++, notification));
      while (_active.length > limit) {
        _active.removeAt(0);
      }
    });
  }

  void _remove(_NoticeItem item) {
    if (!mounted || !_active.contains(item)) return;
    setState(() => _active.remove(item));
  }

  @override
  Widget build(BuildContext context) {
    if (_active.isEmpty) {
      return const SizedBox.shrink();
    }

    return Align(
      alignment: Alignment.bottomRight,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final item in _active)
                _FloatingNotification(
                  key: ObjectKey(item),
                  notification: item.notification,
                  onClosed: () => _remove(item),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Einzelne Benachrichtigungskarte. Sie blendet sich selbst ein, hält sich
/// für die gewünschte Dauer und gleitet anschließend wieder nach rechts
/// hinaus.
class _FloatingNotification extends StatefulWidget {
  final RadiomatNotification notification;
  final VoidCallback onClosed;

  const _FloatingNotification({
    super.key,
    required this.notification,
    required this.onClosed,
  });

  @override
  State<_FloatingNotification> createState() => _FloatingNotificationState();
}

class _FloatingNotificationState extends State<_FloatingNotification>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _holdTimer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _controller.forward();
    _holdTimer = Timer(widget.notification.duration, _close);
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    _holdTimer?.cancel();
    await _controller.reverse();
    if (mounted) {
      widget.onClosed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final notification = widget.notification;
    final baseColor = notification.type.color;
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    // Etwas hellere Variante der Grundfarbe für das Icon – wie im
    // Vorbild leuchtet es auf der Fläche leicht hervor.
    final iconColor = Color.lerp(baseColor, Colors.white, 0.55)!;

    return SizeTransition(
      sizeFactor: curved,
      // Von der Unterkante wachsen, damit der Stapel nach oben wächst.
      axisAlignment: 1,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.35, 0),
              end: Offset.zero,
            ).animate(curved),
            child: GestureDetector(
              onTap: _close,
              child: Container(
                decoration: BoxDecoration(
                  color: baseColor.withValues(alpha: 0.68),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(14, 12, 16, 13),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(notification.type.icon, size: 28, color: iconColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            notification.message,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              height: 1.25,
                            ),
                          ),
                          if (notification.detail != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              notification.detail!,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
