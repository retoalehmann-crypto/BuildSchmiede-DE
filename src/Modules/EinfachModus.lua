-- Path of Building
--
-- Module: EinfachModus (BuildSchmiede DE)
-- Einfache Ansicht / Expertenansicht fuer den Build-Bildschirm.
--
-- Einfach (Standard):
--   Seitenleiste zeigt nur Fertigkeitenbaum, Fertigkeiten, Gegenstaende,
--   Berechnungen und Konfiguration sowie die beiden Hauptknoepfe
--   "Build-Code kopieren" und "Build importieren".
-- Experte: wie im Original-PoB (alle Knoepfe).
-- Der Umschalter sitzt in der Kopfleiste; die Einstellung wird in
-- Settings.xml (<EinfacheAnsicht an=".."/>) gespeichert.
--
local s_format = string.format
local t_insert = table.insert

-- BuildSchmiede DE: gemeinsamer Import-Dialog (Build-Code oder Link)
local buildImport = require("Modules.BuildImport")
-- BuildSchmiede DE: Kennwerte-Kasten (Lebensbalken, Schaden, Ueberleben)
local schnellansicht = require("Modules.Schnellansicht")

local em = { }

em.KASTEN_Y = 80 -- Oberkante des Kennwerte-Kastens (einfache Ansicht)
em.REIHE = 26 -- Abstand der Knopfreihen

em.an = true -- Standard: einfache Ansicht
em.kopierZeit = 0 -- bis wann "Code kopiert" angezeigt wird
em.KOPIER_DAUER = 4 -- Sekunden

local ERLAUBT_EINFACH = { TREE = true, SKILLS = true, ITEMS = true, CALCS = true, CONFIG = true }
em.ERLAUBT_EINFACH = ERLAUBT_EINFACH

-- Positionen der Seitenleiste (wie im Original in Build.lua)
local function setzeKnopf(knopf, punkt, anker, x, y)
	knopf:SetAnchor(punkt, anker, punkt == "LEFT" and "RIGHT" or "TOPLEFT")
	knopf.x = x
	knopf.y = y
end
em.setzeKnopf = setzeKnopf

function em:Aktiviere(bm)
	self.bm = bm
	local c = bm.controls
	if not c.modeTree then
		return
	end

	if not c.emToggle then
		-- Umschalter in der Kopfleiste, rechts neben den Build-Speicherplaetzen
		c.emToggle = new("ButtonControl"):ButtonControl({"LEFT", c.buildLoadouts, "RIGHT"}, {12, 0, 90, 20}, "", function()
			em:Umschalten()
		end)
		c.emToggle.label = function()
			return em.an and L("Expert") or L("Simple")
		end
		c.emToggle.tooltipText = function()
			if em.an then
				return L("Switch to the expert view (all areas like the original PoB)")
			end
			return L("Switch to the simple view (only the most important areas)")
		end
	end

	if not c.emCode then
		local side = bm.anchorSideBar
		c.emCode = new("ButtonControl"):ButtonControl({"TOPLEFT", side, "TOPLEFT"}, {0, 26, design.KnopfBreite(L("Copy build code"), 140), 20}, L("Copy build code"), function()
			if not em:KopiereCode() then
				main:OpenMessagePopup(L("Error"), L("Could not create a build code."))
			end
		end)
		c.emCode.tooltipText = L("Creates a code for this build and copies it to the clipboard (for sharing, e.g. on Discord)")
		-- BuildSchmiede DE: kurze Beschriftung im einfachen Modus, damit Code + Import in die Leiste passen
		c.emImport = new("ButtonControl"):ButtonControl({"LEFT", c.emCode, "RIGHT"}, {4, 0, design.KnopfBreite(L("Import"), 120), 20}, L("Import"), function()
			em:ImportPopup()
		end)
		c.emImport.tooltipText = L("Paste a build code or a link to a build (e.g. pobb.in)")
		c.emStatus = new("LabelControl"):LabelControl({"LEFT", c.emImport, "RIGHT"}, {10, 4, 0, 16}, "")
		c.emStatus.label = function()
			if GetTime() < em.kopierZeit then
				return colorCodes.POSITIVE .. L("Code copied - paste it with Ctrl+V")
			end
			return ""
		end
		c.emStatus.IsShown = function()
			return em.an
		end
	end
	if not c.emStats then
		-- Kennwerte-Kasten (nur einfache Ansicht), ersetzt dort die Original-Kennwertliste
		c.emStats = schnellansicht.kasten({"TOPLEFT", side, "TOPLEFT"}, {0, em.KASTEN_Y, 300, 0}, bm)
		c.emStats.IsShown = function()
			return em.an
		end
		c.statBox.IsShown = function()
			return not em.an
		end
		c.warnings.IsShown = function()
			return not em.an
		end
	end
	self:anwenden()
