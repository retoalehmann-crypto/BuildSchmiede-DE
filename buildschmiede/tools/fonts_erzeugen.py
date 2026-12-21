#!/usr/bin/env python3
"""BuildSchmiede DE: Schriften der SimpleGraphic-Runtime neu backen.

Erzeugt fuer jede Schrift Groessen 10 bis 64 Pixel die Dateien <Name>.tgf und
<Name>.<Hoehe>.tga im Format des PathOfBuilding-FontGenerators, aber mit 256
Zeichen (Latin-1, inkl. Umlaute). Dazu gehoert die angepasste SimpleGraphic.dll
(Fork BuildSchmiede-SimpleGraphic, Branch buildschmiede-latin1, 256 Glyphen).

Zelle: Hoehe = Groesse, Basislinie = Ascender; wie fontgen.cpp
(BlackBox, Origin, CellIncrement, yo = Ascent - Origin.y).

Nutzung (aus dem Repo-Wurzelverzeichnis):
  python3 buildschmiede/tools/fonts_erzeugen.py --ttf-dir /tmp/fontin \
      --vera /usr/share/fonts/truetype/ttf-bitstream-vera/VeraMono.ttf \
      --liberation /usr/share/fonts/truetype/liberation \
      [--ziel runtime/SimpleGraphic/Fonts]

Die TTF-Dateien sind wegen ihrer Lizenzen nicht im Repository. Die Fontin-
Schriften (Jos Buivenga, exljbris, frei fuer privaten und kommerziellen
Gebrauch, nicht weiterverteilen) gibt es unter http://www.exljbris.com/fontin.html
"""
import argparse
import os
import struct

from PIL import Image, ImageDraw, ImageFont

HOEHEN = [10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 32, 36, 40, 48, 56, 64]
ZEICHEN = 256


def m_min2(a, b):
    return a if a < b else b


def m_max2(a, b):
    return a if a > b else b


def schrift(ttf, groesse):
    f = ImageFont.truetype(ttf, groesse, layout_engine=ImageFont.Layout.BASIC)
    return f


def glyph_rasters(f, codepoint, groesse, ascent):
    """Liefert (xs, advance, xo, yo, daten) fuer ein Zeichen (Basislinie links)."""
    zeichen = chr(codepoint)
    advance = int(round(f.getlength(zeichen)))
    left, top, right, bottom = f.getbbox(zeichen, anchor="ls")
    xs = max(0, right - left)
    ys = max(0, bottom - top)
    yo = ascent + top  # top ist negativ oberhalb der Basislinie
    daten = bytearray(groesse * xs)
    if xs and ys:
        flaeche = Image.new("L", (xs + groesse, ys + groesse), 0)
        zeichner = ImageDraw.Draw(flaeche)
        zeichner.text((groesse - left, groesse - top), zeichen, font=f, fill=255, anchor="ls")
        px = flaeche.load()
        for y in range(ys):
            zielY = y + yo
            if zielY < 0 or zielY >= groesse:
                continue
            basis = zielY * xs
            for x in range(xs):
                daten[basis + x] = px[x + groesse, y + groesse]
    return xs, advance, left, yo, daten


def atlas(glyphen, hoehe):
    """Baut TGA-Daten und Eintraege; glyphphen: Liste (xs, adv, xo, yo, daten)."""
    padding = hoehe >> 2
    zellHoehe = hoehe + padding
    beste = None
    xmax = 32
    while xmax <= 2048:
        zeilen, zeileBreite = 1, 0
        machbar = True
        for xs, adv, xo, yo, _ in glyphen:
            zelle = xs + padding
            if zelle > xmax:
                machbar = False
                break
            if zeileBreite + zelle <= xmax:
                zeileBreite += zelle
            else:
                zeileBreite = 0
                zeilen += 1
        if machbar:
            ymax = 1
            while ymax < zeilen * zellHoehe:
                ymax <<= 1
            dim = max(xmax, ymax)
            if beste is None or dim < beste[0]:
                beste = (dim, xmax, ymax)
            if ymax < xmax:
                break
        xmax <<= 1
    _, imgW, imgH = beste
    bild = Image.new("RGBA", (imgW, imgH), (255, 255, 255, 0))
    px = bild.load()
    ix, iy = 0, 0
    eintraege = []
    for xs, adv, xo, yo, daten in glyphen:
        zelle = xs + padding
        if ix + zelle > imgW:
            ix, iy = 0, iy + zellHoehe
        if iy + zellHoehe > imgH:
            neuH = imgH
            while neuH < iy + zellHoehe:
                neuH <<= 1
            groesser = Image.new("RGBA", (imgW, neuH), (255, 255, 255, 0))
            groesser.paste(bild, (0, 0))
            bild = groesser
            imgH = neuH
            px = bild.load()
        for gy in range(hoehe):
            for gx in range(xs):
                a = daten[gy * xs + gx]
                if a:
                    px[ix + gx, iy + gy] = (255, 255, 255, a)
        eintraege.append((ix, iy, xs, xo, adv - (xo + xs)))
        ix += zelle
    return bild, eintraege


