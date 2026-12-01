import 'package:flutter/material.dart';
import '../models/ambient_colors.dart';

/// Abstrakte Basis für alle Radiomat-Themes.
/// Jedes Theme-Modul muss diese Klasse implementieren.
abstract class RadiomatTheme {
  /// Eindeutige ID des Themes (z. B. 'mib2', 'mib3').
  String get id;

  /// Anzeigename des Themes.
  String get displayName;

  /// Kurzbeschreibung.
  String get description;

  /// Erstellt das Flutter ThemeData, dynamisch gefärbt
  /// durch die aktuellen Ambientebeleuchtungs-Farben.
  /// Darf KEINE festen Akzentfarben enthalten!
  ThemeData buildThemeData(AmbientColors ambientColors);

  /// Hintergrundfarbe des Themes.
  Color get backgroundColor;

  /// Textfarbe für primären Text.
  Color get primaryTextColor;

  /// Textfarbe für sekundären/gedämpften Text.
  Color get secondaryTextColor;

  /// Optionale Schriftfamilie.
  String? get fontFamily;

  /// Optionaler Screenshot für die Theme-Auswahl im Setup.
  String? get previewAssetPath => null;
}
