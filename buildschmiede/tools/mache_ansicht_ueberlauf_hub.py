#!/usr/bin/env python3
"""Zeichnet Vorschau-Bilder fuer Startfenster-Hub und Tab-Ueberlauf (BuildSchmiede DE).

Nur zur Veranschaulichung fuer den Nutzer - die Bilder werden NICHT aus dem
Programm erzeugt, sondern mit den echten Bildschirmmassen nachgezeichnet.

Aufruf: python3 mache_ansicht_ueberlauf_hub.py <zielordner>
"""
import sys
import os
from PIL import Image, ImageDraw, ImageFont

ZIEL = sys.argv[1] if len(sys.argv) > 1 else "/home/ubuntu/buildschmiede/bilder"
F = "/usr/share/fonts/truetype/noto/NotoSans-%s.ttf"


def schrift(groesse, gewicht="Regular"):
    return ImageFont.truetype(F % gewicht, groesse)


BG = (20, 20, 20)
BG_PANEL = (31, 31, 31)
TAB_AKTIV = (84, 84, 84)
TAB_INAKTIV = (26, 26, 26)
GOLD = (199, 163, 92)
WEISS = (255, 255, 255)
GRAU = (153, 153, 153)
GRAU_HELL = (200, 200, 200)
KNOFF = (84, 84, 84)
KNOFF_RAND = (128, 128, 128)

KLASSEN = {
    "Witch": (227, 175, 246),
    "Marauder": (226, 92, 92),
    "Ranger": (138, 211, 74),
    "Templar": (255, 255, 255),
    "Shadow": (255, 204, 153),
    "Duelist": (238, 202, 124),
    "Scion": (220, 219, 220),
}


def knopf(d, x, y, w, h, text, schr, aktiv=True, fg=WEISS):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=KNOFF if aktiv else (40, 40, 40), outline=KNOFF_RAND)
    tw = d.textlength(text, font=schr)
    d.text((x + (w - tw) / 2, y + (h - schr.size) / 2 - 1), text, font=schr, fill=fg if aktiv else (110, 110, 110))


