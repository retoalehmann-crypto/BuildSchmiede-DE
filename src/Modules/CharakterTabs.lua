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

local m_floor = math.floor
local m_max = math.max

local tabs = { }

tabs.HOEHE = 30 -- Hoehe der Tab-Leiste oben (0 = Leiste aus)
tabs.liste = { }
tabs.aktiv = 1
tabs._wunsch = { }
tabs.scroll = 0

local MAX_BREITE = 190
tabs.MINDEST_BREITE = 76 -- kleinste Tabbreite beim Zusammendruecken
local PLUS_BREITE = 24
local RAND_RECHTS = 4
local LUECKE = 12 -- Abstand zwischen Tabs und "+"
local PFEIL_BREITE = 18
local PFEIL_ABSTAND = 4
local SCROLL_SCHRITT = 60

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

-- Passt der Text nicht in maxBreite, wird er mit "..." gekuerzt
-- (Mehrbyte-Zeichen werden nicht angeschnitten)
local kuerzCache = { }
local function kuerze(text, maxBreite)
	if DrawStringWidth(16, "VAR", text) <= maxBreite then
		return text
	end
	local schluessel = text .. "|" .. maxBreite
	if kuerzCache[schluessel] then
		return kuerzCache[schluessel]
	end
	local ergebnis = "..."
	local i = 0
	while i < #text do
		local byte = text:byte(i + 1)
		local n = (byte >= 0xF0 and 4) or (byte >= 0xE0 and 3) or (byte >= 0xC0 and 2) or 1
		local teil = text:sub(1, i + n) .. "..."
		if DrawStringWidth(16, "VAR", teil) > maxBreite then
			break
		end
		ergebnis = teil
		i = i + n
	end
	if #kuerzCache > 200 then
		kuerzCache = { }
	end
	kuerzCache[schluessel] = ergebnis
	return ergebnis
end
tabs.kuerze = kuerze

-- Berechnet Breiten und Scrollzustand der Tab-Leiste fuer die Fensterbreite.
-- Passt alles: Tabs bekommen ihre Wunschbreite. Wird es zu eng, werden alle
-- zusammengedrueckt (bis MINDEST_BREITE). Reicht auch das nicht, erscheinen
-- "<"- und ">"-Knoepfe und die Leiste laesst sich scrollen.
function tabs:layout()
	local n = #self.liste
	local breiteOhne = m_max(main.screenW - 4 - PLUS_BREITE - PFEIL_ABSTAND - LUECKE, 0)
	local summe = 0
	local signatur = n .. ":" .. main.screenW
	for i = 1, n do
		local w = m_max(self.MINDEST_BREITE, breiteVon(self.liste[i]))
		self._wunsch[i] = w
		summe = summe + w
		signatur = signatur .. ":" .. w
	end
	if self._layout and self._layoutKey == signatur then
		return self._layout
	end
	local l = { breiten = { }, scrollbar = false, verfuegbar = breiteOhne, maxScroll = 0 }
	if n > 0 then
		local raum = breiteOhne - 4 * (n + 1)
		local faktor = summe > 0 and raum / summe or 0
		local mindSumme = 0
		for i = 1, n do
			-- nie breiter als gewuenscht, nie schmaler als die Mindestbreite
			local w = faktor >= 1 and self._wunsch[i] or m_max(self.MINDEST_BREITE, m_floor(self._wunsch[i] * faktor))
			l.breiten[i] = w
			mindSumme = mindSumme + w
		end
		if faktor < 1 and mindSumme > raum then
			-- selbst Mindestbreiten passen nicht: scrollen
			l.scrollbar = true
			l.verfuegbar = m_max(breiteOhne - 2 * (PFEIL_BREITE + PFEIL_ABSTAND), 0)
			local gesamt = 4
			for i = 1, n do
				l.breiten[i] = self._wunsch[i]
				gesamt = gesamt + l.breiten[i] + 4
			end
			l.maxScroll = m_max(0, gesamt - l.verfuegbar - 4)
		end
	end
	self._layoutKey = signatur
	self._layout = l
	if self.scroll > l.maxScroll then
		self.scroll = l.maxScroll
	end
	return l
