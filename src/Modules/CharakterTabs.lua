-- Path of Building
--
-- Module: Charakter-Tabs (BuildSchmiede DE)
-- Mehrere Builds gleichzeitig offen halten und schnell wechseln.
--
-- Path of Building laedt immer nur einen Build. Dieses Modul merkt sich
-- die Liste der offenen Builds (Dateipfad und Name) und wechselt ueber
-- main:SetMode("BUILD", Datei, Name), was PoB bereits vollstaendig neu
-- aufbaut. Vor dem Wechsel werden ungespeicherte Aenderungen abgefragt.
-- Die Liste wird in Settings.xml (<OffeneBuilds>) gespeichert.
--
local pairs = pairs
local ipairs = ipairs
local t_insert = table.insert
local t_remove = table.remove
local m_min = math.min

local tabs = { }

tabs.HOEHE = 30 -- Hoehe der Tab-Leiste oben (0 = Leiste aus)
tabs.liste = { }
tabs.aktiv = 1

local MAX_BREITE = 190

-- Zweizeiliger Hinweis fuer OpenSavePopup (Texte einzeln uebersetzbar)
local function unsavedHinweis(zeile2)
	return "^7" .. L("This build has unsaved changes.") .. "\n^7" .. zeile2
end

local function breiteVon(eintrag)
	if not eintrag then
		return 0
	end
	return m_min(DrawStringWidth(16, "VAR", eintrag.name or "") + 44, MAX_BREITE)
end

function tabs:indexVon(eintrag)
	for i, e in ipairs(self.liste) do
		if e == eintrag then
			return i
		end
	end
end

function tabs:indexVonDatei(datei)
	for i, e in ipairs(self.liste) do
		if e.datei == datei then
			return i
		end
	end
end

function tabs:xVon(i)
	local x = 4
	for k = 1, i - 1 do
		x = x + breiteVon(self.liste[k]) + 4
	end
	return x
end

function tabs:xPlus()
	local n = #self.liste
	if n == 0 then
		return 4
	end
	return self:xVon(n) + breiteVon(self.liste[n]) + 10
end

-- Normiert den Dateinamen eines Builds (nil/false/"" = unbenannter Build)
-- Ungespeicherte Aenderungen frisch auswerten (gleiche Liste wie Build.lua OnFrame)
local function ungespeichert(bm)
	return bm.modFlag or bm.notesTab.modFlag or bm.partyTab.modFlag or bm.configTab.modFlag
		or bm.treeTab.modFlag or bm.treeTab.searchFlag or bm.spec.modFlag or bm.skillsTab.modFlag
		or bm.itemsTab.modFlag or bm.calcsTab.modFlag or bm.zielBuildTab.modFlag
end
tabs.ungespeichert = function(self, bm) return ungespeichert(bm) end

local function dateiVon(build)
	if build.dbFileName and build.dbFileName ~= false and build.dbFileName ~= "" then
		return build.dbFileName
	end
	return nil
end

-- Wird aus buildMode:Init nach dem Laden des Builds aufgerufen.
function tabs:registriere(datei, name)
	datei = (datei and datei ~= "" and datei) or nil
	if self.vorgemerkt then
		if not self.liste[1] and self.vorgemerkteListe then
			self.liste = self.vorgemerkteListe
			self.aktiv = self.vorgemerkteAktiv or 1
		end
		self.vorgemerkt = nil
	end
	local i = datei and self:indexVonDatei(datei)
	if i then
		self.aktiv = i
		if name then
			self.liste[i].name = name
		end
	else
		t_insert(self.liste, { datei = datei, name = name or L("Unnamed build"), unbenannt = not datei })
		self.aktiv = #self.liste
	end
end

-- Gleicht den aktiven Tab mit dem geladenen Build ab (Save As, Speichern)
function tabs:aktualisiere(build)
	local eintrag = self.liste[self.aktiv]
	if not eintrag then
		return
	end
	local datei = dateiVon(build)
	local name = build.buildName or eintrag.name
	if eintrag.datei ~= datei or eintrag.name ~= name or eintrag.unbenannt == (datei ~= nil) then
		eintrag.datei = datei
		eintrag.name = name
		eintrag.unbenannt = not datei
		self:ErneuereControls()
	end
end

-- Entfernt den leeren Start-Tab (Unnamed build, nichts geaendert), wenn ein
-- anderer Build geoeffnet wird
function tabs:entferneLeerenStartTab(bm)
	local e = self.liste[self.aktiv or 0]
	if e and e.unbenannt and not ungespeichert(bm) then
		self:entferneEintrag(e, true)
	end
end

