# Radiomat – Features im Detail

Diese Dokumentation beschreibt die Funktionen von Radiomat ausführlich. Einen
kurzen Überblick gibt die [`README.md`](../README.md).

## Inhalt

- [Cockpit-Themes](#cockpit-themes)
  - [Anzeigereihenfolge](#anzeigereihenfolge)
  - [Player-Leiste](#player-leiste)
- [Player & Wiedergabe](#player--wiedergabe)
- [Sleep-Timer](#sleep-timer)
- [Systemweite Mediensteuerung & Android Auto](#systemweite-mediensteuerung--android-auto)
- [Senderliste & Suche](#senderliste--suche)
- [Senderlogos](#senderlogos)
- [Eigene Sender & Überschreibungen](#eigene-sender--überschreibungen)
- [Ambientebeleuchtung](#ambientebeleuchtung)
- [Benachrichtigungen](#benachrichtigungen)
- [Setup](#setup)
- [Backup & Umzug](#backup--umzug)

---

## Cockpit-Themes

Radiomat bietet drei umschaltbare Oberflächen. Alle nutzen dieselben Favoriten,
Sender, Farben und Einstellungen. Umgeschaltet wird im Setup unter
**Darstellung › Theme**. Die Auswahl wird gespeichert, sofort angewendet und in
der `.radiomat`-Datei mitgeführt. Jedes Theme erscheint in der Auswahl als
große, abgerundete Kachel mit Name, Beschreibung und Screenshot. Erst bei
voller Einstellungsbreite stehen die Kacheln nebeneinander, sonst untereinander.

Alle Komponenten skalieren dynamisch über `LayoutBuilder` und
`MediaQuery.sizeOf(context)` – ohne künstliche `maxWidth`-Begrenzung, aber mit
Schutz gegen Überlaufen auf kleinen Bildschirmen.

### Discover Media (`mib2`)

Das Referenz-Theme im Stil des VW Discover Media (MIB2/MIB2.5):

- Sechs rechteckige Favoriten-Kacheln pro Seite, bis zu 18 Seiten.
- Im Querformat stehen alle sechs nebeneinander, im Hochformat in zwei Reihen
  zu je drei. Zwischen Kopfzeile und Kacheln bleibt immer ein Abstand von
  10–20 px; die Kacheln werden dafür passend zur verfügbaren Höhe verkleinert,
  auch wenn die Player-Leiste aktiv ist.
- Frei konfigurierbare, dreizeilige Kopfzeile.
- Animierte untere Navigationsleiste mit „Webradio“ (mit „Band“-Eintrag),
  „Senderliste“ und „Setup“.
- Die Leiste ist standardmäßig eingeklappt (nur Icons) und klappt bei
  Mausbewegung oder Touch innerhalb von 0,5 s auf. Nach drei Sekunden
  Inaktivität fährt sie wieder zurück. Bei schmalen Fenstern und großer
  Systemschrift werden die Inhalte proportional verkleinert.
- Blättern über die Pfeiltasten oder horizontales Wischen; Pagination-Punkte
  zeigen die aktuelle Seite.

### RCD 315 / RNS 315 (`rns315`)

Klassisches VW-Radio mit Favoriten-Halbkreis:

- Sechs kreisrunde Senderlogos liegen auf einer Ellipse zwischen 160° und 20°.
  Die Winkel werden über gleiche Bogenlängen bestimmt, damit die Kreise
  gleichmäßig sitzen.
- Der Durchmesser skaliert mit `min(Breite, Höhe)` (20–118 px). `ry` ist auf das
  1,6-Fache von `rx` begrenzt – der Bogen wirkt im Hochformat flach und rund
  statt hoch und spitz.
- Belegte Plätze zeigen das Logo, freie Plätze ihre Nummer.
- Bogen und Anzeige sind oberhalb der Pagination-Punkte vertikal zentriert; die
  Anzeige sitzt zwischen den seitlichen Kreisen.
- Lange Sender- und Titeltexte umbrechen mit bis zu drei Zeilen und halten
  mindestens 10 px Abstand zur Innenkante der unteren Kreise.
- Unten zwei gleich gestaltete, 9 px abgerundete Knöpfe **Senderliste** und
  **Setup** ohne Icons, dazwischen die Beschriftung **Webradio**.
- Seitenwechsel per Wischen oder über die Pagination-Punkte.

### RCD 510 / RNS 510 (`rcd510`)

Klassisches VW-Radio mit textbasierten Senderkacheln:

- Sechs breite Kacheln, links die Platznummer, daneben der ausgeschriebene
  Sendername – **ohne Logos**.
- Auf großen Fenstern zwei Reihen zu je drei, unter 700 px Inhaltsbreite drei
  Reihen zu je zwei, damit die Sendernamen lesbar bleiben. Namen werden
  einzeilig mit Ellipsis dargestellt.
- Die Kacheln sind immer Querformat-Rechtecke mit höchstens 20 % der Breite als
  Höhe (mindestens 5:1). Das Raster ist auf 1080 px begrenzt.
- Darüber eine rahmenlose, zentrale Anzeige mit Sendername, Interpret und Titel
  zwischen zwei quadratischen Pfeiltasten in Kachelhöhe (mindestens 26 px).
  Die Kopfzeile ist auf 1100 px begrenzt und hat keinen Hintergrund und keinen
  Rahmen.
- Dünne, hellgraue Linien an festen Positionen über und unter den Senderinfos
  enden 10 px vor den Pfeilen. Sie bleiben unabhängig vom Text stabil.
- Der aktive Sender ist weiß umrandet, alle anderen Kacheln und die Pfeiltasten
  sind mit `#563B34` umrandet.
- Zwischen Senderinfos und Favoriten sowie zwischen Favoriten und
  Pagination-Punkten bleibt immer mindestens 10 % der Höhe als Safe Zone frei.
- Die untere Funktionstastenleiste zeigt **Webradio**, **Senderliste**,
  **Speicher**, **Extras** und **Setup**; sie ist auf 62 px Höhe begrenzt.
  „Senderliste“ öffnet die Senderauswahl, „Setup“ die Einstellungen, die
  übrigen Tasten sind Dummies.

### Anzeigereihenfolge

In Discover Media und RCD 315 / RNS 315 lassen sich die drei Zeilen der
Player-Anzeige unabhängig belegen mit **Sendername**, **Titel**, **Interpret**,
**Land** oder **Aus (Nichts anzeigen)**. Striktes Feld-Mapping: Wenn Titel oder
Interpret gewählt ist und noch keine ICY-Daten vorliegen, rutscht kein Land als
Fallback nach. Das RCD-510-Theme zeigt fest Sendername, Interpret und Titel.

### Player-Leiste

Unabhängig vom Theme erscheint unten eine stark abgerundete Player-Leiste
(16 px), sobald ein Sender aktiv ist. Ihre Höhe richtet sich nach der kürzeren
Bildschirmseite (46–68 px), damit sie auch im Hochformat nicht überproportional
wirkt; Cover, Schrift und Bedienelemente skalieren mit und die Textzeilen
passen sich der Innenhöhe an. Das Cover folgt mit
11 px Radius und 7 px Abstand ringum, sodass es links bündig mit oben/unten
abschließt. Sie zeigt links das Senderlogo, danach Titel und
Interpret in der im Setup gewählten Reihenfolge; der Sendername steht an der
Stelle der Qualitätsangabe („Lossless“) hinter dem zweiten Feld. Rechts liegen
**Play/Pause** (in der Akzentfarbe des Themes), **Vorheriger** und **Nächster**
– die beiden Letzteren schalten durch die gespeicherten Favoriten.

Der Abstand zur Theme-Navigation ist identisch mit dem links und rechts zum
Fensterrand (10–20 px). Die Leiste nimmt dafür eigenen Platz ein:
Favoriten-Kacheln und andere Inhalte werden nicht verdeckt. Im Setup unter
**Darstellung › Anzeigereihenfolge** lässt sie sich mit „Player-Leiste anzeigen“
ausschalten; die Wahl wird gespeichert und mit dem Backup gesichert.

---

## Player & Wiedergabe

- Jeder Sender kann sofort per Klick abgespielt werden – auch ohne vorher als
  Favorit gespeichert zu sein. Die Wiedergabe läuft über `media_kit` mit
  `media_kit_libs_audio` auf Android, Linux und Windows.
- **Favoriten:** Long-Press auf einen leeren Slot speichert den laufenden
  Sender (mit visuellem Flash in Farbe 1). Long-Press auf einen belegten Slot
  öffnet „Überschreiben“ oder „Löschen“. Erneutes Tippen auf die aktive Kachel
  stoppt den Sender und wählt die Kachel ab; ein weiterer Tipp startet ihn
  wieder.
- **Android-Vollbild:** `SystemUiMode.immersiveSticky` blendet Status- und
  Navigationsleiste aus. `windowFullscreen` und
  `windowLayoutInDisplayCutoutMode="shortEdges"` verhindern doppelte Ränder
  bzw. Letterboxing an Notch und Display-Aussparungen. `SafeArea` respektiert
  verbleibende Insets.

### ICY-Metadaten

Interpret und Titel werden live aus dem Stream gelesen (`Icy-MetaData: 1`,
`icy-metaint`). Der Parser trennt an `-`, `–`, `|` und `/` (inklusive
Whitespace-Trimming).

Manche Sender senden „Titel - Interpret“ statt „Interpret - Titel“. Der
`TrackOrderService` gleicht die beiden Hälften mit der iTunes-Suche ab und
merkt sich die erkannte Reihenfolge pro `stationUuid` in `SharedPreferences`
(`radiomat_station_track_order`). Der Vergleich ignoriert Klammerzusätze,
Umlaute/Akzente, Apostrophe sowie Aufzählungszeichen wie `x`, `&`, `feat.` und
`The`. Gespeicherte Reihenfolgen werden pro Sitzung einmal gegengeprüft und bei
Abweichung korrigiert; ohne eindeutigen Treffer bleibt die Standardreihenfolge
(Interpret zuerst). Pro Sender und Sitzung höchstens acht Versuche, Titelpaare
werden zusätzlich im Speicher gecacht.

---

## Sleep-Timer

Im Setup unter **Wiedergabe › Sleep-Timer**:

- Zehn Presets: 5, 10, 15, 30 Minuten sowie 1, 2, 3, 6, 12 und 24 Stunden.
- Freier Zeitraum von **00:00:01 bis 24:00:00** über einen dreispaltigen Wheel
  Picker (Std. 0–24, Min./Sek. 0–59). Die Zahlentrommeln lassen sich per Touch
  und Mausrad bedienen; die Auswahlmarkierung nutzt den aktuellen Akzentfarbton.
  Bei 24 Std. werden Minuten und Sekunden automatisch auf 0 begrenzt und
  gesperrt.
- Restzeit wird **jede Sekunde** live aktualisiert; ein Abbruch ist jederzeit
  möglich – auch mitten im Ausblenden.
- Die Lautstärke wird über `RadioPlayerService.setVolume` linear von der
  Ausgangslautstärke auf 0 gesenkt; bei 0 % wird der Stream per `stop()`
  beendet. Danach wird die alte Lautstärke wiederhergestellt, damit der nächste
  Sender nicht stumm bleibt.
- Das Ausblenden dauert normalerweise 30 Sekunden. Bei kürzeren Zeiträumen
  verteilt es sich proportional auf die gesamte Laufzeit (mit feineren
  Takt-Schritten); bei genau einer Sekunde wird direkt auf 0 gesetzt.
- Der Dienst läuft als appweiter `ChangeNotifier` unabhängig von Ansicht und
  Cockpit-Theme.
- Die gewählte Dauer wird sekundengenau in `SharedPreferences`
  (`radiomat_sleep_timer_seconds`) gespeichert und als `sleepTimerSeconds` ins
  Backup übernommen. Ältere Minuten-Werte werden beim Laden und Import
  übernommen.

---

## Systemweite Mediensteuerung & Android Auto

Radiomat ist über `audio_service` an die Mediensteuerung des Betriebssystems
angebunden. Unter Linux sorgt `audio_service_mpris` für MPRIS (D-Bus), sodass
KDE Plasma, GNOME und andere Desktop-Umgebungen den Player anzeigen und
steuern können. Unter Android nutzt die App eine MediaSession mit Foreground
Service, Media-Button-Unterstützung und einem MediaBrowserService für Android
Auto. Die einmalige Ankündigung der Browse-Wurzel
(`notifyChildrenChanged`) erfolgt nur unter Android: `audio_service_mpris`
implementiert sie unter Linux nicht und würde den Start mit einer
`UnimplementedError` abbrechen.

### Was der Audio-Handler macht

Der `RadiomatAudioHandler` spiegelt den bestehenden `media_kit`-Player:

- **Playback-State:** `playing`, `buffering`, `ready`, `idle` und `error`
  werden samt passender Controls an das System gemeldet. Der Foreground-Service
  läuft, solange wiedergegeben wird.
- **Metadaten:** Bei jedem Senderwechsel und bei neuen ICY-Daten werden
  `MediaItem`-Felder aktualisiert:
  - `title`: der der in den Einstellungen gewählten Reihenfolge erste Wert
    aus Titel/Interpret (z. B. der Interpret, wenn „Interpret“ vor „Titel“ steht)
  - `artist`: der zweite Wert aus Titel/Interpret (z. B. der Titel)
  - `album`: Sendername
  - `displayTitle`/`displaySubtitle`/`displayDescription`: drei getrennte
    Zeilen für die Android-Benachrichtigung – Sendername ganz oben, darunter
    die konfigurierten Titel-/Interpret-Werte
  - `album`: „Radiomat“
  - `artUri`: kompakte `file://`-URI des lokal zwischengespeicherten Logos
    (vom `LogoCacheService` einmalig geschrieben) oder die HTTP-Favicon-URL.
    `data:`-URIs mit vollständigem Base64 werden bewusst nicht verwendet, da
    sie MPRIS/D-Bus und die App blockieren können.
- **System-Controls:** `play`, `pause`, `stop`, `skipToNext` und
  `skipToPrevious`. Vorwärts/rückwärts blättert durch die gespeicherten
  Favoriten in der Reihenfolge Seite → Slot, mit Wrap-around am Ende. Headset-
  tasten, Desktop-Medientasten, Benachrichtigung und Sperrbildschirm nutzen
  dieselben Befehle.
- **Reihenfolge aus den Einstellungen:** Die System-Metadaten greifen auf
  `SettingsService.displayConfig` zu. Titel und Interpret werden in der dort
  gewählten Reihenfolge auf die zwei System-Zeilen gemappt; der Sendername
  erscheint als Album. Wird im Setup z. B. „Interpret“ vor „Titel“ gewählt,
  steht der Interpret oben und der Titel darunter – genauso unter Linux und
  Android. Fehlen ICY-Daten, wird der Sendername als Fallback verwendet.
  Änderungen wirken sofort.
- **Last State:** Nach dem Stoppen bleibt die Benachrichtigung sichtbar und
  zeigt weiter den zuletzt gehörten Sender mit Logo und Titeldaten. Der Zustand
  wechselt auf „nicht spielend"; ein Tipp auf Play startet exakt diesen Sender
  erneut. Es gibt kein kurzes Verschwinden und keinen Rückfall auf
  „Radiomat/Webradio".
- **Audio-Qualität:** Für Android werden explizit Audio-Attribute für
  Musik/Media gesetzt (`contentType: music`, `usage: media`). Ohne diese
  Einstellung kann Android den Stream wie einen Sprachkanal behandeln
  (Telefonie-Qualität).
- **Lade-Reihenfolge:** Bevor Android Auto die Bibliothek abfragt oder ein
  Sender angeklickt wird, wartet der Handler auf das Laden von Favoriten,
  eigenen Sendern und Logos. Dadurch funktioniert die Wiedergabe auch beim
  Start über Android Auto ohne geöffnete App.
- **Unterbrechungen:** Nach Audio-Fokus-Verlust wird der bereits geladene
  Stream über `resume()` fortgesetzt, nicht neu geöffnet. Ducking führt zu
  einer echten Pause mit anschließender Fortsetzung, damit der Ton nicht
  dauerhaft leise bleibt.
- **Audio-Fokus:** `media_kit` fordert selbst keinen Audio-Fokus an. Der
  Audio-Handler ruft deshalb beim Start `AudioSession.setActive(true)` und beim
  Stopp `setActive(false)` auf. Nur so übernimmt Android Auto den Radiomat-Stream
  statt beim zuletzt fokussierten Player (z. B. Spotify) zu bleiben. Bei Anrufen
  und Navi-Ansagen wird pausiert und danach fortgesetzt.
- **Audio-Fokus-Details:** Über `audio_session` pausiert die Wiedergabe bei Anrufen
  oder Navi-Ansagen und wird danach automatisch fortgesetzt. Beim Trennen von
  Kopfhörern wird pausiert.
- **Android-Auto-Bibliothek:** Der Browse-Tree hat auf der Root-Ebene die
  Ordner **Favoriten** und **Senderliste**. Unter „Senderliste" liegen
  **Sender nach Land** und **Sender nach Kategorie**. Ein
  separater Ordner „Eigene Sender" existiert nicht mehr – eigene Sender liegen
  ohnehin in den Favoriten. Länder und Kategorien kommen von
  radio-browser.info. Länder werden vollständig über ihren ISO-Code in die
  Systemsprache übersetzt (z. B. NL → Niederlande, GB → Vereinigtes Königreich,
  TR → Türkei), Kategorien über ein Tag-Mapping (western-europe → Westeuropa).
  Beim Öffnen erscheinen die Sender als abspielbare Einträge mit Logo – ohne
  „Radiomat"-Zusatz. Länder werden zusätzlich mit echten Flaggenbildern aus `assets/flags/` dargestellt (ohne Laufzeit-Rendering).
- **Sortierung:** Android Auto bietet keine Sortier-Option für Medien-Apps.
  Länder bleiben nach Senderanzahl sortiert, Kategorien sind alphabetisch
  (A–Z) und Sender innerhalb von Kategorien/Ländern nach Popularität
  (Votes). Ein geöffnetes Land zeigt zuerst „Alle Sender" und darunter die
  Bundesländer bzw. Staaten des Landes; deren Senderliste ist ebenfalls nach
  Popularität sortiert.
- **Suche:** Das Suchfeld von Android Auto (Tastatur/Sprache) durchsucht Sender.
  In einem geöffneten Land oder einer Kategorie wird die Suche auf diesen
  Bereich eingeschränkt, sofern Android Auto den Browse-Kontext mitschickt.
  Die Auswahl über `playFromMediaId` startet den Stream direkt; die App-UI
  bleibt synchron, weil beide auf denselben Player zugreifen.

### Native Android-Konfiguration

- Activity: `AudioServiceActivity` (statt `FlutterActivity`)
- Service: `AudioService` mit `android:foregroundServiceType="mediaPlayback"`
  und Intent-Filter `android.media.browse.MediaBrowserService`
- Receiver: `MediaButtonReceiver` für `MEDIA_BUTTON`
- Permissions: `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`,
  `WAKE_LOCK`, `BLUETOOTH`, `BLUETOOTH_CONNECT`
- `res/xml/automotive_app_desc.xml` mit `<uses name="media"/>`

Die Initialisierung erfolgt in `main.dart` über `AudioService.init` mit dem
Benachrichtigungskanal `de.whosaidtim.radiomat.channel.audio`.

Hinweis: Die Anordnung der drei Buttons im Android-Auto-Miniplayer ist vom
System vorgegeben (Play/Pause links, Prev/Next rechts) und kann von einer
Medien-App nicht geändert werden.

Android Auto rendert seine Oberfläche selbst und erlaubt Drittanbieter-
Medien-Apps keine eigenen Themes oder Cockpit-Layouts. Die Auswahl des
Radiomat-Themes bleibt in der App erhalten; die Android-Auto-Oberfläche nutzt
die vom System vorgegebene, fahrersichere Darstellung.

---

## Senderliste & Suche

- Drei große Einstiege: **Eigene Sender**, **Sender nach Land sortiert** und
  **Sender nach Kategorie sortiert**.
- **Kontextbezogene Suche** („Suche“): auf der obersten Ebene global,
  innerhalb einer Kategorie, eines Landes, eines Bundeslandes oder der eigenen
  Sender ausschließlich dort. Die Suche ist gedrosselt (420 ms Debounce).
- Alle Länder von radio-browser.info (`/json/countries`) inklusive der
  **16 deutschen Bundesländer**. Länderflaggen über `country_flags`;
  Bundesländer bleiben mangels Datenquelle textbasiert.
- Sortiermenü je Liste: Alphabet A–Z/Z–A, Senderanzahl auf-/absteigend; Länder
  zusätzlich „Deutschland zuerst“, eigene Sender zusätzlich
  „Eigene/Modifizierte zuerst“.
- Lazy-Loading-Pagination für flüssiges Scrollen auch bei großen Listen.
- Ein Tipp auf einen Sender startet den Stream sofort.

---

## Senderlogos

Es gibt keine globale, kostenlose und vollständige Radio-Logo-Datenbank.
Radiomat kombiniert deshalb mehrere kostenlose Quellen. Der Resolver probt in
dieser Reihenfolge:

1. Lokaler Platten-Cache und Base64-Cache
2. `favicon` von radio-browser.info
3. Sender-Website: `og:image`, `twitter:image`, `apple-touch-icon`, Icon-Links
   und Web-App-Manifest-Icons
4. Übliche Pfade (`/favicon.ico`, `/favicon.png`, `/apple-touch-icon.png`, …)
5. `icy-logo` und `icy-url` aus dem Stream-Header
6. Wikimedia Commons (nur in der manuellen Online-Logosuche)

Für die Systemoberflächen gilt immer: eigenes Logo → Favicon → App-Icon als
letztes Fallback. Jedes Logo wird zentriert auf ein Quadrat beschnitten und
mit runden Ecken (entspricht 9 px) versehen – auch im „Now Playing"-Screen von
Android Auto wirkt das Cover damit gleichmäßig. Das Ergebnis wird pro Sender
im Logo-Cache gespeichert. Unter Android werden die Dateien über einen eigenen
`ContentProvider` als `content://`-URI bereitgestellt, weil Android Auto keine
app-privaten `file://`-Dateien öffnen kann.

Weitere Details:

- Das erste brauchbare Logo erscheint sofort; höher auflösende Kandidaten
  ersetzen es automatisch. Nach vier Sekunden ohne Ergebnis erscheint das
  Fallback-Icon, während die Auflösung im Hintergrund weiterläuft.
- Bilder unter **160 px** werden verworfen, damit nichts unscharf hochskaliert
  wird; der Resolver probt dann die nächste Quelle.
- Maximal acht parallele Logo-Auflösungen und zwei parallele ICY-Prüfungen
  begrenzen die Netzwerklast. HTTPS/HTTP-Wechsel und Domain-Fallback werden
  ebenfalls versucht.
- Alle Logos werden quadratisch mit abgerundeten Ecken (8 px) und
  `BoxFit.cover` dargestellt – runde Logos füllen die Fläche komplett aus.
- Erfolgreiche Logos werden unter dem App-Support-Verzeichnis (`logo_cache/`)
  mit deterministischem Hash und 30 Tagen TTL gespeichert. Veraltete Bilder
  werden weiterhin angezeigt, falls das Netzwerk fehlschlägt. Ab 1.200 Dateien
  werden die ältesten Einträge entfernt. Fehlversuche werden nicht dauerhaft
  negativ gecacht.
- Der `LogoCacheService` speichert das finale Logo zusätzlich als Base64 in
  `station_logos.json` (pro `stationUuid`). Diese Einträge landen als
  `stationLogos` im `.radiomat`-Backup und werden beim Import wiederhergestellt.
- **Online-Logosuche:** Im Bearbeiten-Dialog öffnet „Online suchen“ ein Raster
  mit Kandidaten von Sender-Website, radio-browser, üblichen Logo-Pfaden,
  ICY-Header und Wikimedia Commons. Ein editierbares Suchfeld (vorbelegt mit dem
  Sendernamen) steuert die Wikimedia-Suche. Ein Klick übernimmt das Bild als
  `customLogoBase64` und damit automatisch ins Backup.

Nicht integriert sind RadioDNS/SPI, Radioplayer-APIs und kommerzielle
Logo-Dienste (Brandfetch/Logo.dev) – sie erfordern Partnerzugänge,
Senderunterstützung oder Kosten.

---

## Eigene Sender & Überschreibungen

- Eigene Sender bestehen aus **Name und Stream-URL** (MP3, AAC oder HLS).
- Lokale Bilder werden plattformübergreifend über `dart:ui` auf maximal
  **500 × 500 px** PNG herunterskaliert und als Base64 (`customLogoBase64`) im
  Datenmodell gespeichert. Alternativ kann eine Web-URL als `favicon` dienen.
- **Datenbank-Sender überschreiben:** Name und Logo eines Senders aus
  radio-browser.info lassen sich anpassen. Die Überschreibung wird pro
  `stationUuid` gespeichert, hat Vorrang vor den API-Daten und erscheint
  zusätzlich unter „Eigene Sender“ mit dem Badge **„Modifizierter Sender“**.
- Beim erneuten Bearbeiten wird die gespeicherte Überschreibung mit den
  Original-Metadaten zusammengeführt (`mergeOverride`), damit Homepage, Land,
  Tags, Codec usw. erhalten bleiben. Der angepasste Name dient auch als
  Suchbegriff der Online-Logosuche.
- „Überschreibung entfernen“ stellt den Original-Sender wieder her.
- Immer werden die aktuell hinterlegten Werte angezeigt (`effectiveName`,
  `effectiveLogo`, `effectiveFavicon`).

---

## Ambientebeleuchtung

- **Farbe 1 (`primary`)** steuert primäre UI-Elemente, Haupt-Trennlinien,
  aktive Indikatoren und Fokus-Rahmen.
- **Farbe 2 (`accent`)** steuert sekundäre Akzente, Highlights, Badges, aktive
  Pagination-Punkte und Sub-Elemente.
- Standard-Presets (alphabetisch): Audi Progressive Red, CUPRA Kupfer,
  CUPRA Petrol, GTI Rot, R Cyan, SEAT Mint, SEAT Orange, Skoda Electric,
  Skoda Emerald, Skoda Grün, VW Dark Blue und VW Light Blue.
- Eigene Presets aus der aktuellen Farbkombination speichern, auswählen und
  löschen (`radiomat_ambient_custom_presets`).
- Color-Picker mit Hex-Eingabe; Änderungen wirken sofort via
  `Provider`/`ChangeNotifier` in der gesamten Oberfläche.
- In Themes werden keine festen Akzentfarben hartcodiert – alle Akzente,
  Trennlinien, Fokus-Rahmen und Indikatoren kommen dynamisch aus
  `AmbientProvider` / `AmbientColors`.

---

## Benachrichtigungen

- VW-artige Overlay-Meldungen gleiten seitlich unten rechts herein und stapeln
  sich nach oben – die neueste immer ganz unten.
- Die Typfarbe füllt die gesamte Karte mit leichter Transparenz (ca. 68 %),
  dazu ein heller Rand und ein weicher Schatten:
  - Erfolg: Grün (`#4CAF50`) mit Haken
  - Info: Blau (`#3E7CB1`) mit Info-Icon
  - Warnung: Gelb (`#C99522`) mit Ausrufezeichen
  - Fehler: Rot (`#D64545`) mit Ausrufezeichen
- Auf großen Bildschirmen (kurze Seite ≥ 600 px) bis zu fünf Meldungen
  gleichzeitig, auf Smartphones bis zu drei. Jede erscheint ca. 0,28 s mit
  `easeOutCubic`, schließt nach vier Sekunden automatisch und lässt sich per
  Tipp einzeln ausblenden.
- Ausgelöst u. a. beim Speichern/Löschen von Favoriten, Anlegen/Bearbeiten/
  Löschen eigener Sender, Theme-Wechsel, Export/Import, Sleep-Timer-Start/
  Abbruch/Ende sowie bei Stream-Abbrüchen.

---

## Setup

Zweigeteiltes Layout wie im Fahrzeug-Display: links eine dunkle Kategorie-Leiste
mit Gruppen, rechts die jeweilige Seite mit schlichten, flachen und leicht
abgerundeten (9 px) Bedienflächen in neutralem Dunkelgrau. Der aktive Reiter
ist nur leicht aufgehellt. Auf schmalen Bildschirmen erscheint zuerst eine
Kategorie-Übersicht aus denselben Flächen mit Icon, Titel und Untertitel; die
Seite öffnet sich per Antippen, der Zurück-Pfeil führt zur Übersicht bzw. zum
Player.

| Gruppe | Seiten |
| :-- | :-- |
| **Darstellung** | Theme, Farben, Anzeigereihenfolge (inkl. Player-Leiste) |
| **Wiedergabe** | Sleep-Timer |
| **Inhalte** | Eigene Sender, Favoriten-Seiten |
| **Sicherung** | Backup |

Auf den Favoriten-Seiten lassen sich Seiten mit `−` / `+` hinzufügen und
entfernen (Anzeige `x / 18`). „Alle Favoriten löschen“ öffnet eine
bildschirmfüllende, rot pulsierende Sicherheitsabfrage („Ja, ich bin sicher!“ /
„Nein, abbrechen!“).

---

## Backup & Umzug

Der Export erzeugt eine `.radiomat`-Datei (JSON, UTF-8, `schemaVersion: 4`) über
`file_picker` / `file_writer_io.dart`. Enthalten sind:

- Ambientefarben und eigene Presets
- alle Favoriten-Seiten und Slots
- eigene Sender und Sender-Überschreibungen
- automatisch aufgelösten Senderlogos (Base64, `stationLogos`)
- aktives Cockpit-Theme (`activeThemeId`)
- Player-Anzeige (`displayConfig`), Sleep-Timer-Dauer (`sleepTimerSeconds`)
  und die Sichtbarkeit der Player-Leiste (`showPlayerBar`)

Der Import stellt diesen Stand auf einem anderen Gerät oder nach einer
Neuinstallation wieder her. Das Format ist abwärtskompatibel zu v1–v4;
alte Minuten-Werte des Sleep-Timers werden übernommen.
