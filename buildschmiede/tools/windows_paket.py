#!/usr/bin/env python3
"""Baut das portable Windows-Paket von BuildSchmiede DE (Zip).

Aufruf (aus dem Repository-Wurzelverzeichnis):
    python3 buildschmiede/tools/windows_paket.py [--ziel dist] [--version X]

Inhalt (an den Dateien der offiziellen PoB-Setup.exe ausgerichtet, siehe
docs/Windows-Build.md):
  - runtime/  -> Wurzel (SimpleGraphic.exe umbenannt in "Path of Building.exe",
    DLLs, Fonts, Lua-Hilfsbibliotheken)
  - src/      -> Wurzel (Launch.lua, Classes/, Modules/, Data/, TreeData/, ...)
  - changelog.txt, LICENSE.md, help.txt
  - uebersetzungen/ (de.csv, glossar.csv, sprache.cfg)
  - BuildSchmiede-Version.txt (aus buildschmiede/version.txt)
  - SIMPLEGRAPHIC-LICENSE.txt (buildschmiede/lizenzen/)
  - BuildSchmiede-DE.ico (eigenes Programm-Icon, buildschmiede/windows/)
  - README-BuildSchmiede-DE.txt (buildschmiede/windows/)

Nicht enthalten: PoB-Entwicklungswerkzeuge (src/Export), HeadlessWrapper.lua,
LaunchInstall.lua, _SimpleGraphic.def.lua, Entwickler-Lua-Profiler und
manifest.xml. Ohne manifest.xml ist der PoB-Community-Updater inaktiv; die
Bedingung in Launch.lua (launch.buildschmiede) schaltet ihn zusaetzlich ab.
"""
import argparse
import os
import shutil
import sys
import zipfile

WURZEL = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

RUNTIME_AUSSCHLUSS = {"lua/lua-profiler.lua", "zlib1.dll"}
PROGRAMM_AUSSCHLUSS = {
    "HeadlessWrapper.lua",
    "LaunchInstall.lua",
    "_SimpleGraphic.def.lua",
    "Settings.xml",
}
PROGRAMM_AUSSCHLUSS_ORDNER = {"Export", "Builds"}
WURZEL_DATEIEN = ["changelog.txt", "LICENSE.md", "help.txt"]
EXE_ALT = "Path{space}of{space}Building.exe"
EXE_NEU = "Path of Building.exe"
ORDNER = "BuildSchmiede-DE"
# Nur diese Dateien aus uebersetzungen/ ins Paket (extrakt/ ist Werkzeug-Ausgabe)
UEBERSETZUNGS_DATEIEN = ["de.csv", "glossar.csv", "sprache.cfg", "en.csv"]


def kopiere_dateien(quelle, ziel, ausschluss=(), ausschluss_ordner=()):
    anzahl = 0
    for dp, dn, fn in os.walk(quelle):
        dn[:] = sorted(d for d in dn if d not in ausschluss_ordner)
        for f in sorted(fn):
            rel = os.path.relpath(os.path.join(dp, f), quelle).replace(os.sep, "/")
            if rel in ausschluss:
                continue
            zielpfad = os.path.join(ziel, rel)
            os.makedirs(os.path.dirname(zielpfad), exist_ok=True)
            shutil.copy2(os.path.join(dp, f), zielpfad)
            anzahl += 1
    return anzahl


def pruefe_repo():
    pflicht = ["src/Launch.lua", "src", "runtime", "uebersetzungen", "uebersetzungen/de.csv",
               "buildschmiede/version.txt", "buildschmiede/lizenzen/SimpleGraphic-LICENSE.txt",
               "buildschmiede/windows/README-BuildSchmiede-DE.txt",
               "buildschmiede/windows/BuildSchmiede-DE.ico"]
    fehlt = [p for p in pflicht if not os.path.exists(os.path.join(WURZEL, p))]
    if fehlt:
        sys.exit("Fehlende Dateien: " + ", ".join(fehlt))


