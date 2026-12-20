#!/usr/bin/env python3
"""Regressionspruefung: Alle als uebersetzt markierten Dateien sind frei von
offenen Oberflaechentexten (Issue #3).

Aufruf (aus dem Repository-Wurzelverzeichnis):
    python3 buildschmiede/tools/pruefe_uebersetzung.py

Die Dateien stehen in buildschmiede/tools/uebersetzte_dateien.txt, Texte ohne
Uebersetzungsbedarf (Pfade, Schriftnamen, Beispiel-Gegenstaende) in
buildschmiede/tools/ui_ausschluss.txt. Rueckgabewert 0 = alles uebersetzt.
"""
import os
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
WURZEL = os.path.dirname(os.path.dirname(TOOLS))
sys.path.insert(0, TOOLS)
import sammle_ui_texte as sut  # noqa: E402


def lies_liste(name):
    with open(os.path.join(TOOLS, name), encoding="utf-8") as f:
        return [z for z in f.read().split("\n") if z and not z.startswith("#")]


def main():
    ausschluss = set(lies_liste("ui_ausschluss.txt"))
    fehler = 0
    dateien = lies_liste("uebersetzte_dateien.txt")
    for rel in dateien:
        treffer = [t for t in sut.analyse(os.path.join(WURZEL, rel)) if t[3] not in ausschluss]
        if treffer:
            fehler += len(treffer)
            for zeile, fn, k, wert, _, _ in treffer:
                print(f"OFFEN {rel}:{zeile}  {fn} #{k}  {wert[:80]!r}")
    if fehler:
        print(f"{fehler} offene Oberflaechentexte in {len(dateien)} als uebersetzt markierten Dateien.")
        return 1
    print(f"Alle {len(dateien)} als uebersetzt markierten Dateien sind vollstaendig uebersetzt.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
