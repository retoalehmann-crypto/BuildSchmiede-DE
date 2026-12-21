SimpleGraphic.dll mit Umlauten (BuildSchmiede DE)

Ausgangspunkt
  Fork:    https://github.com/retoalehmann-crypto/BuildSchmiede-SimpleGraphic
  Branch:  buildschmiede-latin1
  Basis:   Upstream PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic, Tag v2.5.6
  Patch:   engine/render/r_font.cpp - 256 statt 128 Glyphen pro Schrift,
           d. h. Latin-1 (Umlaute, Akzente) statt nur ASCII.

Schriften (runtime/SimpleGraphic/Fonts)
  Neu gebacken mit buildschmiede/tools/fonts_erzeugen.py (256 Zeichen,
  Groessen 10-64, Format wie PathOfBuilding-FontGenerator).
  Ausgangsschriften: Liberation Sans / Liberation Sans Bold (SIL OFL),
  Fontin / Fontin Italic / Fontin SmallCaps (Jos Buivenga, exljbris,
  frei fuer privaten und kommerziellen Gebrauch, nicht weiterverteilen -
  siehe lizenzen/Fontin-LIZENZ.txt), Bitstream Vera Sans Mono (Vera-Lizenz).
  Die TTF-Dateien selbst liegen NICHT im Repository, nur die gebackenen Atlanten
  (wie im Original-PoB). Fuer "Fontin SmallCaps Italic" gibt es kein eigenes
  Fontin-SmallCaps-Kursiv; es wird das kursive Fontin verwendet.

Beim Mergen von PoB-Updates
  Bringt ein Update eine neue SimpleGraphic.dll oder neue Schriften mit, muss
  der Patch im Fork auf die neue Version uebertragen und neu gebaut werden,
  sonst erscheinen Umlaute wieder als [U+00FC].
