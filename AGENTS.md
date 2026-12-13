# AGENTS.md – Radiomat: Architektur & Spielregeln

> **Verbindlich für KI-Agenten:**
> 1. Diese Datei bei jeder strukturellen Änderung, jedem neuen Modul/Theme/Service und jedem neuen Feature aktualisieren.
> 2. Git-Commit-Nachrichten **immer auf Deutsch**.
> 3. Zielplattformen: **Android, Linux, Windows** – kein Web. `dart:io` ausschließlich in `*_io.dart`, nie in geteiltem UI-Code.
> 4. Themes enthalten **keine hartcodierten Akzentfarben**; Akzente, Trennlinien, Fokusrahmen und Indikatoren kommen aus `AmbientProvider` / `AmbientColors` (`primary`, `accent`).
> 5. Vor Abschluss: `flutter analyze` und `flutter test`; bei Layout-Änderungen zusätzlich die Theme-Layout-Tests beachten.

---

## 1. Projekt

Webradio im Fahrzeug-Cockpit-Stil. Sender stammen von `de1.api.radio-browser.info`, Wiedergabe läuft über `media_kit`, Systemsteuerung über `audio_service`. Alle Daten bleiben lokal; Übertragung per `.radiomat`-Datei.

```text
lib/
├── main.dart              MediaKit.ensureInitialized(), MultiProvider, AudioService.init
├── models/                RadioStation, FavoriteSlot, FavoritesPage, AmbientColors, RadiomatExport
├── screens/               HomeScreen (IndexedStack + Overlay), player_bar.dart
├── services/              API, Audio, Einstellungen, Favoriten, Logos, Backup, Sleep-Timer, Hinweise
└── themes/                radiomat_theme.dart, theme_registry.dart, player_actions.dart
    ├── mib2/              Discover Media (Referenz-Theme)
    ├── rns315/            RCD/RNS 315 – Favoriten auf Halbkreis
    └── rcd510/            RCD/RNS 510 – breite Textkacheln
android/ linux/ windows/   Plattform-Konfiguration und Installer
assets/                    Icons, Flaggen, Theme-Screenshots
test/                      Widget- und Service-Tests
.github/workflows/         release.yml (Tag v*)
```

| Datei | Zuständigkeit |
| :-- | :-- |
| `screens/home_screen.dart` | Navigation, Overlay-Position der Player-Leiste, Stream-Fehler → Hinweis |
| `screens/player_bar.dart` | Appweite Leiste, `playerBarLines`, `playerBarHeight/Margin/Clearance`, Animationskonstanten |
| `services/radio_player_service.dart` | `media_kit`-Player, `playStation/stop/resume/togglePlayPause`, `setVolume`, artist/track |
| `services/radiomat_audio_handler.dart` | MediaSession/MPRIS, Android-Auto-Browse-Tree, Suche, Audio-Fokus |
| `services/settings_service.dart` | `PlayerDisplayConfig`, Theme, Sleep-Timer, Player-Leiste (SharedPreferences) |
| `services/sleep_timer_service.dart` | Restzeit, Fade, Stream-Stopp |
| `services/track_order_service.dart` | Erkennt „Interpret – Titel" vs. „Titel – Interpret" via iTunes |
| `services/image_loader_io.dart` | Mehrstufiger Logo-Resolver mit Platten-Cache |
| `services/logo_cache_service.dart` | Base64-Logos, `file://`-/ `content://`-URIs für System-Player |
| `services/export_import_service.dart` | `.radiomat` Export/Import via `file_picker` |
| `themes/player_actions.dart` | Themeübergreifend: Feldauflösung, Favoriten, Stop, Bearbeiten |
| `themes/mib2/mib2_settings_view.dart` | Setup mit Kategorie-Leiste; **Aussehen**, **Themes**, Farben, Wiedergabe, Inhalte, Sicherung |

---

## 2. Schnittstellen

**Themes:** Neues Cockpit unter `lib/themes/<id>/`, erbt von `RadiomatTheme` (`id`, `displayName`, `description`, `buildThemeData(ambientColors)`, `previewAssetPath`) und wird in `ThemeRegistry` registriert. `ThemeRegistry.resolve(id)` fällt auf `mib2` zurück. Aktive ID: `SettingsService.activeThemeId` (`radiomat_active_theme_id`), im Setup unter **Darstellung › Themes**.

**Ambiente:** `primary` = Hauptlinien/Indikatoren/Fokus, `accent` = Highlights/Badges/Pagination. Presets und Custom-Presets (`radiomat_ambient_custom_presets`) reagieren live via Provider.

