import 'package:flutter/material.dart';
import '../../models/ambient_colors.dart';
import '../radiomat_theme.dart';

/// MIB2 / MIB2.5 Theme – angelehnt an das VW Discover Media.
/// Dunkler Hintergrund, helle Schrift, blaue Ambientebeleuchtung.
class Mib2Theme extends RadiomatTheme {
  @override
  String get id => 'mib2';

  @override
  String get displayName => 'Discover Media / MIB 2';

  @override
  String get description =>
      'Referenz-Theme im Stil des VW Discover Media MIB2/MIB2.5 '
      'Infotainment-Systems mit sechs Favoriten-Kacheln pro Seite.';

  @override
  Color get backgroundColor => const Color(0xFF1A1A1A);

  @override
  Color get primaryTextColor => const Color(0xFFE0E0E0);

  @override
  Color get secondaryTextColor => const Color(0xFF999999);

  @override
  String? get fontFamily => null; // System-Schrift (roboto-ähnlich)

  @override
  String? get previewAssetPath => 'assets/theme-mib2.png';

  @override
  ThemeData buildThemeData(AmbientColors ambientColors) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: backgroundColor,
      colorScheme: ColorScheme.dark(
        surface: backgroundColor,
        primary: ambientColors.primary,
        secondary: ambientColors.accent,
        onSurface: primaryTextColor,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF222222),
        foregroundColor: primaryTextColor,
        elevation: 0,
      ),
      dividerColor: ambientColors.primary.withAlpha(128),
      iconTheme: IconThemeData(color: primaryTextColor),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          color: primaryTextColor,
          fontSize: 24,
          fontWeight: FontWeight.w600,
        ),
        headlineMedium: TextStyle(
          color: primaryTextColor,
          fontSize: 20,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(
          color: primaryTextColor,
          fontSize: 16,
        ),
        bodyMedium: TextStyle(
          color: secondaryTextColor,
          fontSize: 14,
        ),
        bodySmall: TextStyle(
          color: secondaryTextColor,
          fontSize: 12,
        ),
        labelMedium: TextStyle(
          color: primaryTextColor,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF2A2A2A),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: const Color(0xFF111111),
        selectedItemColor: ambientColors.primary,
        unselectedItemColor: secondaryTextColor,
      ),
    );
  }
}
