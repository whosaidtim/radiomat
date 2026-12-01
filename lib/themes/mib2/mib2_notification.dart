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

/// Overlay im VW-/MIB2-Stil: Benachrichtigungen schweben von oben herein,
/// kurz vor dem Ende der Einblendung wächst die farbige Linie am unteren
/// Rand mittig in beide Richtungen.
class Mib2NotificationHost extends StatefulWidget {
  const Mib2NotificationHost({super.key});

  @override
  State<Mib2NotificationHost> createState() => _Mib2NotificationHostState();
}

class _Mib2NotificationHostState extends State<Mib2NotificationHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  StreamSubscription<RadiomatNotification>? _subscription;

  final List<RadiomatNotification> _queue = [];
  RadiomatNotification? _current;
  Timer? _holdTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _subscription = context.read<NotificationService>().notifications.listen(
      _onNotification,
    );
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _subscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onNotification(RadiomatNotification notification) {
    _queue.add(notification);
    if (_current == null && !_dismissing) {
      _showNext();
    }
  }

  void _showNext() {
    if (!mounted || _queue.isEmpty) return;
    final next = _queue.removeAt(0);
    setState(() {
      _current = next;
      _dismissing = false;
    });
    _controller.forward(from: 0).then((_) {
      if (!mounted || _current != next) return;
      _holdTimer?.cancel();
      _holdTimer = Timer(next.duration, _dismiss);
    });
  }

  Future<void> _dismiss() async {
    if (_dismissing || _current == null) return;
    _holdTimer?.cancel();
    _dismissing = true;
    await _controller.reverse();
    if (!mounted) return;
    setState(() => _current = null);
    _dismissing = false;
    if (_queue.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (mounted) _showNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final notification = _current;
    if (notification == null) {
      return const SizedBox.shrink();
    }

    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final lineProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.55, 1, curve: Curves.easeOutCubic),
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, -1.15),
        end: Offset.zero,
      ).animate(curved),
      child: FadeTransition(
        opacity: curved,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: GestureDetector(
                onTap: _dismiss,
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
    );
  }
}