**Anzeige (`PlayerDisplayConfig`):**
- Drei Zeilen unabhängig belegbar mit `stationName`, `title`, `artist`, `country`, `none`.
- **Strikt:** Fehlen ICY-Daten, rutscht kein Land als Fallback nach.
- `radioTextCase`: `original` (Standard), `upper` („Caps-Lock") oder `title` („First-Letter-Capslock"). `formatRadioText()` gilt nur für **Titel und Interpret** – nie für Sendername, Land oder Fehlermeldungen. Enum und Helper liegen in `models/radio_text_case.dart`, `settings_service.dart` re-exportiert sie.
- **Priorität pro Sender:** `CustomStationsService.radioTextCaseFor(station, global)` = Sender-Override (bzw. eigener Sender) > globale Einstellung > Originaltext. `null` am Sender bedeutet „Global". Der Wert wird im Sender-Dialog (*Radiotext-Schreibweise*) gesetzt, in `RadioStation.radioTextCase` gespeichert und ist Teil von `stationOverrides`/`customStations` im Backup. Alle Anzeigestellen nutzen die Auflösung: Theme-Header (`resolveField`), Player-Leiste, `MediaItem`, RCD-510.
- Gespeichert in SharedPreferences und im `.radiomat`-Backup; fehlender Wert = `original`.

**Player-Leiste:** Nur bei aktivem Sender und wenn `showPlayerBar` (Standard `true`) gilt. Wird als `AnimatedPositioned` mit Fade **über** den Views gezeichnet. Die Reserve `playerBarClearance` unter den Pagination-Punkten wird **nur bei sichtbarer Leiste** benötigt und über `AnimatedContainer` / `AnimatedPositioned` mit `playerBarAnimationDuration` (500 ms, `easeInOutCubic`) ein- und ausgeblendet: Ohne Leiste nutzen die Favoriten die volle Höhe, mit Leiste verkleinern sie sich weich. Nie die Reserve konstant lassen und per `Transform` kompensieren – das erzeugt ein Loch zwischen Raster und Punkten (Querformat auf Android).

**Setup-Menü:** Gruppen *Darstellung* (Themes, Farben, Aussehen), *Wiedergabe* (Sleep-Timer), *Inhalte* (Eigene Sender, Favoriten-Seiten), *Sicherung* (Backup). Auf schmalen Screens erst Kategorie-Übersicht, dann Seite per Antippen.

---

## 3. Fallstricke – bitte nicht „verbessern"

- **Nie** vollständige Base64-`data:`-URIs an das Betriebssystem geben (MPRIS/D-Bus hängt). `artUri` ist eine kompakte `file://`-URI bzw. HTTP-Favicon.
- **AA-Namen/Logos immer effektiv:** Browse-Tree, Queue, Suche, `getMediaItem` und Now-Playing nutzen ausschließlich `effectiveName`/`effectiveLogo`/`effectiveFavicon` (Override > eigener Sender aus der aktuellen Liste > Snapshot/API). Letzteres ist Pflicht: Favoriten speichern Sender-Kopien – ohne den Abgleich gegen die eigene Senderliste würde eine Umbenennung dort nie ankommen und der Originalname bliebe stehen. Auch das Stopped-`album` wird bei jeder Publikation aus dem effektiven Namen neu gesetzt. Fehlt zu einem Sender weder Custom-Logo noch Cache-Eintrag, stößt der Handler die Logo-Auflösung im Hintergrund an (`_resolveLogoInBackground`, dedupliziert) und meldet danach Queue + alle Eltern-Ordner per `notifyChildrenChanged` – so bekommt auch ein nur in AA gesehener Sender sein echtes Logo statt nur des Favicons.
- `AudioServiceBackground.notifyChildrenChanged` **nur unter Android** aufrufen; `audio_service_mpris` wirft sonst `UnimplementedError` und beendet die App. Zusätzlich `try/catch`.
- Genau drei System-Controls: **Prev / Play-Pause / Next**. Kein `MediaControl.stop` (Android 13+ erzeugt sonst einen Zusatz-Button). Pause = Stopp wie Antippen der aktiven Kachel; Play startet denselben Sender erneut.
- Nach dem Stopp bleibt das **letzte `MediaItem` mit Metadaten** erhalten (`androidStopForegroundOnPause: false`); nur Status auf `Paused` setzen.
- `media_kit` fordert **keinen Audio-Fokus** an: `AudioSession.setActive(true/false)` ist zwingend, sonst bleibt Android Auto bei Spotify. Für Android `AndroidAudioAttributes(contentType: music, usage: media)` setzen – sonst Telefonie-Qualität. Fortsetzung nach Unterbrechung über `resume()`.
- Keine Flaggen zur Laufzeit rendern – das blockierte den App-Start. Bilder liegen in `assets/flags/` und werden als `content://` ausgeliefert.
- Nur `icy_metadata_stub.dart` existiert als Stub; Web ist entfernt. Keine neuen Stubs ohne Notwendigkeit anlegen.
- RCD-510-Safe-Zones (10 % oben/unten), MIB2-Mindesthöhe der Kacheln und die 500-ms-Punkt-Animation nicht durch statische Werte ersetzen.

