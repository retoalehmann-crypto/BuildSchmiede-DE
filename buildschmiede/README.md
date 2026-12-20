# BuildSchmiede DE – Entwicklungsstart

Stand: 20. Dezember 2026 · Ausgangsbasis: Path of Building Community 2.69.1 (Branch `dev`, Commit `440bbac`) · Lizenz MIT

Dieses Dokument beantwortet drei Fragen: Womit fangen wir an, was brauchen wir dafür, und wie arbeiten zwei Entwickler (Reto und sein Kollege) gemeinsam an einem Stand.

## 1. Was heute schon steht

Am ersten Tag wurde die Ausgangslage geprüft und die ersten Werkzeuge gebaut. Drei Befunde sind für alles Weitere wichtig.

**Der PoB-Kern läuft nativ auf ARM64.** Die Testumgebung dieses Projekts ist selbst ein ARM64-Rechner mit derselben Prozessorfamilie wie der Raspberry Pi 5. PoB wurde dort ohne Änderung am Produktcode headless gestartet und hat fünf Test-Builds durchgerechnet. Das ist der wichtigste Beleg für die Pi-Version: Die Berechnungslogik ist auf dem Pi nutzbar.

**Wir brauchen den aktuellen LuaJIT aus dem Git-Master.** Die Ubuntu-Version von LuaJIT (Build 2023) verweist mit Syntaxfehlern auf drei Codezeilen im PoB-dev-Branch, die die neue Syntax `a?.b` und `a ..= b` nutzen. Der aktuelle LuaJIT-Master (2.1.1795877850) unterstützt beides. Die Pi- und Linux-Version muss LuaJIT also selbst bauen, nicht das Paket der Distribution nehmen.

**Sieben PoB-Dateien beginnen mit dem Engine-Header `#@ SimpleGraphic`.** Die Windows-Engine überspringt diese Zeile; LuaJIT und der Linux-Interpreter stolpern darüber. Dafür wurde ein kleiner Loader geschrieben, der den Header beim Laden ignoriert. Genau dieses Problem taucht auch im Arch-Linux-Paket auf; die Lösung dort ist ein Patch, der die Header entfernt.

| Werkzeug oder Ergebnis | Datei | Zweck |
| --- | --- | --- |
| Baseline-Test | `tools/headless_bench.lua` | Lädt Test-Builds, rechnet sie durch, schreibt Lade- und Rechenzeiten in eine CSV |
| Test Ziel-Build-Vergleich | `tools/test_zielbuild.lua` | Prüft Code, Links, Baumvergleich, Gemmen, Kennwerte und Reiter (54 Prüfungen; braucht `lua-zlib`) |
| Baseline-Messung ARM64 | `baseline/baseline_arm64_sandbox.csv` | Vergleichswerte für Pi 5 und x86 (Rechnen 0,06–0,08 s je Build) |
| Textextraktion | `tools/extrahiere_texte.py` | Liest alle Textbausteine aus dem Lua-Code, sortiert nach Übersetzungsrelevanz |
| Startglossar | `uebersetzungen/glossar.csv` | Verbindliche Begriffsübersetzungen (Quelle PoE-DE) |
| Auswertung der Extraktion | `uebersetzungen/extrakt/` | 23.368 Treffer, 11.524 eindeutige Texte |

Die Extraktion teilt die Texte in vier Gruppen ein. Gruppe A sind die Oberflächentexte der Fenster und Knöpfe (2.051 eindeutig), Gruppe B sind Anzeigen von Werten und Konfigurationen (3.284), Gruppe C sind die internen Modifizierer-Regeln und Statistikschlüssel (6.508) und Gruppe D ist der Rest (340). Für die Übersetzung ist Gruppe A der erste Auftrag, danach B. Gruppe C wird nur dort übersetzt, wo Beschriftungen tatsächlich sichtbar sind.

## 2. Was wir als Erstes tun

Die Reihenfolge folgt einer einfachen Regel: Erst die Grundlage, auf der beide Entwickler sicher arbeiten können, dann der kleinste sichtbare Fortschritt.

| Nr. | Aufgabe | Ergebnis | Wer |
| --- | --- | --- | --- |
| 1 | Gemeinsames Repository auf GitHub | Fork-Basis mit `dev`, eigener Branch `buildschmiede-dev` | Reto (Zugang), beide prüfen den Klon |
| 2 | Windows-Entwicklungsumgebung | PoB startet aus dem Quellcode (Dev-Modus, F5 zum Neustart) | Kollege |
| 3 | Pi-Testgerät aufsetzen | Raspberry Pi 5 mit 8 GB, Raspberry Pi OS 64-Bit, SSH, LuaJIT aus dem Master | Reto |
| 4 | Übersetzungsschicht `L()` | Menüleiste liest ihre Texte aus einer Übersetzungsdatei | Kollege |
| 5 | Übersetzung Gruppe A | erste 500 Texte der Hauptfenster, Start im Glossar | beide (je Reiter) |
| 6 | Pi-Prototyp | headless PoB auf dem Pi, Werte eines Builds über lokale Weboberfläche | Reto |

Nach etwa zwei Wochen sollten drei Dinge sichtbar sein: ein deutsches Hauptfenster mit Knopf zum Umschalten auf Englisch, PoB rechnet auf dem Pi und ein Messwert-Vergleich ARM64 gegen x86 liegt vor. Danach lässt sich sauber entscheiden, wie viel von der Oberfläche für den Pi neu gebaut wird (Konzept, Variante A oder B).

