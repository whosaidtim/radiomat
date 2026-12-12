<div align="center">

# 📻 Radiomat

**Webradio im Fahrzeug-Cockpit-Stil – für Android, Linux und Windows.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Plattformen](https://img.shields.io/badge/Plattformen-Android%20%7C%20Linux%20%7C%20Windows-2ea44f)](#installation)
[![Backup](https://img.shields.io/badge/Backup-.radiomat-00b0f0)](#was-radiomat-kann)

</div>

<p align="center">
  <img src="assets/screenshots/player-mib2.png" alt="Radiomat Player im Discover-Media-Stil" width="100%">
</p>

<p align="center">
  <sub>Der Player im Stil des VW Discover Media: sechs Favoriten-Kacheln, konfigurierbare Anzeige,
  Ambientebeleuchtung und die appweite Player-Leiste.</sub>
</p>

---

## Was ist Radiomat?

Radiomat ist ein Webradio-Player mit dem Bediengefühl eines klassischen VW-Infotainment-Systems.
Die Sender kommen von der freien [radio-browser.info](https://www.radio-browser.info/)-API,
die Wiedergabe läuft über `media_kit`. Favoriten, Einstellungen und Logos bleiben lokal auf dem
Gerät und lassen sich als `.radiomat`-Datei sichern und auf ein anderes Gerät übertragen.

Es gibt drei umschaltbare Cockpit-Oberflächen: **Discover Media**, **RCD 315 / RNS 315** und
**RCD 510 / RNS 510**.

---

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="assets/screenshots/player-rns315.png" alt="RCD 315 / RNS 315" width="100%"></td>
    <td width="50%"><img src="assets/screenshots/player-rcd510.png" alt="RCD 510 / RNS 510" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>RCD 315 / RNS 315 – Favoriten auf einem Halbkreis</sub></td>
    <td align="center"><sub>RCD 510 / RNS 510 – breite Textkacheln</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/station-list-countries.png" alt="Senderliste nach Land" width="100%"></td>
    <td width="50%"><img src="assets/screenshots/station-list-categories.png" alt="Senderliste nach Kategorie" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Senderliste nach Land, mit Bundesländern und Suche</sub></td>
    <td align="center"><sub>Senderliste nach Kategorie</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/settings-colors.png" alt="Setup: Farben" width="100%"></td>
    <td width="50%"><img src="assets/screenshots/settings-themes.png" alt="Setup: Themes" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Setup › Farben: Ambientebeleuchtung und Presets</sub></td>
    <td align="center"><sub>Setup › Themes: Cockpit-Oberfläche wählen</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="assets/screenshots/settings-sleep-timer.png" alt="Setup: Sleep-Timer" width="100%"></td>
    <td width="50%"><img src="assets/screenshots/settings-custom-stations.png" alt="Setup: Eigene Sender" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Setup › Sleep-Timer: Presets und freier Zeitraum</sub></td>
    <td align="center"><sub>Setup › Eigene Sender und modifizierte Sender</sub></td>
  </tr>
</table>

---

## Was Radiomat kann

**Hören**
- Sender sofort abspielen, auch ohne Favorit zu sein
- Sechs Favoriten pro Seite (bis 18 Seiten), mit Pfeiltasten, Wischen und Pagination wechseln
- Stopp durch erneutes Antippen der aktiven Kachel; Systemsteuerung unter Linux (MPRIS) und Android, Android Auto
- Sleep-Timer mit zehn Presets oder frei von 1 Sekunde bis 24 Stunden; blendet aus und stoppt den Stream
- Live-Titel und Interpret aus dem Stream, inklusive automatischer Erkennung der Reihenfolge

**Sender finden**
- Eigene Sender, Länder mit Flaggen, alle 16 Bundesländer und Kategorien
- Kontextbezogene Suche und Sortierung; Sender werden bei Bedarf nachgeladen
- Mehrstufige Logosuche (Cache, Sender-Website, radio-browser, Wikimedia) mit Online-Auswahl

**Anpassen**
- Drei Zeilen der Player-Anzeige frei belegen; Schreibweise für Radiotext: Original, Caps-Lock oder First-Letter-Capslock – global oder pro Sender im Bearbeiten-Dialog überschrieben
- Zwei Akzentfarben, zwölf Presets, eigene Presets und Color-Picker mit Hex-Eingabe
- Player-Leiste und Theme im Setup umschaltbar; alle Änderungen wirken sofort

**Sichern**
- `.radiomat`-Backup (JSON, Schema v4) mit Favoriten, eigenen Sendern, Logos, Farben, Theme, Anzeige und Sleep-Timer
- Export und Import als Datei – ohne Konto, ohne Cloud

---

## Bedienung

| Aktion | Wie? |
| :-- | :-- |
| Sender starten / stoppen | Kachel antippen / aktive Kachel erneut antippen |
| Favorit speichern | Long-Press auf einen leeren Slot |
| Favorit überschreiben oder löschen | Long-Press auf einen belegten Slot |
| Seite wechseln | Pfeiltasten, Wischen oder Pagination-Punkte |
| Einstellungen öffnen | „Setup" in der unteren Leiste |
| Theme wechseln | Setup › Darstellung › Themes |
| Anzeige und Radiotext ändern | Setup › Darstellung › Aussehen |
| Sleep-Timer starten / abbrechen | Setup › Wiedergabe › Sleep-Timer |
| Sender oder Logo bearbeiten | Stift-Symbol in der Senderliste |
| Backup exportieren / importieren | Setup › Sicherung › Backup |

---

## Installation

**Voraussetzungen:** Flutter 3.x mit Dart 3.14+. Für Linux `clang`, `cmake`, `ninja-build`,
`pkg-config` und GTK 3; für Windows Visual Studio mit „Desktop development with C++";
für Android das Android SDK.

```bash
git clone https://github.com/whosaidtim/radiomat.git
cd radiomat
flutter pub get

flutter run -d linux          # oder: -d windows / -d <device-id>
```

**Release-Builds**

```bash
flutter build linux --release
flutter build windows --release
flutter build apk --release
```

Unter Linux kann die Desktop-Verknüpfung samt Icon installiert werden:

```bash
./linux/install_desktop_entry.sh
```

Fertige Installer und die signierte APK liegen in den
[GitHub Releases](https://github.com/whosaidtim/radiomat/releases).

---

## Entwicklung

```bash
flutter analyze
flutter test
```

Das App-Icon entsteht aus `assets/app-icon.png`; für Android kommen die adaptiven Layer
hinzu, für Linux ein Icon mit abgerundeten Ecken:

```bash
dart run flutter_launcher_icons
convert assets/app-icon.png -resize 512x512 \( +clone -alpha transparent -draw 'roundrectangle 0,0 511,511 64,64' \) -compose CopyOpacity -composite linux/radiomat-512.png
bash linux/install_desktop_entry.sh
```

Technische Hintergründe zur Umsetzung stehen in [`docs/TECHNIK.md`](docs/TECHNIK.md),
die Architektur- und Stilregeln für Mitwirkende in [`AGENTS.md`](AGENTS.md).

---

## Hinweise

- Radiomat gibt es nur für Android, Linux und Windows – nicht für den Browser.
- Für Sendersuche, Logos und Wiedergabe ist eine Internetverbindung nötig.
- radio-browser.info ist communitybetrieben; einzelne Sender oder Logos können vorübergehend fehlen.
- Alle persönlichen Daten bleiben lokal – keine Konten, keine Telemetrie, kein Cloud-Zwang.

<div align="center">
  <sub>Viel Spaß beim Hören – und gute Fahrt. 🚗📻</sub>
</div>
