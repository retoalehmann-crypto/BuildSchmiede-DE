#!/usr/bin/env bash
# BuildSchmiede DE: Windows-Rauchtest unter Wine (x86-64-Runner).
#
# Startet das gebaute Windows-Paket unter Xvfb/Wine, prueft, dass der Prozess
# laeuft, wartet auf das Ende des Ladebalkens ("Processing tree...", unter
# Wine deutlich langsamer als unter Windows), klickt die Haupt-Tabs durch,
# sucht mit tesseract (falls vorhanden) den Knopf "Tattoos" in der Baum-Leiste,
# oeffnet das Zuruecksetzen-Fenster und legt PNG-Screenshots in $AUSGABE ab
# (Standard /tmp/rauchtest, nur Fensterbereich bis 1440x840).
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
	timeout 15 xwd -root -silent -out "$AUSGABE/$1.xwd" 2>/dev/null && \
		timeout 30 convert "$AUSGABE/$1.xwd" -crop 1440x840+0+0 +repage "$AUSGABE/$1.png" 2>/dev/null
	rm -f "$AUSGABE/$1.xwd"
}
klick() {
	if command -v xdotool > /dev/null; then
		timeout 15 xdotool mousemove "$1" "$2" click 1
	else
		echo "Warnung: xdotool fehlt, kein Klick"
	fi
}
taste() {
	command -v xdotool > /dev/null && timeout 15 xdotool key "$1"
}
# Gruenanteil (g - r) im Ladebalken-Bereich: > 0,05 = Baum laedt noch
gruen() {
	timeout 30 convert "$AUSGABE/$1.png" -crop "$BALKEN" +repage -format "%[fx:mean.g-mean.r]" info: 2>/dev/null
}

# Aufraeumen: App, timeout-Wrapper und Wine-Server beenden, damit der CI-Job
# nie an offenen Prozessen haengt (zusaetzlich zum EXIT-trap)
aufraeumen() {
	pkill -f "Path of Building.exe" 2>/dev/null
	sleep 2
	pkill -f "timeout 2400" 2>/dev/null
	timeout 30 wineserver -k 2>/dev/null
	kill "$XVFB" 2>/dev/null
}
trap aufraeumen EXIT

cd "$PAKET" || exit 2
# DEBUG_POPUP=reset: Testhaken in Main.lua oeffnet das Zuruecksetzen-Fenster
DEBUG_POPUP="${DEBUG_POPUP:-}"
# BuildSchmiede DE 0.3.6: zusaetzlich die Experten-Ansicht mit Navigationsleiste
# fotografieren (EXPERTE=0 schaltet das ab). PoB liest Settings.xml aus dem
# Benutzerordner; unter Wine: C:\users\<user>\Documents\Path of Building (Main.lua: userPath)
EXPERTE="${EXPERTE:-1}"
# BUILDSCHMIEDE_KEIN_UPDATE=1 unterdrueckt den Update-Hinweis beim Start (Blockiert die Klicks)
SETTINGS_DIR="$WINEPREFIX/drive_c/users/$USER/Documents/Path of Building"
schreibe_einfach() {
	mkdir -p "$SETTINGS_DIR"
	printf '<?xml version="1.0" encoding="UTF-8"?>\n<PathOfBuilding>\n\t<EinfacheAnsicht an="%s"/>\n</PathOfBuilding>\n' "$1" > "$SETTINGS_DIR/Settings.xml"
}
ANSICHT_1="einfach"
if [ "$EXPERTE" = "1" ] && [ "$DEBUG_POPUP" != "reset" ]; then
	schreibe_einfach false
	# erzwingt die Experten-Ansicht (Testhaken in EinfachModus.lua, ab 0.3.7)
	ANSICHT_1="experte"
fi
# Erststart richtet das Wine-Prefix ein (kann etwas dauern)
timeout 2400 env BUILDSCHMIEDE_DEBUG_POPUP="$DEBUG_POPUP" BUILDSCHMIEDE_KEIN_UPDATE=1 BUILDSCHMIEDE_ANSICHT="$ANSICHT_1" wine "Path of Building.exe" > "$AUSGABE/wine.log" 2>&1 &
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
	BW=0
	for w in $(xdotool search --onlyvisible --class "path of building" 2>/dev/null); do
		eval "$(xdotool getwindowgeometry --shell "$w" 2>/dev/null)"
		if [ "${WIDTH:-0}" -gt "$BW" ]; then BW=$WIDTH; BH=$HEIGHT; fi
	done
	if [ "$BW" -gt 0 ]; then
		SCALE=$(awk -v w="$BW" 'BEGIN { printf "%.3f", w / 1280 }')
		echo "Fenster ${BW}x${BH}, Skalierung $SCALE"
	fi
fi
KX() { awk -v v="$1" -v s="$SCALE" 'BEGIN { printf "%d", v * s }'; }
KY() { awk -v v="$1" -v s="$SCALE" 'BEGIN { printf "%d", v * s }'; }
BX=$(awk -v s="$SCALE" 'BEGIN { printf "%d", 300 * s }')
BXX=$(awk -v s="$SCALE" 'BEGIN { printf "%d", 890 * s }')
BY=$(awk -v s="$SCALE" 'BEGIN { printf "%d", 742 * s }')
BALKEN="$BX"x30+"$BXX"+"$BY"

