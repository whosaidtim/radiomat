# AGENTS.md – Radiomat Architektur & Entwickler-Leitfaden

> **VERBINDLICHE ANWEISUNG FÜR ALLE KI-AGENTEN (z. B. OpenCode, Antigravity, Codex, Claude):**
> 1. **Aktualitätspflicht:** Diese Datei (`AGENTS.md`) MUSS bei jeder strukturellen Änderung, jedem neuen Modul/Theme/Service oder jeder neuen Funktion sauber, präzise und lesbar aktualisiert werden.
> 2. **Git-Commit-Regel:** Alle Git-Commits in diesem Repository MÜSSEN zwingend auf **Deutsch** verfasst werden.
> 3. **Plattform-Kompatibilität:** Alle Änderungen müssen für **Android, Linux, Windows und Web** sauber kompilieren (`kIsWeb` / bedingte Imports beachten, niemals `dart:io` direkt in plattformübergreifendem Code importieren).
> 4. **Theme-Regel:** In Themes dürfen **keine festen Akzentfarben** hartcodiert werden. Alle Akzente, Trennlinien, Fokus-Rahmen und Indikatoren müssen dynamisch über `AmbientProvider` / `AmbientColors` (`primary`, `accent`) bezogen werden.

---

## 1. Projektübersicht

**Radiomat** ist eine Multi-Plattform-Flutter-App (Android, Linux, Windows, Web) für Webradio im Stil klassischer und moderner Fahrzeug-Infotainment-Cockpits. Die App trennt strikt zwischen Geschäftslogik/Datenmodellen, Audio-Engine, themenübergreifender Ambientebeleuchtung und modularen Cockpit-Themes.

---

## 2. Ordnerstruktur

```text
radiomat/
├── AGENTS.md                           # Verbindliche Architektur- und Agenten-Dokumentation
├── analysis_options.yaml               # Linter-Konfiguration (flutter_lints)
├── pubspec.yaml                        # Abhängigkeiten (provider, http, media_kit, shared_preferences, file_picker, etc.)
├── android/                            # Android-Plattformkonfiguration (inkl. INTERNET-Permission)
├── linux/                              # Linux-Desktop-Konfiguration
├── windows/                            # Windows-Desktop-Konfiguration
├── web/                                # Web-Plattformkonfiguration
└── lib/
    ├── main.dart                       # App-Einstiegspunkt, MediaKit.ensureInitialized(), MultiProvider
    ├── models/
    │   ├── ambient_colors.dart         # AmbientColors (Farbe 1 & Farbe 2), AmbientPreset (inkl. Custom-Presets)
    │   ├── favorite_slot.dart          # Einzelner Favoriten-Slot (RadioStation? station)
    │   ├── favorites_page.dart         # Favoriten-Seite mit 6 Slots (FavoritesPage.slotsPerPage = 6)
    │   ├── radio_station.dart          # Sender-Datenmodell für radio-browser.info
    │   └── radiomat_export.dart        # Export-/Import-Datenmodell mit schemaVersion (v2 inkl. customPresets)
    ├── screens/
    │   └── home_screen.dart            # Haupt-Navigation (IndexedStack: Player, Senderliste, Einstellungen)
    ├── services/
    │   ├── ambient_provider.dart       # Globaler ChangeNotifier für Ambientebeleuchtung & Custom-Presets + SharedPreferences
    │   ├── export_import_service.dart  # Export/Import als .radiomat-JSON über FilePicker
    │   ├── file_writer_stub.dart       # Web-Stub für Dateischreibzugriffe (kIsWeb-kompatibel)
    │   ├── file_writer_io.dart         # Native dart:io-Implementierung (Linux, Windows, Android)
    │   ├── favorites_service.dart      # Verwaltung & Persistierung der Favoriten-Seiten
    │   ├── icy_metadata_stub.dart      # Web-Stub für ICY-Stream-Metadaten
    │   ├── icy_metadata_io.dart        # Native ICY-StreamTitle-Parser (Icy-MetaData: 1 / icy-metaint)
    │   ├── image_loader_stub.dart      # Web-Stub für Logo-Bytes
    │   ├── image_loader_io.dart        # Robuster nativer HTTP-Logo-Loader (HTTPS-Upgrade, Redirects, SSL-Toleranz)
    │   ├── radio_browser_api.dart      # HTTP-Client für https://de1.api.radio-browser.info/json (Suche, Länder, Pagination)
    │   └── radio_player_service.dart   # Plattformübergreifender Audio-Player (media_kit) + Live-ICY-Metadaten
    └── themes/
        ├── radiomat_theme.dart         # Abstrakte Basisklasse für alle Cockpit-Themes
        ├── theme_registry.dart         # Zentrale Registry zur Anmeldung & Auswahl von Themes
        └── mib2/                       # Referenz-Theme: VW Discover Media (MIB2 / MIB2.5)
            ├── mib2_theme.dart         # Theme-Definition & ThemeData-Builder
            ├── mib2_radio_player_view.dart   # Hauptansicht (DAB+-Metadaten, Pfeiltasten, Long-Press-Favoriten)
            ├── mib2_favorites_grid.dart      # Proportionale 6er-Favoriten-Kachelreihe (Desktop & Mobile)
            ├── mib2_pagination_dots.dart     # Skalierte Seiten-Indikatoren
            ├── mib2_bottom_bar.dart          # Untere Navigationsleiste (Play/Pause/Stop, Status, Liste, Setup)
            ├── mib2_station_logo.dart        # Senderlogo-Darstellung mit In-Memory-Cache & Fallback-Icon
            ├── mib2_station_list_view.dart   # Globale Suche, alle Länder/Bundesländer, Lazy Loading, Sofort-Wiedergabe
            └── mib2_settings_view.dart       # Einstellungen (Ambientebeleuchtung, Custom-Presets, Seiten, Export/Import)
```

