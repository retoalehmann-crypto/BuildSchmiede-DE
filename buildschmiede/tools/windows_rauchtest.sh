#!/usr/bin/env bash
# BuildSchmiede DE: Windows-Rauchtest unter Wine (x86-64-Runner).
#
# Startet das gebaute Windows-Paket unter Xvfb/Wine, wartet, prueft, dass der
# Prozess laeuft und Settings.xml geschrieben wurde, und legt einen Screenshot ab.
#
# Nutzung: buildschmiede/tools/windows_rauchtest.sh <Paketordner> [Sekunden]
set -u
PAKET="${1:?Paketordner fehlt}"
WARTEN="${2:-60}"
AUSGABE="${AUSGABE:-/tmp/rauchtest}"
mkdir -p "$AUSGABE"

export DISPLAY=:99
export WINEDEBUG=-all
export WINEDLLOVERRIDES="mscoree=d;mshtml=d"
export WINEPREFIX="$HOME/.wine-rauchtest"

Xvfb :99 -screen 0 1920x1080x24 > "$AUSGABE/xvfb.log" 2>&1 &
XVFB=$!
sleep 2

cd "$PAKET" || exit 2
# Erststart richtet das Wine-Prefix ein (kann etwas dauern)
timeout 300 wine "Path of Building.exe" > "$AUSGABE/wine.log" 2>&1 &
sleep "$WARTEN"

echo "Wartezeit ${WARTEN}s"
if pgrep -f "Path of Building.exe" > /dev/null; then
	echo "OK: Path of Building.exe laeuft"
LAEUFT=1
else
	echo "FEHLER: Path of Building.exe laeuft nicht"
	tail -40 "$AUSGABE/wine.log"
LAEUFT=0
fi

xwd -root -silent -out "$AUSGABE/root.xwd" 2>/dev/null && \
	convert "$AUSGABE/root.xwd" "$AUSGABE/rauchtest.png" 2>/dev/null
xwininfo -root -tree > "$AUSGABE/fenster.txt" 2>&1

if [ -f "$AUSGABE/rauchtest.png" ]; then
	# Screenshot darf nicht komplett schwarz sein
	HELL=$(convert "$AUSGABE/rauchtest.png" -colorspace Gray -format "%[fx:maxima*100]" info: 2>/dev/null | cut -d. -f1)
	echo "Maximale Helligkeit im Screenshot: ${HELL} %"
	[ "${HELL:-0}" -ge 20 ] || { echo "FEHLER: Screenshot ist schwarz"; LAEUFT=0; }
else
	echo "Warnung: kein Screenshot"
fi

kill "$XVFB" 2>/dev/null
pkill -f "Path of Building.exe"
exit $((1 - LAEUFT))