if [ "$DEBUG_POPUP" = "reset" ]; then
	# Testhaken-Modus: Fenster erscheint ueber dem Startfenster, Baum-Tab
	# wird nicht geoeffnet (dort bleibt der Baum unter Wine haengen)
	echo "Testhaken-Modus: warte auf Zuruecksetzen-Fenster"
	for i in $(seq 1 20); do
		sleep 10
		shot 6_reset_popup
		HELL2=$(convert "$AUSGABE/6_reset_popup.png" -colorspace Gray -format "%[fx:mean*100]" info: 2>/dev/null | cut -d. -f1)
		echo "Fenster-Check $i: Helligkeit ${HELL2:-0} %"
		# Abdunkelung durch das Popup: mittlere Helligkeit deutlich unter 30 %
		[ "${HELL2:-100}" -lt 30 ] && break
	done
	taste Escape; sleep 2
	shot 7_nach_escape
	klick "$(KX 127)" "$(KY 88)"; sleep 4         # Tab "Fertigkeiten"
	shot 2_fertigkeiten
	klick "$(KX 225)" "$(KY 88)"; sleep 4         # Tab "Items"
	shot 3_items
	klick "$(KX 280)" "$(KY 115)"; sleep 4        # Tab "Konfiguration"
	shot 4_konfiguration
	cp "$AUSGABE/6_reset_popup.png" "$AUSGABE/rauchtest.png" 2>/dev/null
	xwininfo -root -tree > "$AUSGABE/fenster.txt" 2>&1
	exit $((1 - LAEUFT))
fi

# Warten, bis der Ladebalken verschwunden ist (max. 20 Minuten)
LADUNG=0
for i in $(seq 1 40); do
	pgrep -f "Path of Building.exe" > /dev/null || break
	shot ladung
	GR=$(gruen ladung)
	echo "Ladebalken-Check $i: g-r=${GR}"
	LADUNG=$i
	if [ -n "$GR" ] && awk -v g="$GR" 'BEGIN { exit !(g < 0.05) }'; then
		echo "Baum geladen (Check $i)"
		break
	fi
	sleep 30
done
rm -f "$AUSGABE/ladung.png"
sleep 3

# BuildSchmiede DE 0.3.6: Experten-Ansicht (einspaltige Navigationsleiste links)
if [ "$EXPERTE" = "1" ] && [ "$DEBUG_POPUP" != "reset" ]; then
	echo "Experten-Ansicht: Navigationsleiste links"
	klick "$(KX 100)" "$(KY 126)"; sleep 4      # Eintrag "Baum" (Mitte)
	shot 8_experte_baum
	klick "$(KX 100)" "$(KY 182)"; sleep 4      # Eintrag "Items" (Mitte)
	shot 9_experte_items
	klick "$(KX 100)" "$(KY 394)"; sleep 4      # Eintrag "Konfiguration" (Mitte)
	shot 10_experte_konfiguration
	pkill -f "Path of Building.exe" 2>/dev/null; sleep 3
	pkill -f "timeout 2400" 2>/dev/null
	# zurueck zur einfachen Ansicht fuer die weiteren Screens
	schreibe_einfach true
	timeout 2400 env BUILDSCHMIEDE_DEBUG_POPUP="$DEBUG_POPUP" BUILDSCHMIEDE_KEIN_UPDATE=1 BUILDSCHMIEDE_ANSICHT="einfach" wine "Path of Building.exe" > "$AUSGABE/wine2.log" 2>&1 &
	sleep 45
	for i in $(seq 1 40); do
		pgrep -f "Path of Building.exe" > /dev/null || break
		shot ladung
		GR=$(gruen ladung)
		echo "Ladebalken-Check (einfach) $i: g-r=${GR}"
		if [ -n "$GR" ] && awk -v g="$GR" 'BEGIN { exit !(g < 0.05) }'; then
			break
		fi
		sleep 30
	done
	rm -f "$AUSGABE/ladung.png"
	sleep 3
fi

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
	for Q in 5_baum_zurueck 1_baum; do
		convert "$AUSGABE/$Q.png" -resize 200% -colorspace Gray -normalize -threshold 55% \
			"$AUSGABE/ocr_$Q.png" 2>/dev/null
		for MODUS in 11 6; do
			for SPR in deu eng; do
				timeout 60 tesseract "$AUSGABE/ocr_$Q.png" "$AUSGABE/ocr_${Q}_${MODUS}_$SPR" -l $SPR --psm $MODUS tsv \
					> /dev/null 2>&1
			done
		done
	done
	for T in "$AUSGABE"/ocr_*_*.tsv; do
		[ -z "$TREFFER" ] || break
		TREFFER=$(awk -F'\t' 'tolower($12) ~ /tatto|tatlo|zuruecksetzen|zurucksetzen/ {print $7" "$8" "$9" "$10; exit}' "$T" 2>/dev/null)
	done
fi
if [ -n "$TREFFER" ]; then
	set -- $TREFFER
	MX=$(( (2 * $1 + $3) / 4 )); MY=$(( (2 * $2 + $4) / 4 ))
	echo "Reset-Knopf bei ($MX,$MY) gefunden"
	klick "$MX" "$MY"; sleep 3
	shot 6_reset_popup
	taste Escape; sleep 2
	shot 7_nach_escape
else
	echo "Warnung: Reset-Knopf nicht per OCR gefunden"
fi

cp "$AUSGABE/1_baum.png" "$AUSGABE/rauchtest.png" 2>/dev/null
xwininfo -root -tree > "$AUSGABE/fenster.txt" 2>&1
exit $((1 - LAEUFT))