---

## 3. Theme- und Ambientebeleuchtungs-Schnittstelle

### 3.1 Globale Ambientebeleuchtung (`AmbientColors` & `AmbientProvider`)
Die Farbsteuerung ist global und themenübergreifend in `lib/models/ambient_colors.dart` und `lib/services/ambient_provider.dart` definiert:
- **Farbe 1 (`primary`)**: Steuert primäre UI-Elemente, Haupt-Trennlinien, aktive Indikatoren und Fokus-Rahmen.
- **Farbe 2 (`accent`)**: Steuert sekundäre Akzente, Highlights, Badges, aktive Pagination-Punkte und Sub-Elemente.
- **Standard-Presets**: `VW-Blau`, `GTI-Rot`, `R-Cyan`, `Cupra-Kupfer`, `Warmweiß`, `Emerald-Grün`.
- **Custom-Presets**: Nutzer können aktuelle Farbkombinationen unter eigenem Namen speichern, auswählen und löschen (`radiomat_ambient_custom_presets` in `SharedPreferences` + `.radiomat`-Export).
- **Live-Anpassung & Persistenz**: Änderungen über Presets oder den integrierten Color-Picker (inkl. Hex-Eingabe) wirken sofort via `Provider`/`ChangeNotifier`.

### 3.2 Modulare Theme-Engine (`RadiomatTheme` & `ThemeRegistry`)
Neue Fahrzeug-Cockpits werden unter `lib/themes/<theme_id>/` angelegt und erben von `RadiomatTheme` (`lib/themes/radiomat_theme.dart`):
- `id`: Eindeutige Theme-Kennung (z. B. `'mib2'`).
- `displayName` & `description`: Metadaten für die Theme-Auswahl.
- `buildThemeData(AmbientColors ambientColors)`: Erzeugt das `ThemeData` dynamisch auf Basis der aktuellen Ambientefarben.
- `backgroundColor`, `primaryTextColor`, `secondaryTextColor`, `fontFamily`: Basis-Layout-Eigenschaften.
- Registrierung erfolgt zentral in `ThemeRegistry` (`lib/themes/theme_registry.dart`).

---

## 4. Audio-Engine & Live-ICY-Metadaten

