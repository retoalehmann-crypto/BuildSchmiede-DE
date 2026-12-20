#!/usr/bin/env python3
"""Sammelt Oberflaechentexte (String-Literale) in PoB-Lua-Dateien, die noch nicht
durch L() laufen (Issue #3).

Aufruf (aus dem Repository-Wurzelverzeichnis):
    python3 buildschmiede/tools/sammle_ui_texte.py src/Classes/ItemsTab.lua ...
    python3 buildschmiede/tools/sammle_ui_texte.py --datei            # sortierte Textliste
    python3 buildschmiede/tools/sammle_ui_texte.py --streng DATEI ... # Exit 1, wenn Texte offen sind
    ... --ausschluss LISTE   Texte, die nicht zu zaehlen sind (Datenwerte, Beispiele)

Ausgewertet werden Aufrufe bekannter Oberflaechenfunktionen. Gemeldet wird jedes
Argument, das aus genau einem String-Literal besteht. Aufrufe mit L("...") zaehlen
als uebersetzt. Die Spieldaten (src/Data/*.lua) sind bewusst nicht Teil der Pruefung:
Item- und Gem-Namen kommen von dort und werden ueber die Umschaltung auf Englisch
(separates Feature) behandelt.
"""
import re
import sys

# Funktion -> Indizes (ab 1) der Argumente, die sichtbarer Text sind.
# Andere String-Argumente sind Schriftarten (z. B. "FONTIN SC" in AddLine),
# Steuernamen (OpenPopup "save"/"edit"/"cancel") oder IDs.
UI_FUNKTIONEN = {
    "LabelControl": {3},
    "ButtonControl": {3},
    "CheckBoxControl": {3, 5},
    "SectionControl": {3},
    "EditBoxControl": {3},
    "AddLine": {2},
    "AddText": {1},
    "AddDescription": {1},
    "OpenPopup": {3},
    "OpenConfirmPopup": {1, 2, 3},
    "OpenMessagePopup": {1, 2},
    "add": {1},
    "DrawString": {6},      # DrawString(x, y, ausrichtung, groesse, schrift, text)
    "DrawStringWidth": {3}, # DrawStringWidth(groesse, schrift, text)
}

# Tabellenfelder in Formular- und Steuertabellen, z. B.
#   { type = "Label", label = "..." }  oder  NewSection(..., { label = "..." })
TABELLEN_FELDER = {"label"}

# Symbole und reine Formatierung ohne Uebersetzungsbedarf
IGNORIEREN = {
    "^7", "^7 ", "^9", "^8", "", " ", "...", "…", "+", "-", "x", "=", "?", "i",
    "<", ">", "|", ":", "/", "v", "^", "<<", ">>", "%", "#", "~", "*",
    "I", "II", "III", "IV",  # roemische Ziffern, z. B. als Knopfbeschriftung
}


def tokenize(text):
    """Liefert Tokens (art, wert, start, ende) fuer Strings, Bezeichner und Symbole."""
    toks = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "-" and text.startswith("--", i):
            m = re.match(r"--\[(=*)\[", text[i:])
            if m:
                ende = text.find("]" + m.group(1) + "]", i + len(m.group(0)))
                i = n if ende < 0 else ende + len(m.group(0))
            else:
                j = text.find("\n", i)
                i = n if j < 0 else j + 1
            continue
        if c == "[":
            m = re.match(r"\[(=*)\[", text[i:])
            if m:
                ende = text.find("]" + m.group(1) + "]", i + len(m.group(0)))
                if ende < 0:
                    raise SystemExit(f"nicht geschlossener Langstring bei Zeichen {i}")
                toks.append(("string", text[i + len(m.group(0)):ende], i, ende + len(m.group(0))))
                i = ende + len(m.group(0))
                continue
        if c in "\"'":
            j = i + 1
            while j < n and text[j] != c:
                j += 2 if text[j] == "\\" else 1
            roh = text[i + 1:j]
            toks.append(("string", dekodiere(roh, c), i, j + 1))
            i = j + 1
            continue
        if c.isalpha() or c == "_":
            j = i
            while j < n and (text[j].isalnum() or text[j] == "_"):
                j += 1
            toks.append(("id", text[i:j], i, j))
            i = j
            continue
        if not c.isspace():
            toks.append(("sym", c, i, i + 1))
        i += 1
    return toks


