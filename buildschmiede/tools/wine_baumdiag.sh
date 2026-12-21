#!/usr/bin/env bash
# BuildSchmiede DE: Diagnose des Wine-Haengers beim Baum-Laden.
# Startet das Paket zweimal (normal und mit Platzhalter-PNGs statt JPEG),
# loggt CPU-Zeit je Thread und Syscall-Profile nach dem Start.
set -u
PAKET="${1:?Paketordner fehlt}"
AUSGABE="${AUSGABE:-/tmp/diag}"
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
log_threads() {
	local name=$1
	echo "== Threads $name $(date +%T)" >> "$AUSGABE/threads.txt"
	for p in $(pgrep -f "Path of Building.exe"); do
		ps -o pid,etime,time,pcpu,stat,comm -p "$p" >> "$AUSGABE/threads.txt"
		for t in /proc/"$p"/task/*; do
			awk '{print "  tid", $1, "state", $3, "cpu", ($14 + $15)}' "$t/stat" >> "$AUSGABE/threads.txt" 2>/dev/null
			echo "    wchan $(cat "$t/wchan" 2>/dev/null) name $(cat "$t/comm" 2>/dev/null)" >> "$AUSGABE/threads.txt"
		done
	done
}

lauf() {
	local name=$1 ordner=$2
	cd "$ordner" || return 1
	timeout 420 wine "Path of Building.exe" > "$AUSGABE/wine_$name.log" 2>&1 &
	sleep 60
	log_threads "$name"
	PID=$(pgrep -f "Path of Building.exe" | head -1)
	if [ -n "${PID:-}" ] && command -v strace > /dev/null; then
		sudo timeout 8 strace -f -p "$PID" -o "$AUSGABE/strace_$name.txt" 2>/dev/null
		sort "$AUSGABE/strace_$name.txt" | awk '{$1=""; $2=""; $3=""; print}' | sed 's/(.*//' | sort | uniq -c | sort -rn | head -15 >> "$AUSGABE/strace_top_$name.txt"
	fi
	sleep 60
	log_threads "${name}_nach2min"
	shot "$name"
	echo "$name: Ladebalken g-r=$(balken "$name")"
	# Neu entstandene Dateien im Paketordner (Logs, Cache)
	find . -newer "$AUSGABE/wine_$name.log" -type f -size -2M 2>/dev/null | head -20 >> "$AUSGABE/neue_dateien.txt"
	pkill -f "Path of Building.exe"
	sleep 3
}

# 1) Normal
rm -rf /tmp/diag_normal && cp -r "$PAKET" /tmp/diag_normal
lauf normal /tmp/diag_normal

# 2) Baum-Sheets als Platzhalter-PNG (gleiche Dateinamen, kein JPEG/WebP)
rm -rf /tmp/diag_dummy && cp -r "$PAKET" /tmp/diag_dummy
convert -size 64x64 xc:none "$AUSGABE/dummy.png" 2>/dev/null
for f in $(find /tmp/diag_dummy -path "*TreeData*" -type f \( -name "*.jpg" -o -name "*.png" \) ! -name tree.lua); do
	cp "$AUSGABE/dummy.png" "$f"
done
lauf dummy /tmp/diag_dummy

kill "$XVFB" 2>/dev/null
pkill -f "Path of Building.exe"
exit 0
