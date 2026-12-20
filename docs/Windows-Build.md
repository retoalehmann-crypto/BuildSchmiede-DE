# Windows-Build (BuildSchmiede DE)

## Ablauf

`.github/workflows/buildschmiede-windows.yml` laeuft bei jedem Push auf
`buildschmiede-dev`, bei Pull Requests dorthin, bei Tags `v*` und manuell
(Actions -> "BuildSchmiede DE Windows-Paket" -> "Run workflow").

1. **Uebersetzung pruefen**: `pruefe_uebersetzung.py`, `pruefe_glossar.py`,
   `test_sprache.lua`, `test_zielbuild.lua` (headless mit LuaJIT).
2. **Windows-Zip bauen**: `buildschmiede/tools/windows_paket.py --ziel dist`
3. **Installer bauen**: `buildschmiede/tools/windows_installer.py --ziel dist`
   (ruft `makensis` mit `buildschmiede/windows/installer.nsi` auf).
4. **Syntaxpruefung** aller Lua-Dateien im Paket (Startdateien mit BOM ausgenommen).
5. **Pruefsumme** `SHA256SUMS.txt` (Zip und Setup.exe), Upload als Artefakt
   "BuildSchmiede-DE-Windows"; bei einem Tag zusaetzlich als Release-Asset.

Version aus `buildschmiede/version.txt` (Format `x.y.z`). Dateien:

| Datei | Inhalt |
|---|---|
| `BuildSchmiede-DE-<version>-windows.zip` | portabel, einfach entpacken (ca. 650 MB) |
| `BuildSchmiede-DE-<version>-Setup.exe` | NSIS-Installer (LZMA, ca. 300 MB) |

Lokales Bauen braucht Python 3 und NSIS (`sudo apt-get install nsis`);
der Installer laesst sich unter Linux ohne Wine bauen.

## Paketinhalt

Das Paket bildet die Ordnerstruktur der offiziellen PoB-Setup.exe nach
(abgeglichen am 20.12.2026 mit PathOfBuildingCommunity-Setup 2.69.1):

| Quelle im Repo | Ziel im Zip | Ausnahmen |
|---|---|---|
| `runtime/` | Wurzel | `lua/lua-profiler.lua`, `zlib1.dll` |
| `src/` | Wurzel | `Export/`, `Builds/`, `HeadlessWrapper.lua`, `LaunchInstall.lua`, `_SimpleGraphic.def.lua`, `Settings.xml` |
| `changelog.txt`, `LICENSE.md`, `help.txt` | Wurzel | |
| `uebersetzungen/` | `uebersetzungen/` | nur `de.csv`, `glossar.csv`, `sprache.cfg`, `en.csv` |
| `buildschmiede/windows/BuildSchmiede-DE.ico` | Wurzel | eigenes Icon fuer Verknuepfungen |

Die Programmdatei `runtime/Path{space}of{space}Building.exe` wird zu
`Path of Building.exe` umbenannt (so heisst sie auch nach dem PoB-Installer).
`SimpleGraphic.exe`/`.dll` und die DLLs in `runtime/` sind vorkompilierte
Artefakte aus PathOfBuilding-SimpleGraphic; es wird nichts neu kompiliert.

## Installer (installer.nsi)

- Installation ohne Administratorrechte nach
  `%LOCALAPPDATA%\Programs\BuildSchmiede DE`, Eintrag unter "Apps".
- Verknuepfungen (Desktop, Startmenue) mit `BuildSchmiede-DE.ico`.
- Als Lizenzseite dient `README-BuildSchmiede-DE.txt` (enthaelt Disclaimer,
  MIT- und SimpleGraphic-Lizenzverweise).
- Deinstallation: fragt, ob `Settings.xml` und `Builds/` nach
  `%APPDATA%\BuildSchmiede DE\` gesichert werden sollen.
- Die Installer-Oberflaeche ist Deutsch (NSIS MUI "German"), unabhaengig von
  der Sprachumschaltung im Programm.

## Name und Icon

- Fenstertitel: `APP_NAME = "BuildSchmiede DE"` in `src/Launch.lua`.
- Eigenes Programm-Icon (Amboss-Zeichnung) fuer Verknuepfungen; erzeugt mit
  `buildschmiede/tools/mache_icon.py` nach `buildschmiede/windows/BuildSchmiede-DE.ico`.
- Das Icon der EXE selbst bleibt das PoB-Icon: es ist in `SimpleGraphic.exe`
  einkompiliert und liesse sich nur durch Neukompilieren von SimpleGraphic
  aendern (keine PoB-Grafik, aber auch kein eigenes Logo laut Leitplanken).
- Taskleiste/Startmenue: Windows gruppiert unter dem EXE-Icon; wer das eigene
  Icon dauerhaft moechte, braucht die SimpleGraphic-Neukompilierung.

## Portabel und ohne PoB-Updates

Ohne `manifest.xml` und mit `launch.buildschmiede = true` (Launch.lua) ist
der PoB-Community-Updater abgeschaltet. Sonst wuerde ein PoB-Update die
deutsche Uebersetzung ueberschreiben. Da die DLLs im Programmordner liegen,
speichert PoB Settings.xml und Builds/ neben der EXE (portabel), auch in der
Installer-Variante.

Ein eigener Updater braucht ein oeffentliches Verteil-Repository mit eigener
`manifest.xml` (Muster: `update_manifest.py`). Bis dahin werden neue Versionen
manuell als Zip oder Setup verteilt.

## Lizenz und Disclaimer

- PoB Community: MIT (`LICENSE.md` im Paket)
- SimpleGraphic (David Gowor und weitere): eigene Lizenz mit Namensnennung,
  Quelle und Text in `buildschmiede/lizenzen/SimpleGraphic-LICENSE.txt`,
  im Paket als `SIMPLEGRAPHIC-LICENSE.txt`
- `README-BuildSchmiede-DE.txt` (aus `buildschmiede/windows/`) enthaelt den
  Disclaimer "inoffiziell, nicht mit Grinding Gear Games verbunden".

## Offene Punkte

- Test von Setup.exe und Deinstallation auf einem echten Windows-Rechner
  (Wine in der Sandbox startet nicht)
- Eigenes Startbild (Splash Screen)
- Optional: `.7z` zusaetzlich zum Zip
