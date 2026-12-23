-- Path of Building
--
-- Module: StartHub (BuildSchmiede DE)
-- Startfenster: Detailkarte rechts neben der Build-Liste. Zeigt die
-- Kennwerte des ausgewaehlten Builds (Hauptfertigkeit, Schaden, Leben,
-- Energie-Schild, Mana), wie sie beim letzten Speichern berechnet wurden.
-- Die Werte liest BuildListHelpers aus der Build-Datei (<PlayerStat>).
--
local ipairs = ipairs
local s_format = string.format
local m_floor = math.floor
local m_max = math.max
local m_min = math.min

local hub = { }

hub.LISTE_BREITE = 560 -- Breite der Build-Liste, wenn die Karte sichtbar ist
hub.ABSTAND = 16
hub.BREITE = 900 - hub.LISTE_BREITE - hub.ABSTAND -- 324
hub.MINDEST_FENSTER = 1240 -- darunter: Liste wie bisher 900 px breit, keine Karte

function hub:passt()
	return main.screenW >= self.MINDEST_FENSTER
end

-- 1234567 -> "1,23 Mio"
local function zahl(v)
	if not v or v ~= v or v == 0 then
		return "-"
	end
	local text
	if v >= 1e9 then
		text = s_format("%.2f", v / 1e9) .. " Mrd"
	elseif v >= 1e6 then
		text = s_format("%.2f", v / 1e6) .. " Mio"
	elseif v >= 1e3 then
		text = s_format("%.1f", v / 1e3) .. " k"
	else
		text = s_format("%d", v)
	end
	return (text:gsub("%.", ","))
end
hub.zahl = zahl

-- Gesamtschaden (DPS + Schaden ueber Zeit) der Hauptfertigkeit
local function schaden(build)
	local st = build.stats or { }
	if st.CombinedDPS and st.CombinedDPS > 0 then
		return st.CombinedDPS
	end
	return (st.TotalDPS or 0) + (st.TotalDotDPS or 0)
end
hub.schaden = schaden

-- Text auf maxBreite kuerzen (Mehrbyte-Zeichen bleiben ganz)
local function kuerzeText(text, maxBreite, hoehe)
	if DrawStringWidth(hoehe, "VAR", text) <= maxBreite then
		return text
	end
	local ergebnis = "..."
	local i = 0
	while i < #text do
		local byte = text:byte(i + 1)
		local n = (byte >= 0xF0 and 4) or (byte >= 0xE0 and 3) or (byte >= 0xC0 and 2) or 1
		local teil = text:sub(1, i + n) .. "..."
		if DrawStringWidth(hoehe, "VAR", teil) > maxBreite then
			break
		end
		ergebnis = teil
		i = i + n
	end
	return ergebnis
end
hub.kuerzeText = kuerzeText

-- Richtet Liste und Karte fuer das aktuelle Fenster ein (nach Init der Liste)
function hub:Aktiviere(modus)
	self.modus = modus
	local bl = modus.controls.buildList
	if not bl then
		return
	end
	local suche = modus.controls.searchText
	local x0 = -450 + self.LISTE_BREITE + self.ABSTAND

	if not modus.controls.hubRahmen then
		local rahmen = new("Control"):Control({"TOPLEFT", modus.anchor, "TOPLEFT"}, {x0, 100, self.BREITE, 0})
		rahmen.width = function()
			return hub.BREITE
		end
		rahmen.height = function()
			return main.screenH - 105
		end
		rahmen.Draw = function(self, viewPort, noTooltip)
			hub:zeichne(modus)
		end
		modus.controls.hubRahmen = rahmen

		local knopf = new("ButtonControl"):ButtonControl({"TOPLEFT", modus.anchor, "TOPLEFT"}, {x0 + 16, 0, self.BREITE - 32, 28}, L("Open build"), function()
			local b = bl.selValue
			if b then
				bl:LoadBuild(b)
			end
		end)
		knopf.y = function()
			return main.screenH - 105 - 16 - 28
		end
		knopf.enabled = function()
			local b = bl.selValue
			return b ~= nil and not b.folderName
		end
		modus.controls.hubOeffnen = knopf
	end
	modus.controls.hubRahmen.IsShown = function()
		return hub:passt()
	end
	modus.controls.hubOeffnen.IsShown = function()
		return hub:passt()
	end

