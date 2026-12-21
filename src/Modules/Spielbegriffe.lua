-- Path of Building
--
-- Module: Spielbegriffe (BuildSchmiede DE)
--
-- Zeigt Gegenstands- und Fertigkeitsnamen (Basistypen, Uniques, Waehrungen,
-- Essenzen, Karten, Gems ...) auf Knopfdruck deutsch oder englisch an,
-- unabhaengig von der Menuesprache.
--
-- Datenbasis: Data/BuildSchmiedeBegriffe.lua (erzeugt von
-- buildschmiede/tools/begriffe_erzeugen.py aus der offiziellen GGG-Trade-API
-- de.pathofexile.com / www.pathofexile.com).
--
-- Technik: Die Anzeige laeuft zentral ueber DrawString/DrawStringWidth. Beide
-- werden hier umhuellt; nur genau bekannte Begriffe (ganze Woerter) werden
-- ersetzt. Ergebnisse werden je Text zwischengespeichert, damit die Ersetzung
-- nur einmal pro neuem Text stattfindet. Eingabefelder (EditControl) nutzen
-- die Originalfunktionen und bleiben unveraendert.
--
-- Steuerung: Menue "Spielbegriffe:" oder Strg+Alt+L (sofort, ohne Neustart).

local spielbegriffe = { }

spielbegriffe.modus = "de"      -- "de" = deutsche Begriffe, "en" = englisch
spielbegriffe.geladen = false
spielbegriffe.liste = nil       -- sortierte {en, de}-Paare
spielbegriffe.memo = { }
spielbegriffe.anzahlMemo = 0
spielbegriffe.anzahlBegriffe = 0
spielbegriffe.stand = nil
spielbegriffe.laedt = false

local MEMO_GRENZE = 50000

local function istBuchstabeZiffer(c)
	return c ~= "" and c:match("[%w_]") ~= nil
end

