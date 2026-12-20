#!/usr/bin/env python3
"""BuildSchmiede DE - Extraktion uebersetzbarer Textbausteine aus dem PoB-Quellcode.

PoB hat keine Uebersetzungsschicht: Alle Texte stehen als Literale direkt im
Lua-Code (rund 50.000 Zeilen in src/). Dieses Werkzeug liest den Code mit einem
kleinen Lua-Tokenizer (erkennt Kommentare, Kurz- und Langstrings, Escapes) und
filtert daraus die Textbausteine heraus, die im Spiel sichtbar sind.

Ausgaben:
  strings_roh.csv      alle gefundenen Textbausteine mit Datei und Zeile
  strings_nach_haeufigkeit.csv   eindeutige Texte, nach Vorkommen sortiert
  statistik_nach_ordner.csv      Anzahl Kandidaten je Unterordner

Aufruf:
  python3 tools/extrahiere_texte.py <pob_src>/src <ausgabeordner>
"""

import csv
import os
import re
import sys
from collections import Counter, defaultdict

LANGSTRING = re.compile(r"^\[(=*)\[")
FILE_ENDUNG = re.compile(r"\.(png|jpe?g|webp|gif|tga|dds|xml|txt|json|lua|wav|ogg|mp3|zip)$", re.I)
PFAD_ANFANG = re.compile(r"^(\.\.?/|/|Assets/|Data/|Classes/|Modules/|TreeData/|SimpleGraphic)")
NUR_SYMBOL = re.compile(r"^[\s\W\d_%$#<>{}\[\]():;,./|+*=\-\\'\"^~]*$")
FORMAT_NUR = re.compile(r"^[%a-zA-Z ]*%[sdqf%.]+[%sdqf%. ]*$")
FARBE = re.compile(r"^#?[0-9A-Fa-f]{6,8}$")
WORTE = re.compile(r"[A-Za-zÄÖÜäöüßÀ-ÿ]{2,}")

# Generierte Spiel-/Handelsdaten: Diese Texte werden spaeter aus den offiziellen
# GGG-Sprachdateien bzw. API-Daten uebersetzt, nicht aus dem Code.
DATEN_ORDNER = ("Data", "TreeData", "Export")
KONTROLL_NAME = re.compile(
    r"(Control$|Anchor$|^(TOP|BOTTOM|LEFT|RIGHT|CENTER|MIDDLE|SCREEN|UPPER|LOWER)"
    r"|^[A-Z_]+$|^[a-z_]+$|^[a-z]+[A-Z])")

# Einordnung nach Uebersetzungsrelevanz
ANZEIGE_DATEIEN = ("Modules/ConfigOptions.lua", "Modules/BuildDisplayStats.lua",
                   "Modules/CalcSections.lua")
PARSER_MUSTER = re.compile(r"(Modules/(ModParser|Calc)|Classes/Item\.lua|Data\.lua)")


def kategorie(rel: str) -> str:
    rel = rel.replace(os.sep, "/")
    if rel in ANZEIGE_DATEIEN:
        return "B-anzeige"
    if PARSER_MUSTER.search(rel):
        return "C-parser"
    if rel.startswith("Classes/") or rel in ("Launch.lua", "Main.lua", "help.txt") \
            or rel.startswith("Modules/Main"):
        return "A-ui"
    return "D-sonstiges"


