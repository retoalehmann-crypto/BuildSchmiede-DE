-- BuildSchmiede DE
--
-- Module: Design
-- Gestaltungsbausteine nach Designstudie 2.0 (buildschmiede/designstudie/).
-- Farben, Flaechen, Karten und Knopfzustaende zentral an einer Stelle, damit
-- sich das Erscheinungsbild spaeter einfach weiterentwickeln laesst.
--
-- Ladeform wie Sprache.lua:  design = LoadModule("Modules/Design")
-- Alle Farben als RGB-Tripel 0..1.

local design = { }

local function ausHex(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

design.HEX = {
	-- Hintergrundstufen (Tinte)
	tinte900 = "0d0b09",
	tinte850 = "12100d",
	tinte800 = "17140f",
	tinte700 = "201b15",
	tinte600 = "2a241c",
	tinte500 = "3a3226",
	-- Linien
	linie = "3a332b",
	linieHell = "4d4436",
	-- Gold (Marke, aktive Elemente, Primaerknopf)
	gold = "c8a96a",
	goldHell = "e6cf96",
	goldDunkel = "8c7343",
	-- Text
	text = "ece6dc",
	textLeise = "b3aa9b",
	textSchwach = "7d7466",
	-- Status
	gruen = "86c76e",
	rot = "e07a70",
	blau = "78b0e6",
	orange = "e2a35a",
	-- Hover fuer Statusflaechen (leicht abgedunkelt)
	gruenDunkel = "4f7a40",
	rotDunkel = "7d423d",
}

design.FARBE = { }
for name, hex in pairs(design.HEX) do
	design.FARBE[name] = { ausHex(hex) }
end

-- Schriftgroessen nach Designstudie (Bedienung 14 px, Hinweise 12 px, Titel 17/26 px)
design.SCHRIFT = {
	hinweis = 12,
	bedienung = 14,
	wert = 14,
	titel = 17,
	gross = 26,
}

-- Abstaende nach 4er-Raster
design.ABSTAND = { xxs = 4, xs = 8, s = 12, m = 16, l = 24, xl = 32 }

function design.RGB(name, alpha)
	local farbe = design.FARBE[name]
	if not farbe then
		return 1, 1, 1, alpha or 1
	end
	return farbe[1], farbe[2], farbe[3], alpha or 1
end

function design.Setze(name, alpha)
	SetDrawColor(design.RGB(name, alpha))
end

function design.Flaeche(name, x, y, width, height, alpha)
	design.Setze(name, alpha)
	DrawImage(nil, x, y, width, height)
end

-- Rahmen als vier schmale Flaechen (SimpleGraphic kennt keine Linien)
function design.Rahmen(name, x, y, width, height, dicke)
	dicke = dicke or 1
	design.Setze(name)
	DrawImage(nil, x, y, width, dicke)
	DrawImage(nil, x, y + height - dicke, width, dicke)
	DrawImage(nil, x, y, dicke, height)
	DrawImage(nil, x + width - dicke, y, dicke, height)
end

-- Karte: Fuellung mit Linienrahmen und abgesetztem Titelband oben
-- titel (optional): Text im Titelband, dessen Hoehe ergibt sich aus der Schrift
function design.Karte(x, y, width, height, titel, fuellung, rahmen)
	fuellung = fuellung or "tinte800"
	rahmen = rahmen or "linie"
	design.Flaeche(fuellung, x, y, width, height)
	design.Rahmen(rahmen, x, y, width, height)
	if titel then
		design.Flaeche("tinte700", x + 1, y + 1, width - 2, 22)
		design.Setze("goldHell")
		DrawString(x + 8, y + 1, "LEFT", 20, "VAR", titel)
	end
end

-- Knopfzustaende nach Designstudie:
--   normal    Tinte 700, Linie, heller Text
--   hover     Tinte 600, Gold-Linie, Gold-Hell-Text
--   gedrueckt Tinte 800, Gold-Linie
--   gesperrt  Tinte 850, dunkle Linie, schwacher Text
--   primaer   Gold gefuellt, dunkler Text (hoover: Gold hell)
-- Rueckgabe: rahmen, fuellung, text, textGedrueckt
function design.KnopfFarben(zustand, primaer)
	if not zustand or zustand == "normal" then
		if primaer then
			return "gold", "gold", "tinte900", true
		end
		return "linieHell", "tinte700", "text", false
	elseif zustand == "hover" then
		if primaer then
			return "goldHell", "goldHell", "tinte900", true
		end
		return "gold", "tinte600", "goldHell", false
	elseif zustand == "gedrueckt" then
		if primaer then
			return "goldDunkel", "goldDunkel", "tinte900", true
		end
		return "gold", "tinte800", "goldHell", false
	elseif zustand == "aktiv" then
		-- aktiver Eintrag der Navigationsleiste (Designstudie: hinterlegt mit linker Goldkante)
		return "goldDunkel", "tinte700", "goldHell", false
	end
	-- gesperrt
	if primaer then
		return "goldDunkel", "goldDunkel", "textSchwach", true
	end
	return "tinte600", "tinte850", "textSchwach", false
end

-- Statusfarben fuer Kennwerte (Designstudie: gruen besser, rot schlechter, blau Ziel, orange offen)
function design.Status(name)
	return design.RGB(name) ~= nil and name or "text"
end

-- BuildSchmiede DE (0.3.7): moderner Knopf
-- Die Zeichen-Engine (SimpleGraphic) zeichnet nur Rechtecke und Bilder, ohne
-- weiche Schatten oder Kurven. Umsetzbar ist: sanfter Verlauf in Baendern
-- (oben heller, unten dunkler), helle Oberkante, 1-px-Schatten und optisch
-- abgerundete Ecken (die Eckpixel bleiben frei, die Nachbarecken sind
-- halbtransparent). Rueckgabe false, wenn zu klein -> Aufrufer zeichnet klassisch.
function design.ModernKnopf(rahmen, fuell, x, y, width, height, eckigLinks)
	local m_floor = math.floor
	local m_max = math.max
	if not rahmen or not fuell or width < 8 or height < 8 then
		return false
	end
	-- Schatten direkt unter dem Knopf (1 px)
	SetDrawColor(0, 0, 0, 0.45)
	DrawImage(nil, x + 3, y + height, width - 6, 1)
	-- Rahmen mit abgeschnittenen Ecken
	design.Setze(rahmen)
	DrawImage(nil, x + 1, y, width - 2, 1)
	DrawImage(nil, x + 1, y + height - 1, width - 2, 1)
	if eckigLinks then
		DrawImage(nil, x, y, 1, height)
	else
		DrawImage(nil, x, y + 1, 1, height - 2)
	end
	DrawImage(nil, x + width - 2, y + 1, 1, height - 2)
	-- Fuellung mit Verlauf in drei Baendern
	local iy = y + 1
	local ih = height - 2
	local oben = m_max(1, m_floor(ih * 0.5))
	local unten = m_max(1, m_floor(ih * 0.3))
	design.Flaeche(fuell, x + 1, iy, width - 2, ih)
	SetDrawColor(1, 1, 1, 0.07)
	DrawImage(nil, x + 1, iy, width - 2, oben)
	SetDrawColor(1, 1, 1, 0.03)
	DrawImage(nil, x + 1, iy + oben, width - 2, ih - oben)
	SetDrawColor(0, 0, 0, 0.14)
	DrawImage(nil, x + 1, iy + ih - unten, width - 2, unten)
	-- hellere Oberkante (Lichtreflex)
	SetDrawColor(1, 1, 1, 0.12)
	DrawImage(nil, x + 2, iy, width - 4, 1)
	-- halbtransparente Nachbarecken -> optisch rund
	SetDrawColor(design.RGB(fuell, 0.5))
	DrawImage(nil, x + 1, iy, 1, 1)
	DrawImage(nil, x + width - 2, iy, 1, 1)
	DrawImage(nil, x + width - 2, iy + ih - 1, 1, 1)
	if not eckigLinks then
		DrawImage(nil, x + 1, iy + ih - 1, 1, 1)
	end
	return true
end

-- Kuerzt Text auf eine Breite mit "...", ohne einen Farbcode (^xRRGGBB, ^7 ...) zu zerschneiden.
function design.KuerzeFarbcode(text, maxBreite, groesse, font)
	if type(text) ~= "string" or not maxBreite or maxBreite <= 0 or type(DrawStringWidth) ~= "function" then
		return text
	end
	groesse = groesse or 14
	font = font or "VAR"
	local punkt = "..."
	if DrawStringWidth(groesse, font, text) <= maxBreite then
		return text
	end
	local lo, hi = 0, #text
	while lo < hi do
		local mitte = math.floor((lo + hi + 1) / 2)
		if DrawStringWidth(groesse, font, text:sub(1, mitte) .. punkt) <= maxBreite then
			lo = mitte
		else
			hi = mitte - 1
		end
	end
	-- nicht mitten in einem Farbcode enden (z. B. "^xAF" oder "^")
	local teil = text:sub(1, lo)
	while teil:sub(-1) == "^" or teil:match("%^x?%x?%x?$") ~= nil do
		teil = teil:sub(1, -2)
	end
	return teil .. punkt
end

-- BuildSchmiede DE: Knopfbreite an die (laengere) deutsche Beschriftung anpassen.
-- mindest = bisherige feste Breite; im Englischen bleibt sie damit unveraendert.
-- text ist der englische Schluessel; er wird hier uebersetzt (L()).
function design.KnopfBreite(text, mindest, groesse)
	mindest = mindest or 60
	if type(text) ~= "string" or type(DrawStringWidth) ~= "function" then
		return mindest
	end
	if type(L) == "function" then
		text = L(text)
	end
	local ohneFarbcodes = type(StripEscapes) == "function" and StripEscapes(text) or text
	local b = DrawStringWidth(groesse or 16, "VAR", ohneFarbcodes) + 16
	if b > mindest then
		return b
	end
	return mindest
end

-- BuildSchmiede DE: Die Original-Oberflaeche zeichnet Flaechen und Rahmen mit
-- grauen Toenen (SetDrawColor(g, g, g)). Diese Abbildung uebertraegt sie auf die
-- warme Tinte-/Linien-Skala der Designstudie 2.0. Nicht gelistete Werte bleiben.
local grauTabelle = {
	[0] = "tinte900",
	[0.05] = "tinte850",
	[0.08] = "tinte850",
	[0.1] = "tinte800",
	[0.12] = "tinte800",
	[0.15] = "tinte700",
	[0.17] = "tinte700",
	[0.18] = "tinte700",
	[0.2] = "tinte700",
	[0.25] = "tinte600",
	[0.3] = "tinte600",
	[0.33] = "textSchwach",
	[0.4] = "linie",
	[0.5] = "linieHell",
	[0.6] = "linieHell",
	[0.66] = "linie",
	[0.7] = "linieHell",
	[0.75] = "linieHell",
	[0.8] = "linieHell",
	[0.85] = "linieHell",
	[0.9] = "linieHell",
	[1] = "text",
}

function design.SetzeGrau(wert, alpha)
	wert = tonumber(wert) or 0
	local name = grauTabelle[wert]
	if name then
		design.Setze(name, alpha)
	else
		SetDrawColor(wert, wert, wert, alpha)
	end
end

return design