### Werkzeuge, die beide installieren

| Zweck | Werkzeug |
| --- | --- |
| Editor | Visual Studio Code mit Lua Language Server (`sumneko.lua`), siehe PoB-`CONTRIBUTING.md` |
| Versionsverwaltung | Git und GitHub Desktop oder die Git-Befehle im Terminal |
| Windows-Build | nichts nötig: PoB startet direkt aus dem Quellcode, Dev-Modus aktiviert automatisch |
| Pi-Test | SSH-Zugang, `git`, `make`, `build-essential`, Lua-Module per `luarocks` |
| Kommunikation | gemeinsames Manus-Projekt „BuildSchmiede DE“ |

## 3. Zusammenarbeit über Manus

Ein Manus-Projekt bündelt mehrere Aufgaben unter einem Dach. Alle Mitglieder mit Vollzugriff sehen die Aufgaben des Projekts und können dort mit dem Manus-Agenten arbeiten. Dieses Gespräch wurde bereits in das Projekt „BuildSchmiede DE“ verschoben, die Projektanweisungen enthalten die Leitplanken (Original-Grafiken, Disclaimer, keine Monetarisierung, Merge-Regeln).

So wird der Kollege eingebunden:

1. Der Kollege legt sich ein Manus-Konto an.
2. Reto öffnet in Manus das Projekt „BuildSchmiede DE“ und fügt den Kollegen über die Projekteinstellungen als Mitglied mit Vollzugriff hinzu.
3. Danach kann der Kollege im Projekt eigene Aufgaben starten oder direkt in dieser Aufgabe mitarbeiten.

Wichtig ist die Trennung der beiden Ebenen. Manus ist das Gesprächs- und Arbeitsumfeld, in dem der Agent Recherche, Übersetzung, Code schreibt und Tests fährt. Der Code selbst lebt nicht in Manus, sondern auf GitHub. Jeder Entwickler arbeitet in seiner eigenen Aufgabe und seiner eigenen Umgebung, und der gemeinsame Stand entsteht über das Repository. So geht nichts verloren, wenn eine Aufgabe beendet ist, und die Versionsgeschichte bleibt sauber.

Die Credits werden bei gemeinsamen Aufgaben über das Konto dessen abgerechnet, der die Aufgabe gestartet hat.

## 4. GitHub-Ablauf

Der GitHub-Zugang von Manus hat derzeit keine Berechtigung, ein Repository anzulegen. Zwei Wege lösen das: Entweder Reto legt das leere, private Repository `BuildSchmiede-DE` selbst auf GitHub an, oder er erweitert in den GitHub-Einstellungen (Settings → Applications → Manus) die Berechtigung auf „All repositories“. Danach übernimmt Manus die restlichen Schritte.

Der geplante Ablauf:

| Schritt | Befehl |
| --- | --- |
| Upstream-Klon lokal | `git clone -b dev https://github.com/PathOfBuildingCommunity/PathOfBuilding.git` |
| Eigenes Remote | `git remote add buildschmiede https://github.com/retoalehmann-crypto/BuildSchmiede-DE.git` |
| Integrationsbranch | `git checkout -b buildschmiede-dev` |
| Arbeit an einem Thema | eigene Branches wie `uebersetzung/items-tab`, Merge per Pull Request auf `buildschmiede-dev` |
| Upstream-Update | `git fetch origin && git merge origin/dev` (auf `buildschmiede-dev`) |

Regeln für beide Entwickler: ein Thema pro Branch, Pull Requests mit Screenshot und kurzer Beschreibung, Upstream-Merge mindestens einmal pro Woche, und keine Änderungen an generierten Datendateien (`Data/`, `TreeData/`).

## 5. Was wir von Reto brauchen

| Punkt | Warum |
| --- | --- |
| GitHub-Repository anlegen oder Berechtigung erweitern | Grundlage für die gemeinsame Arbeit |
| Entscheidung zum Projektnamen | `BuildSchmiede DE` ist ein Arbeitstitel, er steht später im Fenstertitel und im Disclaimer |
| Raspberry Pi 5 mit 8 GB und SSD/NVMe bestellen (falls noch nicht vorhanden) | Testgerät für die Pi-Version; 4 GB reichen knapp |
| Ein E-Mail-Postfach für den Kontakt (User-Agent bei GGG und poe.ninja) | von beiden APIs verlangt |
| Zehn bis zwanzig eigene Builds als XML-Dateien | echte Referenz-Builds für Tests und für die Abnahme der Übersetzung |
| Name des Kollegen (Manus-Konto) | Einladung ins Projekt |

## 6. Wochenplan Woche 1 und 2

| Woche | Reto | Kollege |
| --- | --- | --- |
| 1 | Repository, Pi aufsetzen, LuaJIT bauen, headless PoB auf dem Pi starten | Windows-Dev-Umgebung, `L()`-Funktion, Übersetzungsschicht für die Menüleiste |
| 1 (gemeinsam) | Glossar sichten und freigeben, Reiter aufteilen (Items, Fertigkeiten, Baum, Konfiguration, Import) | |
| 2 | Pi-Messungen (Startzeit, Rechenzeit, Speicher), Prototyp mit lokaler Weboberfläche | Übersetzung Gruppe A (erste 500 Texte), Umschalt-Knopf Deutsch/Englisch |
| 2 (gemeinsam) | Gegenlesen, Abnahme Woche-2-Ziele, Entscheidung Pi-Variante A oder B | |