-- Wechselt zum Ziel-Eintrag. Ist er noch nicht in der Liste (Datei), wird er
-- nach erfolgreichem Wechsel eingefuegt. Ungespeicherte Aenderungen werden
-- vorher abgefragt.
function tabs:wechselnZiel(eintrag)
	local bm = main.modes.BUILD
	local function jetzt()
		self:aktualisiere(bm)
		self:entferneLeerenStartTab(bm)
		local j = self:indexVon(eintrag)
		if not j then
			t_insert(self.liste, eintrag)
			j = #self.liste
		end
		if eintrag.unbenannt then
			return
		end
		self.aktiv = j
		self:ErneuereControls()
		main:SetMode("BUILD", eintrag.datei, eintrag.name)
	end
	if ungespeichert(bm) then
		local aktivEintrag = self.liste[self.aktiv]
		bm:OpenSavePopup(function()
			jetzt()
		end, function()
			-- Nicht speichern: Inhalt verwerfen. Unbenannte Builds haben keine
			-- Datei, ihr Tab wird deshalb entfernt.
			if aktivEintrag and aktivEintrag.unbenannt then
				self:entferneEintrag(aktivEintrag, true)
			else
				bm:ResetModFlags()
			end
			jetzt()
		end, unsavedHinweis(string.format(L("Save them before switching to \"%s\"?"), eintrag.name)))
	else
		jetzt()
	end
end

function tabs:wechseln(i)
	local eintrag = self.liste[i]
	if not eintrag or i == self.aktiv then
		return
	end
	self:wechselnZiel(eintrag)
end

-- Oeffnet einen Build aus der Build-Liste bzw. aus der Zeile "Offene Builds"
function tabs:oeffne(datei, name)
	if not datei then
		return
	end
	if main.mode == "BUILD" then
		local i = self:indexVonDatei(datei)
		if i then
			self:wechseln(i)
		else
			self:wechselnZiel({ datei = datei, name = name or L("Unnamed build") })
		end
	else
		-- Build-Liste: Build direkt laden, Init traegt den Tab ein
		self:entferneLeerenStartTab(main.modes.BUILD)
		main:SetMode("BUILD", datei, name)
	end
end

function tabs:wechsleRelativ(richtung)
	local n = #self.liste
	if n < 2 then
		return
	end
	local i = (self.aktiv - 1 + richtung) % n + 1
	self:wechseln(i)
end

function tabs:schliessen(i)
	local eintrag = self.liste[i]
	if not eintrag then
		return
	end
	local bm = main.modes.BUILD
	if i == self.aktiv and ungespeichert(bm) then
		bm:OpenSavePopup(function()
			self:entferneEintrag(eintrag)
		end, function()
			self:entferneEintrag(eintrag)
		end, unsavedHinweis(L("Save them before closing this tab?")))
	else
		self:entferneEintrag(eintrag)
	end
end

-- ohneWechsel: Eintrag nur aus der Liste nehmen (der Modus wird anders beendet)
function tabs:entferneEintrag(eintrag, ohneWechsel)
	local i = self:indexVon(eintrag)
	if not i then
		return
	end
	local warAktiv = (i == self.aktiv)
	t_remove(self.liste, i)
	if not warAktiv and self.aktiv and i < self.aktiv then
		self.aktiv = self.aktiv - 1
	end
	self:ErneuereControls()
	if not warAktiv or ohneWechsel then
		return
	end
	if not self.liste[1] then
		main.modes.BUILD:CloseBuild()
		return
	end
	local neuer = self.liste[m_min(i, #self.liste)]
	if neuer.unbenannt then
		neuer = self.liste[1]
	end
	if neuer and neuer.datei then
		self.aktiv = self:indexVon(neuer)
		main:SetMode("BUILD", neuer.datei, neuer.name)
	end
end

-- "+": anderer oder neuer Build (ueber die Build-Liste); der aktuelle bleibt offen
function tabs:neuOeffnen()
	local bm = main.modes.BUILD
	local function oeffne()
		self:entferneLeerenStartTab(bm)
		main:SetMode("LIST")
	end
	if ungespeichert(bm) then
		bm:OpenSavePopup(function()
			oeffne()
		end, function()
			bm:ResetModFlags()
			oeffne()
		end, unsavedHinweis(L("Save them before opening another build?")))
	else
		oeffne()
	end
end

-- Erzeugt die Tab-Knoepfe im BUILD-Modus neu (nach jeder Listen-Aenderung)
function tabs:ErneuereControls()
	local bm = main.modes.BUILD
	if not bm or not bm.controls then
		return
	end
	for k in pairs(bm.controls) do
		if type(k) == "string" and k:sub(1, 5) == "ctTab" then
			bm.controls[k] = nil
		end
	end
	bm.controls.ctPlus = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xPlus() end, 3, 24, 24}, "+", function()
		tabs:neuOeffnen()
	end)
	bm.controls.ctPlus.tooltipText = L("Open or create another build (the current one stays open)")
	for i = 1, #self.liste do
		local idx = i
		local knopf = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xVon(idx) end, 3, function() return breiteVon(tabs.liste[idx]) - 20 end, 24}, "", function()
			tabs:wechseln(idx)
		end)
		knopf.label = function()
			local e = tabs.liste[idx]
			if not e then
				return ""
			end
			return (idx == tabs.aktiv and "^7" or "^8") .. e.name
		end
		knopf.tooltipText = function()
			local e = tabs.liste[idx]
			if not e then
				return nil
			end
			return "Build: " .. e.name .. "\n" .. string.format(L("Path: %s"), e.datei or L("(not saved yet)")) .. "\n" .. L("Switch builds with Ctrl+Tab")
		end
		local zu = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xVon(idx) + breiteVon(tabs.liste[idx]) - 18 end, 7, 16, 16}, "x", function()
			tabs:schliessen(idx)
		end)
		zu.tooltipText = L("Close this tab")
		bm.controls["ctTab" .. idx] = knopf
		bm.controls["ctTab" .. idx .. "x"] = zu
	end