-- dynamisch, damit eine Fenstergroessenaenderung sofort greift
bl.x = function()
return hub:passt() and -450 or 0
end
bl.width = function()
return hub:passt() and hub.LISTE_BREITE or 900
end
if suche then
suche.x = bl.x
suche.width = bl.width
end

	hub:ErzeugeCharaktere(modus)
end

-- BuildSchmiede DE 0.3 (Punkt 3): echte Charakterdaten aus dem GGG-Profil.
-- Zeigt die Charaktere des Kontos nach Liga gruppiert; ein Klick auf einen
-- Charakter oeffnet ihn als neuen Build mit Items, Fertigkeiten und Baum.
local gggProfil = require("Modules.GggProfil")

hub.gruppen = nil
hub.status = ""
hub.fehler = nil
hub.autoGeladen = false
hub._zeilen = { }
hub.ZEILEN_HOEHE = 18
hub.CHAR_START = 300 -- Abstand vom Kartenanfang bis zum Abschnitt

function hub:maxZeilen()
	-- Zeilen enden oberhalb des poe.ninja-Knopfs (ab screenH - 181),
	-- mit Platz fuer die Zeile "... n mehr"
	local platz = (main.screenH - 181 - 12) - (100 + hub.CHAR_START + 70) - hub.ZEILEN_HOEHE
	return m_max(2, m_min(24, m_floor(platz / hub.ZEILEN_HOEHE)))
end

function hub:LadeCharaktere()
	local feld = hub.modus and hub.modus.controls.hubKonto
	local konto = feld and feld.buf or ""
	if konto:gsub("%s+", "") == "" then
		hub.fehler = L("^xAF6025Please enter your account name.")
		return
	end
	hub.status = L("Loading characters...")
	hub.fehler = nil
	gggProfil:Charaktere(konto, function(liste, fehler)
		hub.status = ""
		if fehler then
			hub.fehler = fehler
			hub.gruppen = nil
			return
		end
		main.lastAccountName = konto:gsub("%s+", "")
		hub.gruppen = gggProfil:Gruppiert(liste)
	end)
end

-- Anzeigezeilen: Ligakoepfe und Charaktere
function hub:charZeilen()
	local zeilen = { }
	for _, g in ipairs(hub.gruppen or { }) do
		t_insert(zeilen, { liga = true, text = gggProfil:LigaBeschriftung(g) })
		for _, c in ipairs(g.charaktere) do
			t_insert(zeilen, { charakter = c, text = s_format("%s  ^8Stufe %d", c.name, c.level or 0) })
		end
	end
	return zeilen
end

