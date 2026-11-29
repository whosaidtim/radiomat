import 'favorite_slot.dart';

/// Eine Favoriten-Seite mit genau [slotsPerPage] Plätzen.
class FavoritesPage {
  static const int slotsPerPage = 6;

  final List<FavoriteSlot> slots;

  FavoritesPage({List<FavoriteSlot>? slots})
      : slots = slots ??
            List.generate(slotsPerPage, (_) => FavoriteSlot.empty());

  bool get isEmpty => slots.every((s) => s.isEmpty);
  bool get isFull => slots.every((s) => s.isNotEmpty);

  /// Gibt den Index des ersten leeren Slots zurück, oder -1.
  int get firstEmptyIndex => slots.indexWhere((s) => s.isEmpty);

  Map<String, dynamic> toJson() {
    return {
      'slots': slots.map((s) => s.toJson()).toList(),
    };
  }

  factory FavoritesPage.fromJson(Map<String, dynamic> json) {
    final slotsList = (json['slots'] as List<dynamic>?)
            ?.map((s) => FavoriteSlot.fromJson(s as Map<String, dynamic>))
            .toList() ??
        List.generate(slotsPerPage, (_) => FavoriteSlot.empty());
    return FavoritesPage(slots: slotsList);
  }
}
