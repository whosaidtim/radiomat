# AGENTS.md – Radiomat Architektur & Entwickler-Leitfaden

> **VERBINDLICHE ANWEISUNG FÜR ALLE KI-AGENTEN (z. B. OpenCode, Antigravity, Codex, Claude):**
> 1. **Aktualitätspflicht:** Diese Datei (`AGENTS.md`) MUSS bei jeder strukturellen Änderung, jedem neuen Modul/Theme/Service oder jeder neuen Funktion sauber, präzise und lesbar aktualisiert werden.
> 2. **Git-Commit-Regel:** Alle Git-Commits in diesem Repository MÜSSEN zwingend auf **Deutsch** verfasst werden.
> 3. **Plattform-Kompatibilität:** Alle Änderungen müssen für **Android, Linux, Windows und Web** sauber kompilieren (`kIsWeb` / bedingte Imports beachten, niemals `dart:io` direkt in plattformübergreifendem Code importieren).
> 4. **Theme-Regel:** In Themes dürfen **keine festen Akzentfarben** hartcodiert werden. Alle Akzente, Trennlinien, Fokus-Rahmen und Indikatoren müssen dynamisch über `AmbientProvider` / `AmbientColors` (`primary`, `accent`) bezogen werden.

---

## 1. Projektübersicht

**Radiomat** ist eine Multi-Plattform-Flutter-App (Android, Linux, Windows, Web) für Webradio im Stil klassischer und moderner Fahrzeug-Infotainment-Cockpits. Die App trennt strikt zwischen Geschäftslogik/Datenmodellen, themenübergreifender Ambientebeleuchtung und modularen Cockpit-Themes.

*Hinweis zum aktuellen Stand:* Das UI- und API-Grundgerüst inklusive Favoriten-Verwaltung, Ambientebeleuchtung und `.radiomat`-Export/Import ist vollständig umgesetzt. Die Audio-Wiedergabe ist bewusst noch nicht integriert.

---

## 2. Ordnerstruktur

```text
radiomat/
├── AGENTS.md                           # Verbindliche Architektur- und Agenten-Dokumentation
├── analysis_options.yaml               # Linter-Konfiguration (flutter_lints)
├── pubspec.yaml                        # Abhängigkeiten (provider, http, shared_preferences, file_picker, etc.)
├── android/                            # Android-Plattformkonfiguration (inkl. INTERNET-Permission)
├── linux/                              # Linux-Desktop-Konfiguration
├── windows/                            # Windows-Desktop-Konfiguration
├── web/                                # Web-Plattformkonfiguration
└── lib/
    ├── main.dart                       # App-Einstiegspunkt, MultiProvider (AmbientProvider, FavoritesService)
    ├── models/
    │   ├── ambient_colors.dart         # AmbientColors (Farbe 1 & Farbe 2), AmbientPreset & Presets-Liste
    │   ├── favorite_slot.dart          # Einzelner Favoriten-Slot (RadioStation? station)
    │   ├── favorites_page.dart         # Favoriten-Seite mit 6 Slots (FavoritesPage.slotsPerPage = 6)
    │   ├── radio_station.dart          # Sender-Datenmodell für radio-browser.info
    │   └── radiomat_export.dart        # Export-/Import-Datenmodell mit schemaVersion
    ├── screens/
    │   └── home_screen.dart            # Haupt-Navigation (IndexedStack: Player, Senderliste, Einstellungen)
    ├── services/
    │   ├── ambient_provider.dart       # Globaler ChangeNotifier für Ambientebeleuchtung + SharedPreferences
    │   ├── export_import_service.dart  # Export/Import als .radiomat-JSON über FilePicker
    │   ├── file_writer_stub.dart       # Web-Stub für Dateischreibzugriffe (kIsWeb-kompatibel)
    │   ├── file_writer_io.dart         # Native dart:io-Implementierung (Linux, Windows, Android)
    │   ├── favorites_service.dart      # Verwaltung & Persistierung der Favoriten-Seiten
    │   └── radio_browser_api.dart      # HTTP-Client für https://de1.api.radio-browser.info/json
    └── themes/
        ├── radiomat_theme.dart         # Abstrakte Basisklasse für alle Cockpit-Themes
        ├── theme_registry.dart         # Zentrale Registry zur Anmeldung & Auswahl von Themes
        └── mib2/                       # Referenz-Theme: VW Discover Media (MIB2 / MIB2.5)
            ├── mib2_theme.dart         # Theme-Definition & ThemeData-Builder
            ├── mib2_radio_player_view.dart   # Hauptansicht (Sendername, Metadaten, Favoriten-PageView)
            ├── mib2_favorites_grid.dart      # 6er-Favoriten-Kachelreihe mit Aktiv-Rahmen
            ├── mib2_pagination_dots.dart     # Dynamische Seiten-Indikatoren
            ├── mib2_bottom_bar.dart          # Untere Navigationsleiste
            ├── mib2_station_logo.dart        # Senderlogo-Darstellung mit Fallback-Icon
            ├── mib2_station_list_view.dart   # Baumstruktur-Senderliste (Genre & Land/Bundesland)
            └── mib2_settings_view.dart       # Einstellungen (Ambientebeleuchtung, Presets, Export/Import)
```

