#!/usr/bin/env python3
"""BuildSchmiede DE: Datenbasis fuer die Spielbegriffe (Englisch/Deutsch).

Quelle: offizielle GGG-Trade-API. Die deutsche Sprachfassung liegt unter
de.pathofexile.com, die englische unter www.pathofexile.com:

  /api/trade/data/static   Waehrungen, Fragmente, Essenzen, Karten, ...
  /api/trade/data/items    Basistypen (Gegenstaende), Gems, Maps, ...

Beide Listen sind je Kategorie in gleicher Reihenfolge sortiert; die deutsche
Fassung kann am Ende weniger Eintraege haben. Zugeordnet wird deshalb
1. bei static ueber die sprachunabhaengige id,
2. bei items ueber (Kategorie, Position).

Ergebnis: src/Data/BuildSchmiedeBegriffe.lua  (EN -> DE)
Nutzung:  python3 buildschmiede/tools/begriffe_erzeugen.py [--cache /tmp/begriffe]

GGG-Nutzungsregeln: ein Abruf je Datei pro Lauf, User-Agent mit Kontakt,
Antworten werden fuer Wiederholungen lokal zwischengespeichert.
"""
import argparse
import datetime
import json
import os
import sys
import time
import urllib.request

UA = "BuildSchmiedeDE/0.3 (Kontakt: buildschmiede-de@users.noreply.github.com)"
HOSTS = {"de": "de.pathofexile.com", "en": "www.pathofexile.com"}
QUELLEN = ("static", "items")
WURZEL = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ZIEL = os.path.join(WURZEL, "src", "Data", "BuildSchmiedeBegriffe.lua")
MAX_ALTER_STD = 24


def hole(datei, cache):
    pfad = os.path.join(cache, datei + ".json")
    if os.path.exists(pfad) and (time.time() - os.path.getmtime(pfad)) < MAX_ALTER_STD * 3600:
        return json.load(open(pfad, encoding="utf-8"))
    sprache, quelle = datei.split("_")
    url = f"https://{HOSTS[sprache]}/api/trade/data/{quelle}"
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    for versuch in range(3):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                daten = json.loads(r.read().decode("utf-8"))
            json.dump(daten, open(pfad, "w", encoding="utf-8"))
            time.sleep(3)  # Rate-Limit der Trade-API schonen
            return daten
        except Exception as e:  # noqa: BLE001
            print(f"Abruf {url} fehlgeschlagen ({versuch + 1}/3): {e}", flush=True)
            time.sleep(5 * (versuch + 1))
    if os.path.exists(pfad):
        print(f"nutze alten Zwischenspeicher {pfad}")
        return json.load(open(pfad, encoding="utf-8"))
    raise SystemExit(f"Quelle {url} nicht erreichbar")


def gueltig(en, de):
    if not en or not de or en == de:
        return False
    if len(en) < 3 or len(en) > 80 or "\n" in en + de or ";" in en + de:
        return False
    if any(c in en + de for c in "<>{}|%"):
        return False
    return True


def basen_zuordnen(en_typen, de_typen, anker=None):
    """Ordnet Basistypen zu (EN-Liste, DE-Liste).

    Gleich lange Listen: Zuordnung nach Position (Reihenfolge identisch).
    Kuerzere DE-Liste (neue Basen noch nicht uebersetzt): Needleman-Wunsch mit
    - 0 fuer ein Paar, das zum Unique-Basismapping passt oder nicht bekannt ist,
    - WIDERSPRUCH fuer ein Paar gegen das Mapping,
    - 1 pro ausgelassener (in DE fehlender) Basis,
    - kleiner Zuschlag fuer Paare abseits der Positionszuordnung, damit bei
      Gleichstand die Positionszuordnung gilt.
    Liefert Liste (EN-Typ, DE-Typ)."""
    if len(en_typen) == len(de_typen):
        return list(zip(en_typen, de_typen))
    anker = anker or {}
    n, m = len(en_typen), len(de_typen)
    WIDERSPRUCH, ZUSCHLAG = 2.0, 0.01
    versatz = (n - m) / 2.0

    def paar_kosten(i, j):
        k = ZUSCHLAG * abs((j - i) - versatz)
        a = en_typen[i]
        if a in anker:
            k += 0.0 if anker[a] == de_typen[j] else WIDERSPRUCH
        return k

    unendlich = float("inf")
    kosten = [[0.0] * (m + 1) for _ in range(n + 1)]
    for i in range(1, n + 1):
        kosten[i][0] = i
    for j in range(1, m + 1):
        kosten[0][j] = unendlich
    for i in range(1, n + 1):
        zeile, vor = kosten[i], kosten[i - 1]
        for j in range(1, m + 1):
            zeile[j] = min(vor[j - 1] + paar_kosten(i - 1, j - 1), vor[j] + 1)
    paare, i, j = [], n, m
    while i > 0:
        if j > 0 and kosten[i][j] == kosten[i - 1][j - 1] + paar_kosten(i - 1, j - 1):
            paare.append((en_typen[i - 1], de_typen[j - 1]))
            i -= 1
            j -= 1
        else:
            i -= 1
    paare.reverse()
    return paare


def sammle(begriffe, quelle, en, de):
    alt = begriffe.get(en)
    if alt is not None and alt != de:
        konflikte.add((en, alt, de))
        return
    begriffe[en] = de


