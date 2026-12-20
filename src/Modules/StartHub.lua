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
end

local function drawText(x, y, hoehe, farbe, text)
	SetDrawColor(farbe[1], farbe[2], farbe[3])
	DrawString(x, y, "LEFT", hoehe, "VAR", text)
end

-- Zeichnet die Karte (Draw des Rahmens-Controls)
function hub:zeichne(modus)
	local rahmen = modus.controls.hubRahmen
	local x, y = rahmen:GetPos()
	local w, h = hub.BREITE, rahmen:GetProperty("height")
	if h <= 0 then
		return
	end
	SetDrawColor(0.08, 0.08, 0.08)
	DrawImage(nil, x, y, w, h)
	SetDrawColor(0.78, 0.64, 0.36)
	DrawImage(nil, x, y, w, 3)

	local build = modus.controls.buildList.selValue
	local lx = x + 16
	local weiss = { 1, 1, 1 }
	local grau = { 0.6, 0.6, 0.6 }
	local gold = { 1, 0.85, 0.5 }

	if not build then
		drawText(x + w / 2 - 120, y + 60, 16, grau, L("Select a build on the left."))
		drawText(x + w / 2 - 120, y + 80, 16, grau, L("Then its key values appear here."))
		return
	end
	if build.folderName then
		drawText(x + w / 2 - 100, y + 60, 16, grau, L("Folder: double-click to open it."))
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
end

return hub
