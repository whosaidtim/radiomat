# AGENTS.md – Radiomat Architektur & Entwickler-Leitfaden

> **VERBINDLICHE ANWEISUNG FÜR ALLE KI-AGENTEN (z. B. OpenCode, Antigravity, Codex, Claude):**
> 1. **Aktualitätspflicht:** Diese Datei (`AGENTS.md`) MUSS bei jeder strukturellen Änderung, jedem neuen Modul/Theme/Service oder jeder neuen Funktion sauber, präzise und lesbar aktualisiert werden.
> 2. **Git-Commit-Regel:** Alle Git-Commits in diesem Repository MÜSSEN zwingend auf **Deutsch** verfasst werden.
> 3. **Plattform-Kompatibilität:** Alle Änderungen müssen für **Android, Linux, Windows** sauber kompilieren (`kIsWeb` / bedingte Imports beachten, niemals `dart:io` direkt in plattformübergreifendem Code importieren). Web-Support wurde entfernt.
> 4. **Theme-Regel:** In Themes dürfen **keine festen Akzentfarben** hartcodiert werden. Alle Akzente, Trennlinien, Fokus-Rahmen und Indikatoren müssen dynamisch über `AmbientProvider` / `AmbientColors` (`primary`, `accent`) bezogen werden.

---

## 1. Projektübersicht

**Radiomat** ist eine Multi-Plattform-Flutter-App (Android, Linux, Windows) für Webradio im Stil klassischer und moderner Fahrzeug-Infotainment-Cockpits. Die App trennt strikt zwischen Geschäftslogik/Datenmodellen, Audio-Engine, themenübergreifender Ambientebeleuchtung und modularen Cockpit-Themes.

---

## 2. Ordnerstruktur

```text
radiomat/
├── AGENTS.md                           # Verbindliche Architektur- und Agenten-Dokumentation
├── README.md                           # Projektvorstellung, Funktionsübersicht und Screenshot
├── docs/
│   ├── screenshot.png                  # Hero-Screenshot der Player-Ansicht
│   └── screenshot-*.png                # Weitere Screenshots für die README-Galerie
├── assets/
│   ├── app-icon.png                    # Globale App-Icon-Vorlage (2048×2048 px, mit Schriftzug)
│   ├── app-icon-background.png         # Adaptive-Icon-Hintergrund (Farbverlauf ohne Motiv)
│   ├── app-icon-foreground.png         # Adaptive-Icon-Vordergrund (Radio ohne Schriftzug, 66%-Safe-Zone)
│   └── app-icon-monochrome.png         # Monochrome Silhouette für Android-12-Themen
├── .github/
│   └── workflows/release.yml            # Tag-Workflow (v*): Tests, signierte APK, Linux AppImage+DEB, Windows EXE+MSI, GitHub Release
├── analysis_options.yaml               # Linter-Konfiguration (flutter_lints)
├── pubspec.yaml                        # Abhängigkeiten (provider, http, media_kit, shared_preferences, file_picker, country_flags, path_provider, etc.)
├── android/                            # Android-Plattformkonfiguration (inkl. INTERNET-Permission, key.properties und proguard-rules.pro)
├── linux/                              # Linux-Desktop-Konfiguration (radiomat.desktop für AppImage/DEB)
├── windows/                            # Windows-Desktop-Konfiguration (radiomat_setup.iss, Product.wxs für EXE/MSI)
└── lib/
    ├── main.dart                       # App-Einstiegspunkt, MediaKit.ensureInitialized(), MultiProvider
    ├── models/
    │   ├── ambient_colors.dart         # AmbientColors (Farbe 1 & Farbe 2), AmbientPreset (inkl. Custom-Presets)
    │   ├── favorite_slot.dart          # Einzelner Favoriten-Slot (RadioStation? station)
    │   ├── favorites_page.dart         # Favoriten-Seite mit 6 Slots (FavoritesPage.slotsPerPage = 6)
    │   ├── radio_station.dart          # Sender-Datenmodell (inkl. homepage, customLogoBase64, isCustom)
    │   └── radiomat_export.dart        # Export-/Import-Datenmodell mit schemaVersion (v4 inkl. customStations, stationOverrides, stationLogos, activeThemeId)
    ├── screens/
    │   ├── home_screen.dart            # Haupt-Navigation (IndexedStack: Player, Senderliste, Einstellungen) + Overlay-Positionierung der Player-Leiste
    │   └── player_bar.dart             # Appweite untere Player-Leiste (Logo, Titel/Interpret, Play/Pause, Prev/Next, 16 px Rundung)
    ├── services/
    │   ├── ambient_provider.dart       # Globaler ChangeNotifier für Ambientebeleuchtung & Custom-Presets + SharedPreferences
    │   ├── custom_stations_service.dart# Verwaltung & Persistierung eigener Radiosender
    │   ├── export_import_service.dart  # Export/Import als .radiomat-JSON über FilePicker
    │   ├── file_writer_io.dart         # Native dart:io-Implementierung (Linux, Windows, Android)
    │   ├── favorites_service.dart      # Verwaltung & Persistierung der Favoriten-Seiten
    │   ├── icy_metadata_stub.dart      # Web-Stub für ICY-Stream-Metadaten
    │   ├── icy_metadata_io.dart        # Native ICY-StreamTitle-Parser (Icy-MetaData: 1 / icy-metaint)
    │   ├── image_loader_io.dart        # Mehrstufiger Logo-Resolver (Cache, favicon, Website-Metadaten, Manifest, icy-logo) + Platten-Cache
    │   ├── logo_cache_service.dart     # Persistiert Logos als Base64 + file://-URI für System-Player
    │   ├── notification_service.dart   # Zentraler Broadcast-Stream für MIB2-Benachrichtigungen (Erfolg, Info, Warnung, Fehler)
    │   ├── radio_browser_api.dart      # HTTP-Client für https://de1.api.radio-browser.info/json (kontextbezogene Suche, Länder, Pagination)
    │   ├── auto_browse_labels.dart     # Übersetzung und Sortierung der Android-Auto-Bibliothek
    │   ├── radio_player_service.dart   # Plattformübergreifender Audio-Player (media_kit) + erweiterter ICY-Parser
    │   ├── radiomat_audio_handler.dart # Systemweite Mediensteuerung (audio_service, MPRIS, Android Auto)
    │   ├── settings_service.dart       # Persistente Einstellungen (PlayerDisplayConfig, Theme, Sleep-Timer-Sekunden, Player-Leiste)
    │   ├── sleep_timer_service.dart    # Sleep-Timer mit Restzeit, proportionalem Fade und Stream-Stopp
    │   └── track_order_service.dart    # Erkennt pro Sender, ob Titel oder Interpret zuerst gesendet wird (iTunes-Abgleich, gecacht)
    └── themes/
        ├── radiomat_theme.dart         # Abstrakte Basisklasse für alle Cockpit-Themes
        ├── theme_registry.dart         # Zentrale Registry zur Anmeldung & Auswahl von Themes
        ├── player_actions.dart         # Themeübergreifende Favoriten-, Anzeige- und Bearbeiten-Logik
        ├── mib2/                       # Theme 1: Discover Media (mib2)
        │   ├── mib2_theme.dart         # Theme-Definition & ThemeData-Builder
        │   ├── mib2_radio_player_view.dart   # Hauptansicht (Vollbild-Skalierung, konfigurierbare Header-Felder, Pfeiltasten, Long-Press, Swipe zwischen Seiten)
        │   ├── mib2_favorites_grid.dart      # Dynamisch über volle Fensterbreite skalierte 6er-Favoriten-Kachelreihe
        │   ├── mib2_pagination_dots.dart     # Dynamisch skalierte Seiten-Indikatoren
        │   ├── mib2_bottom_bar.dart          # Animiert aufklappbare untere Navigationsleiste (Webradio/Band-Dummy, Senderliste, Setup)
        │   ├── mib2_station_logo.dart        # Hybrid-Logo-Darstellung (Base64, Logo-Resolver mit Platten-Cache, Website-/Icy-Quellen, BoxFit.cover)
        │   ├── mib2_station_list_view.dart   # Einstiegsmenü (Eigene/Land/Kategorie), kontextbezogene Suche ("Suche"), Länderflaggen, alle Länder/Bundesländer, Lazy Loading
        │   ├── mib2_custom_station_dialog.dart # Dialog zum Anlegen/Bearbeiten eigener Sender (inkl. 500x500 PNG Base64-Skalierung)
        │   ├── mib2_logo_search_dialog.dart  # Online-Logosuche (Sender-Website, radio-browser, Wikimedia) mit Auswahlraster
        │   ├── mib2_notification.dart        # VW-artiges Benachrichtigungs-Overlay (seitliches Einschweben unten rechts, farbige Flächen, Stapel mit 3 bzw. 5 Meldungen)
        │   └── mib2_settings_view.dart       # Einstellungen mit linker Kategorie-Leiste (Gruppen: Darstellung, Inhalte, Sicherung) und Inhalt rechts; auf schmalen Screens erst eine Kategorie-Übersicht, Seiten öffnen per Antippen
        ├── rns315/                     # Theme 2: RCD 315 / RNS 315
        │   ├── rns315_theme.dart              # Theme-Definition & ThemeData-Builder
        │   ├── rns315_radio_player_view.dart  # Hauptansicht mit zentraler 3-Zeilen-Anzeige und Favoriten-Halbkreis
        │   ├── rns315_arc_geometry.dart       # Bogen-Geometrie: gleichmäßige Bogenlängen, begrenzte Streckung, zentrierte Anordnung
        │   ├── rns315_arc_favorites.dart      # Sechs kreisrunde Senderlogos auf einem Halbkreis (leere Plätze zeigen Nummern)
        │   └── rns315_bottom_bar.dart         # Untere Leiste: zwei 9-px-Knöpfe („Senderliste“, „Setup“) und „Webradio“, ohne Icons
        └── rcd510/                     # Theme 3: RCD 510 / RNS 510
            ├── rcd510_theme.dart              # Theme-Definition & ThemeData-Builder
            ├── rcd510_radio_player_view.dart  # Hauptansicht: 3-zeilige Anzeige zwischen Pfeiltasten, zwei Kachelreihen, Funktionstasten
            ├── rcd510_favorites_grid.dart     # Sechs breite Textkacheln (2 Reihen × 3) nur mit Sendernamen, keine Logos
            └── rcd510_bottom_bar.dart         # Untere Leiste: Band, Senderliste, Speicher, Extras, Man.
```

