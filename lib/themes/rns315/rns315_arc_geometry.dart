import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Maße des RNS-Favoritenbogens, unabhängig von der endgültigen Position.
///
/// Die sechs Plätze liegen auf einer Ellipse zwischen 160° und 20°. Statt
/// gleicher Winkel werden gleiche Bogenlängen verwendet, damit die Kreise –
/// besonders im Hochformat – nicht oben zusammengedrängt und an den Seiten
/// auseinandergezogen wirken.
class Rns315ArcMetrics {
  static const int slotCount = 6;
  static const double startAngle = 160 * math.pi / 180;
  static const double endAngle = 20 * math.pi / 180;

  /// Durchmesser eines Favoriten-Kreises.
  final double diameter;
  final double radiusX;
  final double radiusY;

  /// Winkel der sechs Plätze in Radiant, absteigend von 160° bis 20°.
  final List<double> angles;

  Rns315ArcMetrics({
    required this.diameter,
    required this.radiusX,
    required this.radiusY,
    required this.angles,
  });

  /// Berechnet einen Bogen, der sich an der verfügbaren Fläche orientiert,
  /// aber nicht mehr vertikal verzerrt wird.
  factory Rns315ArcMetrics.compute({
    required double width,
    required double height,
  }) {
    final diameter = (math.min(width, height) * 0.16).clamp(20.0, 118.0);
    final radiusX = math.max(diameter, width / 2 - diameter * 0.8);
    // Höchstens 1,6-mal so hoch wie breit – im Hochformat entsteht so ein
    // flacher, runder Bogen statt einer hohen, spitz zulaufenden Kurve.
    final radiusY = math.max(diameter, math.min(height * 0.72, radiusX * 1.6));
    return Rns315ArcMetrics(
      diameter: diameter,
      radiusX: radiusX,
      radiusY: radiusY,
      angles: equalArcAngles(radiusX, radiusY),
    );
  }

  /// Größter Sinuswert der Platzwinkel – bestimmt den höchsten Kreis.
  double get maxSin => angles.map(math.sin).reduce(math.max);

  /// Höhe des Bogens vom höchsten Kreis bis zum tiefsten Kreis.
  double get bandHeight =>
      radiusY * (maxSin - math.sin(angles.last)) + diameter;

  /// Abstand von der Bogenoberkante bis zur Unterkante der seitlichen
  /// Kreise (Platz 2 bzw. 5). Darunter beginnt die zentrale Anzeige.
  double get sideBottomOffset =>
      radiusY * (maxSin - math.sin(angles[1])) + diameter;

  /// Horizontaler Innenabstand des Textbereichs zum inneren Rand der
  /// unteren Favoriten-Kreise. [clearance] bleibt als Sicherheitsabstand
  /// zwischen Text und Kreis.
  double displayInsetFor(double width, {double clearance = 10}) {
    final bottomInner = radiusX * math.cos(angles.last) - diameter / 2;
    return math.max(0, width / 2 - bottomInner + clearance);
  }

  /// Verteilt [slotCount] Punkte mit gleichen Bogenlängen auf der Ellipse.
  static List<double> equalArcAngles(
    double radiusX,
    double radiusY, {
    int samples = 240,
  }) {
    final points = <Offset>[];
    final cumulative = <double>[0];
    for (var i = 0; i <= samples; i++) {
      final angle = startAngle + (endAngle - startAngle) * i / samples;
      final point = Offset(
        radiusX * math.cos(angle),
        -radiusY * math.sin(angle),
      );
      if (points.isNotEmpty) {
        cumulative.add(cumulative.last + (point - points.last).distance);
      }
      points.add(point);
    }

    final total = cumulative.last;
    final angles = <double>[];
    for (var slot = 0; slot < slotCount; slot++) {
      // Floating-Point-Rundung kann den letzten Zielwert minimal über die
      // Gesamtlänge heben. Begrenzen, sonst läuft der Index über das Ende.
      final target = math.min(total, total * slot / (slotCount - 1));
      var index = 0;
      while (index < samples - 1 && cumulative[index + 1] < target) {
        index++;
      }
      final segment = cumulative[index + 1] - cumulative[index];
      final fraction = segment == 0
          ? 0.0
          : (target - cumulative[index]) / segment;
      angles.add(
        startAngle + (endAngle - startAngle) * (index + fraction) / samples,
      );
    }
    return angles;
  }
}

/// Positionierter Bogen: Maße plus Ellipsenmittelpunkt.
class Rns315ArcGeometry {
  final double diameter;
  final double radiusX;
  final double radiusY;
  final List<double> angles;
  final Offset center;

  const Rns315ArcGeometry({
    required this.diameter,
    required this.radiusX,
    required this.radiusY,
    required this.angles,
    required this.center,
  });

  /// Mittelpunkt des Favoriten-Kreises für den angegebenen Platz.
  Offset centerOfSlot(int index) => Offset(
    center.dx + radiusX * math.cos(angles[index]),
    center.dy - radiusY * math.sin(angles[index]),
  );
}
