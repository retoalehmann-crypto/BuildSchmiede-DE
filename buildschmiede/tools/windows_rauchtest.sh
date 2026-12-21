#!/usr/bin/env bash
# BuildSchmiede DE: Windows-Rauchtest unter Wine (x86-64-Runner).
#
# Startet das gebaute Windows-Paket unter Xvfb/Wine, prueft, dass der Prozess
# laeuft, wartet auf das Ende der Baumberechnung, klickt die Haupt-Tabs durch,
# sucht mit tesseract (falls vorhanden) den Knopf "Tattoos" in der Baum-Leiste,
# oeffnet das Zuruecksetzen-Fenster und legt Screenshots in $AUSGABE ab
# (Standard /tmp/rauchtest).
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
	else
		echo "Warnung: xdotool fehlt, kein Klick"
	fi
}
taste() {
	command -v xdotool > /dev/null && xdotool key "$1"
}

cd "$PAKET" || exit 2
# Erststart richtet das Wine-Prefix ein (kann etwas dauern)
timeout 1500 wine "Path of Building.exe" > "$AUSGABE/wine.log" 2>&1 &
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

# Groesstes App-Fenster suchen -> Skalierung (PoB-Skalierung folgt der Fensterbreite)
SCALE="1.000"
if command -v xdotool > /dev/null; then
	BEST=0; BW=0
	for w in $(xdotool search --onlyvisible --class "path of building" 2>/dev/null); do
		eval "$(xdotool getwindowgeometry --shell "$w" 2>/dev/null)"
		if [ "${WIDTH:-0}" -gt "$BW" ]; then BW=$WIDTH; BH=$HEIGHT; BEST=$w; fi
	done
	if [ "$BW" -gt 0 ]; then
		SCALE=$(printf "%.3f" "$(echo "$BW / 1280" | bc -l)")
		echo "Fenster ${BW}x${BH} (id $BEST), Skalierung $SCALE"
	fi
fi
KX() { printf "%d" "$(echo "$1 * $SCALE" | bc -l)"; }
KY() { printf "%d" "$(echo "$2 * $SCALE" | bc -l)"; }

# Auf das Ende der Baumberechnung warten (max. 150 s)
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
	pgrep -f "Path of Building.exe" > /dev/null || break
	sleep 10
done
klick "$(KX 60)" "$(KY 88)"; sleep 4          # Tab "Baum"
shot 1_baum
klick "$(KX 127)" "$(KY 88)"; sleep 4         # Tab "Fertigkeiten"
shot 2_fertigkeiten
klick "$(KX 225)" "$(KY 88)"; sleep 4         # Tab "Items"
shot 3_items
klick "$(KX 280)" "$(KY 115)"; sleep 4        # Tab "Konfiguration"
shot 4_konfiguration
klick "$(KX 60)" "$(KY 88)"; sleep 4          # zurueck zu "Baum"
shot 5_baum_zurueck

# Knopf "Baum/Tattoos zuruecksetzen" in der Baum-Leiste per OCR finden
TREFFER=""
if command -v tesseract > /dev/null; then
	convert "$AUSGABE/5_baum_zurueck.png" -crop 1920x260+0+0 +repage -resize 200% \
		"$AUSGABE/ocr_oben.png" 2>/dev/null
	tesseract "$AUSGABE/ocr_oben.png" "$AUSGABE/ocr_oben" -l deu --psm 11 tsv > /dev/null 2>&1
	cp "$AUSGABE/ocr_oben.tsv" "$AUSGABE/ocr_oben.tsv.bak" 2>/dev/null
	TREFFER=$(awk -F'\t' 'tolower($12) ~ /tattoo/ {print $7" "$8" "$9" "$10; exit}' "$AUSGABE/ocr_oben.tsv" 2>/dev/null)
fi
if [ -n "$TREFFER" ]; then
	set -- $TREFFER
	MX=$(( (2 * $1 + $3) / 4 )); MY=$(( (2 * $2 + $4) / 4 ))
	echo "Reset-Knopf bei ($MX,$MY) gefunden"
	klick "$MX" "$MY"; sleep 3
	shot 6_reset_popup
	# Fokus im Popup verlagern, damit Tooltips/Hover keine Rolle spielen
	taste Escape; sleep 2
	shot 7_nach_escape
else
	echo "Warnung: Reset-Knopf nicht per OCR gefunden"
fi

cp "$AUSGABE/1_baum.png" "$AUSGABE/rauchtest.png" 2>/dev/null
xwininfo -root -tree > "$AUSGABE/fenster.txt" 2>&1

kill "$XVFB" 2>/dev/null
pkill -f "Path of Building.exe"
exit $((1 - LAEUFT))