---

## 3. Theme- und Ambientebeleuchtungs-Schnittstelle

### 3.1 Globale Ambientebeleuchtung (`AmbientColors` & `AmbientProvider`)
Die Farbsteuerung ist global und themenübergreifend in `lib/models/ambient_colors.dart` und `lib/services/ambient_provider.dart` definiert:
- **Farbe 1 (`primary`)**: Steuert primäre UI-Elemente, Haupt-Trennlinien, aktive Indikatoren und Fokus-Rahmen.
- **Farbe 2 (`accent`)**: Steuert sekundäre Akzente, Highlights, Badges, aktive Pagination-Punkte und Sub-Elemente.
- **Presets**: `VW-Blau`, `GTI-Rot`, `R-Cyan`, `Cupra-Kupfer`, `Warmweiß`, `Emerald-Grün`.
- **Live-Anpassung & Persistenz**: Änderungen über Presets oder den integrierten Color-Picker (inkl. Hex-Eingabe) wirken sofort via `Provider`/`ChangeNotifier` und werden in `SharedPreferences` (`radiomat_ambient_primary`, `radiomat_ambient_accent`) gespeichert.

### 3.2 Modulare Theme-Engine (`RadiomatTheme` & `ThemeRegistry`)
Neue Fahrzeug-Cockpits werden unter `lib/themes/<theme_id>/` angelegt und erben von `RadiomatTheme` (`lib/themes/radiomat_theme.dart`):
- `id`: Eindeutige Theme-Kennung (z. B. `'mib2'`).
- `displayName` & `description`: Metadaten für die Theme-Auswahl.
- `buildThemeData(AmbientColors ambientColors)`: Erzeugt das `ThemeData` dynamisch auf Basis der aktuellen Ambientefarben.
- `backgroundColor`, `primaryTextColor`, `secondaryTextColor`, `fontFamily`: Basis-Layout-Eigenschaften.
- Registrierung erfolgt zentral in `ThemeRegistry` (`lib/themes/theme_registry.dart`).

---

## 4. Datenmodelle

- **`RadioStation`** (`lib/models/radio_station.dart`): Repräsentiert einen Sender von `radio-browser.info` (`stationUuid`, `name`, `urlResolved`, `favicon`, `country`, `state`, `tags`, `votes`, `codec`, `bitrate`).
- **`FavoriteSlot`** (`lib/models/favorite_slot.dart`): Einzelner Speicherplatz auf einer Favoriten-Seite (`station`, `isEmpty`, `isNotEmpty`).
- **`FavoritesPage`** (`lib/models/favorites_page.dart`): Eine Seite mit fest `slotsPerPage = 6` Favoriten-Plätzen.
- **`RadiomatExport`** (`lib/models/radiomat_export.dart`): Kapselt `schemaVersion`, `ambientColors`, `favoritesPages`, `activeThemeId` und `settings`.

---

## 5. `.radiomat` Export- & Import-Format

Dateien mit der Endung `.radiomat` enthalten strukturiertes JSON (UTF-8). Der Export und Import läuft plattformübergreifend über `ExportImportService` (`file_picker` + bedingter Import `file_writer_stub.dart` / `file_writer_io.dart`):

```json
{
  "schemaVersion": 1,
  "ambientColors": {
    "primary": 4278235376,
    "accent": 4278221015
  },
  "favoritesPages": [
    {
      "slots": [
        { "station": { "stationuuid": "...", "name": "...", "url_resolved": "..." } },
        { "station": null }
      ]
    }
  ],
  "activeThemeId": "mib2",
  "settings": {}
}
```

---

## 6. Umgesetzte Features

- **MIB2 / MIB2.5 Referenz-Theme (`lib/themes/mib2/`)**:
  - **Radio-Player**: Großer Sendername, zweizeilige Metadaten, horizontal wischbare/klickbare `PageView` mit je 6 Favoriten-Kacheln, Aktiv-Rahmen in Farbe 1, dynamische Pagination-Punkte, untere Navigationsleiste.
  - **Senderliste**: Kopfzeile mit Trennlinie in Farbe 1, umschaltbare Gliederung nach **Genre/Kategorie** und **Land/Region** (inkl. deutscher Bundesländer), Breadcrumb-Statuszeile, aufklappbare Baumstruktur, Senderlogos mit Fallback-Icon, Suchfilter und Favoriten-Zuweisung auf beliebige Seiten/Plätze.
  - **Einstellungen**: Live-Ambientebeleuchtung (Presets + Color-Picker mit Hex-Eingabe), Verwaltung der Favoriten-Seitenanzahl (hinzufügen/entfernen) sowie `.radiomat` Export & Import.
- **API-Anbindung (`RadioBrowserApi`)**: Direkte Abfrage von `https://de1.api.radio-browser.info/json` mit `User-Agent: Radiomat/1.0.0 (Flutter)` (ohne API-Key) für Genres, Länder, Bundesländer und Suche.
- **Persistenz**: Automatische Speicherung aller Favoriten-Seiten (`radiomat_favorites`) und Ambientefarben über `shared_preferences`.
