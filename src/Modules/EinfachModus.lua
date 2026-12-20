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
		-- Umschalter in der Kopfleiste rechts neben der Stufe
		c.emToggle = new("ButtonControl"):ButtonControl({"LEFT", c.characterLevel, "RIGHT"}, {10, 0, 90, 20}, "", function()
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
		c.emCode = new("ButtonControl"):ButtonControl({"TOPLEFT", side, "TOPLEFT"}, {0, 26, 140, 20}, L("Copy build code"), function()
			if not em:KopiereCode() then
				main:OpenMessagePopup(L("Error"), L("Could not create a build code."))
			end
		end)
		c.emCode.tooltipText = L("Creates a code for this build and copies it to the clipboard (for sharing, e.g. on Discord)")
		c.emImport = new("ButtonControl"):ButtonControl({"LEFT", c.emCode, "RIGHT"}, {4, 0, 120, 20}, L("Import build"), function()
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
	-- Kennwerte-Kasten unter "Hauptfertigkeit" (nur einfache Ansicht)
	c.emStats = schnellansicht.kasten({"TOPLEFT", side, "TOPLEFT"}, {0, 74, 300, 0}, bm)
	c.emStats.IsShown = function()
		return em.an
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

	if an then
		-- Reihe 1: Baum | Fertigkeiten | Gegenstaende | Berechnungen
		-- Reihe 2: Konfiguration | Build-Code kopieren | Build importieren
		setzeKnopf(c.modeTree, "TOPLEFT", side, 0, 0)
		c.modeConfig:SetAnchor("TOPLEFT", side, "TOPLEFT")
		c.modeConfig.x = 0
		c.modeConfig.y = 26
		c.emCode:SetAnchor("LEFT", c.modeConfig, "RIGHT")
		c.emCode.x = 4
		c.emCode.y = 0
		c.emImport:SetAnchor("LEFT", c.emCode, "RIGHT")
		c.mainSkillLabel.y = 52
	else
		-- wie im Original
		setzeKnopf(c.modeTree, "TOPLEFT", side, 0, 26)
		c.modeConfig:SetAnchor("TOPRIGHT", side, "TOPLEFT")
		c.modeConfig.x = 300
		c.modeConfig.y = 0
		c.mainSkillLabel.y = 80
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
