# Radiomat – Technische Hintergründe

Hier steht, **wie** Radiomat umgesetzt ist. Was die App kann und wie man sie bedient,
steht in der [`README.md`](../README.md). Die verbindlichen Regeln für Mitwirkende
stehen in [`AGENTS.md`](../AGENTS.md).

## Aufbau

```text
lib/
├── main.dart            MediaKit.ensureInitialized(), MultiProvider, AudioService.init
├── models/              RadioStation, FavoritesPage, AmbientColors, RadiomatExport
├── screens/             HomeScreen (IndexedStack + Overlay), player_bar.dart
├── services/            API, Audio, Einstellungen, Logos, Backup, Sleep-Timer
└── themes/              mib2 · rns315 · rcd510 + player_actions.dart
```

Die Themes sind austauschbar und teilen sich Favoriten, Sender und Einstellungen.
Neue Oberflächen erben von `RadiomatTheme` und werden in `ThemeRegistry` registriert.

## Wiedergabe und Metadaten

`RadioPlayerService` kapselt `media_kit` (`media_kit_libs_audio` auf Android, Linux und
Windows). Ein Sender wird direkt über `playStation()` gestartet, ohne vorher Favorit zu
sein. Nach außen sind `isPlaying`, `isBuffering`, `errorMessage`, `artist` und `track`
sichtbar; der Sleep-Timer steuert die Lautstärke über `setVolume()`.
Alle Befehle an den Player laufen über eine gemeinsame Sperre
(`_commandLock`, `package:synchronized`), damit UI, Android Auto und Sleep-Timer
nicht gleichzeitig native libmpv-Operationen auslösen. `dispose()` wartet
ebenfalls darauf.

ICY-Metadaten liest `icy_metadata_io.dart` über `Icy-MetaData: 1` und die
`icy-metaint`-Blöcke. `StreamTitle` wird an `' - '`, `' – '`, `'|'` und `' / '` in
Interpret und Titel zerlegt. Manche Sender senden beides in umgekehrter Reihenfolge;
`TrackOrderService` vergleicht die beiden Hälfte per iTunes-Suche, merkt sich das
Ergebnis pro `stationUuid` und korrigiert es einmal pro Sitzung.

Der Sleep-Timer läuft als appweiter `ChangeNotifier`. Er senkt die Lautstärke linear
auf 0, stoppt dann den Stream und stellt die alte Lautstärke für die nächste
Wiedergabe wieder her.

## Systemsteuerung

`RadiomatAudioHandler` spiegelt den `media_kit`-Player in eine Android-MediaSession
und über `audio_service_mpris` in MPRIS (D-Bus). Die `MediaItem`-Felder `title` und
`artist` werden aus `SettingsService.displayConfig` in der gewählten Reihenfolge
befüllt; der Sendername steht als `album`. `artUri` ist eine kompakte `file://`-URI
des zwischengespeicherten Logos – niemals eine vollständige Base64-`data:`-URI,
denn das blockiert MPRIS/D-Bus.

Nach dem Stopp bleibt das letzte `MediaItem` als Last State erhalten
(`androidStopForegroundOnPause: false`), damit die Benachrichtigung nicht
verschwindet. Es gibt genau drei System-Controls: Prev, Play/Pause und Next;
Pause bedeutet Stopp wie beim Antippen der aktiven Kachel.

`media_kit` fordert selbst keinen Audio-Fokus an. Deshalb ruft der Handler
`AudioSession.setActive(true/false)` auf und setzt für Android
`AndroidAudioAttributes(contentType: music, usage: media)`. Nach einer Unterbrechung
wird der bereits geladene Stream über `resume()` fortgesetzt.

`AudioServiceBackground.notifyChildrenChanged` wird nur unter Android aufgerufen:
die Linux-Implementierung unterstützt es nicht und würde den Start mit
`UnimplementedError` beenden.

### Android Auto

Der Browse-Tree hat auf der Root-Ebene **Favoriten** und **Senderliste**, darunter
**Sender nach Land** und **Sender nach Kategorie**. Länder werden per ISO-Code in
die Systemsprache übersetzt, Kategorien über ein Tag-Mapping. Länder zeigen echte
Flaggenbilder aus `assets/flags/` – zur Laufzeit gerenderte Flaggen hatten den
App-Start blockiert. Suche läuft über `RadioBrowserApi.searchStations`; gefundene
Sender werden zwischengespeichert, damit `playFromMediaId` sie direkt starten kann.
Vor jeder Browse- oder Play-Anfrage wartet der Handler auf das Laden von
Favoriten, eigenen Sendern und Logos. Namen und Artwork kommen immer aus den
effektiven Werten (Überschreibung > eigener Sender > API-Daten). Hat ein Sender
weder eigenes Logo noch Cache-Eintrag, löst der Handler die Logo-Suche im
Hintergrund aus und aktualisiert danach Queue, Now-Playing und die betroffenen
Browse-Ordner, damit auch nur in Android Auto gesehene Sender ihr echtes Logo
zeigen statt nur des Favicons.