---

## 3. Theme- und Ambientebeleuchtungs-Schnittstelle

### 3.1 Globale Ambientebeleuchtung (`AmbientColors` & `AmbientProvider`)
Die Farbsteuerung ist global und themenübergreifend in `lib/models/ambient_colors.dart` und `lib/services/ambient_provider.dart` definiert:
- **Farbe 1 (`primary`)**: Steuert primäre UI-Elemente, Haupt-Trennlinien, aktive Indikatoren und Fokus-Rahmen.
- **Farbe 2 (`accent`)**: Steuert sekundäre Akzente, Highlights, Badges, aktive Pagination-Punkte und Sub-Elemente.
- **Standard-Presets** (alphabetisch sortiert): `Audi Progressive Red` (`#F50537`), `CUPRA Kupfer`, `CUPRA Petrol` (`#003B49`), `GTI Rot`, `R Cyan`, `SEAT Mint` (`#CCD3A9`), `SEAT Orange` (`#E95E1A`), `Skoda Electric` (`#78FAAE`), `Skoda Emerald` (`#0E3A2F`), `Skoda Grün`, `VW Dark Blue` (`#001E50`) und `VW Light Blue` (`#00B0F0`).
- **Custom-Presets**: Nutzer können aktuelle Farbkombinationen unter eigenem Namen speichern, auswählen und löschen (`radiomat_ambient_custom_presets` in `SharedPreferences` + `.radiomat`-Export).
- **Live-Anpassung & Persistenz**: Änderungen über Presets oder den integrierten Color-Picker (inkl. Hex-Eingabe) wirken sofort via `Provider`/`ChangeNotifier`.

### 3.2 Modulare Theme-Engine (`RadiomatTheme` & `ThemeRegistry`)
Neue Fahrzeug-Cockpits werden unter `lib/themes/<theme_id>/` angelegt und erben von `RadiomatTheme` (`lib/themes/radiomat_theme.dart`):
- `id`: Eindeutige Theme-Kennung (`'mib2'`, `'rns315'`, `'rcd510'`).
- `displayName` & `description`: Metadaten für die Theme-Auswahl.
- `buildThemeData(AmbientColors ambientColors)`: Erzeugt das `ThemeData` dynamisch auf Basis der aktuellen Ambientefarben.
- `backgroundColor`, `primaryTextColor`, `secondaryTextColor`, `fontFamily`: Basis-Layout-Eigenschaften.
- `previewAssetPath`: optionaler Screenshot (Asset-Pfad), der in der Theme-Auswahl unter Name und Beschreibung angezeigt wird.
- Registrierung erfolgt zentral in `ThemeRegistry` (`lib/themes/theme_registry.dart`); `ThemeRegistry.resolve(id)` fällt bei unbekannten IDs auf das Standard-Theme zurück.

**Verfügbare Themes:**
- **Discover Media** (`mib2`): Referenz-Theme mit sechs rechteckigen Favoriten-Kacheln, Kopfzeile mit Pfeiltasten und animierter Icon-Leiste.
- **RCD 315 / RNS 315** (`rns315`): klassisches VW-Radio. Sechs kreisrunde Senderlogos liegen auf einem Halbkreis um die zentrale 3-Zeilen-Anzeige; leere Plätze zeigen ihre Nummer. Unten zwei gleich gestaltete, 9 px abgerundete Knöpfe „Senderliste“ und „Setup“ ohne Icons, dazwischen die Beschriftung „Webradio“. Die Seiten wechseln per Wischen oder über die Pagination-Punkte am unteren Rand.
- **RCD 510 / RNS 510** (`rcd510`): klassisches VW-Radio mit breiten Senderkacheln – auf großen Fenstern zwei Reihen zu je drei, auf schmalen Fenstern (z. B. Smartphones) drei Reihen zu je zwei. Die Kacheln zeigen ausschließlich Text (Platznummer + ausgeschriebener Sendername, keine Logos) und sind höchstens ein Fünftel so hoch wie breit (5:1). Darüber steht die rahmenlose zentrale Anzeige mit Sendername, Interpret und Titel zwischen zwei quadratischen Pfeiltasten, die genau so hoch wie eine Favoriten-Kachel sind; dünne, hellgraue Linien an festen Positionen über und unter den Senderinfos enden 10 px vor den Pfeilen. Der aktive Sender ist weiß umrandet, alle anderen Kacheln und die Pfeiltasten mit `#563B34`. Unten die Funktionstastenleiste „Webradio“, „Senderliste“, „Speicher“, „Extras“ und „Setup“. „Senderliste“ öffnet die Senderauswahl, „Setup“ die Einstellungen; „Webradio“, „Speicher“ und „Extras“ sind Dummy-Tasten.

