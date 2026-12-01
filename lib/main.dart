import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'services/ambient_provider.dart';
import 'services/custom_stations_service.dart';
import 'services/favorites_service.dart';
import 'services/logo_cache_service.dart';
import 'services/notification_service.dart';
import 'services/radio_player_service.dart';
import 'services/settings_service.dart';
import 'services/sleep_timer_service.dart';
import 'themes/theme_registry.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Unter Android im Vollbild starten: Status- und Navigationsleiste
  // ausblenden, damit das Cockpit die komplette Fläche nutzt.
  if (defaultTargetPlatform == TargetPlatform.android) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF111111),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  }

  MediaKit.ensureInitialized();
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
        ChangeNotifierProvider(create: (_) => CustomStationsService()),
        ChangeNotifierProvider(create: (_) => LogoCacheService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider(create: (_) => RadioPlayerService()),
        Provider<NotificationService>(
          create: (_) => NotificationService(),
          dispose: (_, service) => service.dispose(),
        ),
        ChangeNotifierProvider(
          create: (context) => SleepTimerService(
            player: context.read<RadioPlayerService>(),
            notifications: context.read<NotificationService>(),
          ),
        ),
      ],
      child: Consumer2<AmbientProvider, SettingsService>(
        builder: (context, ambient, settings, _) {
          final theme = ThemeRegistry.resolve(settings.activeThemeId);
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
