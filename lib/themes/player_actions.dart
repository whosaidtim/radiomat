import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/radio_station.dart';
import '../services/ambient_provider.dart';
import '../services/custom_stations_service.dart';
import '../services/favorites_service.dart';
import '../services/notification_service.dart';
import '../services/radio_player_service.dart';
import '../services/settings_service.dart';
import 'mib2/mib2_custom_station_dialog.dart';

/// Gemeinsame Player-Aktionen für alle Cockpit-Themes.
///
/// Die Themes (MIB2, RNS 315, …) unterscheiden sich nur im Layout. Speichern,
/// Durchschalten und Bearbeiten von Favoriten sowie die Auflösung der drei
/// Player-Anzeigezeilen bleiben dagegen überall identisch.
class RadiomatPlayerActions {
  const RadiomatPlayerActions._();

  /// Sucht den Slot, auf dem der aktuell laufende Sender liegt.
  static int? findActiveSlotOnPage(
    FavoritesService favorites,
    int pageIdx,
    RadioStation? currentStation,
  ) {
    if (currentStation == null || pageIdx >= favorites.pages.length) {
      return null;
    }
    final slots = favorites.pages[pageIdx].slots;
    for (int i = 0; i < slots.length; i++) {
      if (slots[i].station?.stationUuid == currentStation.stationUuid) {
        return i;
      }
    }
    return null;
  }

  /// Schaltet zum nächsten/vorherigen belegten Favoriten – über alle Seiten
  /// hinweg – und startet ihn.
  static void stepFavorite({
    required BuildContext context,
    required PageController pageController,
    required int currentPage,
    required int direction,
  }) {
    final favorites = context.read<FavoritesService>();
    final player = context.read<RadioPlayerService>();
    final pages = favorites.pages;

    final occupied = <({int page, int slot, RadioStation station})>[];
    for (int p = 0; p < pages.length; p++) {
      for (int s = 0; s < pages[p].slots.length; s++) {
        final station = pages[p].slots[s].station;
        if (station != null) {
          occupied.add((page: p, slot: s, station: station));
        }
      }
    }

    if (occupied.isEmpty) {
      final targetPage = (currentPage + direction).clamp(0, pages.length - 1);
      if (targetPage != currentPage) {
        pageController.animateToPage(
          targetPage,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeInOut,
        );
      }
      return;
    }

    final currentUuid = player.currentStation?.stationUuid;
    final currentIdx = occupied.indexWhere(
      (item) => item.station.stationUuid == currentUuid,
    );

    int nextIdx;
    if (currentIdx == -1) {
      nextIdx = direction > 0 ? 0 : occupied.length - 1;
    } else {
      nextIdx = (currentIdx + direction) % occupied.length;
      if (nextIdx < 0) nextIdx += occupied.length;
    }

    final target = occupied[nextIdx];
    if (target.page != currentPage) {
      pageController.animateToPage(
        target.page,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOut,
      );
    }
    player.playStation(target.station);
  }

  /// Schaltet zum nächsten/vorherigen belegten Favoriten, ohne eine
  /// Seiten-Seite zu bewegen (z. B. für die appweite Player-Leiste).
  static Future<void> stepStation(
    BuildContext context, {
    required int direction,
  }) async {
    final favorites = context.read<FavoritesService>();
    final player = context.read<RadioPlayerService>();
    await favorites.ensureLoaded();
    final stations = favorites.pages
        .expand((page) => page.slots)
        .where((slot) => slot.station != null)
        .map((slot) => slot.station!)
        .toList();
    if (stations.isEmpty) return;

    final currentUuid = player.currentStation?.stationUuid;
    final index = currentUuid == null
        ? -1
        : stations.indexWhere((s) => s.stationUuid == currentUuid);
    final next = (index + direction) % stations.length;
    await player.playStation(stations[next]);
  }

