import 'package:flutter/material.dart';

/// Ambientebeleuchtungs-Farbkonfiguration mit zwei frei wählbaren Farben.
class AmbientColors {
  /// Farbe 1 (Hauptfarbe): primäre UI-Elemente, Trennlinien, aktive Rahmen.
  final Color primary;

  /// Farbe 2 (Akzentfarbe): sekundäre Akzente, Highlights, Badges.
  final Color accent;

  const AmbientColors({
    this.primary = const Color(0xFF00B0F0), // VW-Blau Standard
    this.accent = const Color(0xFF0078D7),
  });

  AmbientColors copyWith({Color? primary, Color? accent}) {
    return AmbientColors(
      primary: primary ?? this.primary,
      accent: accent ?? this.accent,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'primary': primary.toARGB32(),
      'accent': accent.toARGB32(),
    };
  }

  factory AmbientColors.fromJson(Map<String, dynamic> json) {
    return AmbientColors(
      primary: Color(json['primary'] as int? ?? 0xFF00B0F0),
      accent: Color(json['accent'] as int? ?? 0xFF0078D7),
    );
  }
}

/// Vordefinierte oder benutzerdefinierte Ambientebeleuchtungs-Presets.
class AmbientPreset {
  final String name;
  final Color primary;
  final Color accent;
  final bool isCustom;

  const AmbientPreset({
    required this.name,
    required this.primary,
    required this.accent,
    this.isCustom = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'primary': primary.toARGB32(),
      'accent': accent.toARGB32(),
    };
  }

  factory AmbientPreset.fromJson(Map<String, dynamic> json) {
    return AmbientPreset(
      name: json['name'] as String? ?? 'Custom',
      primary: Color(json['primary'] as int? ?? 0xFF00B0F0),
      accent: Color(json['accent'] as int? ?? 0xFF0078D7),
      isCustom: true,
    );
  }
}

/// Liste der verfügbaren Presets.
const List<AmbientPreset> ambientPresets = [
  AmbientPreset(
    name: 'VW-Blau',
    primary: Color(0xFF00B0F0),
    accent: Color(0xFF0078D7),
  ),
  AmbientPreset(
    name: 'GTI-Rot',
    primary: Color(0xFFE50000),
    accent: Color(0xFFFF4444),
  ),
  AmbientPreset(
    name: 'R-Cyan',
    primary: Color(0xFF00E5FF),
    accent: Color(0xFF00B8D4),
  ),
  AmbientPreset(
    name: 'Cupra-Kupfer',
    primary: Color(0xFFD4860B),
    accent: Color(0xFFF0A030),
  ),
  AmbientPreset(
    name: 'Warmweiß',
    primary: Color(0xFFFFF4E0),
    accent: Color(0xFFFFD88A),
  ),
  AmbientPreset(
    name: 'Emerald-Grün',
    primary: Color(0xFF00C853),
    accent: Color(0xFF69F0AE),
  ),
];
