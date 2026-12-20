#!/usr/bin/env python3
"""Baut den Windows-Installer (Setup.exe) mit NSIS aus dem fertigen Paket.

Aufruf (aus dem Repository-Wurzelverzeichnis, nach windows_paket.py):
    python3 buildschmiede/tools/windows_installer.py [--ziel dist] [--version X]

Voraussetzung: makensis (Debian/Ubuntu: sudo apt-get install nsis).
"""
import argparse
import os
import subprocess
import sys

WURZEL = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))


def main():
    ap = argparse.ArgumentParser(description="BuildSchmiede DE Setup.exe bauen")
    ap.add_argument("--ziel", default=os.path.join(WURZEL, "dist"))
    ap.add_argument("--version", default=None)
    a = ap.parse_args()
    ziel = os.path.abspath(a.ziel)
    version = a.version or open(os.path.join(WURZEL, "buildschmiede/version.txt"), encoding="utf-8").read().strip()
    if not version.count(".") == 2 or not all(t.isdigit() for t in version.split(".")):
        sys.exit("Version muss im Format x.y.z sein (fuer VIProductVersion): " + version)
    srcdir = os.path.join(ziel, "BuildSchmiede-DE")
    icon = os.path.join(srcdir, "BuildSchmiede-DE.ico")
    if not os.path.exists(os.path.join(srcdir, "Path of Building.exe")):
        sys.exit("Paket fehlt: zuerst windows_paket.py ausfuehren (" + srcdir + ")")
    if not os.path.exists(icon):
        sys.exit("Icon fehlt: " + icon)
    outfile = os.path.join(ziel, "BuildSchmiede-DE-%s-Setup.exe" % version)
    cmd = ["makensis", "-V2",
           "-DVERSION=" + version,
           "-DSRCDIR=" + srcdir,
           "-DICON=" + icon,
           "-DOUTFILE=" + outfile,
           os.path.join(WURZEL, "buildschmiede/windows/installer.nsi")]
    print(" ".join(cmd))
    r = subprocess.run(cmd)
    if r.returncode != 0:
        sys.exit("makensis fehlgeschlagen (Code %d)" % r.returncode)
    print("Installer: %s (%.1f MB)" % (outfile, os.path.getsize(outfile) / 1e6))


if __name__ == "__main__":
    main()