- **`RadioPlayerService`** (`lib/services/radio_player_service.dart`):
  - Nutzt `media_kit` + `media_kit_libs_audio` für Android, Linux, Windows und Web (`MediaKit.ensureInitialized()` in `main.dart`).
  - Jeder Sender kann sofort per Klick abgespielt werden (`playStation`), ohne vorher als Favorit gespeichert zu sein.
  - Exponiert `isPlaying`, `isBuffering`, `errorMessage`, `artist` und `track`.
- **ICY-Metadaten** (`icy_metadata_io.dart` / `icy_metadata_stub.dart`):
  - Fragt auf nativen Plattformen den Stream mit `Icy-MetaData: 1` an, liest `icy-metaint`-Blöcke aus und parst `StreamTitle='Artist - Title';`.
  - Im Player wird dies zweizeilig im DAB+-Stil dargestellt (Zeile 1: Interpret fett, Zeile 2: Titel/Sendungsinfo; Fallback auf Land/Codec/Bitrate).

---

## 5. Datenmodelle

- **`RadioStation`** (`lib/models/radio_station.dart`): Sender von `radio-browser.info` (`stationUuid`, `name`, `urlResolved`, `favicon`, `country`, `state`, `tags`, `votes`, `codec`, `bitrate`).
- **`RadioCountry`** (`lib/services/radio_browser_api.dart`): Land mit `name`, `isoCode` und `stationCount`.
- **`FavoriteSlot`** (`lib/models/favorite_slot.dart`): Einzelner Speicherplatz auf einer Favoriten-Seite (`station`, `isEmpty`, `isNotEmpty`).
- **`FavoritesPage`** (`lib/models/favorites_page.dart`): Eine Seite mit fest `slotsPerPage = 6` Favoriten-Plätzen.
- **`RadiomatExport`** (`lib/models/radiomat_export.dart`): Kapselt `schemaVersion` (aktuell `2`), `ambientColors`, `customPresets`, `favoritesPages`, `activeThemeId` und `settings` (abwärtskompatibel zu v1).

---

## 6. `.radiomat` Export- & Import-Format

Dateien mit der Endung `.radiomat` enthalten strukturiertes JSON (UTF-8). Der Export und Import läuft plattformübergreifend über `ExportImportService` (`file_picker` + bedingter Import `file_writer_stub.dart` / `file_writer_io.dart`):

```json
{
  "schemaVersion": 2,
  "ambientColors": {
    "primary": 4278235376,
    "accent": 4278221015
  },
  "customPresets": [
    { "name": "Mein GTI", "primary": 4293197824, "accent": 4294919236 }
  ],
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

## 7. Umgesetzte Features

- **MIB2 / MIB2.5 Referenz-Theme (`lib/themes/mib2/`)**:
  - **Radio-Player**: Großer Sendername, zweizeilige DAB+-Titelanzeige (Interpret + Songtitel über ICY-Metadaten), funktionale `<` / `>`-Pfeiltasten zum Durchschalten der Favoriten über alle Seiten hinweg, proportional skalierte `PageView` mit je 6 Favoriten-Kacheln (Desktop & Mobile), Speichern des laufenden Senders per **Long-Press** direkt auf dem gewünschten Slot (mit visuellem Flash in Farbe 1), Löschen über kleines `×`, Play/Pause/Stop + Buffering-Anzeige in der vergrößerten Navigationsleiste.
  - **Senderliste**: Dauerhaft erreichbare **globale Suchleiste** über alle Länder/Genres hinweg, umschaltbare Gliederung nach **Genre** und **allen Ländern** von `radio-browser.info` (`/json/countries`, sortierbar nach Senderanzahl oder Alphabet, inkl. der 16 deutschen Bundesländer), Lazy-Loading-Pagination beim Scrollen, robuster Logo-Loader (`image_loader_io.dart` mit HTTPS-Upgrade, Redirects & SSL-Toleranz) und Sofort-Wiedergabe beim Antippen.
  - **Einstellungen**: Live-Ambientebeleuchtung (Standard-Presets, eigene Custom-Presets speichern/löschen, Color-Picker mit Hex-Eingabe), Verwaltung der Favoriten-Seitenanzahl sowie `.radiomat` Export & Import.
