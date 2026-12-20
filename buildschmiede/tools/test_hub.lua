-- BuildSchmiede DE - Test des Startfenster-Hubs (headless)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_hub.lua < /dev/null
--
-- Prueft das Lesen der Build-Kennwerte (BuildListHelpers.ReadBuildHeader)
-- und die Detailkarte im Startfenster (Modules/StartHub.lua).

local ordner = arg[0]:match("^(.*)[/\\]") or "."
if not ordner:find("/") then ordner = "." end
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")

local fehler = 0
local anzahl = 0
local function pruefe(name, ist, soll)
	anzahl = anzahl + 1
	if ist == soll then
		print(string.format("  ok    %s", name))
	else
		fehler = fehler + 1
		if type(ist) == "string" or type(soll) == "string" then
			print(string.format("  FEHLER %s: ist %q, soll %q", name, tostring(ist), tostring(soll)))
		else
			print(string.format("  FEHLER %s: ist %s, soll %s", name, tostring(ist), tostring(soll)))
		end
	end
end
local function ungefaehr(name, ist, soll, tol)
	anzahl = anzahl + 1
	if type(ist) == "number" and math.abs(ist - soll) <= tol then
		print(string.format("  ok    %s", name))
	else
		fehler = fehler + 1
		print(string.format("  FEHLER %s: ist %s, soll ca. %s", name, tostring(ist), tostring(soll)))
	end
end

local m = __mainObject__.main
local frame = function() runCallback("OnFrame") end

-- Test-Builds in ein Arbeitsverzeichnis kopieren
local ziel = "/tmp/buildschmiede_hub"
os.execute("mkdir -p " .. ziel)
local quelle = "../spec/TestBuilds/3.13/"
local dateien = { "OccVortex", "Dual Savior", "Mirage Archer Toxic Rain", "Dual Wield Cospris CoC" }
for _, name in ipairs(dateien) do
	local ein = io.open(quelle .. name .. ".xml", "r")
	assert(ein, "Testbuild fehlt: " .. name)
	local aus = io.open(ziel .. "/" .. name .. ".xml", "w")
	aus:write(ein:read("*a"))
	ein:close()
	aus:close()
end

-- Teil 1: Kennwerte lesen
local h = require("Modules.BuildListHelpers")
local function kopf(name)
	return h.ReadBuildHeader(ziel .. "/" .. name .. ".xml")
end
local ok = kopf("OccVortex")
pruefe("Lesen: Klasse", ok.className, "Witch")
pruefe("Lesen: Aufstieg", ok.ascendClassName, "Occultist")
pruefe("Lesen: Stufe", ok.level, 99)
pruefe("Lesen: Hauptfertigkeit", ok.mainSkillGem, "Vortex")
ungefaehr("Lesen: Gesamtschaden", ok.stats.CombinedDPS, 567005, 1)
pruefe("Lesen: Leben", ok.stats.Life, 6728)
pruefe("Lesen: Energie-Schild", ok.stats.EnergyShield, 1659)
pruefe("Lesen: Mana", ok.stats.Mana, 1391)
local tr = kopf("Mirage Archer Toxic Rain")
pruefe("Lesen 2: Hauptfertigkeit (ohne Support)", tr.mainSkillGem, "Toxic Rain")
local ds = kopf("Dual Savior")
pruefe("Lesen 3: Stufe", ds.level, 1)
pruefe("Lesen 3: Leben", ds.stats.Life, 92)

