#!/usr/bin/env python3
"""BuildSchmiede DE - Prueft, ob feste Knopfbreiten zur (deutschen) Beschriftung passen.

Findet im Lua-Code alle ``ButtonControl(anker, rect, label, ...)``-Aufrufe, deren
rect eine feste Breite hat und deren Beschriftung ein Textliteral (L("...")) ist.
Vergleicht die Textbreite (Fontin, ca. 0,434 * Hoehe je Zeichen) mit der Breite.
Es gilt die deutsche Uebersetzung aus uebersetzungen/de.csv (sonst Englisch).

Nutzung:
  python3 buildschmiede/tools/pruefe_knopfbreiten.py        # Bericht
  python3 buildschmiede/tools/pruefe_knopfbreiten.py --ci   # Rueckgabe 1 bei Fund
"""
import csv
import pathlib
import re
import sys

WURZEL = pathlib.Path(__file__).resolve().parents[2]
SRC = WURZEL / "src"
CSV = WURZEL / "uebersetzungen" / "de.csv"
RAND = 6       # Text darf den Knopfrand nicht beruehren (zentriert: 3 px je Seite)
HOEHE = 16
ZEICHEN = 0.434


def lade_uebersetzung():
    tabelle = {}
    with CSV.open(encoding="utf-8", newline="") as f:
        for zeile in csv.reader(f, delimiter=";"):
            if len(zeile) >= 2 and zeile[0]:
                tabelle[zeile[0]] = zeile[1]
    return tabelle


def sichtbar(text):
    text = re.sub(r"\^x[0-9A-Fa-f]{6}|\^\d|\^.", "", text)
    return text.replace("\\n", " ")


def breite(text, hoehe=HOEHE):
    return len(sichtbar(text)) * hoehe * ZEICHEN


def finde_klammer(code, start):
    """start zeigt auf '('; gibt Index des passenden ')' zurueck (oder -1)."""
    tiefe = 0
    i = start
    n = len(code)
    while i < n:
        c = code[i]
        if c == "-" and code.startswith("--", i):
            ende = code.find("\n", i)
            i = n if ende < 0 else ende
            continue
        if c in "\"'":
            quote = c
            i += 1
            while i < n and code[i] != quote:
                i += 2 if code[i] == "\\" else 1
            i += 1
            continue
        if c == "[" and re.match(r"\[=*\[", code[i:]):
            m = re.match(r"\[(=*)\[", code[i:])
            ende = code.find("]" + m.group(1) + "]", i)
            i = n if ende < 0 else ende + len(m.group(1)) + 2
            continue
        if c == "(":
            tiefe += 1
        elif c == ")":
            tiefe -= 1
            if tiefe == 0:
                return i
        i += 1
    return -1


def splitte_argumente(inhalt):
    """Splittet Argumentliste auf Kommas der obersten Ebene."""
    teile = []
    tiefe = 0
    aktuell = []
    i = 0
    n = len(inhalt)
    while i < n:
        c = inhalt[i]
        if c in "\"'":
            quote = c
            j = i + 1
            while j < n and inhalt[j] != quote:
                j += 2 if inhalt[j] == "\\" else 1
            aktuell.append(inhalt[i:j + 1])
            i = j + 1
            continue
        if c in "({[":
            tiefe += 1
        elif c in ")}]":
            tiefe -= 1
        if c == "," and tiefe == 0:
            teile.append("".join(aktuell).strip())
            aktuell = []
        else:
            aktuell.append(c)
        i += 1
    rest = "".join(aktuell).strip()
    if rest:
        teile.append(rest)
    return teile


def rect_breite(rect):
    """Liefert (breite, index_der_breite_in_rect) oder (None, None)."""
    if not rect.startswith("{"):
        return None, None
    innen = rect[1:finde_klammer(rect, 0)]
    felder = splitte_argumente(innen)
    if len(felder) < 3:
        return None, None
    if re.fullmatch(r"\d+(?:\.\d+)?", felder[2]):
        return float(felder[2]), felder[2]
    return None, None


TEXT = re.compile(r"^L\(\s*([\"'])(.*?)\1\s*\)$", re.S)


def finde_knoepfe(code, nur_klasse=None):
    ergebnis = []
    for m in re.finditer(r":ButtonControl\(", code):
        klammer = m.end() - 1
        ende = finde_klammer(code, klammer)
        if ende < 0:
            continue
        args = splitte_argumente(code[klammer + 1:ende])
        if len(args) < 3:
            continue
        w, wtext = rect_breite(args[1])
        if w is None:
            continue
        t = TEXT.match(args[2])
        if not t:
            continue
        zeile = code.count("\n", 0, m.start()) + 1
        ergebnis.append({
            "zeile": zeile,
            "start": klammer + 1,
            "ende": ende,
            "breite": w,
            "breite_text": wtext,
            "text": t.group(2),
        })
    return ergebnis


def pruefe_datei(datei, uebersetzung):
    code = datei.read_text(encoding="utf-8", errors="replace")
    fehler = []
    for k in finde_knoepfe(code):
        de = uebersetzung.get(k["text"], k["text"])
        b = breite(de)
        if b + RAND > k["breite"]:
            k["de"] = de
            k["textbreite"] = b
            fehler.append(k)
    return fehler


def main():
    uebersetzung = lade_uebersetzung()
    gesamt = 0
    for datei in sorted(SRC.rglob("*.lua")):
        for k in pruefe_datei(datei, uebersetzung):
            gesamt += 1
            print("%s:%d  Breite %.0f < Text %.0f  %r -> %r" % (
                datei.relative_to(WURZEL), k["zeile"], k["breite"], k["textbreite"], k["text"], k["de"]))
    print("%d zu schmale Knoepfe mit fester Breite." % gesamt)
    if "--ci" in sys.argv and gesamt:
        sys.exit(1)


if __name__ == "__main__":
    main()
