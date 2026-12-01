import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/notification_service.dart';

extension on RadiomatNotificationType {
  Color get color => switch (this) {
    RadiomatNotificationType.success => const Color(0xFF8BE05A),
    RadiomatNotificationType.info => Colors.white,
    RadiomatNotificationType.warning => const Color(0xFFFFC64A),
    RadiomatNotificationType.error => const Color(0xFFFF5252),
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

/// Overlay im VW-/MIB2-Stil: Benachrichtigungen schweben schnell von oben
/// herein und stapeln sich untereinander – die neueste immer ganz oben.
///
/// Es werden höchstens [maxVisible] Meldungen gleichzeitig angezeigt. Kommt
/// eine weitere hinzu, verschwindet die älteste am unteren Ende des Stapels.
class Mib2NotificationHost extends StatefulWidget {
  const Mib2NotificationHost({super.key, this.topInset = 0});

  /// Abstand zur Oberkante, damit feste Kopfzeilen (Titel, Zurück-Pfeil)
  /// sichtbar bleiben.
  final double topInset;

  /// Maximale Anzahl gleichzeitig sichtbarer Benachrichtigungen.
  static const int maxVisible = 3;

  @override
  State<Mib2NotificationHost> createState() => _Mib2NotificationHostState();
}

class _Mib2NotificationHostState extends State<Mib2NotificationHost> {
  StreamSubscription<RadiomatNotification>? _subscription;

  /// Neueste Meldung zuerst.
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

  void _onNotification(RadiomatNotification notification) {
    if (!mounted) return;
    setState(() {
      _active.insert(0, _NoticeItem(_nextId++, notification));
      while (_active.length > Mib2NotificationHost.maxVisible) {
        _active.removeLast();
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

    return Padding(
      padding: EdgeInsets.fromLTRB(16, widget.topInset + 12, 16, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in _active)
            _FloatingNotification(
              key: ObjectKey(item),
              notification: item.notification,
              onClosed: () => _remove(item),
            ),
        ],
      ),
    );
  }
}

/// Einzelne Benachrichtigungskarte. Sie blendet sich selbst ein, hält sich
/// für die gewünschte Dauer und blendet sich anschließend wieder aus.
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
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final lineProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 1, curve: Curves.easeOutCubic),
    );

    return SizeTransition(
      sizeFactor: curved,
      axisAlignment: -1,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.25),
                  end: Offset.zero,
                ).animate(curved),
                child: GestureDetector(
                  onTap: _close,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF333333), Color(0xFF232323)],
                      ),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withAlpha(20)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withAlpha(130),
                          blurRadius: 22,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Stack(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 18, 19),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  notification.type.icon,
                                  size: 34,
                                  color: notification.type.color,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        notification.message,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          height: 1.25,
                                        ),
                                      ),
                                      if (notification.detail != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          notification.detail!,
                                          style: TextStyle(
                                            color: Colors.white.withAlpha(175),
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
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 3,
                            child: AnimatedBuilder(
                              animation: lineProgress,
                              builder: (context, _) => Align(
                                alignment: Alignment.center,
                                child: FractionallySizedBox(
                                  widthFactor: lineProgress.value,
                                  child: Container(
                                    color: notification.type.color,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
