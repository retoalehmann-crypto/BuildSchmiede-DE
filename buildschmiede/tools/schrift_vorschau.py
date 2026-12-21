#!/usr/bin/env python3
"""BuildSchmiede DE: Vorschau der .tgf/.tga-Schriften wie SimpleGraphic (r_font.cpp).

Rendert Saetze mit Umlauten in allen Schriften und Groessen in ein PNG und
zeigt je Zeichen die Zellgrenzen, damit man Abschneiden und Ueberlappungen
sieht.

Nutzung:
  python3 buildschmiede/tools/schrift_vorschau.py [--ordner runtime/SimpleGraphic/Fonts]
      [--groessen 10,16,32] [--ausgabe /tmp/schrift_vorschau.png]
"""
import argparse
import os
import re
import sys

from PIL import Image, ImageDraw

ZEILE = re.compile(r"^GLYPH\s+(\d+)\s+(\d+)\s+(\d+)\s+(-?\d+)\s+(-?\d+);", re.M)
HEIGHT = re.compile(r"^HEIGHT\s+(\d+);", re.M)
SAETZE = [
    "Grüße aus Köln – Schaden über Zeit",
    "Ärgerliche Öffnung Übel ß",
    "Unbenannter Build, Zurück, Speichern unter",
    "Wähle links einen Build. Löschen?",
]


def tgf_lesen(pfad):
    text = open(pfad, encoding="latin-1").read()
    erg, akt = {}, None
    for zeile in text.splitlines():
        m = HEIGHT.match(zeile)
        if m:
            akt = int(m.group(1))
            erg[akt] = []
            continue
        m = ZEILE.match(zeile)
        if m and akt is not None:
            x, y, w, sl, sr = (int(v) for v in m.groups())
            erg[akt].append((x, y, w, sl, sr))
    return erg


def tga_lesen(pfad):
    bild = Image.open(pfad).convert("RGBA")
    return bild


def zeichne(schrift, hoehe, saetze, ordner):
    gl = tgf_lesen(os.path.join(ordner, schrift + ".tgf"))[hoehe]
    tga = tga_lesen(os.path.join(ordner, "%s.%d.tga" % (schrift, hoehe)))
    zeilen = []
    for s in saetze:
        breite = sum(gl[ord(c)][2] + gl[ord(c)][3] + gl[ord(c)][4] for c in s if ord(c) < len(gl))
        zeilen.append((s, breite))
    h = hoehe + 4
    W = max(b for _, b in zeilen) + 20
    H = h * len(saetze) + 6
    bild = Image.new("RGBA", (W, H), (18, 18, 22, 255))
    d = ImageDraw.Draw(bild)
    y = 2
    for s, _ in zeilen:
        x = 10
        d.line((0, y + hoehe + 2, W, y + hoehe + 2), fill=(60, 60, 70, 255))
        for c in s:
            i = ord(c)
            if i >= len(gl):
                continue
            gx, gy, w, sl, sr = gl[i]
            zx = x + sl
            if w:
                teil = tga.crop((gx, gy, gx + w, gy + hoehe))
                bild.alpha_composite(teil, (zx, y))
            d.line((x, y, x, y + hoehe + 2), fill=(0, 90, 140, 160))
            x += w + sl + sr
        d.line((x, y, x, y + hoehe + 2), fill=(0, 90, 140, 160))
        y += h
    return bild


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--ordner", default="runtime/SimpleGraphic/Fonts")
    p.add_argument("--groessen", default="10,16,24,32")
    p.add_argument("--ausgabe", default="/tmp/schrift_vorschau.png")
    a = p.parse_args()
    groessen = [int(g) for g in a.groessen.split(",")]
    schriften = sorted(f[:-4] for f in os.listdir(a.ordner) if f.endswith(".tgf"))
    bilder = []
    for name in schriften:
        for h in groessen:
            if os.path.exists(os.path.join(a.ordner, "%s.%d.tga" % (name, h))):
                bilder.append((name, h, zeichne(name, h, SAETZE, a.ordner)))
    W = max(b.width for _, _, b in bilder) + 240
    H = sum(b.height + 22 for _, _, b in bilder)
    seite = Image.new("RGBA", (W, H), (12, 12, 14, 255))
    d = ImageDraw.Draw(seite)
    y = 0
    for name, h, b in bilder:
        d.text((6, y + 4), "%s %d px" % (name, h), fill=(230, 190, 80, 255))
        seite.alpha_composite(b, (240, y))
        y += b.height + 22
    seite.save(a.ausgabe)
    print("%s: %d Vorschauen, %dx%d" % (a.ausgabe, len(bilder), W, H))


if __name__ == "__main__":
    sys.exit(main())
