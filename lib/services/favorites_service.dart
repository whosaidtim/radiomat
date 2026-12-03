import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/favorite_slot.dart';
import '../models/favorites_page.dart';
import '../models/radio_station.dart';

/// Verwaltet die Favoriten-Seiten mit automatischer Persistierung.
class FavoritesService extends ChangeNotifier {
  static const String _prefsKey = 'radiomat_favorites';
  static const int defaultPageCount = 3;
  static const int maxPages = 18;

  List<FavoritesPage> _pages = [];
  int _currentPageIndex = 0;

  List<FavoritesPage> get pages => _pages;
  int get currentPageIndex => _currentPageIndex;
  int get pageCount => _pages.length;
  FavoritesPage get currentPage => _pages[_currentPageIndex];

  Future<void>? _initFuture;

  FavoritesService() {
    _initFuture = _init();
  }

  /// Wartet, bis die gespeicherten Favoriten geladen sind (u. a. für
  /// Android Auto, das die Bibliothek auch ohne sichtbare UI abfragt).
  Future<void> ensureLoaded() => _initFuture ?? Future.value();

  Future<void> _init() async {
    await _load();
    if (_pages.isEmpty) {
      _pages = List.generate(defaultPageCount, (_) => FavoritesPage());
    }
    notifyListeners();
  }

  /// Setzt den aktiven Seitenindex.
  void setCurrentPage(int index) {
    if (index >= 0 && index < _pages.length) {
      _currentPageIndex = index;
      notifyListeners();
    }
  }

  /// Speichert einen Sender auf einem bestimmten Slot.
  Future<void> setFavorite(
    int pageIndex,
    int slotIndex,
    RadioStation station,
  ) async {
    if (pageIndex < 0 || pageIndex >= _pages.length) return;
    if (slotIndex < 0 || slotIndex >= FavoritesPage.slotsPerPage) return;

    final newSlots = List<FavoriteSlot>.from(_pages[pageIndex].slots);
    newSlots[slotIndex] = FavoriteSlot(station: station);
    _pages[pageIndex] = FavoritesPage(slots: newSlots);
    await _save();
    notifyListeners();
  }

  /// Entfernt einen Favoriten von einem Slot.
  Future<void> removeFavorite(int pageIndex, int slotIndex) async {
    if (pageIndex < 0 || pageIndex >= _pages.length) return;
    if (slotIndex < 0 || slotIndex >= FavoritesPage.slotsPerPage) return;

    final newSlots = List<FavoriteSlot>.from(_pages[pageIndex].slots);
    newSlots[slotIndex] = FavoriteSlot.empty();
    _pages[pageIndex] = FavoritesPage(slots: newSlots);
    await _save();
    notifyListeners();
  }

  /// Leert alle Favoriten-Slots auf allen Seiten.
  Future<void> clearAllFavorites() async {
    _pages = List.generate(_pages.length, (_) => FavoritesPage());
    await _save();
    notifyListeners();
  }

  /// Fügt eine neue leere Favoriten-Seite hinzu.
  Future<void> addPage() async {
    if (_pages.length >= maxPages) return;
    _pages.add(FavoritesPage());
    await _save();
    notifyListeners();
  }

  /// Entfernt die letzte Seite, wenn sie leer ist und mehr als eine existiert.
  Future<void> removeLastPage() async {
    if (_pages.length <= 1) return;
    if (_pages.last.isEmpty) {
      _pages.removeLast();
      if (_currentPageIndex >= _pages.length) {
        _currentPageIndex = _pages.length - 1;
      }
      await _save();
      notifyListeners();
    }
  }

  /// Importiert Favoriten aus exportierten Daten.
  Future<void> importPages(List<FavoritesPage> importedPages) async {
    _pages = importedPages;
    _currentPageIndex = 0;
    await _save();
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = _pages.map((p) => p.toJson()).toList();
      await prefs.setString(_prefsKey, json.encode(data));
    } catch (e) {
      debugPrint('Favoriten-Speicherfehler: $e');
    }
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null) {
        final list = json.decode(raw) as List<dynamic>;
        _pages = list
            .map((e) => FavoritesPage.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      debugPrint('Favoriten-Ladefehler: $e');
    }
  }
}
