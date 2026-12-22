-- Path of Building
--
-- Module: Sprache (BuildSchmiede DE)
-- Uebersetzungsschicht fuer die Oberflaeche.
--
-- Zentrale Funktion:
--   L("Items")            -> deutscher Text, wenn in uebersetzungen/de.csv
--   L("Level %d", 5)      -> Uebersetzung mit string.format
-- Fehlt ein Eintrag, bleibt der englische Originaltext stehen; der Text wird
-- gesammelt und kann fuer Uebersetzer als Liste geschrieben werden.
--
-- Farbcodes am Anfang (^0 bis ^9) werden beim Nachschlagen ignoriert, damit in
-- der CSV keine Farbcodes stehen muessen. Auch nach führenden Leerzeichen
-- (z. B. "  ^9(Current)") wird der Farbcode ignoriert.
--
-- Sprache: uebersetzungen/sprache.cfg mit "de" oder "en" (Standard: de).

local sprache = { }

sprache.aktiv = "de"
sprache.tabelle = { }
sprache.fehlend = { }
sprache.geladenAus = nil

local standardPfade = { "uebersetzungen/de.csv", "../uebersetzungen/de.csv" }

local function liesDatei(pfad)
	local h = io.open(pfad, "r")
	if not h then
		return nil
	end
	local inhalt = h:read("*a")
	h:close()
	return inhalt
end

local function ersteDatei(pfade)
	for _, pfad in ipairs(pfade) do
		local inhalt = liesDatei(pfad)
		if inhalt then
			return inhalt, pfad
		end
	end
	return nil, nil
end

-- Zeilen verarbeiten: Kopfzeile "en;de" wird uebersprungen, Zeilen mit # sind
-- Kommentare, Trennzeichen ist das Semikolon, das erste Semikolon trennt.
-- Zeilenumbrueche und Backslashes werden wie im Lua-Code als \n bzw. \\
-- geschrieben und hier in echte Zeichen umgewandelt.
local function escapesUmsetzen(text)
	return (text:gsub("\\(.)", function(c)
		if c == "n" then
			return "\n"
		elseif c == "\\" then
			return "\\"
		end
		return c
	end))
end

function sprache:verarbeiten(inhalt)
	local nummer = 0
	for zeile in (inhalt .. "\n"):gmatch("([^\r\n]*)\r?\n") do
		nummer = nummer + 1
		if not (nummer == 1 and zeile:match("^%s*en%s*;%s*de%s*$")) then
			-- Kommentare beginnen mit # und enthalten kein Semikolon; Schluessel wie
			-- "# of Frenzy Charges" beginnen ebenfalls mit # und werden uebersetzt.
			if zeile ~= "" and not (zeile:sub(1, 1) == "#" and not zeile:find(";", 1, true)) then
				-- Ein Semikolon im englischen Text wird in de.csv als \; geschrieben,
				-- damit es beim Trennen nicht als Feldtrenner zaehlt.
				local trenn = "\1"
				zeile = zeile:gsub("\\;", trenn)
				local en, de = zeile:match("^(.-);(.*)$")
				if en and de and de ~= "" then
					en = en:gsub(trenn, ";")
					de = de:gsub(trenn, ";")
					self.tabelle[escapesUmsetzen(en)] = escapesUmsetzen(de)
				end
			end
		end
	end
end

function sprache:laden(pfade)
	local inhalt, pfad = ersteDatei(pfade or standardPfade)
	if inhalt then
		self:verarbeiten(inhalt)
		self.geladenAus = pfad
		return true
	end
	return false
end

function sprache:einstellungLaden()
	local inhalt = ersteDatei({ "uebersetzungen/sprache.cfg", "../uebersetzungen/sprache.cfg" })
	if inhalt then
		local wert = inhalt:match("%a+")
		if wert == "en" or wert == "de" then
			self.aktiv = wert
		end
	end
end

