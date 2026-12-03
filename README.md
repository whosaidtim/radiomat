<div align="center">

# 📻 Radiomat

**Webradio im Fahrzeug-Cockpit-Stil – für Android, Linux und Windows.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Plattformen](https://img.shields.io/badge/Plattformen-Android%20%7C%20Linux%20%7C%20Windows-2ea44f)](#-was-ist-radiomat)
[![Backup](https://img.shields.io/badge/Backup-.radiomat-00b0f0)](#-kurz‑überblick)

</div>

<p align="center">
  <img src="docs/screenshot.png" alt="Radiomat – Player-Ansicht im Discover-Media-Stil" width="100%">
</p>

<p align="center">
  <sub>Player im Stil des VW Discover Media – sechs Favoriten-Kacheln, Ambientebeleuchtung,
  animierte Navigationsleiste. Alternativ RCD 315 / RNS 315 oder RCD 510 / RNS 510.</sub>
</p>

---

## 🚗 Was ist Radiomat?

Radiomat bringt Webradio in ein klassisches Fahrzeug-Infotainment-Cockpit: große
touchfreundliche Favoriten, Ambientebeleuchtung und wahlweise drei VW-Cockpit-Oberflächen.
Die Sender kommen von der freien [radio-browser.info](https://www.radio-browser.info/)-API,
die Wiedergabe läuft über `media_kit`. Alle Daten bleiben lokal und lassen sich als
`.radiomat`-Datei sichern und übertragen.

> **Ausführliche Feature-Beschreibung:** [docs/FEATURES.md](docs/FEATURES.md)

---

## ✨ Kurz‑überblick

| Bereich | Was es gibt |
| :-- | :-- |
| 🎛️ **Player** | 6 Favoriten pro Seite (bis 18), Pfeile & Wischen, Long-Press zum Speichern, freie 3-Zeilen-Anzeige, Live-ICY-Titel mit automatischer Reihenfolge-Erkennung |
| 🎨 **Themes** | Discover Media · RCD 315 / RNS 315 (Halbkreis mit Icons) · RCD 510 / RNS 510 (rechteckige Textkacheln) |
| ⏱️ **Sleep-Timer** | 10 Presets (5 Min – 24 Std.), Wheel Picker für 1 Sek – 24 Std., Ausblenden auf 0 % und Stream-Stopp |
| 🎧 **Mediensteuerung** | Systemsteuerung unter Linux (MPRIS) und Android, Headset-Tasten, Android Auto mit Favoriten & eigenen Sendern |
| 📻 **Senderliste** | Eigene Sender, Länder (mit Flaggen), 16 Bundesländer, Kategorien, kontextbezogene Suche, Sortierung, Lazy Loading |
| 🖼️ **Logos** | Mehrstufiger Resolver (Cache, Website, radio-browser, ICY, Wikimedia), progressive Anzeige, Online-Suche |
| 🎨 **Farben** | Zwei Akzentfarben, 12 Presets, eigene Presets, Color-Picker mit Hex-Eingabe |
| 🔔 **Hinweise** | VW-artige Meldungen unten rechts, bis zu 5 gleichzeitig, automatisch nach 4 s |
| 💾 **Backup** | `.radiomat` (JSON v4) mit Favoriten, Sendern, Logos, Farben, Theme, Anzeige und Sleep-Timer |

**Plattformen:** Android · Linux · Windows (kein Web-Support) · **Speicherung:** lokal, kein Account nötig

---

## 📸 Einblicke

<table>
  <tr>
    <td width="50%"><img src="docs/screenshot-countries.png" alt="Senderliste nach Land" width="100%"></td>
    <td width="50%"><img src="docs/screenshot-custom-stations.png" alt="Eigene Sender" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Senderliste mit Flaggen und Suche</sub></td>
    <td align="center"><sub>Eigene und modifizierte Sender</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/screenshot-settings-colors.png" alt="Setup: Farben" width="100%"></td>
    <td width="50%"><img src="docs/screenshot-confirm-delete.png" alt="Löschbestätigung" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Setup › Farben</sub></td>
    <td align="center"><sub>Sicherheitsabfrage beim Löschen</sub></td>
  </tr>
</table>

---

## 🕹️ Bedienung auf einen Blick

| Aktion | Bedienung |
| :-- | :-- |
| Sender abspielen / stoppen | Kachel antippen / aktive Kachel erneut antippen |
| Favorit speichern | Long-Press auf einen leeren Slot |
| Favorit überschreiben / löschen | Long-Press auf einen belegten Slot |
| Seite wechseln | Pfeiltasten, Wischen oder Pagination-Punkte |
| Einstellungen öffnen | „Setup“ in der unteren Leiste |
| Theme wechseln | Setup › Darstellung › Theme |
| Sleep-Timer starten / abbrechen | Setup › Wiedergabe › Sleep-Timer |
| Sender / Logo bearbeiten | Stift-Symbol in der Senderliste |

---

## 🧱 Technik & Architektur

Saubere Trennung von Datenmodellen, Services, Audio-Engine, Ambientebeleuchtung und Themes.
Neue Cockpits unter `lib/themes/<id>/` ergänzen und in der `ThemeRegistry` registrieren.

```text
lib/
├── models/     # Sender, Favoriten, Farben, Export-Format
├── screens/    # Hauptnavigation (Player, Senderliste, Setup)
├── services/   # API, Audio, Sleep-Timer, Favoriten, Logos, Einstellungen, Backup
└── themes/     # mib2 · rns315 · rcd510 + gemeinsame Aktionen
```

**Pakete:** `provider` · `http` · `media_kit` + `media_kit_libs_audio` · `shared_preferences` ·
`file_picker` · `flutter_colorpicker` · `country_flags` · `path_provider` ·
`audio_service` · `audio_service_mpris` · `audio_session`

Verbindliche Architektur- und Stilhinweise stehen in [`AGENTS.md`](AGENTS.md)
(deutsche Commits, Plattform-Kompatibilität, keine hartcodierten Akzentfarben in Themes).

---

## 🚀 Installation & Start

**Voraussetzungen:** Flutter 3.x mit Dart 3.14+. Für Linux `clang`, `cmake`, `ninja-build`,
`pkg-config`, GTK 3; für Windows Visual Studio mit „Desktop development with C++“;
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

---

## 🧪 Entwicklung

```bash
flutter analyze
flutter test
```

Das App-Icon wird aus `assets/app-icon.png` erzeugt. Für Android gibt es zusätzlich
Adaptive-Icon-Layer (Hintergrund, Vordergrund ohne Schriftzug, Monochrom) für Kreis,
Squircle und abgerundete Quadrate; unter Linux ist das Desktop-Icon an den Ecken
abgerundet. Nach Austausch der Vorlage bzw. der Layer:

```bash
dart run flutter_launcher_icons
convert assets/app-icon.png -resize 512x512 \( +clone -alpha transparent -draw 'roundrectangle 0,0 511,511 64,64' \) -compose CopyOpacity -composite linux/radiomat-512.png
bash linux/install_desktop_entry.sh
```

Falls Launcher oder Desktop das alte Icon noch zeigen: App neu installieren bzw.
die Desktop-Verknüpfung erneut installieren und die Sitzung neu starten.

---

## 📝 Hinweise

- **Kein Web-Support** – Radiomat ist für Android, Linux und Windows gedacht.
- Für Sendersuche, Logos und Wiedergabe ist eine Internetverbindung nötig.
- radio-browser.info ist communitybetrieben; einzelne Sender oder Logos können
  vorübergehend nicht erreichbar sein.
- Alle persönlichen Daten bleiben lokal – keine Konten, keine Telemetrie, kein Cloud-Zwang.

Weitere Dokumentation: [`docs/FEATURES.md`](docs/FEATURES.md) · [`AGENTS.md`](AGENTS.md)

<div align="center">
  <sub>Viel Spaß beim Hören – und gute Fahrt. 🚗📻</sub>
</div>
