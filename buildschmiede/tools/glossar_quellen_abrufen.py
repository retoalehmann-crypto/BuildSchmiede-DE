#!/usr/bin/env python3
"""Laedt offizielle deutsche PoE-Texte zur Nachpruefung von Begriffsuebersetzungen.

Die Texte werden nur zur Pruefung geladen und nach /tmp abgelegt. Sie gehoeren
Grinding Gear Games und werden weder ins Repository noch in die App uebernommen.
Der Abruf erfolgt mit eigener Kennung und 1,5 Sekunden Pause zwischen Anfragen.

Aufruf:
    python3 buildschmiede/tools/glossar_quellen_abrufen.py BEGRIFF [BEGRIFF ...]
    python3 buildschmiede/tools/glossar_quellen_abrufen.py Schlüsselfertigkeit Keystone
"""
import os
import re
import sys
import time
import urllib.parse
import urllib.request
from html.parser import HTMLParser

USER_AGENT = "BuildSchmiedeDE-Glossarpruefung/1.0"
ZIEL = "/tmp/buildschmiede_glossar"
PAUSE = 1.5


class TextSammler(HTMLParser):
    def __init__(self):
        super().__init__()
        self.teile = []
        self.skip = 0

    def handle_starttag(self, tag, attrs):
        if tag in ("script", "style"):
            self.skip += 1
        if tag in ("br", "p", "div", "li", "tr", "h1", "h2", "h3", "td"):
            self.teile.append("\n")

    def handle_endtag(self, tag):
        if tag in ("script", "style") and self.skip:
            self.skip -= 1

    def handle_data(self, data):
        if not self.skip:
            self.teile.append(data)

    def text(self):
        t = "".join(self.teile)
        t = re.sub(r"[ \t\r]+", " ", t)
        return re.sub(r"\n\s*\n+", "\n", t).strip()


def hole(url):
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=30) as r:
        roh = r.read().decode("utf-8", "replace")
    p = TextSammler()
    p.feed(roh)
    return p.text()


def main(begriffe):
    if not begriffe:
        print(__doc__)
        return 1
    os.makedirs(ZIEL, exist_ok=True)
    for b in begriffe:
        for quelle, url in (
            ("poedb", "https://poedb.tw/de/" + urllib.parse.quote(b.replace(" ", "_"))),
            ("patch", "https://de.pathofexile.com/search?query=" + urllib.parse.quote(b)),
        ):
            try:
                t = hole(url)
            except Exception as e:
                print(f"{b} ({quelle}): Fehler {e}")
                continue
            datei = os.path.join(ZIEL, f"{quelle}_{re.sub(r'[^A-Za-z0-9]+', '_', b)}.txt")
            with open(datei, "w", encoding="utf-8") as f:
                f.write(t)
            treffer = len(re.findall(re.escape(b), t))
            print(f"{b} ({quelle}): {treffer} Treffer in {len(t)} Zeichen -> {datei}")
            time.sleep(PAUSE)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