---

## 4. Audio, ICY & Sleep-Timer

- `RadioPlayerService` exponiert `isPlaying`, `isBuffering`, `errorMessage`, `artist`, `track`; jeder Sender ist direkt abspielbar.
- **Alle Player-Befehle** (`playStation`, `stop`, `resume`, `togglePlayPause`, `setVolume`) laufen über `_commandLock` (`package:synchronized`). UI, Android Auto und Sleep-Timer dürfen libmpv nicht gleichzeitig kommandieren – das ist ein plausibler Auslöser für native Abstürze gewesen. `dispose()` wartet ebenfalls auf die Sperre. Ein bereits laufender Sender wird von `playFromMediaId` nicht erneut geöffnet.
- ICY (`icy_metadata_io.dart`): `Icy-MetaData: 1`, `icy-metaint`-Blöcke, `StreamTitle` trennen an `' - '`, `' – '`, `'|'`, `' / '`. `TrackOrderService` erkennt die Reihenfolge pro `stationUuid` über iTunes (`radiomat_station_track_order`), max. 8 Versuche/Sitzung, Standard: Interpret zuerst.
- Sleep-Timer: Presets 5/10/15/30 min, 1/2/3/6/12/24 h; Wheel Picker 00:00:01–24:00:00. Lautstärke linear auf 0, dann `stop()`; Fade 30 s oder proportional, bei 1 s direkt. Sekunden in `radiomat_sleep_timer_seconds` gespeichert, alte Minutenwerte werden übernommen.

---

## 5. Daten & Backup

`FavoritesPage.slotsPerPage = 6`; `RadioStation` trägt u. a. `stationUuid`, `name`, `urlResolved`, `favicon`, `homepage`, `country`, `state`, `customLogoBase64`, `isCustom`. `RadiomatExport` nutzt `schemaVersion: 4` (abwärtskompatibel zu v1–v3):

```json
{
  "schemaVersion": 4,
  "ambientColors": { "primary": 4278235376, "accent": 4278221015 },
  "customPresets": [{ "name": "Mein GTI", "primary": 4293197824, "accent": 4294919236 }],
  "favoritesPages": [{ "slots": [{ "station": { "stationuuid": "..." } }, { "station": null }] }],
  "customStations": [{ "stationuuid": "custom_...", "name": "...", "url_resolved": "https://...", "customLogoBase64": "...", "isCustom": true }],
  "stationOverrides": [{ "stationuuid": "de12345", "name": "Neuer Name", "customLogoBase64": "...", "radioTextCase": "title" }],
  "stationLogos": { "de12345": "<Base64-PNG>" },
  "activeThemeId": "mib2",
  "settings": {
    "displayConfig": { "mainLine": "stationName", "subLine1": "title", "subLine2": "artist", "radioTextCase": "original" },
    "sleepTimerSeconds": 90,
    "showPlayerBar": true
  }
}
```

**Eigene Sender / Overrides:** Pflicht sind Name + Stream-URL. Lokale Logos werden per `dart:ui` auf 500×500 PNG skaliert und als Base64 gespeichert. Overrides pro `stationUuid` haben Vorrang vor API-Daten; immer `effectiveName`/`effectiveLogo`/`effectiveFavicon` verwenden. Beim erneuten Bearbeiten `mergeOverride` nutzen, damit Homepage/Land/Tags erhalten bleiben. Modifizierte Sender erscheinen unter „Eigene Sender" mit Badge „Modifizierter Sender".

---

## 6. Logos & Hinweise

