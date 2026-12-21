#!/usr/bin/env python3
"""BuildSchmiede DE: Darstellung des Fensters "Baum/Tattoos zuruecksetzen".

Zeichnet das Popup mit den echten Fontin-Atlanten (runtime/SimpleGraphic/Fonts)
und den Farbwerten/Geometrien aus TreeTab:OpenResetTreePopup (gemessen im
Layout-Test test_layout.lua Teil 4) auf einen echten PoB-Screenshot.

Das ist eine maßstabsgetreue Darstellung, kein Live-Screenshot: Unter Wine
laedt der PoB-Baum nicht (auch mit Original-PoB 2.69.0 reproduziert), deshalb
kann die automatische Pruefung das Fenster nicht abfotografieren.

Nutzung:
  python3 buildschmiede/tools/render_reset_fenster.py --hintergrund baum.png --ausgabe reset.png
"""
import argparse
import os

from PIL import Image, ImageDraw

from schrift_vorschau import tgf_lesen, tga_lesen

FONTS = "runtime/SimpleGraphic/Fonts"
SCHRIFT, HOEHE = "Fontin", 16


class Schrift:
    def __init__(self, ordner, name=SCHRIFT, hoehe=HOEHE):
        self.hoehe = hoehe
        self.gl = tgf_lesen(os.path.join(ordner, name + ".tgf"))[hoehe]
        self.tga = tga_lesen(os.path.join(ordner, "%s.%d.tga" % (name, hoehe)))

    def breite(self, text):
        return sum(self.gl[ord(c)][2] + self.gl[ord(c)][3] + self.gl[ord(c)][4]
                   for c in text if ord(c) < len(self.gl))

    def text(self, bild, x, y, s, farbe=(255, 255, 255, 255), mittig=False):
        """Zeichnet s; y = Oberkante der Zeilenhoehe. Mittig: x = Mitte."""
        b = self.breite(s)
        if mittig:
            x = x - b / 2
        x = round(x)
        y = round(y)
        for c in s:
            i = ord(c)
            if i >= len(self.gl):
                continue
            gx, gy, w, sl, sr = self.gl[i]
            if w:
                teil = self.tga.crop((gx, gy, gx + w, gy + self.hoehe))
                r, g, bb, a = teil.split()
                r = r.point(lambda v: v * farbe[0] // 255)
                g = g.point(lambda v: v * farbe[1] // 255)
                bb = bb.point(lambda v: v * farbe[2] // 255)
                a = a.point(lambda v: v * farbe[3] // 255)
                teil = Image.merge("RGBA", (r, g, bb, a))
                bild.alpha_composite(teil, (x + sl, y))
            x += w + sl + sr


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--hintergrund", required=True)
    p.add_argument("--ausgabe", default="/tmp/reset_fenster.png")
    p.add_argument("--fonts", default=FONTS)
    a = p.parse_args()

    schrift = Schrift(a.fonts)
    bild = Image.open(a.hintergrund).convert("RGBA")

    # Hintergrund abdunkeln wie Main.lua vor dem Popup (0.5)
    dunkel = Image.new("RGBA", bild.size, (0, 0, 0, 128))
    bild.alpha_composite(dunkel)
    d = ImageDraw.Draw(bild)

    warnung = "Achtung: Zurücksetzen lässt sich nicht rückgängig machen."
    beschriftung = ["Abbrechen", "Baum zurücksetzen", "Alle Tattoos entfernen"]
    breiten = [100, max(140, schrift.breite(beschriftung[1]) + 16),
               max(170, schrift.breite(beschriftung[2]) + 16)]
    gesamt = sum(breiten) + 16
    popupW = max(570, schrift.breite(warnung) + 20, gesamt + 20)
    popupH = 100
    px = (bild.width - popupW) // 2
    py = (bild.height - popupH) // 2

    # PopupDialog:Draw: Rahmen 0.8, innen 0.1
    d.rectangle((px, py, px + popupW - 1, py + popupH - 1), fill=(204, 204, 204))
    d.rectangle((px + 2, py + 2, px + popupW - 3, py + popupH - 3), fill=(26, 26, 26))
    # Titelleiste ueber dem Fenster
    titel = "Baum/Tattoos zurücksetzen"
    tw = schrift.breite(titel)
    tx = px + (popupW - tw - 8) // 2
    d.rectangle((tx, py - 10, tx + tw + 7, py - 10 + 23), fill=(255, 255, 255))
    d.rectangle((tx + 2, py - 8, tx + 2 + tw + 3, py - 8 + 19), fill=(0, 0, 0))
    schrift.text(bild, tx + 4, py - 7, titel)

    # Warnung (LabelControl bei 10, 30)
    schrift.text(bild, px + 10, py + 30, warnung)

    # Knoepfe lueckenlos (SetAnchor-Kette, 8 px Abstand)
    x = px + 10
    for i, text in enumerate(beschriftung):
        w = round(breiten[i])
        y = py + 65
        d.rectangle((x, y, x + w - 1, y + 19), fill=(128, 128, 128))
        d.rectangle((x + 1, y + 1, x + w - 2, y + 18), fill=(0, 0, 0))
        schrift.text(bild, x + w / 2, y + 4, text, mittig=True)
        x += w + 8

    hinweis = ("Darstellung nach gemessenem Layout (maßstabsgetreue Vorschau, "
               "kein Live-Screenshot)")
    klein = Schrift(a.fonts, "Liberation Sans", 14)
    hx, hy = 12, bild.height - 26
    d.rectangle((hx - 6, hy - 4, hx + klein.breite(hinweis) + 6, hy + 18), fill=(0, 0, 0, 190))
    klein.text(bild, hx, hy, hinweis)

    bild.convert("RGB").save(a.ausgabe)
    print("Popup", popupW, "x", popupH, "Knöpfe", [round(b, 1) for b in breiten],
          "->", a.ausgabe)


if __name__ == "__main__":
    main()
