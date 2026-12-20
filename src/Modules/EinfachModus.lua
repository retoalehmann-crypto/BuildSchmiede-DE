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

-- Statustext im Import-Popup (eigene deutsche Texte statt importCodeDetail)
function em:ImportStatus(text)
	if not text or text == "" then
		return ""
	end
	local it = self.bm.importTab
	if it.importCodeValid then
		if it.importCodeSite then
			local seite = buildSites and buildSites.websiteList and buildSites.websiteList[it.importCodeSite]
			return colorCodes.POSITIVE .. s_format(L("Link detected: %s"), seite and seite.label or "?")
		end
		return colorCodes.POSITIVE .. L("Build code detected")
	end
	return colorCodes.NEGATIVE .. L("Invalid input - paste a build code or a link")
end

function em:aktualisiereImport(k)
	local it = self.bm.importTab
	it.controls.importCodeIn:SetText(k.eingabe.buf, true) -- true = Eingabe pruefen
	k.status.label = self:ImportStatus(k.eingabe.buf)
	k.ok.enabled = (it.importCodeValid and not it.importCodeFetching) and true or false
end

function em:Importiere(k)
	local it = self.bm.importTab
	self:aktualisiereImport(k)
	if not k.ok:IsEnabled() then
		return
	end
	-- immer als neuer Build (der offene Build bleibt unveraendert)
	it.controls.importCodeMode.selIndex = 2
	main:ClosePopup()
	it.controls.importCodeGo.onClick()
end

-- Popup "Build importieren": Code oder Link einfuellen, live pruefen
function em:ImportPopup()
	local bm = self.bm
	local it = bm and bm.importTab
	if not it then
		return
	end
	local k = { }
	k.label = new("LabelControl"):LabelControl(nil, {0, 18, 0, 16}, L("^7Paste a build code or a link to a build (e.g. pobb.in):"))
	k.eingabe = new("EditControl"):EditControl(nil, {0, 40, 420, 20}, "", nil, nil, nil, function(buf)
		em:aktualisiereImport(k)
	end, nil, nil, true)
	k.status = new("LabelControl"):LabelControl(nil, {0, 64, 0, 16}, "")
	k.eingabe.enterFunc = function()
		em:Importiere(k)
	end
	k.ok = new("ButtonControl"):ButtonControl(nil, {-45, 92, 120, 20}, L("Import as new build"), function()
		em:Importiere(k)
	end)
	k.ok.enabled = false
	k.cancel = new("ButtonControl"):ButtonControl(nil, {45, 92, 80, 20}, L("Cancel"), function()
		main:ClosePopup()
	end)
	self.importKontrollen = k
	self:aktualisiereImport(k)
	main:OpenPopup(460, 124, L("Import build"), k, "ok", "eingabe")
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