local function ersetzeBegriff(text, en, de)
	if not text:find(en, 1, true) then
		return text
	end
	local anfangBuchstabe = en:sub(1, 1):match("%a") ~= nil
	local endeBuchstabe = en:sub(-1):match("%a") ~= nil
	local start, teile, letzte = 1, nil, 1
	while true do
		local a, b = text:find(en, start, true)
		if not a then
			break
		end
		local vor = a > 1 and text:sub(a - 1, a - 1) or ""
		local nach = b < #text and text:sub(b + 1, b + 1) or ""
		-- Farbcode direkt vor dem Begriff (z. B. "^x707070Iron Ring" oder "^7Life")
		-- zaehlt als Wortgrenze.
		local farbeDavor = vor ~= "" and (text:sub(1, a - 1):find("%^%d$") ~= nil or text:sub(1, a - 1):find("%^x%x%x%x%x%x%x$") ~= nil)
		local passt = (not anfangBuchstabe or farbeDavor or not istBuchstabeZiffer(vor)) and (not endeBuchstabe or not istBuchstabeZiffer(nach))
		if passt then
			teile = teile or { }
			teile[#teile + 1] = text:sub(letzte, a - 1)
			teile[#teile + 1] = de
			letzte = b + 1
		end
		start = a + 1
	end
	if not teile then
		return text
	end
	teile[#teile + 1] = text:sub(letzte)
	return table.concat(teile)
end

function spielbegriffe:laden()
	if self.geladen or self.laedt then
		return self.geladen
	end
	self.laedt = true
	local ok, daten
	if type(LoadModule) == "function" then
		ok, daten = pcall(LoadModule, "Data/BuildSchmiedeBegriffe")
	else
		ok, daten = pcall(dofile, "Data/BuildSchmiedeBegriffe.lua")
	end
	if not ok or type(daten) ~= "table" or type(daten.begriffe) ~= "table" then
		-- keine Datenbasis: Anzeige bleibt englisch (unveraendert)
		self.laedt = false
		return false
	end
	local liste = { }
	for en, de in pairs(daten.begriffe) do
		if type(en) == "string" and type(de) == "string" and en ~= de and #en >= 3 then
			liste[#liste + 1] = { en, de }
		end
	end
	-- laengste Begriffe zuerst (z. B. "Greater Life Flask" vor "Life Flask")
	table.sort(liste, function(a, b)
		if #a[1] ~= #b[1] then
			return #a[1] > #b[1]
		end
		return a[1] < b[1]
	end)
	self.liste = liste
	self.anzahlBegriffe = #liste
	self.stand = daten.stand
	self.geladen = true
	self.laedt = false
	return true
end

-- Ersetzt bekannte Spielbegriffe im Text. Unveraendert, wenn Modus "en" oder
-- keine Datenbasis vorhanden ist.
function spielbegriffe:ersetze(text)
	if type(text) ~= "string" or text == "" or self.modus ~= "de" then
		return text
	end
	local treffer = self.memo[text]
	if treffer then
		return treffer
	end
	if not self.geladen and not self:laden() then
		return text
	end
	local ergebnis = text
	for i = 1, #self.liste do
		local paar = self.liste[i]
		ergebnis = ersetzeBegriff(ergebnis, paar[1], paar[2])
	end
	if self.anzahlMemo >= MEMO_GRENZE then
		self.memo = { }
		self.anzahlMemo = 0
	end
	self.memo[text] = ergebnis
	self.anzahlMemo = self.anzahlMemo + 1
	return ergebnis
end

function spielbegriffe:setzeModus(wert, ohneCache)
	if wert ~= "de" and wert ~= "en" then
		return false
	end
	if wert ~= self.modus or ohneCache then
		self.modus = wert
		self.memo = { }
		self.anzahlMemo = 0
	end
	return true
end

function spielbegriffe:wechseln()
	self:setzeModus(self.modus == "de" and "en" or "de")
	return self.modus
end

function spielbegriffe:istAktiv()
	return self.modus == "de"
end

-- Beschriftung fuer Menue/Knopf: zeigt die gerade angezeigte Sprache
function spielbegriffe:knopfText()
	if self.modus == "de" then
		return L("Game terms: German")
	end
	return "Game terms: English"
end

-- Einstellung: uebersetzungen/spielbegriffe.cfg (wie sprache.cfg) dient als
-- Fallback; Settings.xml speichert den Wert (Misc gameTerms).
local function einstellungDatei(modus)
	local pfade = { "uebersetzungen/spielbegriffe.cfg", "../uebersetzungen/spielbegriffe.cfg" }
	for _, pfad in ipairs(pfade) do
		if modus == nil then
			local h = io.open(pfad, "r")
			if h then
				local wert = h:read("*a"):match("%a+")
				h:close()
				if wert == "de" or wert == "en" then
					return wert
				end
			end
		else
			local h = io.open(pfad, "w")
			if h then
				h:write(modus, "\n")
				h:close()
				return true
			end
		end
	end
	return nil
end

function spielbegriffe:einstellungLaden()
	local wert = einstellungDatei()
	if wert then
		self.modus = wert
	end
end

function spielbegriffe:einstellungSpeichern()
	return einstellungDatei(self.modus)
end

-- Zentrale Anzeigeumhuellung. Originalfunktionen bleiben als globale
-- SB_OriginalDrawString/SB_OriginalDrawStringWidth erreichbar.
function spielbegriffe:anzeigeUmhuellen()
	if SB_OriginalDrawString or type(DrawString) ~= "function" then
		return false
	end
	local originalString = DrawString
	local originalBreite = DrawStringWidth
	SB_OriginalDrawString = originalString
	SB_OriginalDrawStringWidth = originalBreite
	DrawString = function(left, top, align, height, font, text, ...)
		if type(text) == "string" and spielbegriffe.modus == "de" then
			text = spielbegriffe:ersetze(text)
		end
		return originalString(left, top, align, height, font, text, ...)
	end
	DrawStringWidth = function(height, font, text, ...)
		if type(text) == "string" and spielbegriffe.modus == "de" then
			text = spielbegriffe:ersetze(text)
		end
		return originalBreite(height, font, text, ...)
	end
	return true
end

spielbegriffe:einstellungLaden()
spielbegriffe:anzeigeUmhuellen()

return spielbegriffe
