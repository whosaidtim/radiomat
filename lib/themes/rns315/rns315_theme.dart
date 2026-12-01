import 'package:flutter/material.dart';

import '../../models/ambient_colors.dart';
import '../radiomat_theme.dart';

/// RNS 315 / RCD 315 Theme – klassisches VW-Radio-Cockpit.
///
/// Sechs Favoriten kreisen halbkreisförmig um die zentrale Player-Anzeige.
/// Tiefes Schwarz, helle Schrift und eine reduzierte, technische Anmutung.
class Rns315Theme extends RadiomatTheme {
  @override
  String get id => 'rns315';

  @override
  String get displayName => 'RNS 315 / RCD 315';

  @override
  String get description =>
      'Klassisches VW-Radio mit halbkreisförmig angeordneten Favoriten und '
      'zentraler Senderanzeige.';

  @override
  Color get backgroundColor => const Color(0xFF0B0B0B);

  @override
  Color get primaryTextColor => const Color(0xFFEDEDED);

  @override
  Color get secondaryTextColor => const Color(0xFF9E9E9E);

  @override
  String? get fontFamily => null;

  @override
  String? get previewAssetPath => 'assets/theme-rns315.png';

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
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF111111),
        foregroundColor: Color(0xFFEDEDED),
        elevation: 0,
      ),
      dividerColor: ambientColors.primary.withAlpha(128),
      iconTheme: const IconThemeData(color: Color(0xFFEDEDED)),
      textTheme: TextTheme(
        headlineLarge: const TextStyle(
          color: Color(0xFFEDEDED),
          fontSize: 24,
          fontWeight: FontWeight.w600,
        ),
        headlineMedium: const TextStyle(
          color: Color(0xFFEDEDED),
          fontSize: 20,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: const TextStyle(color: Color(0xFFEDEDED), fontSize: 16),
        bodyMedium: const TextStyle(color: Color(0xFF9E9E9E), fontSize: 14),
        bodySmall: const TextStyle(color: Color(0xFF9E9E9E), fontSize: 12),
        labelMedium: const TextStyle(
          color: Color(0xFFEDEDED),
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF161616),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: const Color(0xFF0D0D0D),
        selectedItemColor: ambientColors.primary,
        unselectedItemColor: secondaryTextColor,
      ),
    );
  }
}