end

-- Hintergrund der Tab-Leiste (im Layer der oberen Leiste von Build.lua zeichnen)
function tabs:zeichne()
	if not self.liste[1] then
		return
	end
	local o = self.HOEHE
	SetDrawColor(0.12, 0.12, 0.12)
	DrawImage(nil, 0, 0, main.screenW, o)
	for i, eintrag in ipairs(self.liste) do
		local x = self:xVon(i)
		local w = breiteVon(eintrag)
		if i == self.aktiv then
			SetDrawColor(0.33, 0.33, 0.33)
			DrawImage(nil, x - 1, 2, w + 2, o - 4)
			SetDrawColor(0.78, 0.64, 0.36)
			DrawImage(nil, x - 1, o - 6, w + 2, 3)
		else
			SetDrawColor(0.08, 0.08, 0.08)
			DrawImage(nil, x, 4, w, o - 8)
		end
	end
	SetDrawColor(0.85, 0.85, 0.85)
	DrawImage(nil, 0, o - 2, main.screenW, 2)
end

-- Offene Builds als Zeile in der Build-Liste (Startbildschirm)
function tabs:ListeControls(modus)
	for k in pairs(modus.controls) do
		if type(k) == "string" and k:sub(1, 6) == "ctList" then
			modus.controls[k] = nil
		end
	end
	if not self.liste[1] then
		return
	end
	modus.controls.ctListLabel = new("LabelControl"):LabelControl({"TOPLEFT", modus.anchor, "TOPLEFT"}, {-450, 28, 0, 16}, L("^7Open builds:"))
	local x = -450 + 110
	for i, eintrag in ipairs(self.liste) do
		local idx = i
		local w = m_min(DrawStringWidth(16, "VAR", eintrag.name) + 24, 220)
		modus.controls["ctList" .. i] = new("ButtonControl"):ButtonControl({"TOPLEFT", modus.anchor, "TOPLEFT"}, {x, 25, w, 20}, eintrag.name, function()
			local e = tabs.liste[idx]
			if e and e.datei then
				tabs:oeffne(e.datei, e.name)
			end
		end)
		modus.controls["ctList" .. i].tooltipText = eintrag.datei
		x = x + w + 6
	end
end

-- Settings.xml lesen (Main:LoadSettings)
function tabs:Vormerken(node)
	local liste = { }
	for _, child in ipairs(node) do
		if type(child) == "table" and child.elem == "Build" and child.attrib.file and child.attrib.file ~= "" then
			t_insert(liste, { datei = child.attrib.file, name = child.attrib.name or L("Unnamed build") })
		end
	end
	local aktiv = tonumber(node.attrib.aktiv) or 1
	if main.newMode == "LIST" then
		-- Programm startet in der Build-Liste: Liste direkt anzeigen
		self.liste = liste
		self.aktiv = 1
		self.vorgemerkt = nil
	else
		self.vorgemerkteListe = liste
		self.vorgemerkteAktiv = aktiv
		self.vorgemerkt = true
	end
end

-- Settings.xml schreiben (Main:SaveSettings)
function tabs:Speicherdaten()
	local node = { elem = "OffeneBuilds", attrib = { aktiv = tostring(self.aktiv or 1) } }
	for _, eintrag in ipairs(self.liste) do
		if eintrag.datei then
			t_insert(node, { elem = "Build", attrib = { file = eintrag.datei, name = eintrag.name } })
		end
	end
	return node
end

return tabs
