import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:radiomat/services/notification_service.dart';
import 'package:radiomat/themes/mib2/mib2_notification.dart';

void main() {
  Future<void> pumpHost(
    WidgetTester tester,
    NotificationService service, {
    Size size = const Size(1200, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Provider<NotificationService>.value(
        value: service,
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Colors.black),
                const Positioned.fill(child: Mib2NotificationHost()),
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

  /// Hintergrundfarbe der sichtbaren Benachrichtigungskarte.
  BoxDecoration cardDecoration(WidgetTester tester) {
    final decorations = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(Mib2NotificationHost),
            matching: find.byType(Container),
          ),
        )
        .map((container) => container.decoration)
        .whereType<BoxDecoration>()
        .where((decoration) => decoration.color != null);
    return decorations.first;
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

    // Die Grundfarbe füllt die Karte mit leichter Transparenz, eine
    // zusätzliche Linie am unteren Rand gibt es nicht mehr.
    final decoration = cardDecoration(tester);
    expect(decoration.color!.r, closeTo(0x4C / 255, 0.01));
    expect(decoration.color!.g, closeTo(0xAF / 255, 0.01));
    expect(decoration.color!.b, closeTo(0x50 / 255, 0.01));
    expect(decoration.color!.a, closeTo(0.68, 0.01));
    expect(find.byType(FractionallySizedBox), findsNothing);

    // Anzeigedauer abwarten, Ausblendanimation abschließen.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('„Radio Test“ gespeichert'), findsNothing);

    await removeHost(tester);
  });

  testWidgets('Meldungen erscheinen unten rechts', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service, size: const Size(1200, 800));

    service.show('Hinweis', duration: const Duration(seconds: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final rect = tester.getRect(
      find
          .descendant(
            of: find.byType(Mib2NotificationHost),
            matching: find.byType(GestureDetector),
          )
          .first,
    );
    expect(rect.right, closeTo(1200 - 16, 1));
    expect(rect.bottom, closeTo(800 - 16, 1));

    await removeHost(tester);
  });

  testWidgets('Warnung füllt die Karte gelb', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show('Achtung', type: RadiomatNotificationType.warning);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final icon = tester.widget<Icon>(find.byIcon(Icons.priority_high_rounded));
    // Das Icon ist eine hellere Variante der Grundfarbe.
    expect(icon.color, Color.lerp(const Color(0xFFC99522), Colors.white, 0.55));
    final fill = cardDecoration(tester).color!;
    expect(fill.r, closeTo(0xC9 / 255, 0.01));
    expect(fill.g, closeTo(0x95 / 255, 0.01));
    expect(fill.b, closeTo(0x22 / 255, 0.01));
    expect(fill.a, closeTo(0.68, 0.01));

    await removeHost(tester);
  });

  testWidgets('Fehler füllt die Karte rot', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show(
      'Stream nicht erreichbar',
      type: RadiomatNotificationType.error,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final fill = cardDecoration(tester).color!;
    expect(fill.r, closeTo(0xD6 / 255, 0.01));
    expect(fill.g, closeTo(0x45 / 255, 0.01));
    expect(fill.b, closeTo(0x45 / 255, 0.01));
    expect(fill.a, closeTo(0.68, 0.01));

    await removeHost(tester);
  });

  testWidgets('Info füllt die Karte blau', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service);

    service.show('Hinweis', type: RadiomatNotificationType.info);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    final fill = cardDecoration(tester).color!;
    expect(fill.r, closeTo(0x3E / 255, 0.01));
    expect(fill.g, closeTo(0x7C / 255, 0.01));
    expect(fill.b, closeTo(0xB1 / 255, 0.01));

    await removeHost(tester);
  });

  testWidgets('Mehrere Meldungen stapeln sich nach oben', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service, size: const Size(1200, 800));

    service.show('Erste Meldung', duration: const Duration(seconds: 5));
    service.show('Zweite Meldung', duration: const Duration(seconds: 5));
    service.show('Dritte Meldung', duration: const Duration(seconds: 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Die neueste Meldung steht ganz unten, ältere rutschen nach oben.
    final yErste = tester.getTopLeft(find.text('Erste Meldung')).dy;
    final yZweite = tester.getTopLeft(find.text('Zweite Meldung')).dy;
    final yDritte = tester.getTopLeft(find.text('Dritte Meldung')).dy;
    expect(yErste, lessThan(yZweite));
    expect(yZweite, lessThan(yDritte));

    await removeHost(tester);
  });

  testWidgets('Auf Smartphones werden höchstens drei Meldungen gestapelt', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service, size: const Size(380, 780));

    for (final label in ['Eins', 'Zwei', 'Drei', 'Vier']) {
      service.show(label, duration: const Duration(seconds: 5));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Eins'), findsNothing);
    expect(find.text('Zwei'), findsOneWidget);
    expect(find.text('Drei'), findsOneWidget);
    expect(find.text('Vier'), findsOneWidget);

    // Die neueste Meldung steht ganz unten.
    final yVier = tester.getTopLeft(find.text('Vier')).dy;
    final yDrei = tester.getTopLeft(find.text('Drei')).dy;
    final yZwei = tester.getTopLeft(find.text('Zwei')).dy;
    expect(yVier, greaterThan(yDrei));
    expect(yDrei, greaterThan(yZwei));

    await removeHost(tester);
  });

  testWidgets('Auf großen Bildschirmen werden bis zu fünf gestapelt', (
    tester,
  ) async {
    final service = NotificationService();
    await pumpHost(tester, service, size: const Size(1440, 900));

    for (final label in ['Eins', 'Zwei', 'Drei', 'Vier', 'Fünf', 'Sechs']) {
      service.show(label, duration: const Duration(seconds: 5));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Eins'), findsNothing);
    expect(find.text('Zwei'), findsOneWidget);
    expect(find.text('Drei'), findsOneWidget);
    expect(find.text('Vier'), findsOneWidget);
    expect(find.text('Fünf'), findsOneWidget);
    expect(find.text('Sechs'), findsOneWidget);

    await removeHost(tester);
  });

  testWidgets('Antippen schließt nur die angetippte Meldung', (tester) async {
    final service = NotificationService();
    await pumpHost(tester, service, size: const Size(1200, 800));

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
