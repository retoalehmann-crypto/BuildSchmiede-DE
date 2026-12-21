#!/usr/bin/env python3
"""BuildSchmiede DE: fehlende de.csv-Eintraege per LLM voruebersetzen.

Aufruf (aus dem Repository-Wurzelverzeichnis):
  python3 buildschmiede/tools/uebersetze_fehlende.py --texte /tmp/fehlend.json \
      [--pilot 30] [--schreiben]

Liest die Liste fehlender Schluessel (JSON-Array), uebersetzt sie in Batches
mit dem eingebauten LLM (Modell gpt-6-luna) unter Verwendung von
uebersetzungen/glossar.csv und bereits uebersetzten de.csv-Zeilen als
Stilbeispiel. Ergebnisse landen in /tmp/uebersetzt_llm.json. Mit --schreiben
werden nur Eintraege angehaengt, die die Qualitaetspruefung bestehen.
"""
import argparse
import json
import os
import re
import sys
from concurrent.futures import ThreadPoolExecutor

from openai import OpenAI

MODELL = "gpt-6-luna"
WURZEL = os.getcwd()
PLATZHALTER = re.compile(r"\{[^{}]*\}")


def maskiere(text):
    teile = []

    def ersetze(m):
        teile.append(m.group(0))
        return "[[%d]]" % (len(teile) - 1)
    return PLATZHALTER.sub(ersetze, text), teile


def demaskiere(text, teile):
    if teile is None:
        return text
    for i, p in enumerate(teile):
        text = text.replace("[[%d]]" % i, p).replace("[[ %d ]]" % i, p).replace("[[%d ]]" % i, p).replace("[[ %d]]" % i, p)
    return text


def nur_platzhalter(text):
    return not re.sub(r"\{[^{}]*\}", "", text).strip(" x")

SYSTEM = """Du uebersetzt die Oberflaeche von "BuildSchmiede DE", einer deutschen
Version des Build-Planers Path of Building fuer das Spiel Path of Exile.

Regeln:
- Zielgruppe: deutschsprachige Spieler, duze sie (wie im Spiel und auf poe.de).
- Kennwerte und Knopfbeschriftungen so kurz wie moeglich halten (sie stehen in
  schmalen Spalten der Schrift Fontin). Kein Punkt am Ende von Kennwerten.
- Terminologie strikt nach dem Glossar. Unbekannte Begriffe wie im Spiel
  uebersetzen (poedb.de / de.pathofexile.com als Vorbild).
- Eigennamen (Uniques, Fertigkeiten, Bosse, Marken wie PoB, Maxroll) bleiben
  unveraendert. Fertigkeitsnamen uebersetzen wie im deutschen Client.
- Platzhalter (%s, %d, %%, \\n, {0}, <br>) und Farbcodes (^7, ^xRRGGBB) exakt
  beibehalten. Keine Semikolons (Zeichen ';') in der Uebersetzung.
- Abkuerzungen wie DPS, ES, AoE, Min/Max bleiben, wenn im Spiel gebraeuchlich.
- Antwort ausschliesslich als JSON."""

SCHEMA = {
    "type": "object",
    "properties": {
        "eintraege": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {"id": {"type": "integer"}, "de": {"type": "string"}},
                "required": ["id", "de"],
                "additionalProperties": False,
            },
        }
    },
    "required": ["eintraege"],
    "additionalProperties": False,
}


def glossar_werte():
    return {z.split(";")[1] for z in open(os.path.join(WURZEL, "uebersetzungen/glossar.csv"), encoding="utf-8").read().split("\n")
            if z and not z.startswith("#") and ";" in z and len(z.split(";")) >= 2}


def glossar():
    zeilen = []
    for z in open(os.path.join(WURZEL, "uebersetzungen/glossar.csv"), encoding="utf-8").read().split("\n"):
        if not z or z.startswith("#") or ";" not in z or z.startswith("en;"):
            continue
        teile = z.split(";")
        if len(teile) >= 2:
            zeilen.append(f"{teile[0]} = {teile[1]}")
    return "\n".join(zeilen)


