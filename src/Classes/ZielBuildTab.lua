-- Path of Building
--
-- Class: Ziel-Build-Reiter (BuildSchmiede DE, Issue #14)
-- Ziel-Build laden (Build-Code oder Link), mit dem aktuellen Build vergleichen
-- und Abweichungen im Fertigkeitenbaum anklickbar anzeigen.
--
local s_format = string.format
local t_insert = table.insert
local m_max = math.max

local zielBuild = require("Modules.ZielBuildVergleich")
local CompareEntry = require("Classes.CompareEntry")

local zeilenHoehe = 17

local function zahl(x)
	x = tonumber(x) or 0
	local ganz, nach = s_format("%.1f", x):match("^(%-?)(%d+)%.(.)$")
	local gruppen = ganz:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", ""):gsub("%.$", "")
	if nach == "0" then
		return gruppen
	end
	return gruppen .. "," .. nach
end

local function artText(art)
	return art ~= "" and (" (" .. art .. ")") or ""
end

local function kostenText(kosten)
	if kosten then
		return s_format("%d %s", kosten, L("points"))
	end
	return L("not connected")
end

-- Klickbare Ergebniszeile
local ZielZeileClass = newClass("ZielZeile", "LabelControl")
function ZielZeileClass:ZielZeile(anchor, rect, label)
	self:LabelControl(anchor, rect, label)
	return self
end
function ZielZeileClass:IsMouseOver()
	if not self:IsShown() or not self.klick then
		return false
	end
	return self:IsMouseInBounds()
end
function ZielZeileClass:Draw(viewPort, noTooltip)
	if self.klick and self:IsMouseOver() then
		local x, y = self:GetPos()
		local w, h = self:GetSize()
		SetDrawColor(0.3, 0.3, 0.3)
		DrawImage(nil, x - 6, y - 1, w + 12, h + 2)
	end
	SetDrawColor(1, 1, 1)
	LabelControl.Draw(self, viewPort, noTooltip)
end
function ZielZeileClass:OnKeyDown(key)
	if key == "LEFT" and self.klick then
		self.klick()
		return self
	end
end

local ZielBuildTabClass = newClass("ZielBuildTab", "ControlHost", "Control")

function ZielBuildTabClass:ZielBuildTab(build)
	self:ControlHost()
	self:Control()
	self.build = build
	self.targetCode = nil
	self.zielEntry = nil
	self.status = "^7"
	self.liste = { }
	self.zeilen = { }
	self.scroll = 0
	self.alleAnzeigen = false

	self.controls.einleitung = new("LabelControl"):LabelControl({ "TOPLEFT", self, "TOPLEFT" }, { 10, 10, 0, 16 },
		L("^7Load a target build from a build code or link (e.g. poe.ninja, pobb.in, pob.codes, Maxroll)."))
	self.controls.einleitung2 = new("LabelControl"):LabelControl({ "TOPLEFT", self.controls.einleitung, "BOTTOMLEFT" }, { 0, 2, 0, 16 },
		L("^7It is compared with your build. Your build is not changed."))
	self.controls.codeLabel = new("LabelControl"):LabelControl({ "TOPLEFT", self.controls.einleitung2, "BOTTOMLEFT" }, { 0, 10, 0, 16 },
		L("^7Build code or link:"))
	self.controls.editCode = new("EditControl"):EditControl({ "TOPLEFT", self.controls.codeLabel, "BOTTOMLEFT" }, { 0, 4, 520, 20 }, "", nil, "%Z", 4000)
	self.controls.laden = new("ButtonControl"):ButtonControl({ "LEFT", self.controls.editCode, "RIGHT" }, { 8, 0, 90, 20 }, L("Load"), function()
		self:Laden()
	end)
	self.controls.vergleichen = new("ButtonControl"):ButtonControl({ "TOPLEFT", self.controls.editCode, "BOTTOMLEFT" }, { 0, 10, 110, 20 }, L("Compare"), function()
		self:Vergleichen()
	end)
	self.controls.loesen = new("ButtonControl"):ButtonControl({ "LEFT", self.controls.vergleichen, "RIGHT" }, { 8, 0, 110, 20 }, L("Unlink Target"), function()
		self:Loesen()
	end)
	self.controls.weitere = new("ButtonControl"):ButtonControl({ "LEFT", self.controls.loesen, "RIGHT" }, { 16, 0, 160, 20 }, L("Show All Nodes"), function()
		self.alleAnzeigen = not self.alleAnzeigen
		self.scroll = 0
		self:ZeilenBauen()
	end)
	self.controls.weitere.shown = false
	self.controls.status = new("LabelControl"):LabelControl({ "TOPLEFT", self.controls.vergleichen, "BOTTOMLEFT" }, { 0, 6, 0, 16 }, self.status)
	self.controls.hinweis = new("LabelControl"):LabelControl({ "TOPLEFT", self.controls.status, "BOTTOMLEFT" }, { 0, 4, 0, 16 },
		L("^7Click a node to search for it in the passive tree. Scroll with the mouse wheel."))
	self.controls.hinweis.shown = false
	self.zeilenTop = self.controls.hinweis
	self:ZeilenBauen()
	return self
end

-- Gespeicherter Ziel-Code im Build-File
function ZielBuildTabClass:Load(xml, fileName)
	if xml.attrib and xml.attrib.targetCode and xml.attrib.targetCode ~= "" then
		self.targetCode = xml.attrib.targetCode
		self.controls.editCode:SetText(self.targetCode)
		self.status = L("^7Target build saved. Click \"Compare\" to load it.")
	end
end

function ZielBuildTabClass:Save(xml)
	if self.targetCode and self.targetCode ~= "" then
		xml.attrib = xml.attrib or { }
		xml.attrib.targetCode = self.targetCode
	end
end

function ZielBuildTabClass:Loesen()
	self.targetCode = nil
	self.zielEntry = nil
	self.controls.editCode:SetText("")
	self.status = L("^7Unlinked from the target build.")
	self.liste = { }
	self:ZeilenBauen()
	self.modFlag = true
	self.build.modFlag = true
end

function ZielBuildTabClass:Laden()
	local text = self.controls.editCode.buf
	self.status = L("^7Loading target build...")
	zielBuild.Laden(text, function(ok, inhalt)
		if not ok then
			self.status = "^xCC6666" .. inhalt
			return
		end
		local okEntry, entry = pcall(function()
			return new("CompareEntry"):CompareEntry(inhalt, L("Target Build"))
		end)
		if not okEntry or not entry or not entry.spec or not entry.calcsTab or not entry.calcsTab.mainOutput then
			self.status = L("^xCC6666The build could not be opened.")
			return
		end
		self.zielEntry = entry
		-- Ziel als Build-Code festhalten (stabil, auch wenn der Link später
		-- einen anderen Charakterstand liefert)
		self.targetCode = zielBuild.AlsCode(inhalt)
		self.controls.editCode:SetText(self.targetCode)
		self.modFlag = true
		self.build.modFlag = true
		self:Vergleichen()
	end)
end

function ZielBuildTabClass:Vergleichen()
	if not self.zielEntry then
		if (self.controls.editCode.buf or ""):match("%S") then
			self:Laden()
		else
			self.status = L("^7Enter a target build first.")
		end
		return
	end
	local build = self.build
	local baum = zielBuild.BaumVergleich(build.spec, self.zielEntry.spec)
	local gemmen, gemInfo = zielBuild.GemmenVergleich(build.skillsTab, self.zielEntry.skillsTab)
	local eigenWerte = zielBuild.Kennwerte(build.calcsTab and build.calcsTab.mainOutput)
	local zielWerte = zielBuild.Kennwerte(self.zielEntry:GetOutput())

	self.liste = { }
	local function kopf(text)
		t_insert(self.liste, { kopf = true, text = text })
	end
	local function zeile(text, klick)
		t_insert(self.liste, { text = text, klick = klick })
	end

	kopf(L("Passive Tree"))
	if baum.hinweis then
		zeile("^7" .. baum.hinweis)
	end
	zeile(s_format(L("^7Allocated points: your build %d, target %d"), baum.anzahlEigen, baum.anzahlZiel))
	if #baum.fehlend == 0 and #baum.ueberzaehlig == 0 then
		zeile(L("^x50E050Done: Your passive tree matches the target build."))
	end
	if #baum.fehlend > 0 then
		kopf(s_format(L("Missing nodes (%d)"), #baum.fehlend))
		for _, k in ipairs(baum.fehlend) do
			zeile(s_format("^xFFCC66%s%s  ^7%s", k.name, artText(k.art), kostenText(k.kosten)), function()
				self:ImBaumZeigen(k.name)
			end)
		end
	end
	if #baum.ueberzaehlig > 0 then
		kopf(s_format(L("Extra nodes (%d)"), #baum.ueberzaehlig))
		for _, k in ipairs(baum.ueberzaehlig) do
			zeile(s_format("^xCC6666%s%s  ^7%s", k.name, artText(k.art), kostenText(k.kosten)), function()
				self:ImBaumZeigen(k.name)
			end)
		end
	end

	kopf(L("Gems"))
	if #gemmen == 0 then
		zeile(L("^x50E050Done: All gems of the target build are present."))
	end
	for _, g in ipairs(gemmen) do
		if g.status == "fehlt" then
			zeile(s_format("^xFFCC66%s  ^7%s %d, %s %d", g.name, L("missing, target:"), g.stufeZiel, L("Quality"), g.qualitaetZiel), function()
				build.viewMode = "SKILLS"
			end)
		else
			zeile(s_format("^xFFAA66%s  ^7%s %d/%d, %s %d/%d", g.name, L("you"), g.stufeEigen, g.qualitaetEigen, L("target"), g.stufeZiel, g.qualitaetZiel), function()
				build.viewMode = "SKILLS"
			end)
		end
	end
	if (gemInfo.unbekanntZiel or 0) > 0 then
		zeile(s_format(L("^x7FB0E0%d gems are unknown to PoB (e.g. from a new league) and are skipped."), gemInfo.unbekanntZiel))
	end

	kopf(L("Stats"))
	local dpsHinweis = zielBuild.DpsHinweis(eigenWerte[4] and eigenWerte[4].wert, zielWerte[4] and zielWerte[4].wert)
	if dpsHinweis then
		zeile(dpsHinweis)
	end
	for i, w in ipairs(eigenWerte) do
		local z = zielWerte[i].wert or 0
		local e = w.wert or 0
		local farbe = (e + 0.001 >= z) and "^x50E050" or "^xCC6666"
		zeile(s_format("%s%s  ^7%s %s, %s %s", farbe, w.name, L("your build:"), zahl(e), L("target:"), zahl(z)))
	end

	self.status = "^7" .. s_format(L("Compared with: %s"), self.zielEntry.buildName or L("Target Build"))
	self.scroll = 0
	self:ZeilenBauen()
end

function ZielBuildTabClass:ImBaumZeigen(name)
	local treeTab = self.build.treeTab
	local muster = "^" .. name:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1") .. "$"
	self.build.viewMode = "TREE"
	if treeTab and treeTab.controls and treeTab.controls.treeSearch then
		treeTab.controls.treeSearch:SetText(muster, true)
	end
end

function ZielBuildTabClass:ZeilenBauen()
	for i = 1, #self.zeilen do
		self.zeilen[i] = nil
		self.controls["zielZeile" .. i] = nil
	end
	self.zeilen = { }
	local alle = #self.liste > 0
	local sichtbar = alle and (self.alleAnzeigen or #self.liste <= 22) and #self.liste or 22
	self.controls.weitere.shown = alle and #self.liste > 22
	self.controls.hinweis.shown = alle
	local anker = self.zeilenTop
	local y = 8
	for i = 1, sichtbar do
		local e = self.liste[self.scroll + i]
		if not e then
			break
		end
		local ctrl
		if e.kopf then
			ctrl = new("LabelControl"):LabelControl({ "TOPLEFT", anker, "BOTTOMLEFT" }, { 0, y, 0, 16 }, "^xF0C060" .. e.text)
			y = 20
		else
			ctrl = new("ZielZeile"):ZielZeile({ "TOPLEFT", anker, "BOTTOMLEFT" }, { 12, y, 0, 16 }, e.text)
			if e.klick then
				ctrl.klick = e.klick
			end
			y = zeilenHoehe
		end
		anker = ctrl
		self.controls["zielZeile" .. i] = ctrl
		t_insert(self.zeilen, ctrl)
	end
end

function ZielBuildTabClass:Scrollen(delta)
	local maxScroll = m_max(0, #self.liste - 22)
	self.scroll = math.max(0, math.min(maxScroll, self.scroll + delta))
	self:ZeilenBauen()
end

function ZielBuildTabClass:Draw(viewPort, inputEvents)
	self.x = viewPort.x
	self.y = viewPort.y
	self.width = viewPort.width
	self.height = viewPort.height
	for id, event in ipairs(inputEvents) do
		if event.type == "KeyDown" and (event.key == "WHEELUP" or event.key == "WHEELDOWN") and #self.zeilen > 0 then
			local mx, my = GetCursorPos()
			local cx, cy = self:GetPos()
			if mx > cx and my > cy + 90 then
				self:Scrollen(event.key == "WHEELUP" and -2 or 2)
			end
		end
	end
	self:ProcessControlsInput(inputEvents, viewPort)
	main:DrawBackground(viewPort)
	self:DrawControls(viewPort)
end

return ZielBuildTabClass