**Aktives Theme:** `SettingsService.activeThemeId` (SharedPreferences-Schlüssel `radiomat_active_theme_id`) hält die Auswahl. `main.dart` baut das `ThemeData` daraus, `HomeScreen` wählt die passende Player-Ansicht. Umgeschaltet wird im Setup unter **Darstellung › Themes**; die ID wandert als `activeThemeId` ins `.radiomat`-Backup und wird beim Import wiederhergestellt.

### 3.3 Vollbild- & Desktop-Skalierung
- Alle Komponenten der Themes skalieren dynamisch über `LayoutBuilder` und `MediaQuery.sizeOf(context)` ohne künstliche `maxWidth`-Begrenzung.
- **MIB2**: Die 6 Favoriten-Kacheln nutzen die gesamte verfügbare Fensterbreite und -höhe proportional (mit Schutz gegen Überlaufen auf kleinen Smartphone-Screens). Im Querformat stehen alle sechs nebeneinander; im Hochformat werden sie in zwei Reihen mit je drei Kacheln untereinander angeordnet. Zwischen Kopfzeile/Pagination und den Kacheln bleibt immer ein vertikaler Mindestabstand (10–20 px); die Kachelgröße wird dafür exakt aus der verfügbaren Zeilenhöhe berechnet (inklusive Mindest-Schriftgröße), sodass auch bei aktiver Player-Leiste kein RenderFlex-Overflow entsteht.
- **RCD 510 / RNS 510**: Unter 700 px Inhaltsbreite wechselt das Raster auf zwei Spalten mit drei Reihen (statt drei Spalten mit zwei Reihen), damit die Sendernamen lesbar bleiben. Die Kacheln sind immer Querformat-Rechtecke mit höchstens 20 % der Breite als Höhe (mindestens 5:1) und werden bei Bedarf weiter verkleinert. Die untere Funktionstastenleiste ist auf 62 px Höhe begrenzt (Tasten ca. 46–48 px). Das Raster ist auf 1080 px begrenzt, die Kopfzeile auf 1100 px und die Funktionstastenleiste auf 1200 px, damit nichts auf großen Fenstern riesig wird. Zwischen Senderinfos und Favoriten sowie zwischen Favoriten und Pagination-Punkten bleiben immer mindestens 10 % der Höhe als Safe Zone frei. Die Kopfzeile hat keinen Hintergrund und keinen Rahmen; die quadratischen Pfeiltasten sind genau so hoch wie eine Favoriten-Kachel (mindestens 26 px) und wie die inaktiven Kacheln mit `#563B34` umrandet.
- **RCD 315 / RNS 315**: Die sechs Kreise liegen auf einer Ellipse zwischen 160° und 20°. Die Winkel werden über **gleiche Bogenlängen** bestimmt (`Rns315ArcMetrics`), damit die Kreise überall gleichmäßig sitzen. Der Durchmesser skaliert mit `min(Breite, Höhe)` (20–118 px); `ry` ist auf das 1,6-Fache von `rx` begrenzt, damit der Bogen im Hochformat flach und rund statt hoch und spitz wirkt. Bogen und Anzeige werden oberhalb der Pagination-Punkte vertikal zentriert; die Anzeige sitzt zwischen den seitlichen Kreisen. Lange Sender-/Titeltexte umbrechen mit bis zu drei Zeilen und halten mindestens 10 px Abstand zur Innenkante der unteren Kreise (`displayInsetFor`).

---

## 4. Audio-Engine, ICY-Parser & Konfigurierbare Player-Anzeige

- **`RadioPlayerService`** (`lib/services/radio_player_service.dart`):
  - Nutzt `media_kit` + `media_kit_libs_audio` für Android, Linux, Windows (`MediaKit.ensureInitialized()` in `main.dart`).
  - Jeder Sender kann sofort per Klick abgespielt werden (`playStation`), ohne vorher als Favorit gespeichert zu sein.
  - Exponiert `isPlaying`, `isBuffering`, `errorMessage`, `artist` und `track`.
- **Erweiterter ICY-Metadaten-Parser** (`icy_metadata_io.dart` / `RadioPlayerService` / `track_order_service.dart`):
  - Fragt auf nativen Plattformen den Stream mit `Icy-MetaData: 1` an und liest `icy-metaint`-Blöcke aus.
  - Trennt `StreamTitle` anhand der Separatoren `' - '`, `' – '`, `'|'` (z. B. `INTERPRET|TITEL`) und `' / '` sauber in `artist` und `track` (inkl. Whitespace-Trimming).
  - **Automatische Reihenfolge-Erkennung**: Manche Sender senden „Titel - Interpret“ statt „Interpret - Titel“. `TrackOrderService` gleicht die beiden Hälften mit der iTunes-Suche ab (Titel- und Interpretenfeld) und merkt sich die erkannte Reihenfolge pro `stationUuid` in `SharedPreferences` (`radiomat_station_track_order`). Der Vergleich ignoriert Klammerzusätze, Umlaute/Akzente, Apostrophe sowie Aufzählungszeichen wie `x`, `&`, `feat.` und `The`. Gespeicherte Reihenfolgen werden pro Sitzung einmal gegengeprüft und bei Abweichung korrigiert; ohne eindeutigen Treffer bleibt die Standardreihenfolge (Interpret zuerst). Pro Sender und Sitzung höchstens 8 Versuche, Titelpaare werden zusätzlich im Speicher gecacht.
- **Frei konfigurierbare Header-Anzeige** (`SettingsService` / `PlayerDisplayConfig`):
  - Im Setup lassen sich **Hauptzeile (groß)**, **Unterzeile 1 (fett)** und **Unterzeile 2 (dezent)** unabhängig belegen mit: *Sendername*, *Titel*, *Interpret*, *Land* oder *Aus (Nichts anzeigen)*.
  - Striktes Feld-Mapping: Wenn *Titel* oder *Interpret* gewählt ist und noch keine ICY-Daten vorliegen, rutscht kein Land als Fallback nach.
  - **Radiotext-Schreibweise** (`RadioTextCase` in `PlayerDisplayConfig`, Setup unter **Darstellung › Aussehen › Radiotext**): *Original (unverändert)* (Standard), *Caps-Lock* oder *First-Letter-Capslock* (erster Buchstabe jedes Wortes groß). `formatRadioText()` wird ausschließlich auf **Titel und Interpret** angewendet, nie auf Sendername oder Land. Alle Anzeigestellen nutzen dieselbe Einstellung: Theme-Header (`RadiomatPlayerActions.resolveField`), appweite Player-Leiste (`playerBarLines`), System-MediaItem (`RadiomatAudioHandler`) und RCD-510-Anzeige. Fehlermeldungen bleiben unverändert. Der Wert wird als `radioTextCase` im `PlayerDisplayConfig` gespeichert und ist damit Teil des `.radiomat`-Backups; fehlende Werte alter Backups bedeuten *Original*.