-- Teil 2: Hilfsfunktionen der Karte
local hub = require("Modules.StartHub")
pruefe("Zahl: Millionen", hub.zahl(1234567), "1,23 Mio")
pruefe("Zahl: Milliarden", hub.zahl(2.5e9), "2,50 Mrd")
pruefe("Zahl: Tausender", hub.zahl(3456), "3,5 k")
pruefe("Zahl: klein", hub.zahl(87), "87")
pruefe("Zahl: leer", hub.zahl(nil), "-")
pruefe("Zahl: null", hub.zahl(0), "-")
local eintrag = {
	buildName = "OccVortex", fileName = "OccVortex.xml", subPath = "", modified = 1600000000,
	fullFileName = ziel .. "/OccVortex.xml", level = ok.level, className = ok.className,
	ascendClassName = ok.ascendClassName, mainSkillGem = ok.mainSkillGem, stats = ok.stats,
}
ungefaehr("Schaden: CombinedDPS", hub.schaden(eintrag), 567005, 1)
pruefe("Schaden: DPS + DoT", hub.schaden({ stats = { TotalDPS = 100, TotalDotDPS = 50 } }), 150)
pruefe("Schaden: ohne Kennwerte", hub.schaden({ }), 0)

-- Teil 3: Startfenster (Build-Liste)
m:SetMode("LIST")
frame()
local lm = m.modes.LIST
pruefe("Hub: Kartenrahmen vorhanden", lm.controls.hubRahmen ~= nil, true)
pruefe("Hub: Oeffnen-Knopf vorhanden", lm.controls.hubOeffnen ~= nil, true)
pruefe("Hub: Liste 560 px bei 1920", lm.controls.buildList.width(), 560)
pruefe("Hub: Suchfeld gleich breit", lm.controls.searchText.width(), 560)
do
	local x, y = lm.controls.hubRahmen:GetPos()
	pruefe("Hub: Karte rechts neben der Liste", x, 1920 / 2 - 450 + 560 + 16)
	pruefe("Hub: Karte gleiche Oberkante wie Liste", y, 4 + 100)
	pruefe("Hub: Karte endet rechts wie die Liste", x + hub.BREITE, 1920 / 2 + 450)
	local _, knopfY = lm.controls.hubOeffnen:GetPos()
	pruefe("Hub: Oeffnen-Knopf unten", knopfY, 4 + 1080 - 105 - 16 - 28)
end
local altW = m.screenW
m.screenW = 1000
pruefe("Hub: schmal: Liste 900 px", lm.controls.buildList.width(), 900)
pruefe("Hub: schmal: Karte ausgeblendet", lm.controls.hubRahmen:IsShown(), false)
pruefe("Hub: schmal: Knopf ausgeblendet", lm.controls.hubOeffnen:IsShown(), false)
m.screenW = altW
pruefe("Hub: breit: Karte wieder sichtbar", lm.controls.hubRahmen:IsShown(), true)

-- Teil 4: Zeichnen und Oeffnen
pruefe("Hub: zeichnen ohne Auswahl", pcall(function() hub:zeichne(lm) end), true)
pruefe("Hub: Oeffnen ohne Auswahl aus", lm.controls.hubOeffnen:IsEnabled(), false)
lm.controls.buildList.selValue = eintrag
pruefe("Hub: zeichnen mit Auswahl", pcall(function() hub:zeichne(lm) end), true)
pruefe("Hub: Oeffnen mit Auswahl aktiv", lm.controls.hubOeffnen:IsEnabled(), true)
lm.controls.buildList.selValue = { folderName = "Ordner" }
pruefe("Hub: zeichnen Ordner", pcall(function() hub:zeichne(lm) end), true)
pruefe("Hub: Oeffnen bei Ordner aus", lm.controls.hubOeffnen:IsEnabled(), false)
lm.controls.buildList.selValue = eintrag
lm.controls.hubOeffnen.onClick()
frame()
pruefe("Hub: Oeffnen laedt den Build", m.mode, "BUILD")
pruefe("Hub: geladene Datei", m.modes.BUILD.dbFileName, ziel .. "/OccVortex.xml")

print(fehler == 0 and string.format("Alle %d Tests bestanden.", anzahl) or string.format("%d von %d Tests fehlgeschlagen.", fehler, anzahl))
os.exit(fehler == 0 and 0 or 1)
