import 'dart:async';

import 'package:audio_service/audio_service.dart';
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
import 'services/radiomat_audio_handler.dart';
import 'services/settings_service.dart';
import 'services/sleep_timer_service.dart';
import 'themes/theme_registry.dart';

Future<void> _applyImmersiveMode() async {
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Unter Android im Vollbild starten: Status- und Navigationsleiste
  // ausblenden, damit das Cockpit die komplette Fläche nutzt.
  // NICHT awaiten: Wird die Engine ohne Activity gestartet (Android Auto
  // bindet nur den Media-Dienst), antwortet der System-Kanal nie und
  // main() würde fuer immer haengen – runApp und AudioService.init
  // wuerden nie erreicht. Fire-and-forget genuegt: Im Vordergrund wirkt
  // es praktisch sofort, im Hintergrund bleibt die Future offen, bis
  // eine Activity den Kanal beantwortet.
  if (defaultTargetPlatform == TargetPlatform.android) {
    unawaited(_applyImmersiveMode());
  }

  MediaKit.ensureInitialized();
  runApp(const RadiomatApp());
}

/// Initialisiert `audio_service` **eager** und stellt den Handler den
/// Nachkommen bereit. Ein bloßer Provider wäre lazy – `AudioService.init`
/// würde nie laufen und es gäbe weder unter Linux (MPRIS) noch unter Android
/// eine Systemsteuerung.
class _AudioServiceBootstrap extends StatefulWidget {
  const _AudioServiceBootstrap({required this.child});

  final Widget child;

  @override
  State<_AudioServiceBootstrap> createState() => _AudioServiceBootstrapState();
}

class _AudioServiceBootstrapState extends State<_AudioServiceBootstrap> {
  RadiomatAudioHandler? _handler;

  @override
  void initState() {
    super.initState();
    _initAudioService();
  }

  Future<void> _initAudioService() async {
    try {
      final handler = await AudioService.init(
        builder: () => RadiomatAudioHandler(
          player: context.read<RadioPlayerService>(),
          favorites: context.read<FavoritesService>(),
          customStations: context.read<CustomStationsService>(),
          logoCache: context.read<LogoCacheService>(),
          settings: context.read<SettingsService>(),
        ),
        config: AudioServiceConfig(
          androidNotificationChannelId: 'de.whosaidtim.radiomat.channel.audio',
          androidNotificationChannelName: 'Radiomat',
          androidNotificationChannelDescription:
              'Steuerung der Radiomat-Webradio-Wiedergabe',
          androidNotificationOngoing: false,
          // Die Benachrichtigung bleibt auch nach Stopp sichtbar und zeigt
          // den zuletzt gehörten Sender (mit Play-Button zum Wiederstart).
          androidStopForegroundOnPause: false,
          androidResumeOnClick: true,
          notificationColor: const Color(0xFF00B0F0),
          androidBrowsableRootExtras: const <String, dynamic>{
            // Android Auto: Suchfeld (Tastatur/Sprache) aktivieren.
            'android.media.browse.SEARCH_SUPPORTED': true,
            AndroidContentStyle.supportedKey: true,
            AndroidContentStyle.browsableHintKey:
                AndroidContentStyle.listItemHintValue,
            AndroidContentStyle.playableHintKey:
                AndroidContentStyle.listItemHintValue,
          },
        ),
      );
      if (!mounted) {
        handler.disposeHandler();
        return;
      }
      setState(() => _handler = handler);
    } catch (e, stack) {
      debugPrint('AudioService-Initialisierung fehlgeschlagen: $e\n$stack');
    }
  }

  @override
  Widget build(BuildContext context) {
    final handler = _handler;
    if (handler == null) return widget.child;
    return Provider<RadiomatAudioHandler>.value(
      value: handler,
      child: widget.child,
    );
  }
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
      child: _AudioServiceBootstrap(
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
      ),
    );
  }
}
