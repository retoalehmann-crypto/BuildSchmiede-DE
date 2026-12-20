#!/usr/bin/env python3
"""Erzeugt das Programmsymbol von BuildSchmiede DE (eigene Zeichnung, keine GGG-Grafik).

Aufruf: python3 buildschmiede/tools/mache_icon.py
Ergebnis: buildschmiede/windows/BuildSchmiede-DE.ico (16-256 px) und .png (Vorschau 256 px).
"""
import os
from PIL import Image, ImageDraw

ZIEL = os.path.join(os.path.dirname(__file__), "..", "windows", "BuildSchmiede-DE.ico")


def zeichne(s):
    """s = Zielgroesse; alles relativ skaliert."""
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    k = s / 256.0
    # abgerundetes Quadrat, dunkles Blaugrau mit Verlauf (Grundton)
    d.rounded_rectangle([0, 0, s - 1, s - 1], radius=int(52 * k), fill=(30, 32, 46, 255))
    # Glut am Boden (Amboss-Arbeitsflaeche)
    for i in range(int(40 * k)):
        a = int(90 * (1 - i / (40 * k)))
        d.rectangle([int(48 * k), int(196 * k) + i, int(208 * k), int(197 * k) + i], fill=(255, 120, 30, a))
    # Amboss: Horn (Polygon), Koerper, Fuss
    horn = [
        (int(34 * k), int(128 * k)), (int(58 * k), int(112 * k)), (int(150 * k), int(104 * k)),
        (int(196 * k), int(92 * k)), (int(222 * k), int(96 * k)), (int(214 * k), int(112 * k)),
        (int(186 * k), int(120 * k)), (int(150 * k), int(124 * k)), (int(150 * k), int(136 * k)),
        (int(118 * k), int(140 * k)), (int(112 * k), int(168 * k)), (int(132 * k), int(182 * k)),
        (int(160 * k), int(186 * k)), (int(40 * k), int(186 * k)), (int(66 * k), int(178 * k)),
        (int(84 * k), int(160 * k)), (int(88 * k), int(136 * k)), (int(34 * k), int(134 * k)),
    ]
    d.polygon(horn, fill=(236, 238, 245, 255))
    # Hammer-Kopf diagonal oben links (Andeutung Werkstatt)
    d.rounded_rectangle([int(56 * k), int(44 * k), int(132 * k), int(66 * k)], radius=int(8 * k), fill=(222, 120, 40, 255))
    d.rectangle([int(88 * k), int(62 * k), int(100 * k), int(104 * k)], fill=(170, 92, 30, 255))
    if s >= 48:
        # Funke
        d.polygon([(int(150 * k), int(40 * k)), (int(156 * k), int(56 * k)), (int(172 * k), int(62 * k)),
                   (int(156 * k), int(68 * k)), (int(150 * k), int(84 * k)), (int(144 * k), int(68 * k)),
                   (int(128 * k), int(62 * k)), (int(144 * k), int(56 * k))], fill=(255, 196, 80, 255))
    return im


def main():
    gross = zeichne(256)
    os.makedirs(os.path.dirname(os.path.abspath(ZIEL)), exist_ok=True)
    gross.save(os.path.splitext(ZIEL)[0] + ".png")
    groessen = [16, 24, 32, 48, 64, 128, 256]
    gross.save(ZIEL, sizes=[(g, g) for g in groessen], format="ICO")
    print("Icon geschrieben:", os.path.abspath(ZIEL))


if __name__ == "__main__":
    main()