Native Voraussetzungen: `AudioServiceActivity`, `AudioService` als
`MediaBrowserService`, `MediaButtonReceiver`, `FOREGROUND_SERVICE(_MEDIA_PLAYBACK)`,
`WAKE_LOCK` und `automotive_app_desc.xml` mit `<uses name="media"/>`.

## Anzeige

`PlayerDisplayConfig` definiert die drei Zeilen des Headers und die Schreibweise
für Radiotext (`radioTextCase`: `original`, `upper`, `title`). `formatRadioText()`
wird nur auf Titel und Interpret angewendet; Sendername und Land bleiben unberührt.
Fehlen ICY-Daten, rutscht kein Land als Fallback nach, weil die Felder strikt
zugeordnet sind.

Pro Sender kann die Schreibweise im Bearbeiten-Dialog überschrieben werden.
`CustomStationsService.radioTextCaseFor()` löst die Priorität Sender-Override →
globale Einstellung → Originaltext auf; `null` am Sender bedeutet „Global".
Der Wert liegt in `RadioStation.radioTextCase` und wandert mit den eigenen
Sendern bzw. `stationOverrides` ins Backup.

Die untere Player-Leiste ist ein Overlay (`AnimatedPositioned` mit Fade in
`HomeScreen`). Die Reserve `playerBarClearance` unter den Pagination-Punkten wird
nur bei sichtbarer Leiste benötigt und mit derselben 500-ms-Animation ein- bzw.
ausgeblendet. Ohne Leiste nutzen die Favoriten die volle Höhe; mit Leiste werden
sie weich verkleinert, ohne dass die Leiste Inhalte verdeckt.

## Logos

Der Resolver in `image_loader_io.dart` probt in dieser Reihenfolge: Platten-Cache →
`favicon` von radio-browser → `og:image`/`twitter:image`/`apple-touch-icon`/
Manifest der Sender-Website → übliche Pfade → `icy-logo`/`icy-url`. Bilder unter
160 px werden verworfen. Das erste brauchbare Logo erscheint sofort, höhere
Auflösungen ersetzen es; nach vier Sekunden greift das Fallback, während die Suche
weiterläuft.

Erfolgreiche Logos liegen 30 Tage im App-Support-Verzeichnis (`logo_cache/`), ab
1.200 Dateien werden die ältesten entfernt. `LogoCacheService` speichert das
endgültige Logo zusätzlich als Base64 und liefert für Systemoberflächen eine
quadratisch zugeschnittene Datei mit runden Ecken. Unter Android geschieht die
Auslieferung über einen `ContentProvider` als `content://`-URI, weil Android Auto
keine app-privaten `file://`-Dateien lesen kann.

## Backup

`.radiomat` ist JSON mit `schemaVersion: 4`. Enthalten sind Ambientefarben und
Custom-Presets, alle Favoriten-Seiten, eigene Sender und Überschreibungen
(einschließlich deren `radioTextCase`), Base64-Logos (`stationLogos`), das aktive
Theme sowie `settings` mit
`displayConfig` (inklusive `radioTextCase`), `sleepTimerSeconds` und
`showPlayerBar`. Ältere Versionen und alte Minuten-Werte des Sleep-Timers werden
beim Import übernommen. Unter Android ist Radiomat als Handler für
`.radiomat`-Dateien registriert (VIEW-Intent mit `pathPattern` für
`file`/`content`): Antippen im Dateimanager startet die App, die Datei wird
an Dart übergeben (`MainActivity` → MethodChannel `backup_intent`,
content://-URIs werden in den Cache kopiert) und der Import wird automatisch
ausgeführt. Unter Linux greift dieselbe Logik
über die MIME-Assoziation (`application/x-radiomat` aus `linux/radiomat.xml`,
`MimeType=` in den .desktop-Dateien, DEB-Postinst aktualisiert die Datenbanken):
Der Dateimanager startet die App mit der Datei als Argument; der Runner
reicht sie über denselben `backup_intent`-Kanal an Dart weiter, und
`HomeScreen` importiert automatisch.

## Plattformen

Kein Web-Support. `dart:io` kommt nur in `*_io.dart` vor; Plattformteile werden
über bedingte Imports eingebunden. Android läuft im Vollbild mit
`windowLayoutInDisplayCutoutMode="shortEdges"`. Unter Linux setzt
`linux/runner/my_application.cc` das Fenstersymbol aus dem gebündelten Asset;
die Desktop-Datei heißt `linux/radiomat.desktop`.

Der Release-Workflow (`.github/workflows/release.yml`) baut bei einem `v*`-Tag
eine signierte APK, eine AppImage und ein `.deb` für Linux sowie `.exe` und `.msi`
für Windows. Der Android-Keystore liegt außerhalb des Repositories; ohne ihn
bleibt der Build unsigned.
