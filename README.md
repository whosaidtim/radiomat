<div align="center">

# 📻 Radiomat

**Webradio im Fahrzeug-Cockpit-Stil – für Android, Linux und Windows.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Plattformen](https://img.shields.io/badge/Plattformen-Android%20%7C%20Linux%20%7C%20Windows-2ea44f)](#-was-ist-radiomat)
[![Backup](https://img.shields.io/badge/Backup-.radiomat-00b0f0)](#-backup--umzug)

</div>

<p align="center">
  <img src="docs/screenshot.png" alt="Radiomat – Player-Ansicht im MIB2-Stil" width="100%">
</p>

<p align="center">
  <sub>Player-Ansicht im Stil des VW Discover Media (MIB2) – sechs Favoriten-Kacheln pro Seite,
  Ambientebeleuchtung und animierte Navigationsleiste. Alternativ im RNS-315-Stil mit
  halbkreisförmig angeordneten Senderlogos.</sub>
</p>

---

## 🚗 Was ist Radiomat?

Radiomat bringt Webradio in ein klassisches Fahrzeug-Infotainment-Cockpit. Statt einer
gewöhnlichen Senderliste gibt es große, touchfreundliche Favoriten, eine dezente
Ambientebeleuchtung und eine aufklappende Navigationsleiste – wahlweise im Stil des
VW Discover Media (MIB2/MIB2.5) oder des klassischen RCD 315 / RNS 315.

Die App verbindet sich mit der freien [radio-browser.info](https://www.radio-browser.info/)-API,
durchsucht tausende Sender nach Land, Region oder Genre und spielt die Streams direkt über
`media_kit` ab. Favoriten, eigene Sender, Farben, Logos und Einstellungen werden lokal
gespeichert und lassen sich als `.radiomat`-Datei sichern und auf ein anderes Gerät übertragen.

| | |
| :-- | :-- |
| **Plattformen** | Android · Linux · Windows (kein Web-Support) |
| **Audio-Engine** | `media_kit` mit `media_kit_libs_audio` |
| **Senderdaten** | radio-browser.info inkl. Ländern, Bundesländern und Kategorien |
| **Speicherung** | lokal via `SharedPreferences` und Dateien – kein Account nötig |
| **Backup** | `.radiomat` (JSON, Schema v4) inklusive Farben, Favoriten, Sendern, Logos und Sleep-Timer |
| **Design** | MIB2-Cockpit-Theme mit frei wählbarer Ambientebeleuchtung |

---

## 📸 Einblicke

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshot-countries.png" alt="Senderliste nach Land mit Flaggen" width="100%">
    </td>
    <td width="50%">
      <img src="docs/screenshot-custom-stations.png" alt="Eigene und modifizierte Sender" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub>Senderliste nach Land – mit Flaggen und Suche</sub></td>
    <td align="center"><sub>Eigene und modifizierte Sender inklusive Bearbeiten</sub></td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/screenshot-settings-colors.png" alt="Setup: Farben und Presets" width="100%">
    </td>
    <td width="50%">
      <img src="docs/screenshot-confirm-delete.png" alt="Sicherheitsabfrage beim Löschen aller Favoriten" width="100%">
    </td>
  </tr>
  <tr>
    <td align="center"><sub>Setup › Farben mit Presets und Color-Picker</sub></td>
    <td align="center"><sub>Sicherheitsabfrage vor dem Löschen aller Favoriten</sub></td>
  </tr>
</table>

---

## ✨ Funktionen

### 🎛️ Fahrzeug-Cockpit & Player

- **Vollbild-Skalierung** ohne künstliche Breitenbegrenzung – die Kacheln nutzen das
  gesamte Fenster und passen sich an Smartphone, Tablet und Desktop an.
- **Sechs Favoriten-Kacheln pro Seite**, bis zu **18 Seiten**. Im Querformat nebeneinander, im Hochformat in zwei Reihen mit je drei Kacheln.
- **Android-Vollbildmodus**: Status- und Navigationsleiste werden ausgeblendet; Notch und Display-Aussparungen werden sauber einbezogen.
- **Blättern** per Pfeiltasten oder horizontales **Wischen** zwischen den Seiten.
- **Long-Press auf einen leeren Slot** speichert den laufenden Sender.
- **Long-Press auf einen belegten Slot** öffnet einen Dialog zum Überschreiben oder Löschen.
- **Erneutes Tippen auf die aktive Kachel** stoppt den Sender und wählt die Kachel ab.
- **Frei konfigurierbare Kopfzeile** mit drei Zeilen: Hauptzeile, Unterzeile 1 und
  Unterzeile 2 – belegbar mit *Sendername*, *Titel*, *Interpret*, *Land* oder *Aus*.
- **ICY-Metadaten**: Interpret und Titel werden live aus dem Stream gelesen und an den
  Separatoren `-`, `–`, `|` und `/` getrennt. Sender, die „Titel - Interpret“ statt
  umgekehrt senden, werden automatisch erkannt (iTunes-Abgleich, pro Sender
  gespeichert und einmal pro Sitzung gegengeprüft) – ohne sender-spezifische
  Sonderfälle.
- **Animierte Navigationsleiste**: „Webradio“ mit „Band“-Eintrag, „Senderliste“ und „Setup“.
  Sie klappt bei Mausbewegung oder Touch auf und nach drei Sekunden Inaktivität wieder ein.
- **Pagination-Punkte** zeigen die aktuelle Favoriten-Seite.
- **VW-artige Benachrichtigungen**: gleiten seitlich unten rechts herein und stapeln
  sich nach oben – die neueste immer ganz unten. Die Typfarbe füllt die ganze Karte
  (leicht transparent, ca. 68 %): Grün mit Haken (Erfolg), Blau mit Info-Icon,
  Gelb mit Ausrufezeichen (Warnung) oder Rot (Fehler/Stream-Abbruch). Auf großen
  Bildschirmen sind bis zu fünf Meldungen gleichzeitig sichtbar, auf Smartphones
  bis zu drei. Jede schließt nach vier Sekunden automatisch und lässt sich per
  Tipp ausblenden.

### 🎨 Cockpit-Themes

Radiomat bringt drei umschaltbare Oberflächen mit, die dieselben Favoriten, Sender und
Einstellungen nutzen:

- **Discover Media** – sechs große Favoriten-Kacheln pro Seite, frei
  konfigurierbare Kopfzeile und animierte Navigationsleiste mit Icons.
- **RCD 315 / RNS 315** – sechs kreisrunde Senderlogos auf einem Halbkreis um die
  zentrale Player-Anzeige. Belegte Plätze zeigen das Logo, freie Plätze die Platznummer.
  Lange Sender- und Titeltexte umbrechen mit bis zu drei Zeilen und halten
  mindestens 10 px Abstand zu den Favoriten-Kreisen.
  Unten liegen zwei gleich gestaltete, 9 px abgerundete Knöpfe **Senderliste** und
  **Setup** ohne Icons, dazwischen die Beschriftung **Webradio**. Die Seiten wechseln
  per Wischen oder über die Pagination-Punkte am unteren Rand.
- **RCD 510 / RNS 510** – klassisches VW-Radio mit breiten Senderkacheln im
  Querformat: auf großen Fenstern zwei Reihen zu je drei, auf Smartphones drei
  Reihen zu je zwei, damit die Sendernamen lesbar bleiben. Die Kacheln sind höchstens ein Fünftel so hoch wie breit
  (5:1) und zeigen nur Text: links die Platznummer, daneben den ausgeschriebenen
  Sendernamen – keine Logos. Darüber steht die rahmenlose zentrale Anzeige mit
  Sendername, Interpret und Titel zwischen zwei quadratischen Pfeiltasten in Höhe der Favoriten-Kacheln;
  dünne, hellgraue Linien an festen Positionen über und unter den Senderinfos enden
  10 px vor den Pfeilen. Der aktive Sender ist weiß umrandet, alle anderen Kacheln und
  die Pfeiltasten in `#563B34`. Zwischen Senderinfos und Favoriten sowie zwischen
  Favoriten und Pagination-Punkten bleibt immer eine Safe Zone von mindestens 10 % der
  Höhe frei. Unten die Funktionstastenleiste **Webradio**, **Senderliste**, **Speicher**,
  **Extras** und **Setup**; „Senderliste“ öffnet die Senderauswahl, „Setup“ die
  Einstellungen, die übrigen Tasten sind Dummies.
- **Umschalten** im Setup unter **Darstellung › Theme**: Jedes Theme erscheint als große,
  abgerundete Kachel mit zentriertem Namen, Beschreibung und einem Screenshot der
  Player-Ansicht. Erst bei voller Einstellungsbreite stehen die Themes nebeneinander,
  davor in voller Breite untereinander. Die Auswahl wird gespeichert und wandert ins `.radiomat`-Backup.
- Die drei Anzeigezeilen (Hauptzeile, Unterzeile 1, Unterzeile 2) gelten in MIB 2 und
  RNS 315 und werden weiterhin unter **Anzeigereihenfolge** belegt. Das RCD-510-Theme
  zeigt fest Sendername, Interpret und Titel untereinander.

### 📻 Senderliste & Suche

- Drei große Einstiege: **Eigene Sender**, **Sender nach Land sortiert** und
  **Sender nach Kategorie sortiert**.
- **Kontextbezogene Suche**: global in der Übersicht, innerhalb einer Kategorie, eines
  Landes, eines Bundeslandes oder der eigenen Sender ausschließlich dort.
- **Alle Länder** der radio-browser-API inklusive **16 deutscher Bundesländer**.
- **Länderflaggen** über `country_flags`; Bundesländer bleiben textbasiert.
- **Sortierung je Liste**: Alphabet A–Z/Z–A, Senderanzahl auf-/absteigend,
  „Deutschland zuerst“ bei Ländern und „Eigene/Modifizierte zuerst“ bei eigenen Sendern.
- **Lazy Loading** für flüssiges Scrollen auch bei großen Listen.
- **Sofort-Wiedergabe**: ein Tipp auf einen Sender startet den Stream direkt, ohne ihn
  vorher als Favorit speichern zu müssen.

### 🖼️ Senderlogos

Radiomat sucht Logos aus mehreren kostenlosen Quellen und zeigt sie progressiv an:

1. lokaler Platten- und Base64-Cache
2. `favicon` von radio-browser.info
3. Sender-Website: `og:image`, `twitter:image`, `apple-touch-icon`, Icon-Links und
   Web-App-Manifest-Icons
4. übliche Logo-Pfade (`/logo.png`, `/assets/logo.png`, …)
5. `icy-logo` und `icy-url` aus dem Stream-Header
6. Wikimedia Commons

- Das **erste brauchbare Logo erscheint sofort**; höher aufgelöste Kandidaten ersetzen es
  anschließend automatisch.
- Bilder unter **160 px** werden verworfen, damit nichts unscharf hochskaliert wird.
- Alle Logos werden quadratisch mit `BoxFit.cover` dargestellt – runde Logos füllen die
  Fläche vollständig aus.
- Erfolgreiche Logos landen für **30 Tage** im Platten-Cache (maximal 1.200 Dateien) und
  zusätzlich als Base64 in `station_logos.json`. Damit sind sie sofort nach dem Start da
  und wandern ins Backup.
- **Online-Logosuche**: Im Bearbeiten-Dialog eines Senders öffnet „Online suchen“ ein Raster
  mit Kandidaten inklusive Quelle und Auflösung. Ein editierbares Suchfeld (vorbelegt mit dem
  Sendernamen) steuert die Wikimedia-Suche. Ein Klick übernimmt das gewählte Logo.

### 🎨 Ambientebeleuchtung

- Zwei frei wählbare Farben: **Farbe 1** für Hauptelemente, Trennlinien und Fokusrahmen,
  **Farbe 2** für Akzente, Badges und Highlights.
- Fertige, alphabetisch sortierte Presets: **Audi Progressive Red**, **CUPRA Kupfer**,
  **CUPRA Petrol**, **GTI Rot**, **R Cyan**, **SEAT Mint**, **SEAT Orange**,
  **Skoda Electric**, **Skoda Emerald**, **Skoda Grün**, **VW Dark Blue** und
  **VW Light Blue**.
- **Eigene Presets** aus der aktuellen Farbkombination speichern, auswählen und löschen.
- **Color-Picker mit Hex-Eingabe** – Änderungen wirken sofort in der gesamten Oberfläche.

### ⚙️ Setup

Das Setup ist zweigeteilt wie im Fahrzeug-Display: links eine dunkle Kategorie-Leiste mit
gruppierten Reitern, rechts die jeweilige Seite mit schlichten, leicht abgerundeten Bedienflächen in
neutralem Dunkelgrau (leicht heller als der Hintergrund). Auf schmalen
Bildschirmen erscheint zuerst nur eine moderne, dunkel eingefärbte Kategorie-Übersicht;
die Seite öffnet sich erst per Antippen.

- **Darstellung** – **Farben** (Ambientebeleuchtung, Presets, Color-Picker),
  **Theme** (Discover Media, RCD 315 / RNS 315 oder RCD 510 / RNS 510) und
  **Anzeigereihenfolge** (die drei Zeilen der Player-Anzeige)
- **Wiedergabe** – **Sleep-Timer** mit Presets von 5 Minuten bis 24 Stunden oder freier Zeit von **1 Sekunde bis 24:00:00**. Ein dreispaltiger Wheel Picker (Std./Min./Sek.) lässt sich per Touch oder Mausrad bedienen; bei 24 Std. werden Minuten und Sekunden auf 0 gesetzt. Die Wiedergabe wird am Ende leiser und bei 0 % gestoppt – normalerweise in den letzten 30 Sekunden, bei kürzeren Zeiträumen über die gesamte Laufzeit. Restzeit und Fortschritt aktualisieren sich jede Sekunde; ein Abbruch ist jederzeit möglich.
- **Inhalte** – **Eigene Sender** (anlegen, bearbeiten, löschen) und **Favoriten**
  (Seitenanzahl mit `−` / `+`, Anzeige `x / 18` und „Alle Favoriten löschen“ mit rot
  pulsierender Sicherheitsabfrage)
- **Sicherung** – **Backup** mit Export und Import der kompletten Konfiguration

### ➕ Eigene Sender & Überschreibungen

- Eigene Sender bestehen aus **Name und Stream-URL** (MP3, AAC oder HLS).
- Lokale Logos werden plattformübergreifend auf maximal **500 × 500 px** als PNG skaliert
  und als Base64 im Sender gespeichert.
- **Datenbank-Sender überschreiben**: Name und Logo eines Senders aus radio-browser.info
  lassen sich anpassen. Die Überschreibung hat Vorrang vor den API-Daten und erscheint
  zusätzlich unter „Eigene Sender“ mit dem Badge **„Modifizierter Sender“**.
- „Überschreibung entfernen“ stellt den Original-Sender wieder her.

### 💾 Backup & Umzug

Der Export erzeugt eine `.radiomat`-Datei (JSON, UTF-8) mit:

- Ambientefarben und eigenen Presets
- allen Favoriten-Seiten und Slots
- eigenen Sendern und Sender-Überschreibungen
- automatisch aufgelösten Senderlogos (Base64)
- dem aktiven Cockpit-Theme, der Player-Anzeige, der gewählten Sleep-Timer-Dauer und weiteren Einstellungen

Der Import stellt diesen Stand auf einem anderen Gerät oder nach einer Neuinstallation
wieder her. Das Format ist abwärtskompatibel zu den früheren Schema-Versionen.

---

## 🕹️ Bedienung auf einen Blick

| Aktion | Bedienung |
| :-- | :-- |
| Sender abspielen | Sender in der Liste oder Favoriten-Kachel antippen |
| Sender stoppen | Aktive Kachel erneut antippen |
| Favorit speichern | Long-Press auf einen leeren Slot |
| Favorit überschreiben/löschen | Long-Press auf einen belegten Slot |
| Favoriten-Seite wechseln | Pfeiltasten, Wischen oder Pagination-Punkte |
| Navigationsleiste aufklappen | Mausbewegung oder Touch-Eingabe |
| Einstellungen öffnen | „Setup“ in der unteren Leiste |
| Cockpit-Theme wechseln | Setup › Darstellung › Theme |
| Sleep-Timer starten/abbrechen | Setup › Wiedergabe › Sleep-Timer |
| Sender bearbeiten | Stift-Symbol in der Senderliste |
| Logo ersetzen | „Online suchen“ oder lokales Bild im Bearbeiten-Dialog |
| Alle Favoriten löschen | Setup › Favoriten-Seiten › rote Sicherheitsabfrage bestätigen |

---

## 🧱 Technik & Architektur

Radiomat trennt Datenmodelle, Services, Audio-Engine, Ambientebeleuchtung und Themes
konsequent voneinander. Neue Cockpit-Themes können unter `lib/themes/<id>/` ergänzt und
zentral in der `ThemeRegistry` registriert werden.

```text
lib/
├── models/        # Sender, Favoriten-Seiten, Farben, Export-Format
├── screens/       # Hauptnavigation (Player, Senderliste, Setup)
├── services/      # API, Audio, Favoriten, Logos, Einstellungen, Backup
└── themes/
    ├── player_actions.dart  # Gemeinsame Favoriten- und Anzeige-Logik
    ├── mib2/                # Discover Media (Referenz-Theme)
    └── rns315/              # RCD 315 / RNS 315 mit Favoriten-Halbkreis
```

**Verwendete Pakete**

`provider` · `http` · `media_kit` + `media_kit_libs_audio` · `shared_preferences` ·
`file_picker` · `flutter_colorpicker` · `country_flags` · `path_provider`

---

## 🚀 Installation & Start

**Voraussetzungen**

- Flutter 3.x mit Dart **3.14** oder neuer
- Für Linux: die üblichen Flutter-Desktop-Abhängigkeiten (`clang`, `cmake`, `ninja-build`,
  `pkg-config`, GTK 3)
- Für Windows: Visual Studio mit „Desktop development with C++“
- Für Android: Android SDK und ein eingerichtetes Gerät/Emulator

```bash
git clone https://github.com/whosaidtim/radiomat.git
cd radiomat
flutter pub get

# Linux
flutter run -d linux

# Windows
flutter run -d windows

# Android (Gerät oder Emulator)
flutter run -d <device-id>
```

### Release-Builds

```bash
flutter build linux --release
flutter build windows --release
flutter build apk --release
```

---

## 🧪 Entwicklung

```bash
flutter analyze
flutter test
```

Der Layout-Test `test/mib2_settings_layout_test.dart` prüft die Setup-Oberfläche bei
320 px, 360 px und 1440 px auf Überläufe.

Verbindliche Architektur- und Stilhinweise für die Weiterentwicklung stehen in
[`AGENTS.md`](AGENTS.md): unter anderem deutsche Commit-Nachrichten, plattformübergreifende
Kompatibilität und keine hartcodierten Akzentfarben in Themes.

Das App-Icon wird aus `assets/app-icon.png` erzeugt. Nach einem Austausch der Vorlage genügt:

```bash
dart run flutter_launcher_icons
convert assets/app-icon.png -resize 512x512 linux/radiomat-512.png
```

Unter Linux lässt sich die Desktop-Verknüpfung samt Icon und korrektem Namen für den
aktuellen Benutzer installieren:

```bash
flutter build linux --release
./linux/install_desktop_entry.sh
```

---

## 📝 Hinweise

- **Web-Support gibt es nicht** – Radiomat ist für Android, Linux und Windows gedacht.
- Für Sendersuche, Logos und Wiedergabe wird eine Internetverbindung benötigt.
- radio-browser.info ist eine communitybetriebene API; einzelne Sender oder Logos können
  vorübergehend nicht erreichbar sein.
- Alle persönlichen Daten bleiben lokal auf dem Gerät. Es gibt keine Konten, keine
  Telemetrie und keinen Cloud-Zwang.

<div align="center">
  <sub>Viel Spaß beim Hören – und gute Fahrt. 🚗📻</sub>
</div>