def tokenize_strings(source: str):
    """Liefert (text, zeile) fuer jedes String-Literal im Lua-Code."""
    i, n, line = 0, len(source), 1
    while i < n:
        c = source[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        # Kommentare
        if source.startswith("--", i):
            m = LANGSTRING.match(source, i + 2)
            if m:
                eq = m.group(1)
                ende = source.find("]" + eq + "]", m.end())
                ende = n if ende < 0 else ende
                line += source.count("\n", i, ende)
                i = ende + len(eq) + 2
                continue
            nl = source.find("\n", i)
            i = n if nl < 0 else nl
            continue
        # Langstrings
        if c == "[" and LANGSTRING.match(source, i):
            m = LANGSTRING.match(source, i)
            eq = m.group(1)
            schluss = "]" + eq + "]"
            ende = source.find(schluss, m.end())
            if ende >= 0:
                text = source[m.end():ende]
                yield text, line
                line += text.count("\n")
                i = ende + len(schluss)
                continue
        if c in "'\"":
            quote = c
            start_line = line
            j = i + 1
            buf = []
            while j < n:
                ch = source[j]
                if ch == "\\" and j + 1 < n:
                    buf.append(source[j + 1])
                    if source[j + 1] == "\n":
                        line += 1
                    j += 2
                    continue
                if ch == quote:
                    break
                if ch == "\n":  # ungueltiger, ungeschlossener String
                    break
                buf.append(ch)
                j += 1
            if j < n and source[j] == quote:
                yield "".join(buf), start_line
                i = j + 1
                continue
        i += 1


def ist_kandidat(text: str) -> bool:
    if len(text.strip()) < 2 or len(text) > 600:
        return False
    if NUR_SYMBOL.match(text):
        return False
    if FORMAT_NUR.match(text) and len(text.split()) <= 2:
        return False
    if FARBE.match(text) or PFAD_ANFANG.match(text) or FILE_ENDUNG.search(text):
        return False
    if text.startswith("http://") or text.startswith("https://"):
        return False
    if not WORTE.search(text):
        return False
    # Schnittstellen-Schluessel, Lua-Muster, Pfade mit Schraegstrichen ohne Leerzeichen
    if "/" in text and " " not in text and not text.startswith("In '") and " and " not in text:
        return False
    if re.match(r"^[\w.]+$", text) and text.lower() == text and "_" in text:
        return False
    # Bezeichner wie UI-Klassennamen (LabelControl) oder Konstanten (TOPLEFT)
    if KONTROLL_NAME.search(text):
        return False
    # Einzelwort ohne Satzzeichen: nur UI-Begriffe mit genau einem Grossbuchstaben
    kern = text.lstrip("^0123456789 ")
    if " " not in kern and not re.search(r"[.,:!?;)]", kern):
        if not (kern[:1].isupper() and sum(ch.isupper() for ch in kern) == 1):
            return False
    return True


def main(src_dir: str, out_dir: str):
    os.makedirs(out_dir, exist_ok=True)
    zeilen = []
    for wurzel, unterordner, dateien in os.walk(src_dir):
        if any(teil in wurzel for teil in (os.sep + ".git", "Fonts")):
            continue
        if os.path.relpath(wurzel, src_dir).split(os.sep)[0] in DATEN_ORDNER:
            unterordner[:] = []
            continue
        for datei in dateien:
            if not datei.endswith(".lua"):
                continue
            pfad = os.path.join(wurzel, datei)
            rel = os.path.relpath(pfad, src_dir)
            try:
                with open(pfad, encoding="utf-8", errors="replace") as fh:
                    quelle = fh.read()
            except OSError:
                continue
            for text, line in tokenize_strings(quelle):
                if ist_kandidat(text):
                    zeilen.append((rel, line, text))

    with open(os.path.join(out_dir, "strings_roh.csv"), "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, delimiter=";")
        w.writerow(["kategorie", "datei", "zeile", "text"])
        w.writerows(sorted((kategorie(rel), rel, line, text) for rel, line, text in zeilen))

    anzahl = Counter(t for _, _, t in zeilen)
    kat_anzahl = Counter(kategorie(rel) for rel, _, _ in zeilen)
    kat_eindeutig = Counter({t: 1 for rel, _, t in zeilen}.keys() and
                            Counter({k: len({t for r, _, t in zeilen if kategorie(r) == k}) for k in kat_anzahl}))
    with open(os.path.join(out_dir, "strings_nach_haeufigkeit.csv"), "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, delimiter=";")
        w.writerow(["vorkommen", "text"])
        for text, k in anzahl.most_common():
            w.writerow([k, text])

    pro_ordner = defaultdict(int)
    for rel, _, _ in zeilen:
        teile = rel.split(os.sep)
        pro_ordner[teile[0] if len(teile) == 1 else os.sep.join(teile[:2 if teile[0] in ("Classes", "Modules", "Data", "Export", "TreeData") else 1])] += 1
    with open(os.path.join(out_dir, "statistik_nach_ordner.csv"), "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh, delimiter=";")
        w.writerow(["ordner", "kandidaten"])
        for ordner, k in sorted(pro_ordner.items(), key=lambda x: -x[1]):
            w.writerow([ordner, k])

    eindeutig = len(anzahl)
    print(f"Textbausteine gesamt: {len(zeilen):,}".replace(",", "."))
    print(f"eindeutig: {eindeutig:,}".replace(",", "."))
    for k, v in sorted(kat_anzahl.items()):
        print(f"  Kategorie {k}: {v:,} Treffer, {kat_eindeutig[k]:,} eindeutig".replace(",", "."))
    for ordner, k in sorted(pro_ordner.items(), key=lambda x: -x[1])[:12]:
        print(f"  {k:6d}  {ordner}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(1)
    main(sys.argv[1], sys.argv[2])