def startfenster():
    W, H = 1920, 1080
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    f20 = schrift(17)
    f18 = schrift(15)
    f16 = schrift(13)
    fklein = schrift(13)

    mitte = W // 2
    liste_x, liste_b = mitte - 450, 560
    karte_x, karte_b = mitte - 450 + 560 + 16, 324

    # Kopfzeile mit Knöpfen
    x = mitte - 259
    for text, w in [("Neu", 70), ("Neuer Ordner", 100), ("Öffnen", 70), ("Kopieren", 80), ("Umbenennen", 90), ("Löschen", 80)]:
        knopf(d, x, 4, w, 20, text, f18, aktiv=text not in ("Kopieren", "Umbenennen", "Löschen"))
        x += w + 8
    knopf(d, x, 4, 210, 20, "Nach Name sortieren", f18)

    # Offene Builds
    d.text((liste_x, 24), "Offene Builds:", font=f18, fill=GRAU_HELL)
    x = liste_x + 110
    for text in ("ThunderPontifex", "OccVortex", "Toxic Rain SSF"):
        w = min(d.textlength(text, font=f18) + 24, 220)
        knopf(d, x, 25, w, 20, text, f18)
        x += w + 6

    # Suchfeld
    d.rectangle([liste_x, 50, liste_x + liste_b - 1, 69], fill=(15, 15, 15), outline=KNOFF_RAND)
    d.text((liste_x + 5, 52), "Suchen ...", font=f18, fill=(120, 120, 120))

    # Liste
    d.rectangle([liste_x, 100, liste_x + liste_b - 1, H - 5], fill=(12, 12, 12), outline=(60, 60, 60))
    builds = [
        ("ThunderPontifex", "Guardian", 86, True),
        ("OccVortex", "Occultist", 99, False),
        ("Toxic Rain SSF", "Deadeye", 100, False),
        ("Cyclone Slayer", "Slayer", 92, False),
        ("Spark Starter", "Hierophant", 87, False),
        ("Lvl 1 Test", "Witch", 1, False),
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
            rechts = f"Level {stufe} {klasse}"  # Liste zeigt vorerst noch englisch
            d.text((liste_x + liste_b - 12 - d.textlength(rechts, font=f18), y), rechts, font=f18, fill=GRAU_HELL)
        y += 22
        d.line([liste_x + 1, y - 3, liste_x + liste_b - 2, y - 3], fill=(40, 40, 40))

    # Karte
    d.rectangle([karte_x, 100, karte_x + karte_b - 1, H - 5], fill=(20, 20, 20))
    d.rectangle([karte_x, 100, karte_x + karte_b - 1, 102], fill=GOLD)
    lx = karte_x + 16
    d.text((lx, 116), "ThunderPontifex", font=schrift(19, "Medium"), fill=WEISS)
    d.text((lx, 148), "Guardian", font=f18, fill=KLASSEN["Templar"])
    d.text((lx + d.textlength("Guardian", font=f18) + 16, 148), "Stufe 86", font=f18, fill=WEISS)
    d.text((lx, 172), "Hauptfertigkeit: Static Strike", font=f18, fill=GRAU)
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

    knopf(d, karte_x + 16, 1080 - 105 - 16 - 28, karte_b - 32, 28, "Build öffnen", f20)

    img.save(os.path.join(ZIEL, "startfenster_hub.png"))

    # Ausschnitt rechts oben (Karte) in doppelter Groesse fuer Lesbarkeit
    ausschnitt = img.crop((karte_x - 10, 90, karte_x + karte_b + 10, 420)).resize(((karte_b + 20) * 2, 660), Image.LANCZOS)
    ausschnitt.save(os.path.join(ZIEL, "startfenster_karte_detail.png"))


def tabbreite(name):
    return min(len(name) * 9 + 44, 190)


def leiste(d, img_w, namen, aktiv, scroll, y, verfuegbar, scrollbar):
    d.rectangle([0, y, img_w - 1, y + 29], fill=BG_PANEL)
    if scrollbar:
        d.rectangle([verfuegbar + 10, y, img_w - 1, y + 28], fill=(43, 43, 43))
    f18 = schrift(15)
    x = 4 - (scroll if scrollbar else 0)
    for i, name in enumerate(namen):
        w = tabbreite(name)
        if x + w < 0:
            x += w + 4
            continue
        if x >= verfuegbar + 4:
            break
        if i == aktiv:
            d.rectangle([x - 1, y + 2, x + w, y + 26], fill=TAB_AKTIV)
            d.rectangle([x - 1, y + 24, x + w, y + 26], fill=GOLD)
            fg = WEISS
        else:
            d.rectangle([x, y + 4, x + w - 1, y + 22], fill=TAB_INAKTIV)
            fg = GRAU_HELL
        text = name
        maxw = w - 24
        while d.textlength(text, font=f18) > maxw and len(text) > 1:
            text = text[:-2] + "..."
        d.text((x + (w - d.textlength(text, font=f18)) / 2 - 10, y + 6), text, font=f18, fill=fg)
        if x + w - 18 + 16 <= verfuegbar + 4 and x >= 0:
            cx = x + w - 10
            d.line([cx - 4, y + 10, cx + 4, y + 18], fill=(200, 200, 200))
            d.line([cx - 4, y + 18, cx + 4, y + 10], fill=(200, 200, 200))
        x += w + 4
    d.rectangle([0, y + 28, img_w - 1, y + 29], fill=(217, 217, 217))
    if scrollbar:
        for i, sym in enumerate(("<", ">")):
            bx = img_w - 28 - 4 - (18 + 4) * (2 - i) if False else img_w - 28 - 8 - 18 - 4 - 18 - 4 + (18 + 4) * i
            d.rectangle([bx, y + 5, bx + 17, y + 24], fill=KNOFF, outline=KNOFF_RAND)
            d.text((bx + 6, y + 6), sym, font=f18, fill=WEISS)
    bx = img_w - 28
    d.rectangle([bx, y + 3, bx + 23, y + 26], fill=KNOFF, outline=KNOFF_RAND)
    d.rectangle([bx + 5, y + 14, bx + 18, y + 16], fill=WEISS)
    d.rectangle([bx + 11, y + 8, bx + 13, y + 22], fill=WEISS)


def ueberlauf():
    namen = ["ThunderPontifex", "OccVortex", "Toxic Rain SSF", "Cyclone Slayer", "Spark Starter", "Cold Snap Bosskiller",
             "Lightning Arrow Farm", "Righteous Fire Jugg", "Boneshatter Slayer", "EA Ballista Champion", "LS Deadeye",
             "Poison Concoction", "Hexblast Miner", "SRS Guardian", "RF Chief", "Icicle Mine", "Flicker Raider",
             "Wave of Conviction", "Molten Strike", "DD Necro", "Impending Doom", "TR Pathfinder", "ED Trickster",
             "Summon Skeletons", "Glacial Cascade", "Vaal Lightning"]
    W = 1920
    verfuegbar = W - 4 - 28 - 4 - 12 - 44
    gesamt = 4 + sum(tabbreite(n) + 4 for n in namen) + 4
    maxscroll = max(0, gesamt - verfuegbar - 4)
    H = 170
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((4, 2), "Ohne Überlauf (wenige Tabs): zusammengedrückt bis max. 190 px, ab Mindestbreite 76 px scrollbar",
           font=schrift(12), fill=GRAU)
    leiste(d, W, namen[:4], 1, 0, 22, verfuegbar, False)
    d.text((4, 62), f"{len(namen)} Tabs – aktiv: 5. Tab (Anfang sichtbar)",
           font=schrift(12), fill=GRAU)
    leiste(d, W, namen, 4, 0, 80, verfuegbar, True)
    d.text((4, 120), "26 Tabs – aktiv: letzter Tab (Leiste automatisch ans Ende gescrollt)",
           font=schrift(12), fill=GRAU)
    leiste(d, W, namen, len(namen) - 1, maxscroll, 138, verfuegbar, True)
    img.save(os.path.join(ZIEL, "tabs_ueberlauf.png"))
    print("Gesamtbreite", gesamt, "verfuegbar", verfuegbar, "maxScroll", maxscroll)


if __name__ == "__main__":
    startfenster()
    ueberlauf()
    print("fertig")
