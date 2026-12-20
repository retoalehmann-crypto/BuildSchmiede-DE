#!/usr/bin/env python3
"""Setzt Oberflaechentexte automatisch unter L() (Issue #3).

Findet mit sammle_ui_texte.py alle String-Literale in Aufrufen von
Oberflaechenfunktionen, die noch nicht durch L() laufen, und ersetzt sie
durch L("...") bzw. L([[ ... ]]). Die Ersetzung aendert nur das jeweilige
String-Literal; Zeilenumbrueche und Einrueckung bleiben unveraendert.

Aufruf (aus dem Repository-Wurzelverzeichnis):
    python3 buildschmiede/tools/setze_L.py DATEI ... [--ausschluss LISTE] [--probe]

    --ausschluss LISTE   Datei mit Texten (eine pro Zeile, \\n als zwei Zeichen),
                         die nicht ersetzt werden (Datenwerte, Pfade, Steuernamen)
    --probe              nur anzeigen, was ersetzt wuerde

Ausgabe: alle ersetzten Texte auf stdout (eine pro Zeile, \\n als zwei Zeichen)
als Vorlage fuer uebersetzungen/de.csv.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sammle_ui_texte as sut  # noqa: E402


def lies_ausschluss(pfad):
    if not pfad:
        return set()
    return {z for z in open(pfad, encoding="utf-8").read().split("\n") if z}


def bearbeite(pfad, ausschluss, probe):
    text = open(pfad, encoding="utf-8").read()
    treffer = [t for t in sut.analyse(pfad) if t[3] not in ausschluss]
    # von hinten ersetzen, damit Positionen gueltig bleiben
    treffer.sort(key=lambda t: t[4], reverse=True)
    letzte = None
    ersetzt = []
    for zeile, fn, k, wert, start, ende in treffer:
        if letzte is not None and ende > letzte:
            raise SystemExit(f"{pfad}:{zeile}: ueberlappende Ersetzung, bitte von Hand pruefen")
        letzte = start
        original = text[start:ende]
        text = text[:start] + "L(" + original + ")" + text[ende:]
        ersetzt.append(wert)
    if not probe:
        open(pfad, "w", encoding="utf-8").write(text)
    return ersetzt


def main():
    argv = sys.argv[1:]
    ausschluss_pfad = None
    probe = "--probe" in argv
    if "--ausschluss" in argv:
        i = argv.index("--ausschluss")
        ausschluss_pfad = argv[i + 1]
        del argv[i:i + 2]
    dateien = [a for a in argv if not a.startswith("--")]
    if not dateien:
        print(__doc__)
        return 2
    ausschluss = lies_ausschluss(ausschluss_pfad)
    gesamt = 0
    alle = set()
    for d in dateien:
        ersetzt = bearbeite(d, ausschluss, probe)
        gesamt += len(ersetzt)
        alle.update(ersetzt)
        print(f"# {d}: {len(ersetzt)} Texte unter L() gesetzt", file=sys.stderr)
    for wert in sorted(alle):
        print(wert.replace("\n", "\\n"))
    print(f"# Gesamt: {gesamt} Ersetzungen, {len(alle)} verschiedene Texte", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