def stilbeispiele(n=60):
    kurz, lang = [], []
    for z in open(os.path.join(WURZEL, "uebersetzungen/de.csv"), encoding="utf-8").read().split("\n"):
        if not z or z.startswith("#") or ";" not in z:
            continue
        k, v = z.split(";", 1)
        if not v:
            continue
        (kurz if len(k) < 20 else lang).append(f"{k} => {v}")
    import random
    random.seed(1)
    return "\n".join(random.sample(kurz, min(n, len(kurz))) + random.sample(lang, 15))


def uebersetze(client, gloss, stil, batch, start, kurz=None):
    masken = [maskiere(t) for t in batch]
    liste = "\n".join(f"{start + i}: {m[0]}" for i, m in enumerate(masken))
    hinweis = ""
    if kurz:
        hinweis = ("\n\nWICHTIG: Die Kennwerte stehen in schmalen Spalten. Uebersetze "
                   "sehr knapp, hoechstens so viele Zeichen wie der englische Text plus 6. "
                   "Kuerze mit gebraeuchlichen Formen (z. B. 'Avoid Fire Chance' -> "
                   "'Feuer vermeiden', 'Added Max' -> 'Max zugefuegt'). "
                   "Bisherige Vorschlaege waren zu lang: " + "; ".join(kurz))
    if any(m[1] for m in masken):
        hinweis += ("\n\nAusdruecke wie [[0]] oder [[1]] sind Platzhalter fuer Spielwerte. "
                    "Uebernehmen Sie sie unveraendert und in derselben Reihenfolge. "
                    "Uebersetzen Sie nur den Text drumherum (z. B. ' to ' -> ' bis ', "
                    "'x ' -> 'x ' mit Malzeichen, 's' bleibt 's', 'sec' -> 'Sek.').")
    resp = client.chat.completions.create(
        model=MODELL,
        messages=[
            {"role": "system", "content": SYSTEM + hinweis + "\n\nGlossar:\n" + gloss + "\n\nSo klingt die bestehende Uebersetzung:\n" + stil},
            {"role": "user", "content": "Uebersetze alle Eintraege:\n" + liste},
        ],
        max_completion_tokens=6000,
        extra_body={"reasoning": {"effort": "low"}},
        response_format={"type": "json_schema", "json_schema": {"name": "uebersetzung", "strict": True, "schema": SCHEMA}},
    )
    if not resp.choices or resp.choices[0].message.content is None:
        raise RuntimeError("leere Antwort " + str(getattr(resp, "model_extra", None))[:300] + " finish=" + str(resp.choices[0].finish_reason if resp.choices else None))
    daten = json.loads(resp.choices[0].message.content)
    erg = {}
    for e in daten["eintraege"]:
        i = e["id"] - start
        if 0 <= i < len(batch):
            erg[batch[i]] = demaskiere(e["de"].strip(), masken[i][1])
    for t in batch:
        erg.setdefault(t, None)
    return erg


