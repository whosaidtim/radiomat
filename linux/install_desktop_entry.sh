#!/usr/bin/env bash
# Installiert die Linux-Desktop-Verknüpfung inklusive App-Icon für den
# aktuellen Benutzer. Dadurch zeigen GNOME, KDE & Co. das Radiomat-Icon und
# den korrekten Namen in Taskleiste, App-Raster und Fensterübersicht an.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
APP_ID="de.whosaidtim.radiomat"

BINARY="${PROJECT_DIR}/build/linux/x64/release/bundle/radiomat"
if [[ ! -x "${BINARY}" ]]; then
  BINARY="${PROJECT_DIR}/build/linux/x64/debug/bundle/radiomat"
fi
if [[ ! -x "${BINARY}" ]]; then
  echo "Kein Linux-Build gefunden. Bitte zuerst 'flutter build linux --release' (oder --debug) ausführen." >&2
  exit 1
fi

DATA_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}"
APPLICATIONS_DIR="${DATA_HOME}/applications"
ICONS_DIR="${DATA_HOME}/icons/hicolor/512x512/apps"
mkdir -p "${APPLICATIONS_DIR}" "${ICONS_DIR}"

ICON_SOURCE="${PROJECT_DIR}/linux/radiomat-512.png"
if [[ ! -f "${ICON_SOURCE}" ]]; then
  ICON_SOURCE="${PROJECT_DIR}/assets/app-icon.png"
fi
if [[ ! -f "${ICON_SOURCE}" ]]; then
  echo "App-Icon nicht gefunden: ${ICON_SOURCE}" >&2
  exit 1
fi
cp "${ICON_SOURCE}" "${ICONS_DIR}/${APP_ID}.png"

DESKTOP_FILE="${APPLICATIONS_DIR}/${APP_ID}.desktop"
cat > "${DESKTOP_FILE}" <<EOF
[Desktop Entry]
Type=Application
Name=Radiomat
GenericName=Webradio
Comment=Webradio im Fahrzeug-Cockpit-Stil
Exec="${BINARY}"
Icon=${APP_ID}
Terminal=false
Categories=AudioVideo;Audio;Player;
Keywords=radio;webradio;stream;
StartupNotify=true
StartupWMClass=${APP_ID}
EOF

update-desktop-database "${APPLICATIONS_DIR}" >/dev/null 2>&1 || true
gtk-update-icon-cache -f -t "${DATA_HOME}/icons/hicolor" >/dev/null 2>&1 || true

echo "Desktop-Verknüpfung installiert: ${DESKTOP_FILE}"
echo "App-Icon installiert: ${ICONS_DIR}/${APP_ID}.png"
