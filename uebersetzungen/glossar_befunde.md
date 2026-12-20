# Glossar-Prüfung vom 20.12.2026 (Issue #7)

Geprüft wurden alle Startbegriffe aus `uebersetzungen/glossar.csv` gegen deutsche Texte aus dem Spiel. Dazu kamen Begriffe, die in der PoB-Oberfläche schon übersetzt sind (z. B. Stufe) oder dafür gebraucht werden (z. B. Liga).

## Quellen

| Quelle | Was | Warum geeignet |
| --- | --- | --- |
| poedb.tw/de/<Begriff> | 33 Seiten: Passivknoten, Modifikationen, Item-Tags, Menübezeichnungen | Die deutschen Texte stammen aus den Lokalisierungsdateien des Spiels, abgeleitet wie bei RePoE |
| de.pathofexile.com, Content-Update 3.30.0 und 3.29.0 | offizielle deutsche Ankündigungen von GGG, zusammen 253.000 Zeichen | verbindliche Schreibweise, die GGG selbst im Deutschen verwendet |

Abruf: `buildschmiede/tools/glossar_pruefung.py` (einmalig, mit User-Agent, 1,5 s Pause zwischen Anfragen). Die Quellen dienen nur der Prüfung. Weder Texte noch Begriffslisten werden in die App übernommen. Das Glossar bleibt eine kurze Liste der eigenen Übersetzungsbegriffe.

## Korrigierte Begriffe

| Englisch | bisher | neu | Beleg |
| --- | --- | --- | --- |
| Life | Lebenspunkte | Leben | poedb.tw/de/Life: „+40 zu maximalem Leben“, 428 Belege |
| Hit Damage | Treffer-Schaden | Trefferschaden | poedb.tw/de/Notable: „40% erhöhten Trefferschaden“ |
| Accuracy | Genauigkeit | Treffgenauigkeit | poedb.tw/de/Accuracy: „+80 zu Treffgenauigkeit“ |
| Evasion Rating | Ausweichwertung | Ausweichwert | poedb.tw/de/Evasion: „15% erhöhter Ausweichwert“, 800 Belege |
| Passive Skill Tree | Passiver Fertigkeitenbaum | Fertigkeitenbaum | poedb.tw/de/Life Menü: „Fertigkeitenbaum“ |
| Keystone | Schlüsselstein | Schlüsselfertigkeit | poedb.tw/de/Keystone: „Schlüsselfertigkeit Passive /49“ |
| Notable | Bemerkenswert | Bedeutende Fertigkeit | poedb.tw/de/Notable: „Bedeutende Fertigkeit Passive /702“ |
| Skill Gem | Fertigkeitsedelstein | Fertigkeitsgem | poedb.tw/de/Life Menü: „Fertigkeitengemmen“, 85 Belege |
| Support Gem | Unterstützungsedelstein | Unterstützungsgem | poedb.tw/de/Life Menü: „Unterstützungsgemmen“, 48 Belege |
| Minion | Diener | Kreatur | poedb.tw/de/Accuracy: „Kreaturen haben +125 zu Treffgenauigkeit“ |
| Timeless Jewel | Zeitloses Juwel | Immerwährendes Juwel | poedb.tw/de/Life: „Source Immerwährendes Juwel“, 98 Belege |

## Bestätigte Begriffe

Schaden, Energieschild, Kritische Trefferchance, Angriffsgeschwindigkeit, Zaubergeschwindigkeit, Rüstung, Blockchance, Feuer-, Kälte-, Blitz- und Chaoswiderstand, Passive Fertigkeit, Meisterschaft, Aszendenz, Aura, Buff, Angriff, Zauber, Fluch, Fläschchen, Währung, Gegenstand, Charakter, Cluster-Juwel.

## Neue Begriffe

| Englisch | Deutsch | Beleg |
| --- | --- | --- |
| Skill | Fertigkeit | „Fertigkeitsgemmen“, „Passive Fertigkeiten“ (Passivknoten wie „Skills“ heißen im Client „Fertigkeiten“) |
| Level | Stufe | de.pathofexile.com Content-Update 3.30.0 |
| League | Liga | „Herausforderungsliga“ |
| Gem | Gemme | „Gemmenstufe“ |

## Redaktionelle Begriffe

Für PoB-eigene Begriffe gibt es keine Spielentwörter. Sie werden von uns festgelegt und können jederzeit geändert werden, ohne dass Nutzer Items falsch einfügen. Betroffen sind: Build, Build-Code, Skill-Set, Item-Set, Konfigurations-Set, Gesamt-DPS, Kombinierter DPS, Effektiver DPS, Import, Konfiguration, Berechnungen.

## Folgen für bestehende Texte

- `uebersetzungen/de.csv` verwendet bereits „Fertigkeitenbaum“, „Stufe“, „Aktueller Build“ und „Hauptfertigkeit“. Das passt zum freigegebenen Glossar.
- Die Mockups und das Konzept nennen noch „Schlüsselstein“, „Fertigkeitsedelstein“ und „Diener“. Für die fertige App gelten die neuen Begriffe.

## Grundsatz für später

Im Client ist der Plural oft anders gebildet als der Singular (Fertigkeitsgem → Fertigkeitsgemmen, Schlüsselfertigkeit → Schlüsselfertigkeiten, Kreatur → Kreaturen). Das Glossar enthält den Singular. Die Pluralform leitet man nach den Belegen oben ab.

## Ergänzung Reiter Fertigkeiten (20.12.2026)

Die Begriffe des Reiters Fertigkeiten wurden gegen denselben Prüfkorpus (38 Seiten von poedb.tw/de, Content-Updates 3.29 und 3.30, Patch Notes) gelegt. Neu im Glossar sind die Gegenstandsplätze (Helm, Körperrüstung, Handschuhe, Stiefel, Gürtel), Corrupted (Verderbt, 132 Belege), Socket (Fassung, 279 Belege für Einzahl und Mehrzahl), Socketed (eingefasst), Gem Quality (Gemmenqualität), Awakened (Erweckt, 47 Belege), die Schadenszustände Bluten, Entzündung, Gift und Schock sowie die PoB-Werte Hit DPS, DoT DPS und Effective Hit Pool.

Besonders wichtig: PoB sprach bisher von «Socket Groups». Der deutsche Client nennt die Stellen in Gegenständen «Fassungen» und eingefasste Gemmen «eingefasst». Die PoB-Gruppe heißt in BuildSchmiede DE deshalb «Fertigkeitsgruppe» (Listenkopf «Fertigkeitsgruppen»), die Fassungen eines Gegenstands «Gegenstandsfassungen». So bleiben die Tipps zur Bedienung («Mit Strg+C und Strg+V kopierst du Fertigkeitsgruppen») eindeutig.

«Erweckt» folgt dem Client; die frühere Community-Schreibweise «Erwacht» wurde nicht übernommen. «DoT DPS» wird als «Schaden über Zeit» übersetzt, weil die Verdopplung sonst entstünde. «Effective Hit Pool» heißt «Verkraftbarer Schaden», wie in der Charakteranzeige von BuildSchmiede DE festgelegt.