def pruefe(en, de):
    """Liefert einen Fehlergrund oder None."""
    if not de:
        return "leer"
    if ";" in de:
        return "Semikolon"
    if en.count("\\n") != de.count("\\n"):
        return "Zeilenumbrueche"
    if sorted(re.findall(r"%[sd%\d.]", en)) != sorted(re.findall(r"%[sd%\d.]", de)):
        return "Platzhalter"
    if PLATZHALTER.findall(en) != PLATZHALTER.findall(de):
        return "Platzhalter"
    fe = re.match(r"^(%s*\^x%x{6})", en)
    fd = re.match(r"^(%s*\^x%x{6})", de)
    if bool(fe) != bool(fd):
        return "Farbcode"
    en_kurz, de_kurz = PLATZHALTER.sub("", en).strip(), PLATZHALTER.sub("", de).strip()
    if de not in glossar_werte() and (len(de_kurz) > max(10, len(en_kurz) + 6) if len(en_kurz) <= 22 else len(de_kurz) > int(len(en_kurz) * 1.6)):
        return "zu lang"
    return None


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--texte", default="/tmp/fehlend.json")
    p.add_argument("--ausgabe", default="/tmp/uebersetzt_llm.json")
    p.add_argument("--pilot", type=int, default=0)
    p.add_argument("--schreiben", action="store_true")
    a = p.parse_args()

    texte = json.load(open(a.texte, encoding="utf-8"))
    if a.pilot:
        texte = texte[: a.pilot]
    texte = [t for t in texte if not nur_platzhalter(t)]
    print(f"{len(texte)} Texte mit uebersetzbarem Anteil", flush=True)
    vorhanden = {}
    if os.path.exists(a.ausgabe):
        vorhanden = json.load(open(a.ausgabe, encoding="utf-8"))
    offen = [t for t in texte if not vorhanden.get(t)]
    gloss, stil = glossar(), stilbeispiele()
    client = OpenAI()
    batche = [offen[i:i + 30] for i in range(0, len(offen), 30)]
    print(f"{len(texte)} Texte, {len(offen)} offen, {len(batche)} Batches", flush=True)
    with ThreadPoolExecutor(max_workers=4) as ex:
        futures = [ex.submit(uebersetzte_sicher, client, gloss, stil, b, texte.index(b[0])) for b in batche]
        for f in futures:
            vorhanden.update(f.result())
    # Runde 2: zu lange Uebersetzungen kuerzen
    lang = [t for t in texte if pruefe(t, vorhanden.get(t)) == "zu lang"]
    if lang:
        print(f"Runde 2 fuer {len(lang)} zu lange Texte", flush=True)
        batche2 = [lang[i:i + 25] for i in range(0, len(lang), 25)]
        with ThreadPoolExecutor(max_workers=4) as ex:
            fs = [ex.submit(uebersetzte_sicher, client, gloss, stil, b, texte.index(b[0]),
                            [vorhanden.get(x) for x in b]) for b in batche2]
            for f in fs:
                for t, d in f.result().items():
                    if d:
                        vorhanden[t] = d
    json.dump(vorhanden, open(a.ausgabe, "w"), ensure_ascii=False, indent=1)

    gut, schlecht = {}, {}
    for t in texte:
        r = pruefe(t, vorhanden.get(t))
        if r:
            schlecht[t] = r
        else:
            gut[t] = vorhanden[t]
    print(f"gut: {len(gut)}, abgelehnt: {len(schlecht)}", flush=True)
    from collections import Counter
    print(Counter(schlecht.values()))
    for t, r in list(schlecht.items())[:10]:
        print("  -", r, repr(t), "=>", repr(vorhanden.get(t)))
    if a.pilot:
        for t, d in list(gut.items())[:40]:
            print(f"{t}  =>  {d}")
    if a.schreiben and gut:
        with open(os.path.join(WURZEL, "uebersetzungen/de.csv"), "a", encoding="utf-8") as f:
            if not open(os.path.join(WURZEL, "uebersetzungen/de.csv"), encoding="utf-8").read().endswith("\n"):
                f.write("\n")
            for t, d in gut.items():
                f.write(f"{t.replace(chr(10), chr(92) + 'n')};{d.replace(chr(10), chr(92) + 'n')}\n")
        print(f"{len(gut)} Eintraege angehaengt")


def uebersetzte_sicher(client, gloss, stil, batch, start, kurz=None):
    for versuch in range(3):
        try:
            r = uebersetze(client, gloss, stil, batch, start, kurz)
            if sum(1 for v in r.values() if v) >= len(batch) * 0.8:
                return r
        except Exception as e:  # noqa: BLE001
            print("Fehler:", str(e)[:200], flush=True)
    return {t: None for t in batch}


if __name__ == "__main__":
    main()
