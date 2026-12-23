-- BuildSchmiede DE - Test der Gestaltungsbausteine (Designstudie 2.0, Phase 1)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_design.lua < /dev/null
--
-- Prueft Farbwerte, Knopfzustaende und dass Karten/Rahmen mit den erwarteten
-- Farben zeichnen. Zeichenfunktionen werden aufgezeichnet statt gerendert.

local ordner = arg[0]:match("^(.*)[/\\]") or "."
if not ordner:find("/") then ordner = "." end
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")

local aufrufe = { }
_G.SetDrawColor = function(r, g, b, a)
	aufrufe[#aufrufe + 1] = { art = "farbe", r = r, g = g, b = b, a = a }
end
_G.DrawImage = function(...)
	aufrufe[#aufrufe + 1] = { art = "flaeche", x = select(2, ...), y = select(3, ...), w = select(4, ...), h = select(5, ...) }
end
_G.DrawString = function(...)
	aufrufe[#aufrufe + 1] = { art = "text", text = select(6, ...) }
end
_G.SetDrawLayer = function() end

local fehler = 0
local anzahl = 0
local function pruefe(name, ist, soll)
	anzahl = anzahl + 1
	if ist == soll then
		print(string.format("  ok    %s", name))
	else
		fehler = fehler + 1
		print(string.format("  FEHLER %s: ist %s, soll %s", name, tostring(ist), tostring(soll)))
	end
end

local function nahe(a, b)
	return a ~= nil and math.abs(a - b) < 0.002
end

local function zuruecksetzen()
	aufrufe = { }
end

local function letzteFarbe()
	for i = #aufrufe, 1, -1 do
		if aufrufe[i].art == "farbe" then
			return aufrufe[i]
		end
	end
end

local function farbeNachText(text)
	for i = 1, #aufrufe do
		if aufrufe[i].art == "text" and aufrufe[i].text == text then
			for j = i - 1, 1, -1 do
				if aufrufe[j].art == "farbe" then
					return aufrufe[j]
				end
			end
		end
	end
end

local d = require("Modules.Design")

-- Farbwerte (Hex -> RGB)
pruefe("Gold #c8a96a R", nahe(d.FARBE.gold[1], 200 / 255), true)
pruefe("Gold #c8a96a G", nahe(d.FARBE.gold[2], 169 / 255), true)
pruefe("Gold #c8a96a B", nahe(d.FARBE.gold[3], 106 / 255), true)
pruefe("Tinte 900 #0d0b09", nahe(d.FARBE.tinte900[1], 13 / 255), true)
pruefe("Gruen #86c76e", nahe(d.FARBE.gruen[1], 134 / 255), true)
pruefe("Rot #e07a70", nahe(d.FARBE.rot[2], 122 / 255), true)
pruefe("Unbekannte Farbe -> weiss", (function() local r, g, b = d.RGB("gibtsnicht") return r == 1 and g == 1 and b == 1 end)(), true)
pruefe("Raster enthaelt 4/8/12/16/24/32", d.ABSTAND.xxs == 4 and d.ABSTAND.xs == 8 and d.ABSTAND.s == 12 and d.ABSTAND.m == 16 and d.ABSTAND.l == 24 and d.ABSTAND.xl == 32, true)
pruefe("Schrift Bedienung 14 px", d.SCHRIFT.bedienung, 14)

-- Knopfzustaende
local rahmen, fuell, text, dunkel = d.KnopfFarben("normal", false)
pruefe("Knopf normal: Rahmen", rahmen, "linieHell")
pruefe("Knopf normal: Fuellung", fuell, "tinte700")
pruefe("Knopf normal: Text", text, "text")
pruefe("Knopf normal: heller Text", dunkel, false)
rahmen, fuell, text, dunkel = d.KnopfFarben("hover", false)
pruefe("Knopf hover: Goldrahmen", rahmen, "gold")
pruefe("Knopf hover: Goldtext", text, "goldHell")
rahmen, fuell, text, dunkel = d.KnopfFarben("gedrueckt", false)
pruefe("Knopf gedrueckt: Fuellung", fuell, "tinte800")
rahmen, fuell, text, dunkel = d.KnopfFarben("aktiv", false)
pruefe("Nav aktiv: Rahmen Gold-Dunkel", rahmen, "goldDunkel")
pruefe("Nav aktiv: Fuellung Tinte 700", fuell, "tinte700")
pruefe("Nav aktiv: Text Gold-Hell", text, "goldHell")
rahmen, fuell, text, dunkel = d.KnopfFarben("gesperrt", false)
pruefe("Knopf gesperrt: schwacher Text", text, "textSchwach")
rahmen, fuell, text, dunkel = d.KnopfFarben("normal", true)
pruefe("Primaerknopf: gold gefuellt", fuell, "gold")
pruefe("Primaerknopf: dunkler Text", dunkel, true)
rahmen, fuell, text, dunkel = d.KnopfFarben("gesperrt", true)
pruefe("Primaerknopf gesperrt: gedunkeltes Gold", fuell, "goldDunkel")

-- Karte: Fuellung Tinte 800, Rahmen Linie, Titel in Gold-Hell
zuruecksetzen()
d.Karte(10, 20, 200, 100, "Dein Build")
pruefe("Karte: 11 Aufrufe (Fuellung, Rahmen, Titelband, Titel)", #aufrufe, 11)
pruefe("Karte: Fuellung Tinte 800", nahe(aufrufe[1].r, 23 / 255) and nahe(aufrufe[1].g, 20 / 255), true)
pruefe("Karte: Fuellungsgroesse", aufrufe[2].w == 200 and aufrufe[2].h == 100, true)
pruefe("Karte: Titelband Tinte 700", nahe(aufrufe[8].r, 32 / 255) and nahe(aufrufe[8].g, 27 / 255), true)
local tf = farbeNachText("Dein Build")
pruefe("Karte: Titel in Gold-Hell", tf ~= nil and nahe(tf.r, 230 / 255) and nahe(tf.g, 207 / 255), true)

-- Rahmen als vier Streifen
zuruecksetzen()
d.Rahmen("linie", 0, 0, 100, 50)
pruefe("Rahmen: Farbe + 4 Streifen", #aufrufe, 5)
pruefe("Rahmen: Linienfarbe #3a332b", nahe(letzteFarbe().r, 58 / 255), true)

-- SectionControl zeichnet Karte mit Gold-Titel
zuruecksetzen()
local sec = new("SectionControl"):SectionControl(nil, { 0, 40, 240, 120 }, "Uebersicht")
sec:Draw()
local sf = farbeNachText("Uebersicht")
pruefe("Section: Titel in Gold-Hell", sf ~= nil and nahe(sf.r, 230 / 255), true)

-- ButtonControl: Primaerknopf dunkler Text, normaler Knopf heller Text
zuruecksetzen()
local btn = new("ButtonControl"):ButtonControl(nil, { 0, 0, 80, 20 }, "Speichern", function() end)
btn:Draw(main.viewPort, true)
-- Headless steht die Maus bei 0/0, der Knopf ist also "hover": Gold-Hell-Text
local bf = farbeNachText("Speichern")
pruefe("Knopf (hover): Text in Gold-Hell #e6cf96", bf ~= nil and nahe(bf.r, 230 / 255), true)
zuruecksetzen()
local pbtn = new("ButtonControl"):ButtonControl(nil, { 0, 0, 80, 20 }, "Speichern", function() end)
pbtn.primaer = true
pbtn:Draw(main.viewPort, true)
bf = farbeNachText("Speichern")
pruefe("Primaerknopf: Text in Tinte 900", bf ~= nil and nahe(bf.r, 13 / 255), true)
zuruecksetzen()
local sbtn = new("ButtonControl"):ButtonControl(nil, { 0, 0, 80, 20 }, "Aus", function() end)
sbtn.enabled = false
sbtn:Draw(main.viewPort, true)
bf = farbeNachText("Aus")
pruefe("Gesperrter Knopf: Text in #7d7466", bf ~= nil and nahe(bf.r, 125 / 255), true)

-- Speichern-Knopf im Build-Fenster ist der Primaerknopf
local bm = main.modes.BUILD
if type(bm.controls) == "table" then
	pruefe("Build-Fenster: Speichern ist Primaerknopf", bm.controls.save ~= nil and bm.controls.save.primaer, true)
else
	pruefe("Build-Fenster: Speichern ist Primaerknopf", bm.PrimaerknopfSpeichern or nil, true)
end

-- BuildSchmiede DE (0.3.5): farbcodessichere Kuerzung und Wertzeilen
_G.DrawStringWidth = function(h, f, t)
	if type(t) ~= "string" then
		return 0
	end
	return #t * (h or 16) * 0.55
end
do
	local lang = "^xAF6025% erhöhtes Leben durch Fertigkeitenbaum:"
	pruefe("Farbcode-Kuerzung: kurzer Text unveraendert", design.KuerzeFarbcode("Leben:", 200, 15, "VAR"), "Leben:")
	local kurz = design.KuerzeFarbcode(lang, 120, 15, "VAR")
	pruefe("Farbcode-Kuerzung: endet mit Auslassung", kurz:sub(-3), "...")
	pruefe("Farbcode-Kuerzung: Farbcode bleibt erhalten", kurz:sub(1, 8), "^xAF6025")
	pruefe("Farbcode-Kuerzung: passt in Breite", DrawStringWidth(15, "VAR", kurz) <= 120, true)
	local mitten = design.KuerzeFarbcode("Leben" .. ("a"):rep(20) .. "^xAF6025 Ende", 12 * 8 * 0.55, 15, "VAR")
	pruefe("Farbcode-Kuerzung: kein zerschnittener Farbcode", mitten:find("%^x?%x?%x?$") == nil, true)
	-- Wertzeilen: langes Label darf den Wert nicht ueberdecken
	local tl = new("TextListControl"):TextListControl({"TOPLEFT"}, { 0, 0, 300, 200 }, { { x = 170, align = "RIGHT_X" }, { x = 174, align = "LEFT" } },
		{ { height = 16, lang, "92%" }, { height = 18, "^7Minion:" } })
	tl.wertzeilen = true
	zuruecksetzen()
	tl:Draw(main.viewPort)
	local gezeichnetesLabel, gezeichneterWert
	for _, a in ipairs(aufrufe) do
		if a.art == "text" then
			if a.text == "92%" then
				gezeichneterWert = a.text
			elseif a.text:find("Leben") then
				gezeichnetesLabel = a.text
			end
		end
	end
	pruefe("Wertzeilen: Wert wird gezeichnet", gezeichneterWert, "92%")
	pruefe("Wertzeilen: langes Label gekuerzt", gezeichnetesLabel ~= nil and gezeichnetesLabel:sub(-3), "...")
	local labelBreite = DrawStringWidth(15, "VAR", gezeichnetesLabel or "")
	local wertBreite = DrawStringWidth(15, "FIXED", "92%")
	pruefe("Wertzeilen: Label und Wert passen nebeneinander", labelBreite + wertBreite + 8 <= 300 - 24, true)
end

-- 0.3.7: ModernKnopf (Verlauf, Schatten, runde Ecken)
do
	zuruecksetzen()
	pruefe("ModernKnopf: gezeichnet", d.ModernKnopf("linieHell", "tinte700", 10, 20, 100, 20, false), true)
	local hatTransparenz, schatten, rahmenZeilen = false, false, 0
	for _, a in ipairs(aufrufe) do
		if a.art == "farbe" and a.a and a.a < 1 then
			hatTransparenz = true
		end
		if a.art == "flaeche" then
			if a.y == 40 and a.h == 1 and a.w == 100 - 6 then
				schatten = true
			end
			if a.y == 20 and a.x == 11 and a.w == 98 then
				rahmenZeilen = rahmenZeilen + 1
			end
		end
	end
	pruefe("ModernKnopf: Verlauf und Ecken mit Transparenz", hatTransparenz, true)
	pruefe("ModernKnopf: Schatten unter dem Knopf", schatten, true)
	pruefe("ModernKnopf: obere Kante mit freien Ecken", rahmenZeilen, 1)
	zuruecksetzen()
	pruefe("ModernKnopf: zu klein -> klassisch", d.ModernKnopf("linieHell", "tinte700", 0, 0, 6, 6, false), false)
	pruefe("ModernKnopf: ohne Farben -> klassisch", d.ModernKnopf(nil, nil, 0, 0, 100, 20, false), false)
end

if fehler == 0 then
	print(string.format("Alle %d Design-Tests bestanden.", anzahl))
	os.exit(0)
end
print(string.format("%d von %d Design-Tests fehlgeschlagen.", fehler, anzahl))
os.exit(1)