- Resolver-Reihenfolge (`image_loader_io.dart`): Platten-Cache → radio-browser-Favicon → Website `og:image`/`twitter:image`/`apple-touch-icon`/Manifest → übliche Pfade → `icy-logo`/`icy-url`. Max. 8 parallele Auflösungen, 2 ICY-Prüfungen.
- Bilder unter **160 px** werden verworfen; progressiv wird das erste brauchbare sofort gezeigt, höhere Auflösungen ersetzen es. Nach 4 s Fallback, Suche läuft weiter.
- Platten-Cache: App-Support-Verzeichnis `logo_cache/`, 30 Tage TTL, ab 1.200 Dateien aufräumen; Fehlschläge nicht dauerhaft negativ cachen. Zusätzlich Base64 in `station_logos.json` → `stationLogos` im Backup.
- Darstellung: quadratisch, `BorderRadius.circular(8)`, `BoxFit.cover`. Online-Suche: Website, radio-browser, Wikimedia Commons.
- Hinweise (`NotificationService.show(...)`): Erfolg Grün, Info Blau, Warnung Gelb, Fehler Rot; 4 s, Tipp schließt, bis zu 5 (Desktop) bzw. 3 (mobil) gestapelt, Host liegt in `HomeScreen` über allen Ansichten.

---

## 7. Plattform & Release

- Anzeigename überall **Radiomat**. `.radiomat`-Dateien öffnen Radiomat über einen VIEW-Intent-Filter (`file`/`content`, `pathPattern=".*\\.radiomat"`); `MainActivity` (ersetzt die Plugin-Activity im Manifest) übergibt die Datei per MethodChannel `de.whosaidtim.radiomat/backup_intent` an Dart (content:// wird in den Cache kopiert), `HomeScreen` importiert geöffnete Dateien automatisch über `ExportImportService.applyImport` (kein Dialog – Öffnen bedeutet Importieren). Unter Linux übernimmt `linux/radiomat.xml` (`application/x-radiomat`) diese Rolle; der Runner reicht die Datei über denselben `backup_intent`-Kanal an Dart weiter (`my_application.cc`), `Platform.executableArguments` bleibt nur Fallback (in der eingebetteten Engine leer). Android: `SystemUiMode.immersiveSticky`, `windowFullscreen`, `windowLayoutInDisplayCutoutMode="shortEdges"`; der `AudioService` läuft mit `android:stopWithTask="false"`, damit Android Auto ihn auch nach dem Wischen aus der Taskliste binden kann; `RadiomatApplication.onCreate` wärmt die audio_service-Engine vor, damit der Handler auch ohne Activity (reiner AA-Start) bereit ist. **Wichtig:** `main()` darf nichts awaiten, was eine Activity braucht – `SystemChrome.setEnabledSystemUIMode` hängt in der headless AA-Engine für immer (kein Activity-Kanal), `runApp`/`AudioService.init` würden nie erreicht und AA hinge im Lade-Spinner. Immersive-Calls deshalb fire-and-forget (`unawaited`). Der Handler überschreibt `onTaskRemoved` mit No-Op. Ein echtes „Stoppen erzwingen" (App-Info) versetzt die App in den Android-Stopped-State – dann kann *keine* App aus AA heraus starten, bis sie einmal manuell geöffnet wurde; das ist OS-Verhalten, kein Bug. Linux: App-ID `de.whosaidtim.radiomat`, Desktop-Datei `linux/radiomat.desktop`, Icon `linux/radiomat-512.png` (64 px gerundete Ecken), Installation via `linux/install_desktop_entry.sh`.
- Icon-Vorlage `assets/app-icon.png`; adaptive Layer (`app-icon-background/foreground/monochrome.png`) mit `flutter_launcher_icons` erzeugen, `adaptive_icon_foreground_inset: 0`. Nach Icon-Wechsel ggf. Launcher-Cache leeren.
- Android-Signing: Keystore `~/radiomat-release.jks` (Alias `radiomat`, JKS), Werte aus `android/key.properties` oder Env `ANDROID_KEYSTORE_FILE/PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Ohne Keystore bleibt der Build **unsigned**. `*.jks`, `*.keystore`, `key.properties` sind gitignored.
- R8 behält `com.ryanheise.audioservice.**`, `com.alexmercerind.**` und App-Klassen.
- Release-Workflow (`.github/workflows/release.yml`): Tag `v*` → `flutter test` (APT mit Timeout/Retry, `--no-install-recommends`; Testlauf selbst mit 300-s-Hard-Timeout und drei Versuchen) → parallele Builds APK, AppImage + `.deb`, EXE + MSI (Windows installiert zusätzlich `unzip` für `flutter-action`) → GitHub Release mit fünf Artefakten. Secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.

**Befehle:** `flutter pub get` · `flutter analyze` · `flutter test` · `flutter build apk/windows/linux --release` · `dart run flutter_launcher_icons`
