#!/usr/bin/env python3
"""Einmaliges Integrationsskript: baut die Charakter-Tabs in PoB-Quelldateien ein.

Idempotent: bereits eingefuegte Stellen werden uebersprungen.
Ziel: src/Modules/Build.lua, src/Modules/Main.lua, src/Modules/BuildList.lua
"""
import os
import sys

SRC = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "src"))


def bearbeite(datei, ersetzungen, optional=()):
    pfad = os.path.join(SRC, datei)
    s = open(pfad, encoding="utf-8").read()
    for alt, neu in ersetzungen:
        if neu in s:
            print("  schon vorhanden:", datei, repr(alt[:50]))
            continue
        c = s.count(alt)
        if c != 1:
            sys.exit("FEHLER %s: %d Treffer fuer %r" % (datei, c, alt[:80]))
        s = s.replace(alt, neu)
        print("  ersetzt:", datei, repr(alt[:50]))
    open(pfad, "w", encoding="utf-8").write(s)


bearbeite("Modules/Build.lua", [
    ("\t-- Controls: top bar, left side\n\tself.anchorTopBarLeft = new(\"Control\"):Control(nil, {4, 4, 0, 20})",
     "\t-- BuildSchmiede DE: Tab-Leiste der offenen Builds oben verschiebt die Kopfleiste\n"
     "\t-- Controls: top bar, left side\n\tself.anchorTopBarLeft = new(\"Control\"):Control(nil, {4, 4 + karakterTabs.HOEHE, 0, 20})"),
    ("\t\treturn buildNameConditional() and 32 or 0\n",
     "\t\treturn buildNameConditional() and 32 + karakterTabs.HOEHE or 0\n"),
    ("self.anchorTopBarRight = new(\"Control\"):Control(nil, {function() return main.screenW / 2 + 6 end, 4, 0, 20})",
     "self.anchorTopBarRight = new(\"Control\"):Control(nil, {function() return main.screenW / 2 + 6 end, 4 + karakterTabs.HOEHE, 0, 20})"),
    ("\t\treturn buildNameConditional() and 60 or 36\n",
     "\t\treturn (buildNameConditional() and 60 or 36) + karakterTabs.HOEHE\n"),
    ("\t\tself.modFlag = true\n\tend\n\n\t-- List of display stats\n",
     "\t\tself.modFlag = true\n\tend\n\n"
     "\t-- BuildSchmiede DE: Charakter-Tabs, geladenen Build als Tab eintragen\n"
     "\tcharakterTabs:registriere(self.dbFileName, self.buildName)\n\n"
     "\t-- List of display stats\n"),
    ("\tself.abortSave = false\n\tself:SyncLoadouts()\n",
     "\tself.abortSave = false\n\tcharakterTabs:ErneuereControls()\n\tself:SyncLoadouts()\n"),
    ("""function buildMode:OpenSavePopup(mode)
\tlocal modeDesc = {
\t\t["LIST"] = "now?",
\t\t["EXIT"] = "before exiting?",
\t\t["UPDATE"] = "before updating?",
\t}
\tlocal controls = { }
\tcontrols.label = new("LabelControl"):LabelControl(nil, {0, 20, 0, 16}, "^7This build has unsaved changes.\\nDo you want to save them "..modeDesc[mode])
""", """-- BuildSchmiede DE: mode darf auch eine Funktion sein (z. B. Tab-Wechsel).
-- Dann traegt label den Hinweis, onNoSave laeuft bei "Don't Save".
function buildMode:OpenSavePopup(mode, onNoSave, label)
\tlocal modeDesc = {
\t\t["LIST"] = "now?",
\t\t["EXIT"] = "before exiting?",
\t\t["UPDATE"] = "before updating?",
\t}
\tlocal controls = { }
\tif type(mode) == "function" then
\t\tlabel = label or "^7This build has unsaved changes.\\nDo you want to save them now?"
\telse
\t\tlabel = "^7This build has unsaved changes.\\nDo you want to save them "..modeDesc[mode]
\tend
\tcontrols.label = new("LabelControl"):LabelControl(nil, {0, 20, 0, 16}, label)
"""),
    ("""\t\tmain:ClosePopup()
\t\tif mode == "LIST" then
\t\t\tself:CloseBuild()
\t\telseif mode == "EXIT" then
\t\t\tExit()
\t\telseif mode == "UPDATE" then
\t\t\tlaunch:ApplyUpdate(launch.updateAvailable)
\t\tend
\tend)""", """\t\tmain:ClosePopup()
\t\tif type(mode) == "function" then
\t\t\tif onNoSave then
\t\t\t\tonNoSave()
\t\t\tend
\t\telseif mode == "LIST" then
\t\t\tself:CloseBuild()
\t\telseif mode == "EXIT" then
\t\t\tExit()
\t\telseif mode == "UPDATE" then
\t\t\tlaunch:ApplyUpdate(launch.updateAvailable)
\t\tend
\tend)"""),
    ("\t\t\t\telseif event.key == \"7\" then\n\t\t\t\t\tself.viewMode = \"PARTY\"\n\t\t\t\tend\n",
     "\t\t\t\telseif event.key == \"7\" then\n\t\t\t\t\tself.viewMode = \"PARTY\"\n"
     "\t\t\t\telseif event.key == \"TAB\" then\n"
     "\t\t\t\t\t-- BuildSchmiede DE: zwischen offenen Builds wechseln\n"
     "\t\t\t\t\tcharakterTabs:wechsleRelativ(IsKeyDown(\"SHIFT\") and -1 or 1)\n"
     "\t\t\t\t\tinputEvents[id] = nil\n"
     "\t\t\t\tend\n"),
    ("\tlocal sideBarWidth = 312\n\tlocal tabViewPort = {\n\t\tx = sideBarWidth,\n\t\ty = 32,\n\t\twidth = main.screenW - sideBarWidth,\n\t\theight = main.screenH - 32\n\t}",
     "\tlocal sideBarWidth = 312\n\tlocal tabVersatz = karakterTabs.HOEHE\n\tlocal tabViewPort = {\n\t\tx = sideBarWidth,\n\t\ty = 32 + tabVersatz,\n\t\twidth = main.screenW - sideBarWidth,\n\t\theight = main.screenH - 32 - tabVersatz\n\t}"),
    ("self.zielBuildTab.modFlag\n\n\tSetDrawLayer(5)\n\n\t-- Draw top bar background\n\tSetDrawColor(0.2, 0.2, 0.2)\n\tDrawImage(nil, 0, 0, main.screenW, 28)\n\tSetDrawColor(0.85, 0.85, 0.85)\n\tDrawImage(nil, 0, 28, main.screenW, 4)\n\tDrawImage(nil, main.screenW/2 - 2, 0, 4, 28)\n",
     "self.zielBuildTab.modFlag\n\tcharakterTabs:aktualisiere(self)\n\n\tSetDrawLayer(5)\n\n\t-- BuildSchmiede DE: Tab-Leiste der offenen Builds\n\tcharakterTabs:zeichne()\n\n\t-- Draw top bar background\n\tSetDrawColor(0.2, 0.2, 0.2)\n\tDrawImage(nil, 0, tabVersatz, main.screenW, 28)\n\tSetDrawColor(0.85, 0.85, 0.85)\n\tDrawImage(nil, 0, 28 + tabVersatz, main.screenW, 4)\n\tDrawImage(nil, main.screenW/2 - 2, tabVersatz, 4, 28)\n"),
    ("\tDrawImage(nil, 0, 32, sideBarWidth - 4, main.screenH - 32)\n\tSetDrawColor(0.85, 0.85, 0.85)\n\tDrawImage(nil, sideBarWidth - 4, 32, 4, main.screenH - 32)",
     "\tDrawImage(nil, 0, 32 + tabVersatz, sideBarWidth - 4, main.screenH - 32 - tabVersatz)\n\tSetDrawColor(0.85, 0.85, 0.85)\n\tDrawImage(nil, sideBarWidth - 4, 32 + tabVersatz, 4, main.screenH - 32 - tabVersatz)"),
])