end

-- Entwertet das zwischengespeicherte Layout (z. B. in Tests nach Fensterwechsel)
function tabs:LayoutNeu()
	self._layoutKey = nil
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

-- x-Position eines Tabs (Bildschirmkoordinaten, inkl. Scrollversatz)
function tabs:xVon(i)
	local l = self:layout()
	local x = 4 - (l.scrollbar and self.scroll or 0)
	for k = 1, i - 1 do
		x = x + l.breiten[k] + 4
	end
	return x
end

function tabs:breiteVon(i)
	return self:layout().breiten[i] or 0
end

function tabs:xPlus()
	return main.screenW - RAND_RECHTS - PLUS_BREITE
end

function tabs:xPfeil(links)
	local xPlus = self:xPlus()
	if links then
		return xPlus - PFEIL_ABSTAND - PFEIL_BREITE * 2 - PFEIL_ABSTAND
	end
	return xPlus - PFEIL_ABSTAND - PFEIL_BREITE
end

-- Rechter Rand des sichtbaren Tab-Bereichs
function tabs:xEndeInhalt()
	local l = self:layout()
	return 4 + l.verfuegbar
end

-- Mindestens teilweise sichtbar?
function tabs:istSichtbar(i)
	local l = self:layout()
	if not l.scrollbar then
		return true
	end
	local x = self:xVon(i)
	return x < self:xEndeInhalt() and x + l.breiten[i] > 0
end

-- Scrollt die Leiste so, dass der aktive Tab vollstaendig sichtbar ist
function tabs:aktiviereAnsicht()
	local l = self:layout()
	if not l.scrollbar then
		self.scroll = 0
		return
	end
	local x = 4
	for k = 1, (self.aktiv or 1) - 1 do
		x = x + l.breiten[k] + 4
	end
	local w = l.breiten[self.aktiv or 1] or 0
	local links, rechts = 4, self:xEndeInhalt()
	if x - self.scroll < links then
		self.scroll = x - links
	elseif x - self.scroll + w > rechts then
		self.scroll = x + w - rechts
	end
	self.scroll = m_max(0, m_min(self.scroll, l.maxScroll))
end

-- Mausrad ueber der Tab-Leiste (richtung -1 = nach links)
function tabs:scrollen(richtung)
	local l = self:layout()
	if not l.scrollbar then
		return false
	end
	self.scroll = m_max(0, m_min(self.scroll + richtung * SCROLL_SCHRITT, l.maxScroll))
	return true
end

