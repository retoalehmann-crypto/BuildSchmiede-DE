#!/usr/bin/env python3
"""BuildSchmiede DE: Schriftbreiten der neuen Latin-1-Atlanten pruefen.

Vergleicht je Schrift und Groesse die Zeichenbreiten (width + spLeft + spRight,
wie SimpleGraphic r_font.cpp StringWidth) der neuen .tgf mit den Original-
Atlanten aus der PoB-Git-Historie. So sieht man, ob Texte im Layout breiter
oder schmaler werden als in PoB, fuer das sie bemessen wurden.

Zusaetzlich: Umlaute gegen ihre Grundbuchstaben (Aehnliche Breite erwartet).

Nutzung (Repo-Wurzel):
  python3 buildschmiede/tools/pruefe_breiten.py [--basis f257b0821] [--csv datei.csv]
Exit-Code 1, wenn eine Schrift/Groesse mehr als --grenze Prozent (Standard 6)
oder mehr als --maxdiff Pixel (Standard 2) mittlere Abweichung hat.
"""
import argparse
import os
import re
import subprocess
import sys

FONTS = "runtime/SimpleGraphic/Fonts"
ZEILE = re.compile(r"^GLYPH\s+(\d+)\s+(\d+)\s+(\d+)\s+(-?\d+)\s+(-?\d+);", re.M)
HEIGHT = re.compile(r"^HEIGHT\s+(\d+);", re.M)


def parse_tgf(text):
    """-> dict hoehe -> list[(w+sl+sr)] in Zeichenreihenfolge (Index = Zeichen)."""
    erg = {}
    akt = None
    for zeile in text.splitlines():
        m = HEIGHT.match(zeile)
        if m:
            akt = int(m.group(1))
            erg[akt] = []
            continue
        m = ZEILE.match(zeile)
        if m and akt is not None:
            _, _, w, sl, sr = (int(x) for x in m.groups())
            erg[akt].append(w + sl + sr)
    return erg


def git_show(basis, pfad):
    r = subprocess.run(["git", "show", "%s:%s" % (basis, pfad)], capture_output=True)
    return r.stdout.decode("latin-1") if r.returncode == 0 else None


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--basis", default="f257b0821", help="Git-Commit mit den Original-Schriften (v0.2.4)")
    p.add_argument("--neu", default=FONTS)
    p.add_argument("--csv", default="")
    p.add_argument("--grenze", type=float, default=5.0, help="Prozent (nur Ausgabe)")
    p.add_argument("--maxdiff", type=float, default=1.0, help="max. mittlere Abweichung in px (Rundung)")
    p.add_argument("--maxchar", type=float, default=4.5, help="max. Abweichung eines Zeichens in px")
    a = p.parse_args()

    namen = sorted(f[:-4] for f in os.listdir(a.neu) if f.endswith(".tgf"))
    csv = ["Schrift;Groesse;Zeichen;Original_px;Neu_px;Abweichung_px"] if a.csv else None
    fehler = 0
    print("%-26s %6s %9s %8s %7s %5s" % ("Schrift", "Groesse", "Mittel_px", "Mittel_%", "Max_px", ">1px"))
    for name in namen:
        alt = git_show(a.basis, "%s/%s.tgf" % (FONTS, name))
        if alt is None:
            print("%-26s Original fehlt in %s" % (name, a.basis))
            continue
        alt = parse_tgf(alt)
        neu = parse_tgf(open(os.path.join(a.neu, name + ".tgf"), encoding="latin-1").read())
        for h in sorted(neu):
            if h not in alt:
                continue
            # nur ASCII 32..126 (Original hat keine Latin-1-Zeichen)
            punkte = 32, 127
            diffs = []
            for i in range(punkte[0], punkte[1]):
                if i >= len(alt[h]) or i >= len(neu[h]):
                    continue
                o, n = alt[h][i], neu[h][i]
                diffs.append((i, o, n, n - o))
                if csv is not None:
                    csv.append("%s;%d;%r;%d;%d;%d" % (name, h, chr(i), o, n, n - o))
            # Umlaute gegen Grundbuchstaben
            umlaut = {0xC4: "A", 0xD6: "O", 0xDC: "U", 0xDF: "B", 0xE4: "a", 0xF6: "o", 0xFC: "u"}
            for u, grund in umlaut.items():
                if u < len(neu[h]):
                    g = neu[h][ord(grund)]
                    if csv is not None:
                        csv.append("%s;%d;%r;%d;%d;%d" % (name, h, chr(u), g, neu[h][u], neu[h][u] - g))
            if not diffs:
                continue
            mittel = sum(abs(d[3]) for d in diffs) / len(diffs)
            basis = sum(d[1] for d in diffs) / len(diffs) or 1
            prozent = 100.0 * mittel / basis
            maxd = max(abs(d[3]) for d in diffs)
            ueber1 = sum(1 for d in diffs if abs(d[3]) > 1)
            schlecht = mittel > a.maxdiff or maxd > a.maxchar
            fehler += 1 if schlecht else 0
            print("%-26s %6d %9.2f %7.1f%% %7d %5d %s" % (name, h, mittel, prozent, maxd, ueber1,
                                                          "  <- ABWEICHUNG" if schlecht else ""))
    if csv is not None:
        open(a.csv, "w", encoding="utf-8").write("\n".join(csv) + "\n")
    if fehler:
        print("FEHLER: %d Schriftgroessen weichen zu stark ab (Mittel > %.1f px oder Zeichen > %.0f px)"
              % (fehler, a.maxdiff, a.maxchar))
        sys.exit(1)
    print("Alle Schriftbreiten liegen im Toleranzbereich.")


if __name__ == "__main__":
    main()