end

-- Setzt Seitenleiste und Sichtbarkeit passend zum Modus
function em:anwenden()
	local bm = self.bm
	if not bm or not bm.controls then
		return
	end
	local c = bm.controls
	local side = bm.anchorSideBar
	local an = self.an

	-- nur im Experten-Modus: Import/Export, Notizen, Party, Vergleich, Ziel-Build
	for _, name in ipairs({ "modeImport", "modeNotes", "modeParty", "modeCompare", "modeZielBuild" }) do
		if c[name] then
			c[name].IsShown = function()
				return not em.an
			end
		end
	end
	if c.emCode then
		c.emCode.IsShown = function()
			return em.an
		end
		c.emImport.IsShown = function()
			return em.an
		end
	end

	-- BuildSchmiede DE: Gruppen-UEberschriften und Disclaimer der Navigationsleiste
	if not c.navLabelBuild then
		c.navLabelBuild = new("LabelControl"):LabelControl({"TOPLEFT", side, "TOPLEFT"}, {6, 2, 0, 16}, L("^x8Build"))
		c.navLabelTools = new("LabelControl"):LabelControl({"TOPLEFT", side, "TOPLEFT"}, {6, 110, 0, 16}, L("^x8Tools"))
		c.navDisclaimer = new("LabelControl"):LabelControl({"BOTTOMLEFT", main.anchorMain, "BOTTOMLEFT"}, {6, -6, 0, 16}, L("^x8Unofficial - not affiliated with GGG"))
		for _, name in ipairs({ "navLabelBuild", "navLabelTools", "navDisclaimer" }) do
			c[name].IsShown = function(control)
				return not em.an and (control.anchor.other == nil or control.anchor.other:IsShown()) and control:GetProperty("shown")
			end
		end
	end
	c.navLabelBuild.y = function() return 2 end
	c.navLabelTools.y = function() return 110 end
	c.navDisclaimer.y = function() return -6 end

	if an then
		-- Reihe 1 (0):    Baum | Fertigkeiten | Gegenstaende         (Original-Breiten 100/92/72)
		-- Reihe 2 (26):   Berechnungen | Konfiguration                   (100/110)
		-- Reihe 3 (52):   Build-Code kopieren | Build importieren        (140/120)
		-- dann:           Kennwerte-Kasten, Hauptfertigkeit + Auswahl
		setzeKnopf(c.modeTree, "TOPLEFT", side, 0, 0)
		c.modeCalcs:SetAnchor("TOPLEFT", side, "TOPLEFT")
		c.modeCalcs.x = 0
		c.modeCalcs.y = em.REIHE
		c.modeConfig:SetAnchor("LEFT", c.modeCalcs, "RIGHT")
		c.modeConfig.x = 4
		c.modeConfig.y = 0
		c.emCode:SetAnchor("TOPLEFT", side, "TOPLEFT")
		c.emCode.x = 0
		c.emCode.y = 2 * em.REIHE
		c.emImport:SetAnchor("LEFT", c.emCode, "RIGHT")
		c.emImport.x = 4
		c.emImport.y = 0
		c.emStats:SetAnchor("TOPLEFT", side, "TOPLEFT")
		c.emStats.x = 0
		c.emStats.y = em.KASTEN_Y
		c.mainSkillLabel.y = em.KASTEN_Y + schnellansicht.hoehe(c.emStats, true) + 8
	else
		-- BuildSchmiede DE: Navigationsleiste nach Designstudie 2.0
		-- Abschnitt "Build":     Baum | Fertigkeiten, Items | Berechnungen, Konfiguration | Notizen
		-- Abschnitt "Werkzeuge": Import/Export | Vergleich, Ziel-Build | Gruppe
		local NAV_BREITE, NAV_ABSTAND = 148, 4
		local NAV_HOEHE, NAV_REIHE = 24, 28
		local Y_START, Y_WERKZEUGE = 20, 128
		local function setzeNav(knopf, y, spalte)
			knopf:SetAnchor("TOPLEFT", side, "TOPLEFT")
			knopf.x = spalte * (NAV_BREITE + NAV_ABSTAND)
			knopf.y = y
			knopf.width = NAV_BREITE
			knopf.height = NAV_HOEHE
		end
		setzeNav(c.modeTree, Y_START, 0)
		setzeNav(c.modeSkills, Y_START, 1)
		setzeNav(c.modeItems, Y_START + NAV_REIHE, 0)
		setzeNav(c.modeCalcs, Y_START + NAV_REIHE, 1)
		setzeNav(c.modeConfig, Y_START + 2 * NAV_REIHE, 0)
		setzeNav(c.modeNotes, Y_START + 2 * NAV_REIHE, 1)
		setzeNav(c.modeImport, Y_WERKZEUGE, 0)
		setzeNav(c.modeCompare, Y_WERKZEUGE, 1)
		setzeNav(c.modeZielBuild, Y_WERKZEUGE + NAV_REIHE, 0)
		setzeNav(c.modeParty, Y_WERKZEUGE + NAV_REIHE, 1)
		c.mainSkillLabel.y = Y_WERKZEUGE + 2 * NAV_REIHE + 8
		-- aktiver Eintrag (Designstudie: gold hinterlegt mit linker Goldkante)
		if not em.navAktivGesetzt or em.navAktivGesetzt ~= c then
			em.navAktivGesetzt = c
			for knopfName, modus in pairs({ modeTree = "TREE", modeSkills = "SKILLS", modeItems = "ITEMS",
				modeCalcs = "CALCS", modeConfig = "CONFIG", modeNotes = "NOTES", modeImport = "IMPORT",
				modeCompare = "COMPARE", modeZielBuild = "ZIELBUILD", modeParty = "PARTY" }) do
				if c[knopfName] then
					c[knopfName].aktiv = function()
						return bm.viewMode == modus
					end
				end
			end
		end
	end

	-- verdeckten Bereich schliessen
	if an and bm.viewMode and not ERLAUBT_EINFACH[bm.viewMode] then
		bm.viewMode = "TREE"
	end