def baue(ziel, version):
    pruefe_repo()
    os.makedirs(ziel, exist_ok=True)
    ordner = os.path.join(ziel, ORDNER)
    if os.path.exists(ordner):
        shutil.rmtree(ordner)
    os.makedirs(ordner)

    n = kopiere_dateien(os.path.join(WURZEL, "runtime"), ordner, RUNTIME_AUSSCHLUSS)
    n += kopiere_dateien(os.path.join(WURZEL, "src"), ordner, PROGRAMM_AUSSCHLUSS, PROGRAMM_AUSSCHLUSS_ORDNER)
    ueb = os.path.join(ordner, "uebersetzungen")
    os.makedirs(ueb, exist_ok=True)
    for f in UEBERSETZUNGS_DATEIEN:
        p = os.path.join(WURZEL, "uebersetzungen", f)
        if os.path.exists(p):
            shutil.copy2(p, ueb)
            n += 1

    for f in WURZEL_DATEIEN:
        shutil.copy2(os.path.join(WURZEL, f), os.path.join(ordner, f))
        n += 1
    shutil.copy2(os.path.join(WURZEL, "buildschmiede/lizenzen/SimpleGraphic-LICENSE.txt"), ordner)
    # BuildSchmiede DE: Schriftenlizenzen (Latin-1-Schriften) und Hinweis zur DLL
    for name in ("Fontin-LIZENZ.txt", "Liberation-Sans-LIZENZ.txt", "Bitstream-Vera-LIZENZ.txt"):
        shutil.copy2(os.path.join(WURZEL, "buildschmiede/lizenzen", name), os.path.join(ordner, "lizenzen-" + name))
        n += 1
    shutil.copy2(os.path.join(WURZEL, "buildschmiede/windows/SimpleGraphic-Latin1-README.txt"), os.path.join(ordner, "lizenzen-SimpleGraphic-Latin1-README.txt"))
    n += 1
    shutil.copy2(os.path.join(WURZEL, "buildschmiede/windows/BuildSchmiede-DE.ico"), ordner)
    with open(os.path.join(ordner, "README-BuildSchmiede-DE.txt"), "w", encoding="utf-8") as f:
        with open(os.path.join(WURZEL, "buildschmiede/windows/README-BuildSchmiede-DE.txt"), encoding="utf-8-sig") as q:
            f.write(q.read().replace("{VERSION}", version))
    with open(os.path.join(ordner, "BuildSchmiede-Version.txt"), "w", encoding="utf-8") as f:
        f.write(version + "\n")
    n += 4

    exe_alt = os.path.join(ordner, EXE_ALT.replace("/", os.sep))
    if not os.path.exists(exe_alt):
        sys.exit("Fehlt: " + EXE_ALT)
    os.rename(exe_alt, os.path.join(ordner, EXE_NEU))

    if os.path.exists(os.path.join(ordner, "manifest.xml")):
        sys.exit("manifest.xml darf nicht im Paket sein (PoB-Updater)")

    zipname = os.path.join(ziel, "%s-%s-windows.zip" % (ORDNER, version))
    with zipfile.ZipFile(zipname, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for dp, dn, fn in os.walk(ordner):
            dn.sort()
            for f in sorted(fn):
                p = os.path.join(dp, f)
                z.write(p, os.path.relpath(p, ziel))
    print("Dateien:", n + 1, "| Zip:", zipname, "(%.1f MB)" % (os.path.getsize(zipname) / 1e6))
    return zipname


def main():
    ap = argparse.ArgumentParser(description="Windows-Paket BuildSchmiede DE bauen")
    ap.add_argument("--ziel", default=os.path.join(WURZEL, "dist"))
    ap.add_argument("--version", default=None)
    a = ap.parse_args()
    version = a.version or open(os.path.join(WURZEL, "buildschmiede/version.txt"), encoding="utf-8").read().strip()
    baue(os.path.abspath(a.ziel), version)


if __name__ == "__main__":
    main()
