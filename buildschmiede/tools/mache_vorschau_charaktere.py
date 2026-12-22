#!/usr/bin/env python3
"""Zeichnet eine Vorschau des Startfensters mit "Meine Charaktere" (BuildSchmiede DE 0.3.0).

Nur zur Veranschaulichung - das Bild wird NICHT aus dem Programm erzeugt,
sondern mit den echten Bildschirmmassen nach StartHub.lua nachgezeichnet
(Karte y=100, CHAR_START=300, Zeilenhoehe 18, max. 22 Zeilen bei 1080,
poe.ninja-Knopf ab screenH-181, "Build oeffnen" ab screenH-149).

Aufruf: python3 mache_vorschau_charaktere.py <zielordner>
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

ZIEL = sys.argv[1] if len(sys.argv) > 1 else "/tmp"
F = "/usr/share/fonts/truetype/noto/NotoSans-%s.ttf"

BG = (20, 20, 20)
GOLD = (199, 163, 92)
WEISS = (255, 255, 255)
GRAU = (153, 153, 153)
GRAU_HELL = (200, 200, 200)
KNOFF = (84, 84, 84)
KNOFF_RAND = (128, 128, 128)
ROT = (175, 96, 37)


def schrift(groesse, gewicht="Regular"):
    return ImageFont.truetype(F % gewicht, groesse)


def knopf(d, x, y, w, h, text, schr, aktiv=True):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=KNOFF if aktiv else (40, 40, 40), outline=KNOFF_RAND)
    tw = d.textlength(text, font=schr)
    d.text((x + (w - tw) / 2, y + (h - schr.size) / 2 - 1), text, font=schr, fill=WEISS if aktiv else (110, 110, 110))


def main():
    W, H = 1920, 1080
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    f20 = schrift(17)
    f18 = schrift(15)
    f16 = schrift(13)
    fklein = schrift(12)

    mitte = W // 2
    liste_x, liste_b = mitte - 450, 560
    karte_x, karte_b = mitte - 450 + 560 + 16, 324

    x = mitte - 259
    for text, w in [("Neu", 70), ("Neuer Ordner", 100), ("Öffnen", 70), ("Kopieren", 80), ("Umbenennen", 90), ("Löschen", 80)]:
        knopf(d, x, 4, w, 20, text, f18, aktiv=text in ("Neu", "Neuer Ordner", "Öffnen"))
        x += w + 8
    knopf(d, x, 4, 210, 20, "Nach Name sortieren", f18)
    d.text((liste_x, 24), "Offene Builds:", font=f18, fill=GRAU_HELL)
    x = liste_x + 110
    for text in ("ThunderPontifex", "OccVortex"):
        w = min(d.textlength(text, font=f18) + 24, 220)
        knopf(d, x, 25, w, 20, text, f18)
        x += w + 6
    d.rectangle([liste_x, 50, liste_x + liste_b - 1, 69], fill=(15, 15, 15), outline=KNOFF_RAND)
    d.text((liste_x + 5, 52), "Suchen ...", font=f18, fill=(120, 120, 120))

    # Build-Liste
    d.rectangle([liste_x, 100, liste_x + liste_b - 1, H - 5], fill=(12, 12, 12), outline=(60, 60, 60))
    builds = [
        ("ThunderPontifex", "Wächter", 92, True),
        ("OccVortex", "Okkultistin", 99, False),
        ("Cyclone Slayer", "Schlächter", 92, False),
        ("Spark Starter", "Hierophant", 87, False),
        ("Neuer Ordner", None, 0, False),
    ]
    y = 104
    for name, klasse, stufe, gewaehlt in builds:
        if gewaehlt:
            d.rectangle([liste_x + 1, y - 2, liste_x + liste_b - 2, y + 18], fill=(45, 58, 77))
        if klasse is None:
            d.text((liste_x + 8, y), ">> " + name, font=f18, fill=GRAU_HELL)
        else:
            d.text((liste_x + 8, y), name, font=f18, fill=WEISS)
            rechts = f"Stufe {stufe} {klasse}"
            d.text((liste_x + liste_b - 12 - d.textlength(rechts, font=f18), y), rechts, font=f18, fill=GRAU_HELL)
        y += 22
        d.line([liste_x + 1, y - 3, liste_x + liste_b - 2, y - 3], fill=(40, 40, 40))

    # Karte
    d.rectangle([karte_x, 100, karte_x + karte_b - 1, H - 5], fill=(20, 20, 20))
    d.rectangle([karte_x, 100, karte_x + karte_b - 1, 102], fill=GOLD)
    lx = karte_x + 16
    d.text((lx, 116), "ThunderPontifex", font=schrift(19, "Medium"), fill=WEISS)
    d.text((lx, 148), "Wächter", font=f18, fill=(255, 255, 255))
    d.text((lx + d.textlength("Wächter", font=f18) + 16, 148), "Stufe 92", font=f18, fill=WEISS)
    d.text((lx, 172), "Hauptfertigkeit: Statischer Schlag", font=f18, fill=GRAU)
    d.line([lx, 200, karte_x + karte_b - 17, 200], fill=(128, 128, 128))
    d.text((lx, 208), "ThunderPontifex.xml", font=f16, fill=GRAU)
    d.text((lx, 228), "Zuletzt bearbeitet: 20.12.2026 13:40", font=f16, fill=GRAU)
    werte = [("Schaden (DPS)", "309,7 k"), ("Leben", "3,5 k"), ("Energieschild", "947"), ("Mana", "794")]
    fwert = schrift(20, "Medium")
    spalte = (karte_b - 40) / 2
    for i, (label, wert) in enumerate(werte):
        ex = lx + (i % 2) * (spalte + 8)
        ey = 268 + (i // 2) * 56
        d.text((ex, ey), label, font=f18, fill=GRAU)
        d.text((ex, ey + 18), wert, font=fwert, fill=GOLD)

    # Meine Charaktere (CHAR_START = 300 relativ zur Karte)
    cs = 100 + 300
    d.line([lx, cs - 6, karte_x + karte_b - 17, cs - 6], fill=(128, 128, 128))
    d.text((lx, cs), "Meine Charaktere", font=schrift(16), fill=WEISS)
    feld_y = cs + 30
    feld_b = karte_b - 32 - 96
    d.rectangle([lx, feld_y, lx + feld_b - 1, feld_y + 17], fill=(15, 15, 15), outline=KNOFF_RAND)
    d.text((lx + 4, feld_y + 1), "Kontoname", font=f16, fill=(120, 120, 120))
    knopf(d, lx + feld_b + 4, feld_y, 92, 18, "Laden", f18)

    gruppen = [
        ("Sanctum", "aktuelle Liga", [
            ("ThunderPontifex", 92), ("ZweiterHeld", 70), ("LightningHex", 45)]),
        ("Standard", None, [
            ("SoloKerl", 99), ("AlterBuild", 85)]),
        ("Hardcore Sanctum", None, [
            ("WuchtigerKrieger", 78)]),
    ]
    zeile = 0
    for liga, art, charaktere in gruppen:
        yy = cs + 70 + zeile * 18
        zeile += 1
        d.text((lx + 8, yy - 1), liga, font=schrift(14), fill=WEISS)
        if art:
            d.text((lx + 8 + d.textlength(liga + "  ", font=schrift(14)), yy), f"({art})", font=f16, fill=GRAU)
        for name, stufe in charaktere:
            yy = cs + 70 + zeile * 18
            zeile += 1
            d.rectangle([lx + 8, yy, karte_x + karte_b - 1, yy + 15], fill=(52, 52, 52), outline=(90, 90, 90))
            d.text((lx + 12, yy + 1), name, font=f16, fill=WEISS)
            rechts = f"Stufe {stufe}"
            d.text((lx + 12 + d.textlength(name + "  ", font=f16), yy + 1), rechts, font=f16, fill=GRAU)

    knopf(d, lx, H - 181, karte_b - 32, 22, "poe.ninja Build-Überblick (Browser)", f16)
    knopf(d, karte_x + 16, H - 149, karte_b - 32, 28, "Build öffnen", f20)

    hinweis = "Vorschau nach Code-Layout (StartHub.lua), kein Live-Screenshot"
    d.text((lx, H - 112), hinweis, font=fklein, fill=(110, 110, 110))
    img.save(os.path.join(ZIEL, "startfenster_charaktere.png"))
    ausschnitt = img.crop((karte_x - 10, 380, karte_x + karte_b + 10, 900)).resize(((karte_b + 20) * 2, 1040), Image.LANCZOS)
    ausschnitt.save(os.path.join(ZIEL, "startfenster_charaktere_detail.png"))
    print("fertig:", ZIEL)


if __name__ == "__main__":
    main()
