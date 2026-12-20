-- BuildSchmiede DE - Test fuer die Uebersetzungsschicht (Issue #2)
--
-- Prueft:
--   1. L() liefert Uebersetzungen aus uebersetzungen/de.csv
--   2. fehlende Eintraege bleiben englisch, mit und ohne Formatargumente
--   3. Farbcodes (^7) werden beim Nachschlagen ignoriert
--   4. Die Reiterbeschriftungen der Seitenleiste erscheinen auf Deutsch
--   5. sprache.cfg mit "en" schaltet auf Englisch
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
pruefe("L('Items')", L("Items"), "Items")
pruefe("L('Calcs')", L("Calcs"), "Berechnungen")
pruefe("L('^7Main Skill:')", L("^7Main Skill:"), "^7Hauptfertigkeit:")
pruefe("Fehlt: L('Level')", L("Level"), "Level")
pruefe("Fehlt mit Format: L('Level %d', 5)", L("Level %d", 5), "Level 5")

newBuild()
local c = build.controls
pruefe("Reiter Import/Export", c.modeImport.label, "Import/Export")
pruefe("Reiter Notizen", c.modeNotes.label, "Notizen")
pruefe("Reiter Fertigkeitenbaum", c.modeTree.label, "Fertigkeitenbaum")
pruefe("Reiter Berechnungen", c.modeCalcs.label, "Berechnungen")
pruefe("Hauptfertigkeit-Label", c.mainSkillLabel.label, "^7Hauptfertigkeit:")

sprache:setzeSprache("en")
pruefe("Englisch: L('Calcs')", L("Calcs"), "Calcs")

print(fehler == 0 and "Alle Tests bestanden." or ("%d Fehler."):format(fehler))
os.exit(fehler == 0 and 0 or 1)