function tabs:ueberMaus()
	if not self.liste[1] then
		return false
	end
	local cursorX, cursorY = GetCursorPos()
	if not cursorX or not cursorY then
		return false
	end
	return cursorY >= 0 and cursorY < self.HOEHE and cursorX >= 0 and cursorX < self:xPfeil(true) + PFEIL_BREITE * 2 + PFEIL_ABSTAND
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
elseif k == "ctPlus" or k == "ctScrollL" or k == "ctScrollR" then
bm.controls[k] = nil
end
end
bm.controls.ctPlus = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xPlus() end, 3, PLUS_BREITE, 24}, "+", function()
tabs:neuOeffnen()
end)
bm.controls.ctPlus.tooltipText = L("Open or create another build (the current one stays open)")
local scrollL = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xPfeil(true) end, 5, PFEIL_BREITE, 20}, "<", function()
tabs:scrollen(-1)
end)
scrollL.tooltipText = L("Scroll the tab bar (or use the mouse wheel)")
scrollL.IsShown = function()
return tabs:layout().scrollbar
end
scrollL.enabled = function()
return tabs.scroll > 0
end
bm.controls.ctScrollL = scrollL
local scrollR = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xPfeil(false) end, 5, PFEIL_BREITE, 20}, ">", function()
tabs:scrollen(1)
end)
scrollR.tooltipText = scrollL.tooltipText
scrollR.IsShown = scrollL.IsShown
scrollR.enabled = function()
local l = tabs:layout()
return tabs.scroll < l.maxScroll
end
bm.controls.ctScrollR = scrollR
for i = 1, #self.liste do
local idx = i
local knopf = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xVon(idx) end, 3, function() return tabs:breiteVon(idx) - 20 end, 24}, "", function()
tabs:wechseln(idx)
end)
knopf.label = function()
local e = tabs.liste[idx]
if not e then
return ""
end
return (idx == tabs.aktiv and "^7" or "^8") .. kuerze(e.name, tabs:breiteVon(idx) - 24)
end
knopf.tooltipText = function()
local e = tabs.liste[idx]
if not e then
return nil
end
return "Build: " .. e.name .. "\n" .. string.format(L("Path: %s"), e.datei or L("(not saved yet)")) .. "\n" .. L("Switch builds with Ctrl+Tab")
end
knopf.IsShown = function()
return tabs:istSichtbar(idx)
end
-- Text nicht ueber "<", ">" und "+" laufen lassen
local originalDraw = knopf.Draw
knopf.Draw = function(btn, viewPort, noTooltip)
SetViewport(0, 0, tabs:xEndeInhalt() + 4, tabs.HOEHE)
originalDraw(btn, viewPort, noTooltip)
SetViewport()
end
local zu = new("ButtonControl"):ButtonControl({"TOPLEFT", nil, "TOPLEFT"}, {function() return tabs:xVon(idx) + tabs:breiteVon(idx) - 18 end, 7, 16, 16}, "x", function()
tabs:schliessen(idx)
end)
zu.tooltipText = L("Close this tab")
zu.IsShown = function()
local l = tabs:layout()
if not l.scrollbar then
return true
end
local x = tabs:xVon(idx)
return x >= 0 and x + tabs:breiteVon(idx) <= tabs:xEndeInhalt() + 4
end
bm.controls["ctTab" .. idx] = knopf
bm.controls["ctTab" .. idx .. "x"] = zu
end
self:aktiviereAnsicht()
end

-- Hintergrund der Tab-Leiste (im Layer der oberen Leiste von Build.lua zeichnen)
function tabs:zeichne()
if not self.liste[1] then
return
end
local o = self.HOEHE
local l = self:layout()
	local endeInhalt = self:xEndeInhalt()
	if design then
		-- BuildSchmiede DE: Tab-Leiste nach Designstudie 2.0
		design.Flaeche("tinte900", 0, 0, main.screenW, o)
		if l.scrollbar then
			design.Flaeche("tinte800", endeInhalt + 6, 0, main.screenW - endeInhalt - 6, o - 2)
		end
	else
	SetDrawColor(0.12, 0.12, 0.12)
	DrawImage(nil, 0, 0, main.screenW, o)
	-- Flaeche rechts (Knoepfe) etwas heller abheben
	if l.scrollbar then
	SetDrawColor(0.17, 0.17, 0.17)
	DrawImage(nil, endeInhalt + 6, 0, main.screenW - endeInhalt - 6, o - 2)
	end
	end
	SetViewport(0, 0, endeInhalt + 4, o)
for i, eintrag in ipairs(self.liste) do
local x = self:xVon(i)
local w = l.breiten[i]
	if x + w > 0 and x < endeInhalt + 4 then
	if i == self.aktiv then
	if design then
	-- aktiver Eintrag gold hinterlegt mit linker Goldkante (Designstudie)
	design.Flaeche("tinte700", x - 1, 2, w + 2, o - 4)
	design.Flaeche("gold", x - 1, 2, 3, o - 4)
	else
	SetDrawColor(0.33, 0.33, 0.33)
	DrawImage(nil, x - 1, 2, w + 2, o - 4)
	SetDrawColor(0.78, 0.64, 0.36)
	DrawImage(nil, x - 1, o - 6, w + 2, 3)
	end
	else
	if design then
	design.Flaeche("tinte850", x, 4, w, o - 8)
	else
	SetDrawColor(0.08, 0.08, 0.08)
	DrawImage(nil, x, 4, w, o - 8)
	end
	end
	end
	end
	SetViewport()
	if design then
	design.Flaeche("linie", 0, o - 2, main.screenW, 2)
	else
	SetDrawColor(0.85, 0.85, 0.85)
	DrawImage(nil, 0, o - 2, main.screenW, 2)
	end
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
