import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/themes/mib2/mib2_bottom_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Untere Leiste läuft bei großer Schrift nicht über', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AmbientProvider(),
        child: MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 200),
              textScaler: TextScaler.linear(3),
            ),
            child: const Scaffold(
              body: Column(children: [Spacer(), Mib2BottomBar(expanded: true)]),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    expect(find.text('Webradio'), findsOneWidget);
    expect(find.text('Senderliste'), findsOneWidget);
    expect(find.text('Setup'), findsOneWidget);
  });

  testWidgets('Untere Leiste bleibt auch eingeklappt stabil', (tester) async {
    tester.view.physicalSize = const Size(280, 180);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AmbientProvider(),
        child: const MaterialApp(
          home: Scaffold(body: Column(children: [Spacer(), Mib2BottomBar()])),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
  });
}