end

function em:Umschalten()
	self.an = not self.an
	self:anwenden()
end

-- Erzeugt den PoB-Code des geladenen Builds und legt ihn in die Zwischenablage
function em:KopiereCode()
	local bm = self.bm
	local it = bm and bm.importTab
	if not it or not it.controls.generateCode then
		return false
	end
	it.controls.generateCode.onClick()
	local code = it.controls.generateCodeOut.buf
	if not code or #code == 0 then
		return false
	end
	Copy(code)
	it.controls.generateCodeOut:SetText("")
	self.kopierZeit = GetTime() + self.KOPIER_DAUER
	return true
end

-- Popup "Build importieren": Code oder Link einfuegen, live pruefen
-- BuildSchmiede DE 0.2.3: gemeinsamer Dialog aus Modules/BuildImport.lua
function em:ImportPopup()
	local it = self.bm and self.bm.importTab
	if not it then
		return
	end
	return buildImport.Dialog({
		titel = L("Import build"),
		okText = L("Import as new build"),
		onImport = function(code)
			-- immer als neuer Build (der offene Build bleibt unveraendert)
			it.controls.importCodeIn:SetText(code, true) -- true = Eingabe pruefen
			it.controls.importCodeMode.selIndex = 2
			it.controls.importCodeGo.onClick()
		end,
	})
end

-- Settings.xml
function em:Vormerken(node)
	if node and node.attrib and node.attrib.an ~= nil then
		self.an = node.attrib.an ~= "false"
	end
end

function em:Speicherdaten()
	return { elem = "EinfacheAnsicht", attrib = { an = tostring(self.an) } }
end

return em