  /// Löst das gewünschte Anzeige-Feld strikt nach Nutzerwahl auf.
  /// Wenn für Titel/Interpret noch keine ICY-Daten vorliegen, rutscht NICHT
  /// das Land nach.
  static String resolveField(
    PlayerDisplayField field,
    RadioStation station,
    RadioPlayerService player,
    CustomStationsService customStations, {
    RadioTextCase textCase = RadioTextCase.original,
  }) {
    final effectiveCase = customStations.radioTextCaseFor(station, textCase);
    switch (field) {
      case PlayerDisplayField.stationName:
        return customStations.effectiveName(station);
      case PlayerDisplayField.title:
        return formatRadioText(player.track ?? '', effectiveCase);
      case PlayerDisplayField.artist:
        return formatRadioText(player.artist ?? '', effectiveCase);
      case PlayerDisplayField.country:
        return [
          station.country,
          station.state,
        ].where((s) => s.isNotEmpty).join(' · ');
      case PlayerDisplayField.none:
        return '';
    }
  }

  /// Speichert den laufenden Sender auf dem angegebenen Slot. Gibt `true`
  /// zurück, wenn tatsächlich gespeichert wurde (für den visuellen Flash).
  static Future<bool> saveCurrentToSlot(
    BuildContext context,
    int pageIdx,
    int slotIndex,
  ) async {
    final player = context.read<RadioPlayerService>();
    final favorites = context.read<FavoritesService>();
    final notifications = context.read<NotificationService>();
    final station = player.currentStation;

    if (station == null) {
      notifications.show(
        'Kein Sender aktiv',
        detail: 'Starte zuerst einen Sender aus der Liste, um ihn per Long-Press zu speichern.',
        type: RadiomatNotificationType.warning,
      );
      return false;
    }

    await favorites.setFavorite(pageIdx, slotIndex, station);
    notifications.show(
      '„${station.name}“ gespeichert',
      detail: 'Seite ${pageIdx + 1} · Platz ${slotIndex + 1}',
      type: RadiomatNotificationType.success,
    );
    return true;
  }

  /// Dialog beim Long-Press auf einen bereits belegten Favoriten-Slot.
  /// Bietet „Bearbeiten“, „Überschreiben“ oder „Löschen“.
  static Future<void> showSlotLongPressDialog(
    BuildContext context,
    int pageIdx,
    int slotIndex,
    RadioStation station,
  ) async {
    final ambient = context.read<AmbientProvider>();
    final customStations = context.read<CustomStationsService>();
    final favorites = context.read<FavoritesService>();
    final notifications = context.read<NotificationService>();

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: Text(
          '„${customStations.effectiveName(station)}“',
          style: const TextStyle(color: Colors.white),
        ),
        content: const Text(
          'Was möchtest du mit diesem Favoriten tun?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: const Text('Abbrechen'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'edit'),
            child: Text(
              'Bearbeiten',
              style: TextStyle(
                color: ambient.colors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: Text(
              'Löschen',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'overwrite'),
            child: Text(
              'Überschreiben',
              style: TextStyle(
                color: ambient.colors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );

    if (!context.mounted) return;

    if (action == 'edit') {
      // Beim erneuten Bearbeiten immer den aktuellen Stand verwenden:
      // Eigene Sender werden direkt aktualisiert, API-Sender als Override
      // gespeichert – jeweils mit allen zuvor gesetzten Custom-Werten.
      final ownStation = customStations.getCustomStation(station.stationUuid);
      final base = ownStation ?? customStations.mergeOverride(station);
      final result = await showCustomStationDialog(
        context,
        accentColor: ambient.colors.primary,
        existing: base,
      );
      if (result != null) {
        if (ownStation != null) {
          await customStations.updateStation(result);
        } else {
          await customStations.setOverride(result);
        }
        notifications.show(
          ownStation != null
              ? 'Sender aktualisiert'
              : 'Überschreibung gespeichert',
          detail: '„${result.name}“',
          type: RadiomatNotificationType.success,
        );
      }
    } else if (action == 'delete') {
      final stationName = customStations.effectiveName(station);
      await favorites.removeFavorite(pageIdx, slotIndex);
      notifications.show(
        'Favorit gelöscht',
        detail: '„$stationName“',
        type: RadiomatNotificationType.success,
      );
    } else if (action == 'overwrite') {
      await saveCurrentToSlot(context, pageIdx, slotIndex);
    }
  }
}
