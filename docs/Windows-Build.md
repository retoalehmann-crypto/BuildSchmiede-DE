# Windows-Build (BuildSchmiede DE)

## Ablauf

`.github/workflows/buildschmiede-windows.yml` laeuft bei jedem Push auf
`buildschmiede-dev`, bei Pull Requests dorthin, bei Tags `v*` und manuell
(Actions -> "BuildSchmiede DE Windows-Paket" -> "Run workflow").

1. **Uebersetzung pruefen**: `pruefe_uebersetzung.py`, `pruefe_glossar.py`,
   `test_sprache.lua`, `test_zielbuild.lua` (headless mit LuaJIT).
2. **Windows-Zip bauen**: `buildschmiede/tools/windows_paket.py --ziel dist`
3. **Syntaxpruefung** aller Lua-Dateien im Paket (Startdateien mit BOM ausgenommen).
4. **Pruefsumme** `SHA256SUMS.txt`, Upload als Artefakt
   "BuildSchmiede-DE-Windows"; bei einem Tag zusaetzlich als Release-Asset.

Die fertige Datei heisst `BuildSchmiede-DE-<version>-windows.zip`
(Version aus `buildschmiede/version.txt`).

## Paketinhalt

Das Paket bildet die Ordnerstruktur der offiziellen PoB-Setup.exe nach
(abgeglichen am 20.12.2026 mit PathOfBuildingCommunity-Setup 2.69.1):

| Quelle im Repo | Ziel im Zip | Ausnahmen |
|---|---|---|
| `runtime/` | Wurzel | `lua/lua-profiler.lua`, `zlib1.dll` |
| `src/` | Wurzel | `Export/`, `Builds/`, `HeadlessWrapper.lua`, `LaunchInstall.lua`, `_SimpleGraphic.def.lua`, `Settings.xml` |
| `changelog.txt`, `LICENSE.md`, `help.txt` | Wurzel | |
| `uebersetzungen/` | `uebersetzungen/` | nur `de.csv`, `glossar.csv`, `sprache.cfg`, `en.csv` |

Die Programmdatei `runtime/Path{space}of{space}Building.exe` wird zu
`Path of Building.exe` umbenannt (so heisst sie auch nach dem PoB-Installer).
`SimpleGraphic.exe`/`.dll` und die DLLs in `runtime/` sind vorkompilierte
Artefakte aus PathOfBuilding-SimpleGraphic; es wird nichts neu kompiliert.

## Portabel und ohne PoB-Updates

Ohne `manifest.xml` und mit `launch.buildschmiede = true` (Launch.lua) ist
der PoB-Community-Updater abgeschaltet. Sonst wuerde ein PoB-Update die
deutsche Uebersetzung ueberschreiben. Da die DLLs im Programmordner liegen,
speichert PoB Settings.xml und Builds/ neben der EXE (portabel).

Ein eigener Updater braucht ein oeffentliches Verteil-Repository mit eigener
`manifest.xml` (Muster: `update_manifest.py`). Bis dahin werden neue Versionen
manuell als Zip verteilt.

## Lizenz und Disclaimer

- PoB Community: MIT (`LICENSE.md` im Paket)
- SimpleGraphic (David Gowor und weitere): eigene Lizenz mit Namensnennung,
  Quelle und Text in `buildschmiede/lizenzen/SimpleGraphic-LICENSE.txt`,
  im Paket als `SIMPLEGRAPHIC-LICENSE.txt`
- `README-BuildSchmiede-DE.txt` (aus `buildschmiede/windows/`) enthaelt den
  Disclaimer "inoffiziell, nicht mit Grinding Gear Games verbunden".

## Offene Punkte

- Test auf einem echten Windows-Rechner (Wine in der Sandbox startet nicht)
- Eigenes Startbild und Programmname im Fenstertitel (needs Entscheidung)
- Optional: Inno-Setup-Installer und `.7z` (LZMA, ca. halb so gross wie Zip)