def dekodiere(roh, quote):
    def ers(m):
        c = m.group(1)
        return {"n": "\n", "t": "\t", "r": "\r"}.get(c, c)
    return re.sub(r"\\(.)", ers, roh)


def aufrufe(toks):
    """Liefert (funktion, [argument-tokenlisten]) fuer jeden Funktionsaufruf."""
    i = 0
    while i < len(toks):
        art, wert, _, _ = toks[i]
        if art == "id" and i + 1 < len(toks) and toks[i + 1][:2] == ("sym", "("):
            # Methodenaufruf "):X(" zaehlt als X
            j = i + 2
            tiefe = 1
            arg, args = [], []
            while j < len(toks) and tiefe:
                t = toks[j]
                if t[:2] == ("sym", "(") or t[:2] == ("sym", "{") or t[:2] == ("sym", "["):
                    tiefe += 1
                elif t[:2] == ("sym", ")") or t[:2] == ("sym", "}") or t[:2] == ("sym", "]"):
                    tiefe -= 1
                    if tiefe == 0:
                        break
                if tiefe == 1 and t[:2] == ("sym", ","):
                    args.append(arg)
                    arg = []
                else:
                    arg.append(t)
                j += 1
            if arg:
                args.append(arg)
            yield wert, args
            i += 1
            continue
        i += 1


def analyse(pfad):
    text = open(pfad, encoding="utf-8").read()
    zeilenstarts = [0]
    for m in re.finditer("\n", text):
        zeilenstarts.append(m.start() + 1)
    toks = tokenize(text)
    treffer = []
    for i in range(len(toks) - 2):
        if toks[i][0] == "id" and toks[i][1] in TABELLEN_FELDER \
                and toks[i + 1][:2] == ("sym", "=") and toks[i + 2][0] == "string":
            wert = toks[i + 2][1]
            if wert not in IGNORIEREN and re.search(r"[A-Za-zÄÖÜäöüß]", wert):
                _, _, pos, ende = toks[i + 2]
                zeile = max(n for n, s in enumerate(zeilenstarts, 1) if s <= pos)
                treffer.append((zeile, toks[i][1], 1, wert, pos, ende))
    for fn, args in aufrufe(toks):
        if fn not in UI_FUNKTIONEN:
            continue
        for k, a in enumerate(args):
            if k + 1 not in UI_FUNKTIONEN[fn]:
                continue
            if len(a) == 1 and a[0][0] == "string":
                wert = a[0][1]
                if wert in IGNORIEREN or not re.search(r"[A-Za-zÄÖÜäöüß]", wert):
                    continue
                _, _, pos, ende = a[0]
                zeile = max(n for n, s in enumerate(zeilenstarts, 1) if s <= pos)
                treffer.append((zeile, fn, k + 1, wert, pos, ende))
    return treffer


def main():
    dateien = [a for a in sys.argv[1:] if not a.startswith("--")]
    nur_datei = "--datei" in sys.argv
    streng = "--streng" in sys.argv
    ausschluss_pfad = None
    if "--ausschluss" in sys.argv:
        i = sys.argv.index("--ausschluss")
        ausschluss_pfad = sys.argv[i + 1]
        del sys.argv[i:i + 2]
    ausschluss = set()
    if ausschluss_pfad:
        ausschluss = {z for z in open(ausschluss_pfad, encoding="utf-8").read().split("\n") if z}
    if not dateien:
        print(__doc__)
        return 2
    gesamt = 0
    alle = set()
    for d in dateien:
        treffer = [t for t in analyse(d) if t[3] not in ausschluss]
        gesamt += len(treffer)
        if not nur_datei:
            print(f"== {d}: {len(treffer)} offene Oberflaechentexte")
            for zeile, fn, k, wert, _, _ in treffer:
                kurz = wert.replace("\n", "\\n")
                print(f"  {zeile:5d}  {fn:18s} #{k}  {kurz[:100]}")
        for _, _, _, wert, _, _ in treffer:
            alle.add(wert)
    if nur_datei:
        for wert in sorted(alle):
            print(wert.replace("\n", "\\n"))
    print(f"Gesamt: {gesamt} offen, {len(alle)} verschiedene Texte", file=sys.stderr)
    if streng and gesamt:
        print("FEHLER: Diese Dateien sind als uebersetzt markiert, es sind aber noch Texte offen.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
