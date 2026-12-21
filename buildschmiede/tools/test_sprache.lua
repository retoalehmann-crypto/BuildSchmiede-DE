-- BuildSchmiede DE - Test fuer die Uebersetzungsschicht (Issues #2 und #3)
--
-- Prueft:
--   1. L() liefert Uebersetzungen aus uebersetzungen/de.csv
--   2. fehlende Eintraege bleiben englisch, mit und ohne Formatargumente
--   3. Farbcodes (^7) werden beim Nachschlagen ignoriert
--   4. Seitenleiste, obere Leiste (Charakter, Stufe) und Build-Auswahl auf Deutsch
--   5. Reiter Fertigkeiten (Issue #3, Teil 2): Listen, Dropdowns, Knopfbreiten
--   6. sprache:setzeSprache("en") schaltet zurueck auf Englisch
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
pruefe("Fehlt mit Format: L('Level %d chars', 5)", L("Level %d chars", 5), "Level 5 chars")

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

-- 5. Reiter Fertigkeiten
local st = build.skillsTab
pruefe("Fertigkeitsgruppen-Label", st.controls.groupList.label, "^7Fertigkeitsgruppen:")
pruefe("Knopf Loeschen (Gruppe)", st.controls.groupList.controls.delete.label, "Löschen")
pruefe("Knopf Alle loeschen", st.controls.groupList.controls.deleteAll.label, "Alle löschen")
pruefe("Knopf Neu (Gruppe)", st.controls.groupList.controls.new.label, "Neu")
pruefe("Tipp Titel", st.controls.groupTip.label:sub(1, 22), "^7Tipps zur Bedienung:")
pruefe("Gemmen-Optionen-Label", st.controls.optionSection.label, "Gemmen-Optionen")
pruefe("Dropdown Sortierung Gesamt-DPS", st.controls.sortGemsByDPSFieldControl.list[1].label, "Gesamt-DPS")
pruefe("Dropdown Sortierung Kombinierter DPS", st.controls.sortGemsByDPSFieldControl.list[2].label, "Kombinierter DPS")
pruefe("Dropdown Sortierung Treffer-DPS", st.controls.sortGemsByDPSFieldControl.list[3].label, "Treffer-DPS")
pruefe("Dropdown Sortierung Schaden ueber Zeit", st.controls.sortGemsByDPSFieldControl.list[5].label, "Schaden über Zeit")
pruefe("Dropdown Sortierung Verkraftbarer Schaden", st.controls.sortGemsByDPSFieldControl.list[9].label, "Verkraftbarer Schaden")
pruefe("Dropdown Gem-Typ Alle", st.controls.showSupportGemTypes.list[1].label, "Alle")
pruefe("Dropdown Gem-Typ Regulaer", st.controls.showSupportGemTypes.list[2].label, "Regulär")
pruefe("Dropdown Gem-Typ Aussergewoehnlich", st.controls.showSupportGemTypes.list[3].label, "Außergewöhnlich")
pruefe("Dropdown Gemmenstufe Normales Maximum", st.controls.defaultLevel.list[1].label, "Normales Maximum")
pruefe("Dropdown Gemmenstufe Verderbtes Maximum", st.controls.defaultLevel.list[2].label, "Verderbtes Maximum")
pruefe("Dropdown Gemmenstufe Erwecktes Maximum", st.controls.defaultLevel.list[3].label, "Erwecktes Maximum")
pruefe("Dropdown Gemmenstufe Charakterstufe", st.controls.defaultLevel.list[4].label, "An Charakterstufe anpassen")
pruefe("Dropdown Gemmenstufe Stufe 1", st.controls.defaultLevel.list[5].label, "Stufe 1")
pruefe("Gemmenstufe Beschreibung mehrzeilig", st.controls.defaultLevel.list[2].description:find("Erweckte Gemmen", 1, true) ~= nil, true)
pruefe("Farbcode nach Leerzeichen", L("  ^9(Current)"), "  ^9(aktuell)")
pruefe("Format Sondergruppe", L("Enable %s:", "Feuerball"), "Feuerball aktivieren:")
local ssl = new("SkillSetListControl"):SkillSetListControl(nil, {0, 50, 350, 200}, st)
pruefe("Skill-Sets Knopf Kopieren", ssl.controls.copy.label, "Kopieren")
pruefe("Skill-Sets Knopf Loeschen", ssl.controls.delete.label, "Löschen")
pruefe("Skill-Sets Knopf Umbenennen", ssl.controls.rename.label, "Umbenennen")
pruefe("Skill-Sets Knopf Neu", ssl.controls.new.label, "Neu")
-- Nachtrag: Texte aus sammle_ui_texte.py
pruefe("Quelle-Label", L("^7Source: "), "^7Quelle: ")
pruefe("Eigene Modifikatoren", L("Custom Modifiers"), "Eigene Modifikatoren")
pruefe("Aktive Fertigkeit Nr.", L("^7Active Skill #%d:", 2), "^7Aktive Fertigkeit Nr. 2:")
pruefe("Kreaturfertigkeit", L("^7Active Skill #%d's Main Minion Skill:", 1), "^7Haupt-Kreaturfertigkeit von Fertigkeit Nr. 1:")
pruefe("Inaktive Gemmen", L("^7Inactive Gems:"), "^7Inaktive Gemmen:")
pruefe("Rueckfrage Loeschen", L("Are you sure you want to delete '%s'?", "Frostblitz"), "Soll 'Frostblitz' wirklich gelöscht werden?")
pruefe("Count-Hinweis mit Backticks", L("^8Note: `count` integer value scales the DPS of associated skill by a scalar."):sub(1, 31), "^8Hinweis: Der ganzzahlige Wert")

-- 5b. Reiter Gegenstaende
local it = build.itemsTab
pruefe("Gegenstandsliste Sortieren", it.controls.itemList.controls.sort.label, "Sortieren")
pruefe("Gegenstandsliste Ungenutzte", it.controls.itemList.controls.deleteUnused.label, "Ungenutzte lösch.")
pruefe("Gegenstandsliste Alle", it.controls.itemList.controls.deleteAll.label, "Alle lösch.")
pruefe("Hilfetext (Langstring)", it.controls.displayItemTip.label:sub(1, 32), "^7Doppelklicke auf einen Gegenst")
pruefe("Knopf Herstellen", L("Craft item..."), "Gegenstand herstellen...")
pruefe("Knopf Implizite", L("Implicits"), "Implizite Modifikatoren")
pruefe("Knopf Wertebereiche", L("Roll Ranges"), "Wertebereiche")
pruefe("Label Modifikator", L("^7Modifier:"), "^7Modifikator:")
pruefe("Label Seltenheit", L("Rarity:"), "Seltenheit:")
pruefe("Label Verzauberung", L("^7Enchantment:"), "^7Verzauberung:")
pruefe("Quelle ohne Leerzeichen", L("^7Source:"), "^7Quelle:")
pruefe("Quelle mit Leerzeichen", L("Source: "), "Quelle: ")
pruefe("Satzpaar Handelsmarkt", L("^7Contains searches from the official trading site to help find") .. " " .. L("^7similar or better items for this build"), "^7Enthält Suchen vom offiziellen Handelsmarkt, um ^7ähnliche oder bessere Gegenstände für diesen Build zu finden")
pruefe("Knopf Salben", L("Anoint..."), "Salben...")
pruefe("Rueckfrage alle Gegenstaende", L("Are you sure you want to delete all items in this build?"), "Sollen wirklich alle Gegenstände in diesem Build gelöscht werden?")

-- 5c. Menues, Fenster, obere Leiste
pruefe("Loadout verwalten", L("Manage Loadouts"), "Loadouts verwalten")
pruefe("Loadout erstellen", L("Create Custom Loadout"), "Eigenes Loadout erstellen")
pruefe("Loadout loeschen", L("Delete Loadout"), "Loadout löschen")
pruefe("Ausrüstung löschen", L("Delete equipment:"), "Ausrüstung löschen:")
pruefe("Juwelen löschen", L("Delete jewels:"), "Juwelen löschen:")
pruefe("Fertigkeiten löschen", L("Delete skills:"), "Fertigkeiten löschen:")
pruefe("Widerstaende", L("RESISTS"), "WIDERSTÄNDE")
pruefe("Bewegungstempo", L("MOVEMENT SPEED"), "BEWEGUNGSTEMPO")
pruefe("Kreaturenwerte", L("Minion Stats"), "Kreaturenwerte")
pruefe("Spektralgeist-Bibliothek", L("Spectre Library"), "Spektralgeister-Bibliothek")
pruefe("Spektralgeister verwalten", L("Manage Spectres..."), "Spektralgeister verwalten...")
pruefe("Knopf Start", L("Start"), "Start")
pruefe("Knopf Fertig", L("Done"), "Fertig")
pruefe("Knopf Nicht speichern", L("Don't Save"), "Nicht speichern")
pruefe("Knopf Aenderungen speichern", L("Save Changes"), "Änderungen speichern")
pruefe("Knopf Build teilen", L("Build Sharing"), "Build teilen")
pruefe("Knopf Teilen", L("Share"), "Teilen")
pruefe("Knopf Erzeugen", L("Generate"), "Erzeugen")
pruefe("Knopf Optionen", L("Options"), "Optionen")
pruefe("Knopf Ueber", L("About"), "Über")
pruefe("Knopf Hilfe", L("Help (web)"), "Hilfe (Web)")
pruefe("Knopf OK", L("Ok"), "OK")
pruefe("Reiter Ähnliche Builds", L("Similar Builds"), "Ähnliche Builds")
pruefe("Reiter Charakter importieren", L("Character Import"), "Charakter importieren")
pruefe("Import nach Kontoname", L("Import By Account Name"), "Nach Kontonamen importieren")
pruefe("Satz Fertigkeitenbaum ueberschreiben", L("Importing the passive tree will overwrite your current tree."), "Der Import überschreibt deinen Fertigkeitenbaum.")
pruefe("Satz Vergleichs-Build", L("Failed to import build for comparison."), "Der Build für den Vergleich konnte nicht importiert werden.")
pruefe("Satz Spektralgeist aktiv", L("^7Raise Spectre gem for their buffs and curses to activate"), "^7„Spektralgeist erheben“ zugeordnet sein, damit ihre Verstärkungen und Flüche wirken")
pruefe("Semikolon im Schluessel (\\;)", L("Note: this code can be very long; you can use 'Share' to shrink it."), "Hinweis: Dieser Code kann sehr lang sein. Mit „Teilen“ wird er kürzer.")
pruefe("Hex-Farbe bleibt", L("^x50E050Update Ready"), "^x50E050Update bereit")
pruefe("Zauberzeit mit Hex", L("^x7F7F7FCast Time: ^7Instant"), "^x7F7F7FZauberzeit: ^7Sofort")
pruefe("Zeilenumbruch in Notiz", L("Tip: After you finish importing a character, make sure you update the bandit choice,\nas it can only be imported by logging in above."), "Tipp: Prüfe nach dem Import, dass die Banditenwahl stimmt.\nSie lässt sich nur über die Anmeldung oben importieren.")
pruefe("Knopf Aktualisieren", L("Update"), "Aktualisieren")
pruefe("Label Default", L("Default"), "Standard")
pruefe("Label Geteilte Gegenstaende", L("^7Shared items:"), "^7Geteilte Gegenstände:")

-- 5d. Fertigkeitenbaum
pruefe("Knopf Reset Tree", L("Reset Tree"), "Baum zurücksetzen")
pruefe("Knopf Reset Tree/Tattoos", L("Reset Tree/Tattoos"), "Baum/Tattoos zurücksetzen")
pruefe("Knopf Remove All Tattoos", L("Remove All Tattoos"), "Alle Tattoos entfernen")
pruefe("Knopf Reset Node", L("Reset Node"), "Knoten zurücksetzen")
pruefe("Knopf Import Tree", L("Import Tree"), "Baum importieren")
pruefe("Knopf Export Tree", L("Export Tree"), "Baum exportieren")
pruefe("Knopf Timeless Jewel", L("Find Timeless Jewel"), "Immerwährendes Juwel suchen")
pruefe("Knopf PoEURL", L("Shrink with PoEURL"), "Mit PoEURL verkürzen")
pruefe("Knopf Baum verwalten", L("Manage Passive Trees"), "Fertigkeitenbäume verwalten")
pruefe("Knopf Klassenwechsel", L("Class Change"), "Klassenwechsel")
pruefe("Label Vergleichen", L("Compare:"), "Vergleichen:")
pruefe("Farbcode vor Umwandeln", L("^5Convert"), "^5Umwandeln")
pruefe("Satz Version umwandeln", L("Convert to Version %s", "3.25"), "In Version 3.25 umwandeln")
pruefe("Rueckfrage alle Bäume", L("Convert will replace all trees that are not Version %s.\nThis action cannot be undone.\n", "3.25"), "Umwandeln ersetzt alle Bäume, die nicht Version 3.25 sind.\nDas lässt sich nicht rückgängig machen.\n")
pruefe("Satz Ersatzknoten", L("^7Fallback Nodes"), "^7Ersatzknoten")
pruefe("Satz Hingabe", L("^7Devotion modifiers:"), "^7Hingabe-Modifikatoren:")
pruefe("Satz Semikolon Juwel", L("^7The socket must be allocated on your current tree; if it isn't, the jewel is only added to your item list."), "^7Die Fassung muss in deinem aktuellen Baum belegt sein. Ist sie es nicht, wird das Juwel nur deiner Gegenstandsliste hinzugefügt.")
pruefe("Tipp Rechtsklick Tattoo", L("Tip: Right click to edit the %s for this node", L("tattoo")), "Tipp: Rechtsklick, um Tattoo dieses Knotens zu bearbeiten")
pruefe("Runenveredelung", L("runegraft"), "Runenveredelung")
pruefe("Satz PoEURL Fehler", L("Failed to get PoEURL link. Try again later."), "PoEURL-Link nicht erreichbar. Versuche es später erneut.")
pruefe("Baum-Link", L("Passive tree link:"), "Fertigkeitenbaum-Link:")
pruefe("Alte Tattoos", L("Show Legacy Tattoos:"), "Alte Tattoos anzeigen:")

-- 5e. Berechnungen, Vergleich, Handel, Gruppe, Konfiguration
pruefe("Config: Raserei-Ladungen", L("# of Frenzy Charges (if not maximum):"), "Anzahl Rasereiladungen (falls nicht Maximum):")
pruefe("Config: Farbcodes", L("# of Empty ^xE05030Red^7 Sockets"), "Anzahl leerer ^xE05030roter^7 Fassungen")
pruefe("Config: Frage", L("Are you Elusive?"), "Bist du Flüchtig?")
pruefe("Config: Begleiter", L("Are you Bleeding?"), "Blutest du?")
pruefe("Config: Minion-Leben", L("Minion is always on Full ^x88FFFFEnergy Shield?"), "Hat die Kreatur immer volles ^x88FFFFEnergieschild?")
pruefe("Config: Heralt", L("Herald of Agony:"), "Bote der Agonie:")
pruefe("Config: Ausprägung", L("Aspect of the Cat:"), "Ausprägung der Katze:")
pruefe("Config: Formel bleibt", L("# Carrion Golem = # Chaos Golem:"), "# Carrion Golem = # Chaos Golem:")
pruefe("Vergleich: Spalte", L("Unbuffed"), "Ohne Buffs")
pruefe("Vergleich: Nur Unterschiede", L("Show only differences"), "Nur Unterschiede anzeigen")
pruefe("Vergleich: Vergleich mit", L("^7Compare with:"), "^7Vergleichen mit:")
pruefe("Vergleich: Unterschied", L("^7Difference"), "^7Unterschied")
pruefe("Handel: Suche laeuft", L("Searching..."), "Suche …")
pruefe("Handel: Login", L("You must log in to use the search feature"), "Du musst dich anmelden, um die Suchfunktion zu verwenden")
pruefe("Config: Browser", L("Mod Browser"), "Modifikator-Browser")
pruefe("Config: Ja", L("Yes"), "Ja")
pruefe("Config: Nein", L("No"), "Nein")
pruefe("Gruppe: Kampf", L("Party"), "Gruppe")

-- 6. Umschaltung
pruefe("Sprachknopf vorhanden", __mainObject__.main.controls.language ~= nil, true)
pruefe("Sprachknopf Beschriftung", __mainObject__.main.controls.language.label, "Menü: Deutsch")
pruefe("Knopftext deutsch", sprache:knopfText(), "Menü: Deutsch")
pruefe("wechseln -> en", sprache:wechseln(), "en")
pruefe("Englisch: Knopftext", sprache:knopfText(), "Menu: English")
pruefe("Englisch: Neustart-Hinweis", L("^7Language changed, restarting..."), "^7Language changed, restarting...")
pruefe("Englisch: Sprachknopftext", sprache:knopfText(), "Menu: English")
pruefe("wechseln -> de", sprache:wechseln(), "de")
pruefe("Deutsch: Knopftext wieder", sprache:knopfText(), "Menü: Deutsch")
pruefe("Deutsch: Neustart-Hinweis", L("^7Language changed, restarting..."), "^7Sprache geändert, Neustart läuft...")
pruefe("setzeSprache ungueltig", sprache:setzeSprache("fr"), false)
pruefe("Sprache nach ungueltig", sprache.aktiv, "de")

-- 6b. Sprache in Settings.xml speichern und laden (Issue #4)
local echtPfad = __mainObject__.main.userPath
os.execute("mkdir -p /tmp/bstest")
__mainObject__.main.userPath = "/tmp/bstest/"
sprache:setzeSprache("en")
local gespeichertOk = pcall(function()
	__mainObject__.main:SaveSettings()
end)
local h = io.open("/tmp/bstest/Settings.xml", "r")
local settingsInhalt = h and h:read("*a") or ""
if h then
	h:close()
end
pruefe("Settings: Speichern ohne Fehler", gespeichertOk, true)
pruefe("Settings: Sprache gespeichert", settingsInhalt:find('language="en"', 1, true) ~= nil, true)
sprache:setzeSprache("de")
local geladenOk = pcall(function()
	__mainObject__.main:LoadSettings(true)
end)
pruefe("Settings: Laden ohne Fehler", geladenOk, true)
pruefe("Settings: Sprache geladen", sprache.aktiv, "en")
__mainObject__.main.userPath = echtPfad
os.remove("/tmp/bstest/Settings.xml")
sprache:setzeSprache("de")
sprache:setzeSprache("en")
pruefe("Englisch: L('Calcs')", L("Calcs"), "Calcs")
pruefe("Englisch: L('Sort by Class')", L("Sort by Class"), "Sort by Class")
pruefe("Englisch: L('Full DPS')", L("Full DPS"), "Full DPS")
pruefe("Englisch: L('Manage Skill Sets')", L("Manage Skill Sets"), "Manage Skill Sets")
pruefe("Englisch: L('  ^9(Current)')", L("  ^9(Current)"), "  ^9(Current)")
pruefe("Englisch: L('Implicits')", L("Implicits"), "Implicits")
pruefe("Englisch: L('Rarity:')", L("Rarity:"), "Rarity:")

-- Teil 9: Kennwerte-Seitenleiste (Modules/BuildDisplayStats.lua, Issue #3 / Schritt 3)
local bdsOk, bds = pcall(require, "Modules.BuildDisplayStats")
pruefe("Kennwerte: Modul laedt", bdsOk, true)
if bdsOk then
	local labels = {}
	for _, ds in ipairs(bds.displayStats) do
		if ds.stat then
			labels[ds.stat] = ds.label
		end
	end
	local minLabels = {}
	for _, ds in ipairs(bds.minionDisplayStats) do
		if ds.stat then
			minLabels[ds.stat] = ds.label
		end
	end
	pruefe("Kennwerte: Leben", labels.Life, "Maximales Leben")
	pruefe("Kennwerte: Energieschild", labels.EnergyShield, "Energieschild")
	pruefe("Kennwerte: Mana", labels.Mana, "Maximales Mana")
	pruefe("Kennwerte: Staerke", labels.Str, "Stärke")
	pruefe("Kennwerte: Geschicklichkeit", labels.Dex, "Geschicklichkeit")
	pruefe("Kennwerte: Intelligenz", labels.Int, "Intelligenz")
	pruefe("Kennwerte: Ruestung", labels.Armour, "Rüstung")
	pruefe("Kennwerte: Feuerwiderstand", labels.FireResist, "Feuerwiderstand")
	pruefe("Kennwerte: Blockchance", labels.EffectiveBlockChance, "Blockchance")
	pruefe("Kennwerte: Bewegungstempo", labels.EffectiveMovementSpeedMod, "Bewegungstempo-Modifikator")
	pruefe("Kennwerte: Treffer", labels.AverageHit, "Ø Treffer")
	pruefe("Kennwerte: Gesamt-DPS", labels.FullDPS, "Gesamt-DPS")
	pruefe("Kennwerte: eHP", labels.TotalEHP, "Verkraftbarer Schaden")
	pruefe("Kennwerte: Kreaturleben", minLabels.Life, "Maximales Leben")
	end
sprache:setzeSprache("en")
package.loaded["Modules.BuildDisplayStats"] = nil -- wie Neustart: Modul neu auswerten
if bdsOk then
	local enLabels = {}
	for _, ds in ipairs(require("Modules.BuildDisplayStats").displayStats) do
		if ds.stat then
			enLabels[ds.stat] = ds.label
		end
	end
	pruefe("Englisch: Kennwerte Leben", enLabels.Life, "Total Life")
	pruefe("Englisch: Kennwerte Gesamt-DPS", enLabels.FullDPS, "Full DPS")
	pruefe("Englisch: Kennwerte Geschicklichkeit", enLabels.Dex, "Dexterity")
end
pruefe("Englisch: Immun-Suffix", L("Immune"), "Immune")
pruefe("Englisch: Waechter-Suffix", L("Guard"), "Guard")
sprache:setzeSprache("de")
pruefe("Kennwerte: Immun-Suffix", L("Immune"), "Immun")
pruefe("Kennwerte: Waechter-Suffix", L("Guard"), "Wächter")
pruefe("Kennwerte: Warnhinweis Stärke", L("You do not meet the Strength requirement of ") .. "Gem", "Anforderung Stärke nicht erfüllt: Gem")

-- Teil 10: Sprachknopf sichtbar (war von der Versionszeile verdeckt) und Menuesprache in den Optionen
do
	local datei = io.open("Modules/Main.lua")
	local quelle = datei:read("*a")
	datei:close()
	local breite = quelle:match('controls%.language = new%("ButtonControl"%).-{144, 0, (%d+), 20}')
	local xVer = quelle:match('controls%.versionLabel = new%("LabelControl"%).-{(%d+), %-2, 0, 16}')
	local xFork = quelle:match('controls%.forkLabel = new%("LabelControl"%).-{(%d+), %-26, 0, 16}')
	pruefe("Sprachknopf Breite", tonumber(breite), 110)
	pruefe("Sprachknopf sichtbar: Versionszeile rechts davon", tonumber(xVer) ~= nil and tonumber(xVer) >= 144 + 110, true)
	pruefe("Sprachknopf sichtbar: Fork-Zeile rechts davon", tonumber(xFork) ~= nil and tonumber(xFork) >= 144 + 110, true)
end
do
	local popupControls
	local altOpen = __mainObject__.main.OpenPopup
	__mainObject__.main.OpenPopup = function(self, w, h, t, c)
		popupControls = c
		return { controls = c }
	end
	local okOpt, errOpt = pcall(function()
		__mainObject__.main:OpenOptionsPopup()
	end)
	__mainObject__.main.OpenPopup = altOpen
	pruefe("Optionen: Fenster baut", okOpt, true)
	if okOpt then
		pruefe("Optionen: Menuesprache vorhanden", popupControls.sprache ~= nil, true)
		pruefe("Optionen: Label Menuesprache", popupControls.spracheLabel and popupControls.spracheLabel.label, "^7Menüsprache:")
		pruefe("Optionen: Auswahl deutsch", __mainObject__.main.spracheWahl, "de")
		pruefe("Optionen: Tooltip", popupControls.sprache.tooltipText, "Oberflächensprache. Nach dem Speichern startet das Programm neu und öffnet den aktuellen Build wieder.")
	end
	pruefe("L('^7Menu language:')", L("^7Menu language:"), "^7Menüsprache:")
	pruefe("L Farbcode: Update-Hinweis", L("^x50E050Update available"), "^x50E050Update verfügbar")
	pruefe("L Farbcode: unbekannt bleibt", L("^x123456UnbekanntXYZ"), "^x123456UnbekanntXYZ")
end

print(fehler == 0 and "Alle Tests bestanden." or ("%d Fehler."):format(fehler))
os.exit(fehler == 0 and 0 or 1)
