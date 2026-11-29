import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/home_screen.dart';
import 'services/ambient_provider.dart';
import 'services/favorites_service.dart';
import 'themes/theme_registry.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RadiomatApp());
}

class RadiomatApp extends StatelessWidget {
  const RadiomatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AmbientProvider()),
        ChangeNotifierProvider(create: (_) => FavoritesService()),
      ],
      child: Consumer<AmbientProvider>(
        builder: (context, ambient, _) {
          final theme = ThemeRegistry.defaultTheme;
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Radiomat',
            theme: theme.buildThemeData(ambient.colors),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