function hub:ErzeugeCharaktere(modus)
	hub.modus = modus
	if modus.controls.hubKonto then
		return
	end
	local x0 = -450 + hub.LISTE_BREITE + hub.ABSTAND + 16
	local breite = hub.BREITE - 32
	local feld = new("EditControl"):EditControl({ "TOPLEFT", modus.anchor, "TOPLEFT" }, { x0, hub.CHAR_START + 30, breite - 96, 18 })
	feld.y = function() return hub:passt() and (hub.CHAR_START + 30) or -1000 end
	feld.IsShown = function() return hub:passt() end
	feld.placeholder = L("Account name")
	feld.tooltipText = L("Your Path of Exile account name, as on pathofexile.com. The profile must be public.")
	feld.enterFunc = function()
		hub:LadeCharaktere()
	end
	modus.controls.hubKonto = feld

	local knopf = new("ButtonControl"):ButtonControl({ "TOPLEFT", feld, "TOPRIGHT" }, { 4, 0, 92, 18 }, L("Load"), function()
		hub:LadeCharaktere()
	end)
	knopf.IsShown = function() return hub:passt() end
	modus.controls.hubCharLaden = knopf

	-- feste Anzahl klickbarer Zeilen (Beschriftung und Sichtbarkeit dynamisch)
	hub.zeilenKnoepfe = { anzahl = 0 }
	for i = 1, 24 do
		local zeile = new("ButtonControl"):ButtonControl({ "TOPLEFT", modus.anchor, "TOPLEFT" }, { x0 + 8, 0, breite - 8, 16 }, "", function()
			local eintrag = hub._zeilen[i]
			if eintrag and eintrag.charakter then
				gggProfil:StarteImport(eintrag.charakter)
			end
		end)
		zeile.y = function()
			return hub.CHAR_START + 70 + (i - 1) * hub.ZEILEN_HOEHE
		end
		zeile.label = function()
			local eintrag = hub._zeilen[i]
			return eintrag and eintrag.text or ""
		end
		zeile.IsShown = function()
			if not hub.passt() or not hub.zeilenKnoepfe or i > hub.zeilenKnoepfe.anzahl or i > hub:maxZeilen() then
				return false
			end
			local eintrag = hub._zeilen[i]
			return eintrag ~= nil and eintrag.charakter ~= nil
		end
		zeile.tooltipText = L("Click: import this character into a new build.\nF8 in the build reloads the character.")
		hub.zeilenKnoepfe[i] = zeile
	end

	if main.lastAccountName and not hub.autoGeladen then
		hub.autoGeladen = true
		feld:SetText(main.lastAccountName)
		hub:LadeCharaktere()
	end

	-- poe.ninja: Build-Uebersicht im Browser oeffnen. Keine automatischen
	-- Abfragen an poe.ninja; Build-Links (poe.ninja/poe1/pob/...) laesst sich
	-- PoB ueber Import/Export bzw. Zielbuild direkt laden.
	local ninja = new("ButtonControl"):ButtonControl({ "TOPLEFT", modus.anchor, "TOPLEFT" }, { x0, 0, breite, 22 }, L("poe.ninja build overview (browser)"), function()
		OpenURL("https://poe.ninja/poe1/builds")
	end)
	ninja.y = function()
		return main.screenH - 105 - 16 - 28 - 32
	end
	ninja.IsShown = function() return hub:passt() end
	ninja.tooltipText = L("Opens poe.ninja in your browser. Links like poe.ninja/poe1/pob/... can be loaded directly via import.")
	modus.controls.hubNinja = ninja
end

local function drawText(x, y, hoehe, farbe, text)
	SetDrawColor(farbe[1], farbe[2], farbe[3])
	DrawString(x, y, "LEFT", hoehe, "VAR", text)
end