bearbeite("Modules/Main.lua", [
    ("sprache = LoadModule(\"Modules/Sprache\")\n",
     "sprache = LoadModule(\"Modules/Sprache\")\n"
     "-- BuildSchmiede DE: offene Builds als Tabs (Modul: CharakterTabs.lua)\n"
     "karakterTabs = LoadModule(\"Modules/CharakterTabs\")\n"),
    ("\t\t\telseif node.elem == \"Misc\" then\n",
     "\t\t\telseif node.elem == \"OffeneBuilds\" then\n"
     "\t\t\t\tkarakterTabs:Vormerken(node)\n"
     "\t\t\telseif node.elem == \"Misc\" then\n"),
    ("\tlocal res, errMsg = common.xml.SaveXMLFile(setXML, self.userPath..\"Settings.xml\")\n",
     "\t-- BuildSchmiede DE: offene Builds (Tabs) speichern\n"
     "\tif karakterTabs.liste[1] then\n"
     "\t\tt_insert(setXML, karakterTabs:Speicherdaten())\n"
     "\tend\n"
     "\tlocal res, errMsg = common.xml.SaveXMLFile(setXML, self.userPath..\"Settings.xml\")\n"),
])

bearbeite("Modules/BuildList.lua", [
    ("\t\tself.controls.buildList:SelByFullFileName(selBuildName and main.buildPath..self.subPath..selBuildName..\".xml\")\n\t\tself:SelectControl(self.controls.buildList)\n\t\treturn\n",
     "\t\tself.controls.buildList:SelByFullFileName(selBuildName and main.buildPath..self.subPath..selBuildName..\".xml\")\n\t\tself:SelectControl(self.controls.buildList)\n"
     "\t\tcharakterTabs:ListeControls(self)\n\t\treturn\n"),
    ("\tself:BuildList()\n\tself.controls.buildList:SelByFullFileName(selBuildName and main.buildPath..self.subPath..selBuildName..\".xml\")\n\tself:SelectControl(self.controls.buildList)\n\n\tself.initialised = true\n",
     "\tself:BuildList()\n\tself.controls.buildList:SelByFullFileName(selBuildName and main.buildPath..self.subPath..selBuildName..\".xml\")\n\tself:SelectControl(self.controls.buildList)\n\n"
     "\t-- BuildSchmiede DE: offene Builds als Zeile ueber der Build-Liste\n"
     "\tcharakterTabs:ListeControls(self)\n\n"
     "\tself.initialised = true\n"),
    ("\tself.controls.searchText = new(\"EditControl\"):EditControl({\"TOP\",self.anchor,\"TOP\"}, {0, 25, 640, 20}",
     "\tself.controls.searchText = new(\"EditControl\"):EditControl({\"TOP\",self.anchor,\"TOP\"}, {0, 50, 640, 20}"),
    ("\tself.controls.buildList = new(\"BuildListControl\"):BuildListControl({\"TOP\",self.anchor,\"TOP\"}, {0, 75, 900, 0}, self)\n\tself.controls.buildList.height = function()\n\t\treturn main.screenH - 80\n\tend",
     "\tself.controls.buildList = new(\"BuildListControl\"):BuildListControl({\"TOP\",self.anchor,\"TOP\"}, {0, 100, 900, 0}, self)\n\tself.controls.buildList.height = function()\n\t\treturn main.screenH - 105\n\tend"),
])
print("Fertig.")