- **Appweite Player-Leiste** (`lib/screens/player_bar.dart`, `HomeScreen`):
  - Dunkle Karte mit 16 px Rundung direkt über der theme-spezifischen Navigation, in allen drei Ansichten sichtbar, aber nur bei aktivem Sender. Höhe richtet sich nach der kürzeren Bildschirmseite (46–68 px), damit die Leiste gerade im Hochformat nicht überproportional wirkt; Cover, Schrift und Bedienelemente skalieren mit; die zwei Textzeilen sind zusätzlich auf die Innenhöhe begrenzt, damit der RenderFlex nicht überläuft. Das Cover folgt mit 11 px Radius und 7 px Innenabstand ringum, sodass es links bündig mit oben/unten abschließt.
  - Text: Titel/Interpret in der im Setup gewählten Reihenfolge; der Sendername steht an der Stelle der Qualitätsangabe („Lossless“) hinter dem zweiten Feld. Rechts: Play/Pause in der Akzentfarbe des aktiven Themes sowie Vorheriger/Nächster (Favoriten, Wrap-around).
  - Der Abstand zur unteren Navigation entspricht genau dem seitlichen Abstand zum Fensterrand (`playerBarMargin`, 10–20 px). Die Leiste wird als Overlay über den Views gezeichnet (`AnimatedPositioned` in `HomeScreen`) und nimmt **keinen Layout-Platz** ein: Player-Views, Senderliste und Setup behalten beim Start/Stopp eines Senders exakt ihre Position, nichts springt hoch oder runter. Damit die Leiste die Pagination-Punkte nicht verdeckt, liegt hinter diesen eine **konstante** `playerBarClearance` (Leistenhöhe + Rand + 6 px) – das Raster ändert sich dadurch nie. Die Punkte gleiten mit `playerBarAnimationDuration`/`playerBarAnimationCurve` (500 ms, `easeInOutCubic`) synchron zur Leiste nach unten, sobald sie verschwindet; bewegt wird nur ihre Position per `AnimatedContainer`/`AnimatedPositioned`, nicht das Layout. Über `SettingsService.showPlayerBar` (`radiomat_show_player_bar`, Standard `true`) im Setup unter **Darstellung › Aussehen** deaktivierbar; die Einstellung ist Teil des `.radiomat`-Backups.