konflikte = set()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--cache", default="/tmp/begriffe")
    p.add_argument("--ausgabe", default=ZIEL)
    p.add_argument("--trocken", action="store_true", help="nur zaehlen, nicht schreiben")
    a = p.parse_args()
    os.makedirs(a.cache, exist_ok=True)
    en_daten = {q: hole("en_" + q, a.cache) for q in QUELLEN}
    de_daten = {q: hole("de_" + q, a.cache) for q in QUELLEN}

    begriffe, zaehler = {}, {}
    # static: Zuordnung ueber id
    de_ids = {g["id"]: {e["id"]: e["text"] for e in g["entries"]} for g in de_daten["static"]["result"]}
    for gruppe in en_daten["static"]["result"]:
        for e in gruppe["entries"]:
            de = de_ids.get(gruppe["id"], {}).get(e["id"])
            if gueltig(e["text"], de):
                sammle(begriffe, gruppe["id"], e["text"], de)
                zaehler[gruppe["id"]] = zaehler.get(gruppe["id"], 0) + 1
    # items: Zuordnung der Uniques ueber ihre Reihenfolge (beide Sprachen
    # gleich sortiert, k-te Unique EN = k-te Unique DE). Daraus entsteht ein
    # Basismapping, das die Basistypen-Sequenz absichert (neue Basen fehlen in
    # der deutschen Fassung und verschieben die Positionen).
    from collections import defaultdict

    def ist_unique(e):
        return bool((e.get("flags") or {}).get("unique"))

    def typ(e):
        return e.get("type") or e.get("text")

    de_kat = {g["id"]: g["entries"] for g in de_daten["items"]["result"]}
    # Monster (Kreaturen): deutsche Fassung anders sortiert (Artikel vorn),
    # eine Positionszuordnung waere falsch. Tiere/Bosse fuer die Anzeige
    # unbedeutend, daher uebersprungen.
    AUSSCHLUSS = {"monster"}
    for gruppe in en_daten["items"]["result"]:
        if gruppe["id"] in AUSSCHLUSS:
            continue
        de_liste = de_kat.get(gruppe["id"], [])
        en_uniques = [e for e in gruppe["entries"] if ist_unique(e)]
        de_uniques = [e for e in de_liste if ist_unique(e)]
        if len(en_uniques) != len(de_uniques):
            print(f"  {gruppe['id']}: {len(en_uniques)} vs {len(de_uniques)} Uniques, ueberspringe Namen")
            en_uniques = de_uniques = []
        anker_de = defaultdict(set)
        for e, d in zip(en_uniques, de_uniques):
            if typ(e) and typ(d):
                anker_de[typ(e)].add(typ(d))
        anker = {k: next(iter(v)) for k, v in anker_de.items() if len(v) == 1}
        en_basen = [typ(e) for e in gruppe["entries"] if not ist_unique(e)]
        de_basen = [typ(e) for e in de_liste if not ist_unique(e)]
        if len(en_basen) != len(de_basen) and not en_uniques:
            print(f"  {gruppe['id']}: {len(en_basen)} vs {len(de_basen)} Basistypen ohne Anker, ueberspringe")
            en_basen = de_basen = []
        basis = {}
        for en, de in basen_zuordnen(en_basen, de_basen, anker):
            if basis.setdefault(en, de) != de:
                konflikte.add((en, basis[en], de))
                continue
            if gueltig(en, de):
                sammle(begriffe, "items." + gruppe["id"], en, de)
                zaehler[gruppe["id"]] = zaehler.get(gruppe["id"], 0) + 1
        for e, d in zip(en_uniques, de_uniques):
            if not e.get("name") or not gueltig(e["name"], d.get("name")):
                continue
            erwartet = basis.get(typ(e))
            if erwartet is not None and erwartet != typ(d):
                print(f"  Basis passt nicht: {e['name']} ({typ(e)} -> {erwartet}, Unique: {typ(d)})")
                continue
            sammle(begriffe, "uniques." + gruppe["id"], e["name"], d["name"])
            zaehler["uniques"] = zaehler.get("uniques", 0) + 1

    for k, alt, de in sorted(konflikte)[:20]:
        print("Konflikt:", repr(k), alt, "vs", de)
    for k in {c[0] for c in konflikte}:
        begriffe.pop(k, None)
    for k in sorted(zaehler):
        print(f"  {k}: {zaehler[k]}")
    print(f"insgesamt {len(begriffe)} Begriffe")
    if a.trocken:
        return

    stand = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")
    zeilen = [
        "-- BuildSchmiede DE: Spielbegriffe Englisch -> Deutsch",
        "-- Automatisch erzeugt von buildschmiede/tools/begriffe_erzeugen.py. Nicht von Hand bearbeiten.",
        "-- Quelle: GGG-Trade-API /api/trade/data/static und /api/trade/data/items,",
        "-- deutsche Fassung de.pathofexile.com, englische Fassung www.pathofexile.com.",
        f"-- Stand: {stand}",
        "return {",
        f'\tstand = "{stand}",',
        f"\tanzahl = {len(begriffe)},",
        "\tbegriffe = {",
    ]
    for en in sorted(begriffe):
        zeilen.append(f'\t\t["{en}"] = "{begriffe[en]}",')
    zeilen += ["\t},", "}", ""]
    open(a.ausgabe, "w", encoding="utf-8", newline="\n").write("\n".join(zeilen))
    print("geschrieben:", a.ausgabe)


if __name__ == "__main__":
    sys.exit(main())
