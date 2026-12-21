#!/usr/bin/env bash
# BuildSchmiede DE: Diagnose des Wine-Haengers beim Baum-Laden.
#   upstream: Original-PoB-Release unter Wine (Vergleich)
#   lang:     unser Paket, bis 45 min auf das Laden warten (CPU + Balken loggen)
#   dummy:    unser Paket mit Platzhalter-PNGs statt Baum-Grafiken
# Nutzung: wine_baumdiag.sh <modus> <paketordner> [original-zip]
set -u
MODUS="${1:?Modus fehlt}"
PAKET="$(readlink -f "${2:?Paketordner fehlt}")"
ORIGINAL="${3:-}"
AUSGABE="${AUSGABE:-/tmp/diag_$MODUS}"
mkdir -p "$AUSGABE"

export DISPLAY=:99
export WINEDEBUG=-all
export WINEDLLOVERRIDES="mscoree=d;mshtml=d"
export WINEPREFIX="$HOME/.wine-rauchtest"

pkill Xvfb 2>/dev/null
Xvfb :99 -screen 0 1920x1080x24 > /dev/null 2>&1 &
XVFB=$!
sleep 2
shot() {
	xwd -root -silent -out "$AUSGABE/$1.xwd" 2>/dev/null && \
		convert "$AUSGABE/$1.xwd" -crop 1440x840+0+0 +repage "$AUSGABE/$1.png" 2>/dev/null
	rm -f "$AUSGABE/$1.xwd"
}
balken() {
	convert "$AUSGABE/$1.png" -crop 300x30+890+742 +repage -format "%[fx:mean.g-mean.r]" info: 2>/dev/null
}
threads() {
	for p in $(pgrep -f "Path of Building.exe"); do
		ps -o etime=,time=,pcpu=,stat=,comm= -p "$p" | tr -s ' '
	done
}
ende() {
	kill "$XVFB" 2>/dev/null
	pkill -f "Path of Building.exe"
	exit 0
}

case "$MODUS" in
dummy)
	rm -rf /tmp/paket && cp -r "$PAKET" /tmp/paket
	convert -size 64x64 xc:none "$AUSGABE/dummy.png"
	find /tmp/paket -path "*TreeData*" -type f \( -name "*.jpg" -o -name "*.png" \) -exec cp "$AUSGABE/dummy.png" {} \;
	PAKET=/tmp/paket
	;;
upstream)
	cd /tmp && unzip -q "$ORIGINAL" -d upstream
	D=$(dirname "$(find /tmp/upstream -name 'Path of Building.exe' | head -1)")
	PAKET=$(readlink -f "$D")
	;;
esac
echo "Paket: $PAKET"

cd "$PAKET" || exit 2
if [ "$MODUS" = "lang" ]; then DAUER=45; else DAUER=3; fi
timeout $((DAUER * 60 + 60)) env BUILDSCHMIEDE_DEBUG_POPUP= wine "Path of Building.exe" > "$AUSGABE/wine.log" 2>&1 &
sleep 60
for i in $(seq 1 "$DAUER"); do
	shot "s_$i"
	echo "$(date +%T) min $i: g-r=$(balken "s_$i") threads: $(threads | head -1)"
	rm -f "$AUSGABE/s_$i.png.xwd"
	sleep 60
done
ende