def tga_schreiben(bild, pfad):  # TGA wie fontgen: Origin unten
    """RLE-komprimierte 32-bit-TGA wie im PathOfBuilding-FontGenerator."""
    w, h = bild.size
    daten = bild.tobytes("raw", "BGRA")
    zeile = 4 * w
    with open(pfad, "wb") as f:
        f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 10, 0, 0, 0, 0, 0, w, h, 32, 0)  )
        for y in range(h - 1, -1, -1):
            z = [daten[y * zeile + 4 * x:y * zeile + 4 * x + 4] for x in range(w)]
            i = 0
            while i < w:
                run = 1
                while i + run < w and run < 128 and z[i + run] == z[i]:
                    run += 1
                if run > 1:
                    f.write(bytes((0x80 | (run - 1),)) + z[i])
                    i += run
                    continue
                start = i
                while i < w and i - start < 128 and (i + 1 >= w or z[i + 1] != z[i]):
                    i += 1
                f.write(bytes((i - start - 1,)) + b"".join(z[start:i]))


def schrift_backen(name, ttf, ziel):
    tgf_zeilen = []
    for hoehe in HOEHEN:
        # Kalibrierung an den Original-Atlanten (GDI CreateFont mit Zellhoehe
        # tmHeight = Groesse): EM = Groesse * upem / (ascent + descent + linegap)
        probe = ImageFont.truetype(ttf, 100)
        zeilenhoehe = probe.font.height  # ascent + descent + linegap bei EM 100
        em = hoehe * 100.0 / float(zeilenhoehe)
        f = schrift(ttf, em)
        ascent = int(round(f.getmetrics()[0]))
        ascent = m_min2(hoehe - 1, m_max2(1, ascent))
        glyphen = []
        for k in range(ZEICHEN):
            if k < 32 and k != 32:
                # Steuerzeichen: leere Zelle mit halber Groesse Breite
                glyphen.append((0, hoehe // 2, 0, 0, bytearray(0)))
                continue
            xs, adv, xo, yo, daten = glyph_rasters(f, k, hoehe, ascent)
            if yo < 0:
                yo = 0
            glyphen.append((xs, adv, xo, yo, daten))
        bild, eintraege = atlas(glyphen, hoehe)
        tga_schreiben(bild, os.path.join(ziel, "%s.%d.tga" % (name, hoehe)))
        tgf_zeilen.append("HEIGHT %d;" % hoehe)
        for g, (x, y, w, sl, sr) in enumerate(eintraege):
            z = " (%s)" % chr(g) if 32 <= g < 127 else ""
            tgf_zeilen.append("GLYPH %3d %3d %2d %2d %2d;\t// %d%s" % (x, y, w, sl, sr, g, z))
        print("  %s %d px -> %dx%d" % (name, hoehe, bild.size[0], bild.size[1]))
    with open(os.path.join(ziel, "%s.tgf" % name), "w", encoding="latin-1") as f:
        f.write("\n".join(tgf_zeilen) + "\n")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--ttf-dir", required=True, help="Ordner mit Fontin-Regular/-Italic/-SmallCaps.ttf")
    p.add_argument("--vera", required=True, help="VeraMono.ttf (Bitstream Vera Sans Mono)")
    p.add_argument("--liberation", required=True, help="Ordner mit LiberationSans-Regular/-Bold.ttf")
    p.add_argument("--ziel", default="runtime/SimpleGraphic/Fonts")
    p.add_argument("--nur", default="", help="Nur Schriften mit diesem Namensanfang backen")
    a = p.parse_args()
    os.makedirs(a.ziel, exist_ok=True)
    schriften = [
        ("Liberation Sans", os.path.join(a.liberation, "LiberationSans-Regular.ttf")),
        ("Liberation Sans Bold", os.path.join(a.liberation, "LiberationSans-Bold.ttf")),
        ("Fontin", os.path.join(a.ttf_dir, "Fontin-Regular.ttf")),
        ("Fontin Italic", os.path.join(a.ttf_dir, "Fontin-Italic.ttf")),
        ("Fontin SmallCaps", os.path.join(a.ttf_dir, "Fontin-SmallCaps.ttf")),
        # Kein eigenes Fontin-SmallCaps-Italic im Paket: kursives Fontin verwenden
        ("Fontin SmallCaps Italic", os.path.join(a.ttf_dir, "Fontin-Italic.ttf")),
        ("Bitstream Vera Sans Mono", a.vera),
    ]
    for name, ttf in schriften:
        if a.nur and not name.startswith(a.nur):
            continue
        if not os.path.exists(ttf):
            print("FEHLT: %s (%s)" % (name, ttf))
            continue
        schrift_backen(name, ttf, a.ziel)


if __name__ == "__main__":
    main()
