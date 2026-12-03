import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:radiomat/services/ambient_provider.dart';
import 'package:radiomat/services/custom_stations_service.dart';
import 'package:radiomat/services/favorites_service.dart';
import 'package:radiomat/themes/mib2/mib2_favorites_grid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpGrid(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final customStations = CustomStationsService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AmbientProvider()),
          ChangeNotifierProvider(create: (_) => FavoritesService()),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: size.width,
              height: size.height,
              child: Mib2FavoritesGrid(
                pageIndex: 0,
                customStations: customStations,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('Hochformat zeigt zwei Reihen mit je drei Favoriten', (
    tester,
  ) async {
    await pumpGrid(tester, const Size(400, 800));
    expect(tester.takeException(), isNull);

    final icons = find.byIcon(Icons.add_rounded);
    expect(icons, findsNWidgets(6));

    final positions = <Offset>[
      for (var i = 0; i < 6; i++) tester.getCenter(icons.at(i)),
    ];
    final rows = positions.map((p) => p.dy.round()).toSet();
    final columns = positions.map((p) => p.dx.round()).toSet();

    expect(rows.length, 2);
    expect(columns.length, 3);
  });

  testWidgets('Sehr flache Fenster erzeugen keinen Höhen-Overflow', (
    tester,
  ) async {
    await pumpGrid(tester, const Size(900, 75));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Querformat zeigt weiterhin eine Reihe mit sechs Kacheln', (
    tester,
  ) async {
    await pumpGrid(tester, const Size(900, 400));
    expect(tester.takeException(), isNull);

    final icons = find.byIcon(Icons.add_rounded);
    expect(icons, findsNWidgets(6));

    final positions = <Offset>[
      for (var i = 0; i < 6; i++) tester.getCenter(icons.at(i)),
    ];
    final rows = positions.map((p) => p.dy.round()).toSet();
    final columns = positions.map((p) => p.dx.round()).toSet();

    expect(rows.length, 1);
    expect(columns.length, 6);
  });
}
