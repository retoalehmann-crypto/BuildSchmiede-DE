-- BuildSchmiede DE - Test fuer die Uebersetzungsschicht (Issues #2 und #3)
--
-- Prueft:
--   1. L() liefert Uebersetzungen aus uebersetzungen/de.csv
--   2. fehlende Eintraege bleiben englisch, mit und ohne Formatargumente
--   3. Farbcodes (^7) werden beim Nachschlagen ignoriert
--   4. Seitenleiste, obere Leiste (Charakter, Stufe) und Build-Auswahl auf Deutsch
--   5. sprache:setzeSprache("en") schaltet zurueck auf Englisch
--
-- Aufruf (aus pob_src/src):
--   luajit ../buildschmiede/tools/test_sprache.lua

local ordner = arg[0]:match("^(.*)[/\\]") or "."
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")

local fehler = 0
local function pruefe(name, ist, soll)
	if ist == soll then
		print(("  ok    %s"):format(name))
	else
		fehler = fehler + 1
		print(("  FEHL  %s: '%s' statt '%s'"):format(name, tostring(ist), tostring(soll)))
	end
end

print("Sprachdatei geladen aus: " .. tostring(sprache.geladenAus))
pruefe("Sprache aktiv", sprache.aktiv, "de")

-- 1. Grundfunktion
pruefe("L('Items')", L("Items"), "Items")
pruefe("L('Calcs')", L("Calcs"), "Berechnungen")
pruefe("L('^7Main Skill:')", L("^7Main Skill:"), "^7Hauptfertigkeit:")
pruefe("L('Sort by Class')", L("Sort by Class"), "Nach Klasse sortieren")
pruefe("L('Save')", L("Save"), "Speichern")
pruefe("Format-Eintrag", L("Couldn't copy build: %s", "Bla"), "Build konnte nicht kopiert werden: Bla")
pruefe("Mehrzeilig", L("Are you sure you want to delete build:\n%s\nThis cannot be undone.", "Test"), "Soll der Build wirklich gelöscht werden:\nTest\nDas kann nicht rückgängig gemacht werden.")

-- 2. Rueckfall
pruefe("Fehlt: L('nicht vorhanden')", L("nicht vorhanden"), "nicht vorhanden")
pruefe("Fehlt mit Format: L('Level %d', 5)", L("Level %d", 5), "Level 5")

-- 3. Build-Modus: Seitenleiste und obere Leiste
newBuild()
local c = build.controls
pruefe("Reiter Import/Export", c.modeImport.label, "Import/Export")
pruefe("Reiter Notizen", c.modeNotes.label, "Notizen")
pruefe("Reiter Fertigkeitenbaum", c.modeTree.label, "Fertigkeitenbaum")
pruefe("Reiter Berechnungen", c.modeCalcs.label, "Berechnungen")
pruefe("Hauptfertigkeit-Label", c.mainSkillLabel.label, "^7Hauptfertigkeit:")
pruefe("Knopf Zurueck", c.back.label, "<< Zurück")
pruefe("Knopf Speichern", c.save.label, "Speichern")
pruefe("Knopf Speichern unter", c.saveAs.label, "Speichern unter")
pruefe("Stufen-Modus Auto", c.levelScalingButton.label, "Auto")
pruefe("L('Level')", L("Level"), "Stufe")

-- 4. Build-Auswahl (LIST-Modus)
__mainObject__.main:SetMode("LIST", false)
runCallback("OnFrame")
local liste = __mainObject__.main.modes["LIST"]
pruefe("Build-Auswahl Neu", liste.controls.new.label, "Neu")
pruefe("Build-Auswahl Neuer Ordner", liste.controls.newFolder.label, "Neuer Ordner")
pruefe("Build-Auswahl Umbenennen", liste.controls.rename.label, "Umbenennen")
pruefe("Build-Auswahl Loeschen", liste.controls.delete.label, "Löschen")
pruefe("Sortierung Klasse", liste.controls.sort.list[2].label, "Nach Klasse sortieren")
pruefe("Sortierung Stufe", liste.controls.sort.list[4].label, "Nach Stufe sortieren")

-- 5. Umschaltung
sprache:setzeSprache("en")
pruefe("Englisch: L('Calcs')", L("Calcs"), "Calcs")
pruefe("Englisch: L('Sort by Class')", L("Sort by Class"), "Sort by Class")

print(fehler == 0 and "Alle Tests bestanden." or ("%d Fehler."):format(fehler))
os.exit(fehler == 0 and 0 or 1)