- **Systemweite Mediensteuerung** (`RadiomatAudioHandler`, `audio_service`, `audio_service_mpris`, `audio_session`):
  - Der `RadiomatAudioHandler` spiegelt den `media_kit`-Player in eine Android-MediaSession und unter Linux in MPRIS (D-Bus). Er meldet `playing`, `buffering`, `idle` und `error` samt controls an das Betriebssystem.
  - `MediaItem`-Metadaten werden bei jedem Senderwechsel und bei neuen ICY-Daten aktualisiert. Aus den laut `SettingsService.displayConfig` konfigurierten Feldern werden **Titel** und **Interpret** in der dort gewählten Reihenfolge auf `title`/`artist` gemappt (z. B. Interpret oben, Titel darunter). `displayTitle`/`displaySubtitle` spiegeln genau diese Reihenfolge im Miniplayer; der **Sendername** steht als `album` und erscheint als `displayTitle` nur, wenn kein Sender läuft. `artUri` = kompakte `file://`-URI des zwischengespeicherten Logos (oder HTTP-Favicon). Änderungen der Anzeigereihenfolge wirken sofort. **Nie** `data:`-URIs mit vollständigem Base64 an das Betriebssystem senden – das hängt MPRIS/D-Bus und die App auf. Wiederholte identische Metadaten werden nicht erneut publiziert.
  - Nach dem Stoppen bleibt das **letzte MediaItem mit allen Sender-Metadaten** als Last State erhalten (`androidStopForegroundOnPause: false`), damit die Benachrichtigung nicht kurz verschwindet oder auf „Radiomat/Webradio“ zurückfällt. Der Status wechselt nur auf `Paused`/`playing=false`; Play startet denselben Sender erneut.
  - `AudioServiceBackground.notifyChildrenChanged` darf **nur unter Android** aufgerufen werden; `audio_service_mpris` (Linux) implementiert es nicht und ein Aufruf beim Start lässt die App mit `UnimplementedError` abstürzen. Der Aufruf ist zusätzlich in `try/catch` abgesichert.
  - System-Controls: Genau drei Buttons **Prev / Play-Pause / Next** (die Anordnung im Android-Auto-Miniplayer ist vom System vorgegeben und nicht app-seitig änderbar) – kein separates Stop-Button (`MediaControl.stop` würde unter Android 13+ einen zusätzlichen CustomAction links erzeugen). Der Pause-Button führt die Stopp-Aktion aus: Stream stoppen und Sender entfernen, genau wie ein Tipp auf die aktive Kachel; danach erscheint Play und startet denselben Sender erneut. `skipToNext`/`skipToPrevious` blättern durch die gespeicherten Favoriten (Seite → Slot, mit Wrap-around). Für Audio-Fokus-Unterbrechungen gibt es eine interne echte Pause.
  - `audio_session` regelt Audio-Fokus: Bei Wiedergabestart wird `AudioSession.setActive(true)` aufgerufen, beim Stopp `setActive(false)`. **`media_kit` fordert selbst keinen Audio-Fokus an** – ohne diesen Schritt bleibt Android Auto beim zuletzt fokussierten Player (z. B. Spotify), obwohl der eigene Stream läuft. Bei Anrufen/Navi-Ansagen wird pausiert und danach automatisch fortgesetzt; `androidWillPauseWhenDucked: true` verhindert endloses Ducking. Die Fortsetzung nutzt `RadioPlayerService.resume()` – der bereits geladene Stream wird weitergeführt, statt ihn neu zu öffnen. Für Android werden explizit `AndroidAudioAttributes` mit `contentType: music` und `usage: media` gesetzt – ohne diese Einstellung kann der Stream über einen Sprachkanal (Telefonie-Qualität) laufen.
  - Android-Auto-Browse-Tree über `getChildren`: Root mit **Favoriten** und **Senderliste**; darunter **Sender nach Land** und **Sender nach Kategorie** (kein eigener „Eigene Sender"-Ordner mehr, da eigene Sender in den Favoriten liegen). Länder werden vollständig über ISO-3166-1-Codes in die Systemsprache übersetzt (z. B. NL → Niederlande, GB → Vereinigtes Königreich, TR → Türkei), Kategorien über ein Tag-Mapping (western-europe → Westeuropa). Kategorien sind alphabetisch (A–Z) sortiert, Sender nach Popularität (Votes), Länder weiterhin nach Senderanzahl; ein Länder-Ordner enthält „Alle Sender" sowie die Bundesländer/Staaten; Länder-Einträge zeigen echte Flaggenbilder aus `assets/flags/` (vom Cache als `content://` ausgeliefert; kein Laufzeit-Rendering – das hatte den App-Start blockiert); Ordner zeigen keinen „Radiomat"-Zusatz. Länder und Kategorien kommen von radio-browser.info, Unterordner listen die Sender inklusive Logo; System-Logos werden zentriert quadratisch zugeschnitten und mit runden Ecken versehen. `search()` durchsucht Sender per `RadioBrowserApi.searchStations` – Android Auto aktiviert dafür Tastatur- und Sprach-Eingabe über `android.media.browse.SEARCH_SUPPORTED`. Gefundene Sender werden in einer begrenzten Map zwischengespeichert, damit `playFromMediaId` sie starten kann; `playFromMediaId` startet den Stream direkt und hält die UI synchron. `FavoritesService.ensureLoaded()`, `CustomStationsService.ensureLoaded()` und `LogoCacheService.ensureLoaded()` werden vor jeder Browse-/Play-Anfrage abgewartet, damit Klicks auch beim Start durch Android Auto ohne sichtbare UI wirken.
  - Android: `AudioServiceActivity` als MainWindow, `AudioService` (MediaBrowserService), `MediaButtonReceiver`, `FOREGROUND_SERVICE(_MEDIA_PLAYBACK)`, `WAKE_LOCK` und `automotive_app_desc.xml` mit `<uses name="media"/>`.
  - Initialisierung in `main.dart` über `AudioService.init` mit `AudioServiceConfig` (Channel `de.whosaidtim.radiomat.channel.audio`).
- **Sleep-Timer** (`SleepTimerService`, `RadioPlayerService`):
  - Im Setup unter **Wiedergabe › Sleep-Timer** mit den Presets 5, 10, 15, 30 Minuten sowie 1, 2, 3, 6, 12 und 24 Stunden. Der freie Zeitraum läuft von **00:00:01 bis 24:00:00** und wird über einen dreispaltigen Wheel Picker (Std. 0–24, Min./Sek. 0–59) eingestellt; bei 24 Std. werden Minuten und Sekunden automatisch auf 0 begrenzt. Die Zahlentrommeln sind per Touch und Mausrad bedienbar, die Auswahlmarkierung nutzt den aktuellen Akzentfarbton.
  - Läuft als appweiter `ChangeNotifier` unabhängig von Ansicht und Theme; Restzeit und Fortschritt werden **jede Sekunde** live aktualisiert, ein Abbruch ist jederzeit möglich.
  - Die Lautstärke wird über `RadioPlayerService.setVolume` linear auf 0 gesenkt; bei 0 % wird der Stream per `stop()` beendet und die alte Lautstärke für die nächste Wiedergabe wiederhergestellt. Das Ausblenden dauert normalerweise **30 Sekunden**, bei kürzeren Zeiträumen verteilt es sich proportional auf die gesamte Laufzeit; bei einer Sekunde wird direkt auf 0 gesetzt.
  - Die zuletzt gewählte Dauer wird sekundengenau in `SharedPreferences` (`radiomat_sleep_timer_seconds`) gespeichert und im `.radiomat`-Backup mitgeführt. Ältere Minuten-Werte werden beim Laden und Import übernommen.

---

## 5. Datenmodelle & Eigene Sender

- **`RadioStation`** (`lib/models/radio_station.dart`):
  - Felder: `stationUuid`, `name`, `urlResolved`, `favicon`, `homepage`, `country`, `state`, `tags`, `votes`, `codec`, `bitrate`, `customLogoBase64`, `isCustom`.
  - **Eigene Sender** (`CustomStationsService`, `mib2_custom_station_dialog.dart`):
    - Pflichtfelder: Sendername + Stream-URL (MP3/AAC/HLS).
    - **Hybrid-Logo**: Entweder Web-URL (`favicon`) oder lokale Bilddatei (PNG/JPG/WebP), die plattformübergreifend über `dart:ui` auf max. `500x500 px` PNG herunterskaliert und als Base64 (`customLogoBase64`) direkt im Datenmodell gespeichert wird.
- **`RadioCountry`** (`lib/services/radio_browser_api.dart`): Land mit `name`, `isoCode` und `stationCount`.
- **`FavoriteSlot`** (`lib/models/favorite_slot.dart`): Einzelner Speicherplatz auf einer Favoriten-Seite (`station`, `isEmpty`, `isNotEmpty`).
- **`FavoritesPage`** (`lib/models/favorites_page.dart`): Eine Seite mit fest `slotsPerPage = 6` Favoriten-Plätzen.
- **`RadiomatExport`** (`lib/models/radiomat_export.dart`): Kapselt `schemaVersion` (aktuell `4`), `ambientColors`, `customPresets`, `favoritesPages`, `customStations`, `stationOverrides`, `stationLogos` (Base64-Logos pro `stationUuid`) und `settings` (abwärtskompatibel zu v1–v3).

---

## 6. `.radiomat` Export- & Import-Format

Dateien mit der Endung `.radiomat` enthalten strukturiertes JSON (UTF-8). Der Export und Import läuft plattformübergreifend über `ExportImportService` (`file_picker` + `file_writer_io.dart`):

```json
{
  "schemaVersion": 4,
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
  "customStations": [
    {
      "stationuuid": "custom_...",
      "name": "Mein Webradio",
      "url_resolved": "https://...",
      "customLogoBase64": "...",
      "isCustom": true
    }
  ],
  "stationOverrides": [
    {
      "stationuuid": "de12345",
      "name": "Neuer Sendername",
      "customLogoBase64": "...",
      "isCustom": true
    }
  ],
  "stationLogos": {
    "de12345": "<Base64-PNG/JPG des automatisch geladenen Logos>"
  },
  "activeThemeId": "mib2",
  "settings": {
    "displayConfig": {
      "mainLine": "stationName",
      "subLine1": "title",
      "subLine2": "artist",
      "radioTextCase": "original"
    },
    "sleepTimerSeconds": 90,
    "showPlayerBar": true
  }
}
```

---

## 7. Umgesetzte Features

- **MIB2 / MIB2.5 Referenz-Theme (`lib/themes/mib2/`)**:
  - **Radio-Player**: Vollbild-Skalierung ohne Breitenbegrenzung, responsives Favoriten-Raster (Querformat 6×1, Hochformat zwei Reihen mit je drei Kacheln), frei konfigurierbare 3-zeilige Header-Anzeige, erweiterter ICY-Parser (`-`, `–`, `|`, `/`) mit automatischer Erkennung der Titel-/Interpreten-Reihenfolge pro Sender, funktionale `<` / `>`-Pfeiltasten zum Durchschalten der Favoriten über alle Seiten hinweg, horizontales Wischen (Swipe) zwischen den Favoriten-Seiten, Speichern des laufenden Senders per **Long-Press** auf leeren Slot (mit visuellem Flash in Farbe 1), Long-Press auf belegten Slot öffnet Dialog mit „Überschreiben“ oder „Löschen“ (einzelnes Löschen), Löschen aller Favoriten über das **Setup** („Alle Favoriten löschen“ mit bildschirmfüllender, rot pulsierender Bestätigung), **Stop durch erneutes Tippen auf die aktive Sender-Kachel** (die Kachel wird dabei abgewählt und der Sender aus dem Player entfernt; erneuter Tipp startet ihn wieder).
  - **Senderliste**: Einstieg mit drei großen Einträgen „Eigene Sender“, „Sender nach Land sortiert“ und „Sender nach Kategorie sortiert“ (kein Umschalt-Button zwischen Ländern und Kategorien mehr). Schlichtes Suchfeld (**"Suche"**) mit **kontextbezogener Suche** (auf oberster Ebene global, innerhalb einer Kategorie/Region/Bundesland/Eigene Sender ausschließlich dort), `+`-Button für eigene Sender (inkl. modifizierter Datenbank-Sender mit Badge „Modifizierter Sender“), alle Länder von `radio-browser.info` (`/json/countries`, Deutschland mit 16 Bundesländern), **Länderflaggen** über `country_flags`, Navigationslisten ohne Ordner-Icons und mit größeren Zeilen, **Sortiermenü je Liste** (Alphabet A–Z/Z–A, Senderanzahl auf-/absteigend; Länder zusätzlich „Deutschland zuerst“, Eigene Sender zusätzlich „Eigene/Modifizierte zuerst“), Lazy-Loading-Pagination, **mehrstufiger Logo-Resolver** (Platten-Cache, radio-browser-Favicon, Website-`og:image`/`apple-touch-icon`/Manifest, ICY-Header, HTTPS/HTTP-Wechsel, Domain-Fallback, Base64-Unterstützung), **Größen-Check ab 160px** (zu kleine Favicons werden übersprungen, um unscharfe Hochskalierungen zu vermeiden), **BoxFit.cover** sorgt für konsistente quadratische Darstellung (runde Logos füllen die Fläche aus, kein „drum herum stehen“), Sofort-Wiedergabe beim Antippen. Bundesländer bleiben mangels verfügbarer Flaggen-/Icon-Datenquelle textbasiert.
  - **Untere Navigationsleiste**: Links „Webradio“ (Dummy-Eintrag ohne Aktion, im aufgeklappten Zustand mit „Band“ darüber) und „Senderliste“, rechts „Setup“ (Einstellungen). Keine Play/Pause/Stop-Buttons mehr. Beschriftungen und Icons sind immer weiß, stehen in einheitlicher, größerer Schrift über den Icons und auf einer gemeinsamen Höhe. Standardmäßig eingeklappt (nur Icons); bei Mausbewegung im Fenster bzw. Touch-Eingaben wächst sie animiert (0,5 s) inklusive Beschriftungen und fährt nach **3 Sekunden Inaktivität** wieder auf die reine Icon-Darstellung zurück. Bei sehr schmalen Fenstern und großer Systemschrift werden die Inhalte proportional herunterskaliert, statt überzulaufen.
  - **Cockpit-Themes**: Im Setup unter **Darstellung › Themes** lässt sich zwischen **Discover Media**, **RCD 315 / RNS 315** und **RCD 510 / RNS 510** umschalten. Die Auswahl wird gespeichert, sofort angewendet und im Backup mitgeführt.
  - **Benachrichtigungen**: VW-artige Overlay-Meldungen gleiten seitlich unten rechts herein und stapeln sich nach oben (die neueste immer ganz unten). Die Typfarbe füllt die komplette Karte mit leichter Transparenz (ca. 68 %) – Grün mit Haken (Erfolg), Blau mit Info-Icon, Gelb mit Ausrufezeichen (Warnung) und Rot (Fehler/Stream-Abbruch); auf großen Bildschirmen bis zu fünf, auf Smartphones bis zu drei Meldungen gleichzeitig. Jede schließt nach vier Sekunden automatisch und lässt sich per Tipp ausblenden. Ausgelöst u. a. beim Speichern/Löschen von Favoriten, beim Anlegen/Bearbeiten/Löschen eigener Sender, bei Export/Import des Backups sowie bei Stream-Abbrüchen.
  - **RCD 510 / RNS 510**: Oben eine rahmenlose Anzeige mit Sendername, Interpret und Titel (zentriert, drei Zeilen) zwischen zwei quadratischen Pfeiltasten in Kachelhöhe, die durch die Favoriten schalten; dünne, hellgraue Linien an festen Positionen über und unter den Senderinfos enden 10 px vor den Pfeilen. Der aktive Sender ist weiß umrandet, alle anderen Kacheln und die Pfeiltasten mit `#563B34`. Darunter sechs breite Textkacheln – auf großen Fenstern zwei Reihen zu je drei, auf Smartphones drei Reihen zu je zwei – links die Platznummer, daneben der Sendername, ganz ohne Logos. Die Kacheln sind höchstens ein Fünftel so hoch wie breit und skalieren nur bis zu einer maximalen Breite; Wischen und Pagination-Punkte wechseln die Favoriten-Seite. Die untere Funktionstastenleiste zeigt „Webradio“, „Senderliste“, „Speicher“, „Extras“ und „Setup“, wobei „Senderliste“ die Senderauswahl und „Setup“ das Setup öffnet.
  - **Einstellungen (Setup)**: Zweigeteiltes Layout wie im Fahrzeug-Display. Links eine dunkle, in Gruppen gegliederte Kategorie-Leiste (**Darstellung** mit Themes, Farben und Aussehen, **Wiedergabe** mit dem Sleep-Timer, **Inhalte** mit Eigenen Sendern und Favoriten-Seiten, **Sicherung** mit Backup); der aktive Reiter ist nur leicht aufgehellt. Rechts erscheint die jeweilige Seite mit schlichten, flachen und leicht abgerundeten (9 px) Bedienflächen in neutralem Dunkelgrau (leicht heller als der Hintergrund), heller Schrift und einer dezenten Aufhellung beim Hover bzw. Drücken. Auf schmalen Bildschirmen erscheint zunächst nur eine Kategorie-Übersicht aus denselben grauen, leicht abgerundeten Flächen mit Icon, Titel und Untertitel; die jeweilige Seite öffnet sich erst per Antippen, der Zurück-Pfeil führt zur Übersicht bzw. zum Player. Inhalte: Theme-Auswahl als große, abgerundete Kacheln mit zentriertem Namen, Beschreibung und Screenshot (`previewAssetPath`) – erst bei voller Einstellungsbreite nebeneinander, davor in voller Breite untereinander, Live-Ambientebeleuchtung (Standard-Presets, eigene Custom-Presets speichern/löschen, Color-Picker mit Hex-Eingabe), **Aussehen** mit der **Player-Anzeige**-Konfiguration (Zeilen, Radiotext-Schreibweise) und dem Schalter für die untere Player-Leiste, **Sleep-Timer** mit zehn Presets und Wheel Picker für 00:00:01 bis 24:00:00 (Restzeit, Ausblenden und Abbruch), Verwaltung **Eigener Sender**, Favoriten-Seiten mit `− Seite entfernen`, mittiger Anzeige `x / 18` und `+ Seite hinzufügen` sowie darunter „Alle Favoriten löschen“ mit einer bildschirmfüllenden, rot pulsierenden Sicherheitsabfrage („Ja, ich bin sicher!“ / „Nein, abbrechen!“) und vollständiger `.radiomat` Export & Import.

### 7.1 Logo-Richtlinien & Auflösung
- **Eigene Sender**: Lokale Bilder werden auf **500x500 px** PNG herunterskaliert und als Base64 gespeichert (Mindestauflösung, keine niedrigen Auflösungen erlaubt).
- **Logo-Resolver** (`image_loader_io.dart`): Sucht Logos in dieser Reihenfolge: Platten-/Speicher-Cache → `favicon` von radio-browser → `og:image`/`twitter:image` der Sender-Website → `apple-touch-icon`/Icon-Links → Web-App-Manifest-Icons → übliche Pfade (`/apple-touch-icon.png`, `/favicon.ico`) → `icy-logo`/`icy-url` aus dem Stream-Header. Maximal 8 parallele Logo-Auflösungen und 2 parallele ICY-Prüfungen begrenzen die Netzwerklast.
- **Progressives Laden**: Das erste brauchbare Logo wird sofort angezeigt; höher aufgelöste Kandidaten ersetzen es anschließend automatisch. Nach 4 Sekunden ohne Ergebnis erscheint zunächst das Fallback-Icon, während die Auflösung im Hintergrund weiterläuft.
- **Platten-Cache**: Erfolgreiche Logos werden unter dem App-Support-Verzeichnis (`logo_cache/`) mit deterministischem Hash und 30 Tagen TTL gespeichert. Veraltete Bilder werden weiterhin angezeigt, falls das Netzwerk fehlschlägt. Ab 1.200 Dateien werden die ältesten Einträge automatisch entfernt. Fehlversuche werden nicht dauerhaft negativ gecacht, damit später verfügbare Logos erneut gefunden werden.
- **Base64-Export-Cache** (`LogoCacheService`): Das final aufgelöste Logo wird zusätzlich als Base64 in `logo_cache/station_logos.json` gespeichert (pro `stationUuid`) und beim nächsten Start sofort verwendet. Diese Base64-Einträge landen als `stationLogos` im `.radiomat`-Backup und werden beim Import wiederhergestellt.
- **Online-Logosuche** (`mib2_logo_search_dialog.dart` / `searchStationLogos`): Im Sender-Bearbeiten-Dialog öffnet „Online suchen“ ein Raster mit Logo-Kandidaten von Sender-Website, radio-browser, üblichen Logo-Pfaden, ICY-Header und Wikimedia Commons. Ein editierbares Suchfeld (vorbelegt mit dem Sendernamen) steuert die Wikimedia-Suche. Ein Klick übernimmt das gewählte Bild als `customLogoBase64` (Override/eigener Sender) und damit automatisch ins Backup.
- **Größen-Check**: Bilder unter **160px** Breite/Höhe werden verworfen; der Resolver probiert dann die nächste Quelle, statt sofort auf das Fallback-Icon zu wechseln. Damit werden auch übliche 180px-`apple-touch-icons` akzeptiert.
- **Konsistente Darstellung**: Alle Logos werden quadratisch mit abgerundeten Ecken (`BorderRadius.circular(8)`) dargestellt, unabhängig davon ob das Original rund oder eckig ist. `BoxFit.cover` sorgt dafür, dass runde Logos die Fläche komplett ausfüllen.

### 7.2 Eigene Sender überschreiben & Bearbeiten
- **Sender-Überschreibungen**: Bestehende Sender (aus der radio-browser.info API) können mit eigenem Namen und eigenem Logo überschrieben werden. Die Überschreibung wird pro `stationUuid` gespeichert und hat beim Anzeigen Vorrang vor den API-Daten.
- **Übersicht im UI**: Jeder Eintrag in der Senderliste hat einen Bearbeiten-Button (`Icons.edit_outlined`). Darin kann der Nutzer:
  - Den Sendernamen ändern
  - Ein eigenes Logo hochladen (mind. 500x500 px PNG)
  - Änderungen werden als Override gespeichert und im Backup (.radiomat-Datei) erhalten
- **Modifizierte Sender in „Eigene Sender“**: Überschriebene Datenbank-Sender erscheinen zusätzlich zur Original-Kategorie in der Sammlung „Eigene Sender“ (Senderliste und Setup) und sind dort mit dem Badge **„Modifizierter Sender“** (`Icons.tune_rounded`, Farbe 2) gekennzeichnet. Bearbeiten aktualisiert den Override; Löschen (`Überschreibung entfernen`) stellt den Original-Sender wieder her.
- **Effective Values**: Immer der aktuell hinterlegte Override wird angezeigt (`effectiveName`, `effectiveLogo`, `effectiveFavicon`).
- **Erneutes Bearbeiten**: Beim Öffnen des Dialogs wird die gespeicherte Überschreibung mit den Original-Metadaten zusammengeführt (`mergeOverride`), damit Homepage, Land, Tags, Codec usw. erhalten bleiben. Custom-Name und Logo werden dadurch beim nächsten Bearbeiten korrekt vorbelegt und dienen auch als Suchbegriff der Online-Logosuche.

### 7.3 Benachrichtigungen
- **Zentrale Schnittstelle**: `lib/services/notification_service.dart` stellt einen Broadcast-Stream bereit; UI-Code ruft `NotificationService.show(...)` mit Typ, Hauptzeile, optionaler Detailzeile und Dauer auf.
- **Overlay**: `lib/themes/mib2/mib2_notification.dart` (`Mib2NotificationHost`) liegt in `HomeScreen` über allen Ansichten (unten rechts, 16 px Abstand zum Rand) und stapelt die Meldungen nach oben.
- **Animation**: Jede Karte gleitet in ca. 0,28 s (`easeOutCubic`) seitlich von rechts herein und blendet dabei ein; ihr Platz wächst von der Unterkante, sodass ältere Meldungen nach oben rutschen. Ausblenden kehrt die Bewegung um.
- **Stapel**: Die neueste Meldung steht ganz unten, ältere darüber. Auf großen Bildschirmen (kürzere Seite ≥ 600 px) sind bis zu fünf Meldungen sichtbar, auf kleineren (z. B. Smartphones) bis zu drei. Jede Karte hat einen eigenen Timer; kommt eine weitere hinzu, verschwindet die älteste am oberen Ende. Ein Tipp schließt nur die angetippte Karte.
- **Fläche**: Die Typfarbe füllt die gesamte Karte mit leichter Transparenz (`alpha 0.68`), dazu ein heller Rand und ein weicher Schatten. Eine Linie am unteren Rand gibt es nicht mehr.
- **Typen**: Erfolg = Haken, Grün (`#4CAF50`); Info = Info-Icon, Blau (`#3E7CB1`); Warnung = Ausrufezeichen, Gelb (`#C99522`); Fehler = Ausrufezeichen, Rot (`#D64545`). Text und Detailzeile sind weiß, das Icon ist eine hellere Variante der Grundfarbe.
- **Verhalten**: 4 Sekunden Anzeige, automatisches Ausblenden, Tipp zum sofortigen Schließen.

### 7.4 Kostenlose Quellen für Senderlogos
Es gibt **keine globale, kostenlose und vollständige Radio-Logo-Datenbank**. Radiomat kombiniert deshalb mehrere kostenlose Quellen:
- **radio-browser.info**: Liefert `favicon` URLs pro Sender (oft klein, wird bei <200px verworfen).
- **Sender-Website**: `og:image`, `twitter:image`, `apple-touch-icon`, Icon-Links und Web-App-Manifest-Icons liefern häufig hochauflösende Logos.
- **Domain-Favicon-Fallback**: `https://<domain>/favicon.ico`, `/favicon.png`, `/apple-touch-icon.png`.
- **ICY-Stream-Header**: Sender können `icy-logo` und `icy-url` selbst veröffentlichen (zuletzt probierte Quelle).
- **Eigene Sender**: Nutzer laden eigene Logos hoch (mindestens 500x500 px empfohlen), die als Base64 in der App gespeichert werden.
- **Nicht integriert**: RadioDNS/SPI, Radioplayer-APIs und kommerzielle Logo-Dienste (Brandfetch/Logo.dev) erfordern Partnerzugänge, spezielle Senderunterstützung oder Kosten.

---

## 8. Plattform-spezifische Hinweise

- **Web-Support**: Entfernt. Alle `kIsWeb`-Bedingungen, `cached_network_image` und Web-Stubs (`image_loader_stub.dart`, `file_writer_stub.dart`) wurden entfernt. Die App läuft nur auf Android, Linux und Windows.
- **`dart:io`**: Nur in plattform-spezifischen Implementierungen (`file_writer_io.dart`, `image_loader_io.dart`) verwendet, nie in gemeinsamem UI-Code.
- **App-Icon**: `assets/app-icon.png` ist die zentrale Vorlage mit Schriftzug. `flutter_launcher_icons` (Dev-Dependency, Konfiguration in `pubspec.yaml`) erzeugt daraus die Android-Icons, das Windows-`.ico` und – aus den drei zusätzlichen Layern – **adaptive Icons für Kreis, Squircle und abgerundete Quadrate**: Hintergrund (`app-icon-background.png`, Farbverlauf), Vordergrund (`app-icon-foreground.png`, Radio ohne Schriftzug innerhalb der 66%-Safe-Zone) und Monochrom-Layer (`app-icon-monochrome.png`) für Android-12-Themen. `adaptive_icon_foreground_inset` ist `0`, weil die Safe-Zone bereits im Asset steckt. Unter Linux setzt `linux/runner/my_application.cc` das Fenstersymbol aus dem gebündelten Asset (`data/flutter_assets/assets/app-icon.png`).
- **Linux-Desktop-Verknüpfung**: `linux/install_desktop_entry.sh` installiert eine `.desktop`-Datei mit dem Namen **Radiomat** und ein 512-px-Icon (`linux/radiomat-512.png`) unter `~/.local/share/applications` bzw. `~/.local/share/icons/hicolor`. Systemweite Installationen erhalten beides über `linux/CMakeLists.txt` nach `share/applications` und `share/icons/hicolor`. Die App-ID lautet `de.whosaidtim.radiomat` und muss zur `.desktop`-Datei passen.
- **Anzeigename**: Überall **Radiomat** mit großem R – Android-Label, Linux-Fenstertitel/-App-Name und Windows-Dateieigenschaften.
- **Android-Vollbild & Notch**: `SystemUiMode.immersiveSticky` in `main.dart` blendet Status- und Navigationsleiste aus. `android:windowFullscreen` und `android:windowLayoutInDisplayCutoutMode="shortEdges"` in den Android-Themes verhindern doppelte Ränder bzw. Letterboxing an Notch und Display-Aussparungen; `SafeArea` respektiert verbleibende Cutout-Insets.
- **Icon neu generieren**: Nach dem Austauschen der Vorlage die drei Adaptiv-Layer neu erzeugen (Radio ohne Schriftzug in der Safe-Zone, geglätteter Farbverlauf als Hintergrund, weiße Silhouette als Monochrom-Layer), dann `dart run flutter_launcher_icons` ausführen. Das Linux-Icon entsteht aus der Vorlage als 512×512-PNG mit 64 px gerundeten, transparenten Ecken (`convert assets/app-icon.png -resize 512x512 \( +clone -alpha transparent -draw 'roundrectangle 0,0 511,511 64,64' \) -compose CopyOpacity -composite linux/radiomat-512.png`). Danach `bash linux/install_desktop_entry.sh` aufrufen, damit Desktop-Umgebungen das neue Icon übernehmen.
- **Icon-Cache**: Launcher und Desktop-Umgebungen halten das alte Icon im Cache. Nach einem Icon-Wechsel unter Linux die Desktop-Verknüpfung neu installieren und ggf. die Sitzung neu starten; unter Android die App deinstallieren und neu installieren oder den Launcher-Cache leeren (`adb shell pm clear <launcher-package>`). Die Build-Nummer (`pubspec.yaml`, aktuell `+3`) wurde dafür erhöht.

---

## 9. Release & Signing

- **Android-Release-Signing**: Der Release-Keystore liegt außerhalb des Repositories unter `~/radiomat-release.jks` (Alias `radiomat`, JKS-Format, damit das separate Key-Passwort gilt). `android/app/build.gradle.kts` liest die Signing-Werte aus `android/key.properties` (lokal) oder – mit Vorrang – aus den Umgebungsvariablen `ANDROID_KEYSTORE_FILE`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Ohne Keystore bleibt der Build **unsigned**, statt stillschweigend mit Debug-Keys zu signieren. `*.jks`, `*.keystore` und `android/key.properties` sind in `.gitignore` eingetragen und werden nie eingecheckt.
- **R8**: `android/app/proguard-rules.pro` behält `com.ryanheise.audioservice.**`, `com.alexmercerind.**` (media_kit) und die App-Klassen; `minifyEnabled`/`shrinkResources` sind für Release aktiv.
- **GitHub Actions** (`.github/workflows/release.yml`): Trigger ist ein Push des Tags `v*` (z. B. `v1.0.1`). Zuerst läuft `flutter test` (APT-Update mit Timeout/Retry, Pakete mit `--no-install-recommends`); danach bauen drei parallele Jobs: Android (signierte `radiomat-<tag>-android.apk`), Linux (AppImage mit `linuxdeploy`/`appimagetool` und `.deb` via `dpkg-deb`, Desktop-Datei `linux/radiomat.desktop`, `radiomat-<tag>-linux-x64.AppImage` / `.deb`) sowie Windows (Inno-Setup-`.exe` und WiX-`.msi` aus `windows/radiomat_setup.iss` / `windows/Product.wxs`, `radiomat-<tag>-windows-x64.exe` / `.msi`). `softprops/action-gh-release` hängt alle fünf Artefakte mit generierten Release-Notes an das GitHub Release.
- **Repository-Secrets** (einmalig in den GitHub-Repository-Einstellungen): `ANDROID_KEYSTORE_BASE64` (Base64 der JKS-Datei), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`.