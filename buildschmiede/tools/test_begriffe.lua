-- BuildSchmiede DE - Test fuer die Spielbegriffe (0.3.0, Punkt 2)
--
-- Prueft:
--   1. Datenbasis laedt (Data/BuildSchmiedeBegriffe.lua)
--   2. bekannte Gegenstands- und Gem-Namen werden ersetzt
--   3. nur ganze Woerter werden ersetzt (Chaos Orbs bleibt unveraendert)
--   4. laengste Begriffe haben Vorrang
--   5. Mehrzeilige Item-Texte werden zeilenweise korrekt ersetzt
--   6. Umschalter (Strg+Alt+L / Menue) wirkt sofort, Modus "en" laesst Texte stehen
--   7. DrawString/DrawStringWidth werden umhuellt, Original bleibt erreichbar
--   8. Main.lua: Optionsfeld, Hotkey, Settings.xml
--
-- Aufruf (aus pob_src/src):
--   luajit ../buildschmiede/tools/test_begriffe.lua

local ordner = arg[0]:match("^(.*)[/\\]") or "."
dofile(ordner .. "/lua_lader.lua")

-- Stub der Zeichenfunktionen, bevor das Modul geladen wird
local gezeichnet = { }
function DrawString(left, top, align, height, font, text)
	gezeichnet[#gezeichnet + 1] = text
	return text
end
function DrawStringWidth(height, font, text)
	return #tostring(text)
end

local fehler = 0
local function pruefe(name, ist, soll)
	if ist == soll then
		print(("  ok    %s"):format(name))
	else
		fehler = fehler + 1
		print(("  FEHL  %s: '%s' statt '%s'"):format(name, tostring(ist), tostring(soll)))
	end
end

require("Modules.Sprache")
local sb = require("Modules.Spielbegriffe")

-- 1. Laden
pruefe("Datenbasis geladen", sb:laden(), true)
print("  Begriffe: " .. sb.anzahlBegriffe .. " (Stand " .. tostring(sb.stand) .. ")")
pruefe("Mindestens 4000 Begriffe", sb.anzahlBegriffe >= 4000, true)
pruefe("Stand gesetzt", type(sb.stand) == "string" and #sb.stand == 10, true)

-- 2. Ersetzung
sb:setzeModus("de", true)
pruefe("Chaos Orb", sb:ersetze("Chaos Orb"), "Chaossphäre")
pruefe("Divine Orb", sb:ersetze("Divine Orb"), "Göttliche Sphäre")
pruefe("Gem-Support", sb:ersetze("Awakened Added Fire Damage Support"), "Erweckte Unterstützung: Zusätzlicher Feuerschaden")
pruefe("Basis mit Farbcode", sb:ersetze("^x707070Iron Ring"), "^x707070Eisenring")
pruefe("Unique", sb:ersetze("Headhunter"), "Kopfjäger")

-- 3. Wortgrenzen
pruefe("kein Teilwort", sb:ersetze("Chaos Orbs"), "Chaos Orbs")
pruefe("kein Teilwort (Praefix)", sb:ersetze("xChaos Orb"), "xChaos Orb")
pruefe("Bindestrich trennt", sb:ersetze("Zwei-Chaos Orb"), "Zwei-Chaossphäre")

-- 4. Laengster Begriff zuerst
pruefe("Kombination", sb:ersetze("3x Chaos Orb, 1 Divine Orb"), "3x Chaossphäre, 1 Göttliche Sphäre")

-- 5. Item-Text
local item = "Rarity: Currency\nChaos Orb\n--------\nStack Size: 10"
pruefe("mehrzeilig", sb:ersetze(item), "Rarity: Currency\nChaossphäre\n--------\nStack Size: 10")

-- 6. Umschalter
pruefe("wechseln -> en", sb:wechseln(), "en")
pruefe("en laesst Text stehen", sb:ersetze("Chaos Orb"), "Chaos Orb")
pruefe("wechseln -> de", sb:wechseln(), "de")
pruefe("de wieder aktiv", sb:ersetze("Chaos Orb"), "Chaossphäre")
pruefe("ungueltiger Modus abgelehnt", sb:setzeModus("fr"), false)

-- 7. Anzeige-Huelle
pruefe("Original gespeichert", type(SB_OriginalDrawString), "function")
gezeichnet = { }
DrawString(0, 0, "LEFT", 16, "VAR", "Chaos Orb")
pruefe("DrawString ersetzt", gezeichnet[1], "Chaossphäre")
gezeichnet = { }
SB_OriginalDrawString(0, 0, "LEFT", 16, "VAR", "Chaos Orb")
pruefe("Original unveraendert", gezeichnet[1], "Chaos Orb")
pruefe("DrawStringWidth misst ersetzten Text", DrawStringWidth(16, "VAR", "Chaos Orb"), #"Chaossphäre")

-- 8. Main.lua-Anbindung
local mainQuelle = io.open("Modules/Main.lua"):read("*a")
pruefe("Modul in Main geladen", mainQuelle:find('spielbegriffe = LoadModule("Modules/Spielbegriffe")', 1, true) ~= nil, true)
pruefe("Hotkey Strg+Alt+L", mainQuelle:find('IsKeyDown("CTRL") and IsKeyDown("ALT")', 1, true) ~= nil, true)
-- 0.3.1: Hinweis als Toast, kein Fehlerdialog (Nutzerbericht)
pruefe("Hotkey: Toast statt Fehlerdialog", mainQuelle:find("ToastNotification:Add(hinweis)", 1, true) ~= nil
	and mainQuelle:find('launch:ShowErrMsg("^7"..L(spielbegriffe', 1, true) == nil, true)
pruefe("Optionsfeld", mainQuelle:find('controls.spielbegriffe = new("DropDownControl")', 1, true) ~= nil, true)
pruefe("Settings.xml laden", mainQuelle:find("node.attrib.gameTerms", 1, true) ~= nil, true)
pruefe("Settings.xml speichern", mainQuelle:find("gameTerms = spielbegriffe.modus", 1, true) ~= nil, true)

local editQuelle = io.open("Classes/EditControl.lua"):read("*a")
pruefe("Eingabefeld ausgenommen", editQuelle:find("local DrawString = SB_OriginalDrawString", 1, true) ~= nil, true)

if fehler > 0 then
	print(("FEHLER: %d"):format(fehler))
	os.exit(1)
end
print("Alle Spielbegriff-Tests bestanden.")