-- Zentrale Uebersetzungsfunktion (global, damit alle Module sie ohne require
-- nutzen koennen). Nicht-Strings werden unveraendert zurueckgegeben.
function L(text, ...)
	if type(text) ~= "string" then
		return text
	end
	local ergebnis = text
	if sprache.aktiv == "de" then
		-- 1. vollstaendiger Text als Schluessel (CSV kann Farbcodes enthalten)
		local de = sprache.tabelle[text]
		if not de then
			-- Farbcode auch nach fuehrenden Leerzeichen entfernen (z. B. "  ^9(Current)")
			local farbe, kern = text:match("^(%s*%^%d)(.*)$")
			if not kern then
				-- BuildSchmiede DE: auch ^xRRGGBB abtrennen (z. B. "^x50E050Update available")
				farbe, kern = text:match("^(%s*%^x%x%x%x%x%x%x)(.*)$")
			end
			if not kern then
				farbe, kern = nil, text
			end
			local ohneFarbe = sprache.tabelle[kern]
			if ohneFarbe then
				de = (farbe or "") .. ohneFarbe
			else
				sprache.fehlend[kern] = true
			end
		end
		if de then
			ergebnis = de
		end
	end
	if select("#", ...) > 0 then
		return string.format(ergebnis, ...)
	end
	return ergebnis
end

function sprache:setzeSprache(wert)
	if wert == "en" or wert == "de" then
		self.aktiv = wert
		return true
	end
	return false
end

-- Menue-Sprache umschalten (BuildSchmiede DE, Issue #4)
function sprache:wechseln()
	self.aktiv = (self.aktiv == "de") and "en" or "de"
	return self.aktiv
end

-- Beschriftung des Umschaltknopfs: zeigt die aktive Sprache
function sprache:knopfText()
	if self.aktiv == "de" then
		return L("Menu: German")
	end
	return "Menu: English"
end

-- Schreibt alle in dieser Sitzung verwendeten, aber noch nicht uebersetzten
-- Texte als sortierte Liste (Vorlage fuer neue Eintraege in de.csv).
function sprache:fehlendeSchreiben(pfad)
	pfad = pfad or "uebersetzungen/fehlend.txt"
	local liste = { }
	for text in pairs(self.fehlend) do
		liste[#liste + 1] = text
	end
	table.sort(liste)
	local h = io.open(pfad, "w")
	if not h then
		return false
	end
	for _, text in ipairs(liste) do
		h:write(text, "\n")
	end
	h:close()
	return true
end

function sprache:initialisieren()
	self.tabelle = { }
	self.fehlend = { }
	self:einstellungLaden()
	return self:laden()
end

sprache:initialisieren()

-- BuildSchmiede DE: kuerzt einen Text auf eine maximale Pixelbreite (mit "...").
-- Deutsche Texte sind oft laenger als das englische Layout vorsieht; an Stellen
-- ohne Platz-Management laufen sie sonst in Werte oder Nachbarboxen.
-- Optional wird vorher eine kleinere Schrift probiert (kleinste zuerst versuchen:
-- groesse, kleinsteGroesse). Messung ueber DrawStringWidth der geladenen Schrift.
function KuerzeAufBreite(text, maxBreite, groesse, kleinsteGroesse)
	if type(text) ~= "string" or not maxBreite or maxBreite <= 0 then
		return text
	end
	groesse = groesse or 16
	if type(DrawStringWidth) ~= "function" then
		return text
	end
	local kleinste = kleinsteGroesse or groesse
	for groesse2 = groesse, kleinste, -2 do
		if DrawStringWidth(groesse2, "VAR", text) <= maxBreite then
			return text
		end
	end
	-- Kuerzen bei der kleinsten Schrift (Binaersuche)
	local punkt = "..."
	if DrawStringWidth(kleinste, "VAR", punkt) >= maxBreite then
		return ""
	end
	local lo, hi = 0, #text
	while lo < hi do
		local mitte = math.floor((lo + hi + 1) / 2)
		if DrawStringWidth(kleinste, "VAR", text:sub(1, mitte) .. punkt) <= maxBreite then
			lo = mitte
		else
			hi = mitte - 1
		end
	end
	return text:sub(1, lo) .. punkt
end

return sprache