-- Zeichnet den Charakterabschnitt (Trennlinie, Ueberschrift, Ligazeilen)
function hub:zeichneCharaktere(x, y, w, h)
	local lx = x + 16
	local grau = { 0.6, 0.6, 0.6 }
	local weiss = { 1, 1, 1 }
	SetDrawColor(0.5, 0.5, 0.5)
	DrawImage(nil, lx, y + hub.CHAR_START - 6, w - 32, 1)
	drawText(lx, y + hub.CHAR_START, 18, weiss, L("My characters"))
	local zeilen = hub:charZeilen()
	hub._zeilen = zeilen
	hub.zeilenKnoepfe.anzahl = m_min(#zeilen, hub:maxZeilen())
	if hub.status ~= "" then
		drawText(lx, y + hub.CHAR_START + 52, 14, grau, hub.status)
	elseif hub.fehler then
		drawText(lx, y + hub.CHAR_START + 52, 14, grau, kuerzeText(hub.fehler, w - 32, 14))
	elseif not hub.gruppen then
		drawText(lx, y + hub.CHAR_START + 52, 14, grau, L("Enter your account name and load your characters."))
	end
	for i = 1, hub.zeilenKnoepfe.anzahl do
		local eintrag = zeilen[i]
		if eintrag.liga then
			drawText(lx + 8, y + hub.CHAR_START + 70 + (i - 1) * hub.ZEILEN_HOEHE - 1, 16, weiss, eintrag.text)
		end
	end
	if #zeilen > hub.zeilenKnoepfe.anzahl then
		drawText(lx, y + hub.CHAR_START + 70 + hub.zeilenKnoepfe.anzahl * hub.ZEILEN_HOEHE, 14, grau,
			s_format(L("... %d more (enlarge window)"), #zeilen - hub.zeilenKnoepfe.anzahl))
	end
end

-- Zeichnet die Karte (Draw des Rahmens-Controls)
function hub:zeichne(modus)
	local rahmen = modus.controls.hubRahmen
	local x, y = rahmen:GetPos()
	local w, h = hub.BREITE, rahmen:GetProperty("height")
	if h <= 0 then
		return
	end
	if design then
		-- BuildSchmiede DE: Karte nach Designstudie 2.0 (Tinte 800, Linienrahmen, Gold-Kante oben)
		design.Flaeche("tinte800", x, y, w, h)
		design.Rahmen("linie", x, y, w, h)
		design.Flaeche("goldDunkel", x + 1, y + 1, w - 2, 2)
	else
		SetDrawColor(0.08, 0.08, 0.08)
		DrawImage(nil, x, y, w, h)
		SetDrawColor(0.78, 0.64, 0.36)
		DrawImage(nil, x, y, w, 3)
	end

	local build = modus.controls.buildList.selValue
	local lx = x + 16
	local weiss = { 1, 1, 1 }
	local grau = { 0.6, 0.6, 0.6 }
	local gold = { 1, 0.85, 0.5 }

	if not build then
		drawText(x + w / 2 - 120, y + 60, 16, grau, L("Select a build on the left."))
		drawText(x + w / 2 - 120, y + 80, 16, grau, L("Then its key values appear here."))
		hub:zeichneCharaktere(x, y, w, h)
		return
	end
	if build.folderName then
		drawText(x + w / 2 - 100, y + 60, 16, grau, L("Folder: double-click to open it."))
		hub:zeichneCharaktere(x, y, w, h)
		return
	end

	-- Name
	drawText(lx, y + 16, 20, weiss, kuerzeText(build.buildName or "?", w - 32, 20))
	-- Klasse und Stufe
	local klasse = (build.ascendClassName and build.ascendClassName ~= "None" and build.ascendClassName)
		or build.className or "?"
	local farbe = colorCodes[(build.className or ""):upper()] or "^7"
	SetDrawColor(1, 1, 1)
	DrawString(lx, y + 46, "LEFT", 16, "VAR",
		farbe .. klasse .. "   ^7" .. s_format(L("Level %d"), build.level or 1))
	-- Hauptfertigkeit
	local fertigkeit = build.mainSkillGem or build.mainSkill
	if not fertigkeit and build.mainSkill then
		fertigkeit = build.mainSkill:gsub("%s*%b()%s*$", "")
	end
	drawText(lx, y + 70, 16, grau, s_format(L("Main skill: %s"), kuerzeText(fertigkeit or "-", w - 120, 16)))
	-- Datei und Aenderungsdatum
	SetDrawColor(0.5, 0.5, 0.5)
	DrawImage(nil, lx, y + 98, w - 32, 1)
	drawText(lx, y + 106, 16, grau, kuerzeText((build.subPath or "") .. (build.fileName or ""), w - 32, 16))
	if build.modified and build.modified > 0 then
		drawText(lx, y + 126, 16, grau, s_format(L("Last edited: %s"), os.date("%d.%m.%Y %H:%M", build.modified)))
	end

	-- Kennwerte in zwei Spalten
	local st = build.stats or { }
	local werte = {
		{ L("Damage per second"), schaden(build) },
		{ L("Life"), st.Life },
		{ L("Energy Shield"), st.EnergyShield },
		{ L("Mana"), st.Mana },
	}
	local spalteBreite = (w - 40) / 2
	for i, eintrag in ipairs(werte) do
		local spalte = (i - 1) % 2
		local zeile = m_floor((i - 1) / 2)
		local ex = lx + spalte * (spalteBreite + 8)
		local ey = y + 168 + zeile * 56
		drawText(ex, ey, 16, grau, kuerzeText(eintrag[1], spalteBreite - 4, 16))
		drawText(ex, ey + 18, 20, gold, zahl(eintrag[2]))
	end

	hub:zeichneCharaktere(x, y, w, h)
end

return hub
