import 'radio_station.dart';

/// Ein Favoriten-Slot auf einer Favoriten-Seite.
/// Kann leer sein (station == null) oder einen Sender halten.
class FavoriteSlot {
  final RadioStation? station;

  const FavoriteSlot({this.station});

  bool get isEmpty => station == null;
  bool get isNotEmpty => station != null;

  Map<String, dynamic> toJson() {
    return {
      'station': station?.toJson(),
    };
  }

  factory FavoriteSlot.fromJson(Map<String, dynamic> json) {
    final stationJson = json['station'] as Map<String, dynamic>?;
    return FavoriteSlot(
      station: stationJson != null ? RadioStation.fromJson(stationJson) : null,
    );
  }

  factory FavoriteSlot.empty() => const FavoriteSlot();
}
