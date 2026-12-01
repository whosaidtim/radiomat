import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:radiomat/services/notification_service.dart';
import 'package:radiomat/themes/mib2/mib2_notification.dart';

void main() {
  Future<void> pumpHost(
    WidgetTester tester,
    NotificationService service, {
    double topInset = 0,
  }) async {
    await tester.pumpWidget(
      Provider<NotificationService>.value(
        value: service,
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Colors.black),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Mib2NotificationHost(topInset: topInset),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> removeHost(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
  }

  test('Service reicht Nachrichten mit Typ weiter', () async {
    final service = NotificationService();
    final future = service.notifications.first;
    service.show(
      'Gespeichert',
      detail: 'Seite 1 · Platz 3',
      type: RadiomatNotificationType.success,
    );
    final notification = await future;
    expect(notification.message, 'Gespeichert');
    expect(notification.detail, 'Seite 1 · Platz 3');
    expect(notification.type, RadiomatNotificationType.success);
    service.dispose();
  });

  testWidgets('Erfolgsmeldung schwebt ein und verschwindet wieder', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show(
      '„Radio Test“ gespeichert',
      detail: 'Seite 1 · Platz 3',
      type: RadiomatNotificationType.success,
      duration: const Duration(seconds: 1),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('„Radio Test“ gespeichert'), findsOneWidget);
    expect(find.text('Seite 1 · Platz 3'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Die Linie ist am Ende der Einblendung vollständig ausgefahren.
    final line = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(line.widthFactor, closeTo(1, 0.02));

    // Anzeigedauer abwarten, Ausblendanimation abschließen.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('„Radio Test“ gespeichert'), findsNothing);

    await removeHost(tester);
  });

  testWidgets('Warnung nutzt gelbes Ausrufezeichen und gelbe Linie', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show('Achtung', type: RadiomatNotificationType.warning);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final icon = tester.widget<Icon>(find.byIcon(Icons.priority_high_rounded));
    expect(icon.color, const Color(0xFFFFC64A));
    final line = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(FractionallySizedBox),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(line.color, const Color(0xFFFFC64A));

    await removeHost(tester);
  });

  testWidgets('Fehler nutzt rotes Ausrufezeichen und rote Linie', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show(
      'Stream nicht erreichbar',
      type: RadiomatNotificationType.error,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final icon = tester.widget<Icon>(find.byIcon(Icons.priority_high_rounded));
    expect(icon.color, const Color(0xFFFF5252));
    final line = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(FractionallySizedBox),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(line.color, const Color(0xFFFF5252));

    await removeHost(tester);
  });

  testWidgets('Info nutzt weißes Info-Icon und weiße Linie', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show('Hinweis', type: RadiomatNotificationType.info);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final icon = tester.widget<Icon>(find.byIcon(Icons.info_outline_rounded));
    expect(icon.color, Colors.white);
    final line = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(FractionallySizedBox),
            matching: find.byType(Container),
          )
          .first,
    );
    expect(line.color, Colors.white);

    await removeHost(tester);
  });

  testWidgets('Benachrichtigungen starten unterhalb der Kopfzeile', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service, topInset: 70);

    service.show('Hinweis', duration: const Duration(seconds: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.getTopLeft(find.text('Hinweis')).dy, greaterThan(70));

    await removeHost(tester);
  });

  testWidgets('Mehrere Meldungen werden gleichzeitig untereinander angezeigt', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show('Erste Meldung', duration: const Duration(seconds: 5));
    service.show('Zweite Meldung', duration: const Duration(seconds: 5));
    service.show('Dritte Meldung', duration: const Duration(seconds: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Alle drei erscheinen sofort, die neueste steht oben.
    final yDritte = tester.getTopLeft(find.text('Dritte Meldung')).dy;
    final yZweite = tester.getTopLeft(find.text('Zweite Meldung')).dy;
    final yErste = tester.getTopLeft(find.text('Erste Meldung')).dy;
    expect(yDritte, lessThan(yZweite));
    expect(yZweite, lessThan(yErste));

    await removeHost(tester);
  });

  testWidgets('Es werden höchstens drei Meldungen gestapelt', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    for (final label in ['Eins', 'Zwei', 'Drei', 'Vier']) {
      service.show(label, duration: const Duration(seconds: 5));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Eins'), findsNothing);
    expect(find.text('Zwei'), findsOneWidget);
    expect(find.text('Drei'), findsOneWidget);
    expect(find.text('Vier'), findsOneWidget);

    // Neueste Meldung ganz oben.
    final yVier = tester.getTopLeft(find.text('Vier')).dy;
    final yDrei = tester.getTopLeft(find.text('Drei')).dy;
    final yZwei = tester.getTopLeft(find.text('Zwei')).dy;
    expect(yVier, lessThan(yDrei));
    expect(yDrei, lessThan(yZwei));

    await removeHost(tester);
  });

  testWidgets('Antippen schließt nur die angetippte Meldung', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show('Erste Meldung', duration: const Duration(seconds: 5));
    service.show('Zweite Meldung', duration: const Duration(seconds: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('Zweite Meldung'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Zweite Meldung'), findsNothing);
    expect(find.text('Erste Meldung'), findsOneWidget);

    await removeHost(tester);
  });
}
