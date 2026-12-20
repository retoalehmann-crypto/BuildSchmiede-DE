#!/usr/bin/env python3
"""Prueft uebersetzungen/glossar.csv und die Uebersetzungen in uebersetzungen/de.csv.

Aufruf (aus dem Repository-Wurzelverzeichnis):
    python3 buildschmiede/tools/pruefe_glossar.py

Geprueft wird:
  1. Format: Kopfzeile, fuenf Spalten je Zeile, keine Doppelungen
  2. Quelle ist eine der erlaubten Werte, Zeilen mit Quelle PoE-DE haben einen Beleg
  3. de.csv enthaelt keine gesperrten Begriffe (frueher falsche Uebersetzungen)

Rueckgabewert 0 = alles in Ordnung, 1 = Fehler gefunden.
"""
import csv
import os
import re
import sys

WURZEL = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GLOSSAR = os.path.join(WURZEL, "uebersetzungen", "glossar.csv")
UEBERSETZUNGEN = os.path.join(WURZEL, "uebersetzungen", "de.csv")

KOPFZEILE = ["en", "de", "quelle", "beleg", "hinweis"]
QUELLEN = {"PoE-DE", "Community", "BuildSchmiede"}

# Begriffe, die gegen den deutschen Client geprueft und verworfen wurden (Issue #7)
GESPERRT = {
    "Schlüsselstein": "Keystone heißt Schlüsselfertigkeit",
    "Fertigkeitsedelstein": "Skill Gem heißt Fertigkeitsgem",
    "Unterstützungsedelstein": "Support Gem heißt Unterstützungsgem",
    "Ausweichwertung": "Evasion Rating heißt Ausweichwert",
    "Bemerkenswert": "Notable heißt Bedeutende Fertigkeit",
    "Zeitloses Juwel": "Timeless Jewel heißt Immerwährendes Juwel",
}


def lies_csv(pfad):
    zeilen = []
    with open(pfad, encoding="utf-8") as f:
        for nr, zeile in enumerate(f, 1):
            zeile = zeile.rstrip("\r\n")
            if not zeile.strip() or zeile.lstrip().startswith("#"):
                continue
            zeilen.append((nr, zeile.split(";")))
    return zeilen


def ohne_farbcodes(text):
    return re.sub(r"\^[0-9a-z]", "", text)


def pruefe():
    fehler = []
    warnungen = []
    zeilen = lies_csv(GLOSSAR)

    erwartet = ";".join(KOPFZEILE)
    if not zeilen or zeilen[0][1] != KOPFZEILE:
        fehler.append("glossar.csv: Kopfzeile muss '" + erwartet + "' sein")
    zeilen = zeilen[1:]

    gespiegelt = {}
    gespiegelt_de = {}
    for nr, felder in zeilen:
        if len(felder) != len(KOPFZEILE):
            fehler.append(f"glossar.csv Zeile {nr}: {len(felder)} statt {len(KOPFZEILE)} Spalten")
            continue
        en, de, quelle, beleg, _ = felder
        if not en or not de:
            fehler.append(f"glossar.csv Zeile {nr}: englischer oder deutscher Begriff fehlt")
        if quelle not in QUELLEN:
            fehler.append(f"glossar.csv Zeile {nr}: Quelle '{quelle}' ist nicht erlaubt")
        if quelle == "PoE-DE" and not beleg.strip():
            fehler.append(f"glossar.csv Zeile {nr}: Quelle PoE-DE braucht einen Beleg")
        if en in gespiegelt:
            fehler.append(f"glossar.csv Zeile {nr}: '{en}' ist doppelt (Zeile {gespiegelt[en]})")
        if de in gespiegelt_de:
            fehler.append(f"glossar.csv Zeile {nr}: '{de}' ist doppelt (Zeile {gespiegelt_de[de]})")
        gespiegelt[en] = nr
        gespiegelt_de[de] = nr

    if os.path.exists(UEBERSETZUNGEN):
        for nr, felder in lies_csv(UEBERSETZUNGEN):
            if len(felder) < 2:
                fehler.append(f"de.csv Zeile {nr}: zweite Spalte fehlt")
                continue
            wert = ohne_farbcodes(felder[1])
            for begriff, grund in GESPERRT.items():
                if re.search(r"(?<!\w)" + re.escape(begriff) + r"(?!\w)", wert):
                    fehler.append(f"de.csv Zeile {nr}: '{begriff}' gefunden, {grund}")
            for en, de, _, _, _ in [z for _, z in zeilen if len(z) == len(KOPFZEILE)]:
                if felder[0] == en and wert != de:
                    warnungen.append(f"de.csv Zeile {nr}: '{en}' ist als '{wert}' uebersetzt, Glossar sagt '{de}'")

    for w in warnungen:
        print("WARNUNG: " + w)
    for f in fehler:
        print("FEHLER: " + f)
    print(f"glossar.csv: {len(zeilen)} Begriffe, {len(fehler)} Fehler, {len(warnungen)} Warnungen")
    return 0 if not fehler else 1


if __name__ == "__main__":
    sys.exit(pruefe())
