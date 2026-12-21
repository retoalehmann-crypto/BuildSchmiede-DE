#!/usr/bin/env bash
# BuildSchmiede DE: Windows-Rauchtest unter Wine (x86-64-Runner).
#
# Startet das gebaute Windows-Paket unter Xvfb/Wine, prueft, dass der Prozess
# laeuft, wartet auf das Ende der Baumberechnung, klickt die Haupt-Tabs durch
# und legt Screenshots in $AUSGABE (Standard /tmp/rauchtest) ab.
#
# Nutzung: buildschmiede/tools/windows_rauchtest.sh <Paketordner> [Start-Wartezeit in s]
set -u
PAKET="${1:?Paketordner fehlt}"
WARTEN="${2:-120}"
AUSGABE="${AUSGABE:-/tmp/rauchtest}"
mkdir -p "$AUSGABE"

export DISPLAY=:99
export WINEDEBUG=-all
export WINEDLLOVERRIDES="mscoree=d;mshtml=d"
export WINEPREFIX="$HOME/.wine-rauchtest"

Xvfb :99 -screen 0 1920x1080x24 > "$AUSGABE/xvfb.log" 2>&1 &
XVFB=$!
sleep 2

shot() {
	xwd -root -silent -out "$AUSGABE/$1.xwd" 2>/dev/null && \
		convert "$AUSGABE/$1.xwd" "$AUSGABE/$1.png" 2>/dev/null
}
klick() {
	if command -v xdotool > /dev/null; then
		xdotool mousemove "$1" "$2" click 1
		sleep 3
	else
		echo "Warnung: xdotool fehlt, kein Klick"
	fi
}

cd "$PAKET" || exit 2
# Erststart richtet das Wine-Prefix ein (kann etwas dauern)
timeout 900 wine "Path of Building.exe" > "$AUSGABE/wine.log" 2>&1 &
sleep "$WARTEN"

echo "Start-Wartezeit ${WARTEN}s"
if pgrep -f "Path of Building.exe" > /dev/null; then
	echo "OK: Path of Building.exe laeuft"
	LAEUFT=1
else
	echo "FEHLER: Path of Building.exe laeuft nicht"
	tail -40 "$AUSGABE/wine.log"
	LAEUFT=0
fi

shot 0_start
if [ -f "$AUSGABE/0_start.png" ]; then
	HELL=$(convert "$AUSGABE/0_start.png" -colorspace Gray -format "%[fx:maxima*100]" info: 2>/dev/null | cut -d. -f1)
	echo "Maximale Helligkeit im Screenshot: ${HELL:-0} %"
	[ "${HELL:-0}" -ge 20 ] || { echo "FEHLER: Screenshot ist schwarz"; LAEUFT=0; }
else
	echo "Warnung: kein Screenshot"
fi

# Fensterposition bestimmen (Wine-Fenster ist rahmenlos)
X=0; Y=0
if command -v xdotool > /dev/null; then
	WID=$(xdotool search --onlyvisible --name "Path of Building" 2>/dev/null | tail -1)
	if [ -n "$WID" ]; then
		eval "$(xdotool getwindowgeometry --shell "$WID" 2>/dev/null)"
		echo "Fenster: x=$X y=$Y ${WIDTH}x${HEIGHT}"
	fi
fi

# Auf das Ende der Baumberechnung warten (max. 150 s)
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
	pgrep -f "Path of Building.exe" > /dev/null || break
	sleep 10
done
shot 1_baum

# Tabs durchklicken (Positionen laut Hauptfenster-Layout bei 100 % Skalierung)
klick $((X + 127)) $((Y + 40)); shot 2_fertigkeiten
klick $((X + 188)) $((Y + 40)); shot 3_items
klick $((X + 163)) $((Y + 65)); shot 4_konfiguration
klick $((X + 50))  $((Y + 40)); shot 5_baum_zurueck

cp "$AUSGABE/1_baum.png" "$AUSGABE/rauchtest.png" 2>/dev/null
xwininfo -root -tree > "$AUSGABE/fenster.txt" 2>&1

kill "$XVFB" 2>/dev/null
pkill -f "Path of Building.exe"
exit $((1 - LAEUFT))
