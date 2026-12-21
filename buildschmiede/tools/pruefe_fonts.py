#!/usr/bin/env python3
"""Prueft die Schriften der SimpleGraphic-Runtime (BuildSchmiede DE).

Die gepatchte SimpleGraphic.dll liest 256 Glyphen pro Schrift. Jede .tgf muss
16 Groessen (10-64) mit je 256 GLYPH-Zeilen enthalten und Latin-1 abdecken
(inkl. Umlauten), und zu jeder Groesse muss eine lesbare .tga existieren.
"""
import os
import re
import struct
import sys

from PIL import Image

ORDNER = os.path.join(os.path.dirname(__file__), "..", "..", "runtime", "SimpleGraphic", "Fonts")
HOEHEN = [10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 32, 36, 40, 48, 56, 64]
UMLAUTE = [0xC4, 0xD6, 0xDC, 0xDF, 0xE4, 0xF6, 0xFC]  # AE OE UE sz ae oe ue
SCHRIFTEN = ["Liberation Sans", "Liberation Sans Bold", "Fontin", "Fontin Italic",
             "Fontin SmallCaps", "Fontin SmallCaps Italic", "Bitstream Vera Sans Mono"]

fehler = 0


def meldung(ok, text):
    global fehler
    if ok:
        print("  ok    " + text)
    else:
        fehler += 1
        print("  FEHLER " + text)


for name in SCHRIFTEN:
    tgf = os.path.join(ORDNER, name + ".tgf")
    if not os.path.exists(tgf):
        meldung(False, "%s.tgf fehlt" % name)
        continue
    bloecke, aktuell, zellen = {}, None, 0
    for zeile in open(tgf, encoding="latin-1"):
        if zeile.startswith("HEIGHT"):
            aktuell = int(zeile.split()[1].rstrip(";"))
            bloecke[aktuell] = 0
        elif aktuell and zeile.startswith("GLYPH"):
            bloecke[aktuell] += 1
    meldung(sorted(bloecke) == HOEHEN, "%s: 16 Groessen 10-64" % name)
    meldung(all(n == 256 for n in bloecke.values()), "%s: je 256 Glyphen (Latin-1)" % name)
    kopf = open(tgf, encoding="latin-1").read().split("HEIGHT 16;", 1)[-1]
    fehlend = [u for u in UMLAUTE if not re.search(r";\t// %d\b" % u, kopf)]
    meldung(not fehlend, "%s: Umlaute im Block 16 %s" % (name, fehlend or ""))
    for h in HOEHEN:
        p = os.path.join(ORDNER, "%s.%d.tga" % (name, h))
        ok = os.path.exists(p)
        if ok:
            try:
                roh = open(p, "rb").read(18)
                w, hh = struct.unpack_from("<HH", roh, 12)
                Image.open(p).verify()
                ok = w >= 32 and hh >= 32 and roh[2] in (2, 10)
            except Exception:
                ok = False
        meldung(ok, "%s.%d.tga lesbar" % (name, h))

print("Alle Schriftpruefungen bestanden." if fehler == 0 else "%d Fehler." % fehler)
sys.exit(0 if fehler == 0 else 1)
