-- BuildSchmiede DE - Test der Charakter-Tabs (headless)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_tabs.lua < /dev/null
--
-- Startet die echte Anwendung headless (HeadlessWrapper.lua), laedt zwei
-- Test-Builds, wechselt zwischen ihnen und prueft die Tab-Liste,
-- ungespeicherte Aenderungen, Schliessen und die Persistenz.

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

local m = __mainObject__.main
local bm = m.modes.BUILD
local tabs = bm.charakterTabs
local frame = function() runCallback("OnFrame") end

-- Zwei Test-Builds in ein Arbeitsverzeichnis kopieren
local ziel = "/tmp/buildschmiede_tabs"
os.execute("mkdir -p " .. ziel) -- MakeDir ist im Headless ein Stub
local quelle = "../spec/TestBuilds/3.13/"
local builds = {}
for _, name in ipairs({ "Dual Savior", "OccVortex", "Mirage Archer Toxic Rain" }) do
	local ein = io.open(quelle .. name .. ".xml", "r")
	assert(ein, "Testbuild fehlt: " .. name)
	local aus = io.open(ziel .. "/" .. name .. ".xml", "w")
	aus:write(ein:read("*a"))
	ein:close()
	aus:close()
	builds[name] = ziel .. "/" .. name .. ".xml"
end

-- Teil 1: Startzustand (Unnamed build)
pruefe("Start: ein Tab (unbenannt)", #tabs.liste, 1)
pruefe("Start: Tab ist unbenannt", tabs.liste[1].unbenannt, true)
pruefe("Start: aktiv = 1", tabs.aktiv, 1)
pruefe("Start: Hoehe der Tab-Leiste", tabs.HOEHE, 30)
pruefe("Start: Plus-Knopf vorhanden", bm.controls.ctPlus ~= nil, true)
pruefe("Start: Tab-Knopf vorhanden", bm.controls.ctTab1 ~= nil, true)
pruefe("Start: Schliessen-Knopf vorhanden", bm.controls.ctTab1x ~= nil, true)
do
	local x, y = bm.controls.back:GetPos()
	pruefe("Start: Zurueck-Knopf unter der Tab-Leiste", y, 4 + tabs.HOEHE)
	local _, sideY = bm.anchorSideBar:GetPos()
	pruefe("Start: Sidebar beginnt unter der Tab-Leiste", sideY, 36 + tabs.HOEHE)
	local x2, y2 = bm.controls.modeTree:GetPos()
	pruefe("Start: Baum in erster Reihe (einfache Ansicht)", y2, sideY)
	bm.einfachModus.an = false
	bm.einfachModus:anwenden()
	local x3, y3 = bm.controls.modeTree:GetPos()
	pruefe("Experte: Baum in Navigationsleiste", y3, sideY + bm.einfachModus.NAVI.eintraege.modeTree)
	bm.einfachModus.an = true
	bm.einfachModus:anwenden()
	local okZ = pcall(function() tabs:zeichne() end)
	pruefe("Start: zeichne() laeuft", okZ, true)
end

-- Teil 2: Build aus der Build-Liste oeffnen (ersetzt den leeren Start-Tab)
tabs:oeffne(builds["OccVortex"], "OccVortex")
frame()
pruefe("Oeffnen: leerer Start-Tab ersetzt", #tabs.liste, 1)
pruefe("Oeffnen: aktiver Tab ist OccVortex", tabs.liste[tabs.aktiv].name, "OccVortex")
pruefe("Oeffnen: Datei des aktiven Tabs", tabs.liste[tabs.aktiv].datei, builds["OccVortex"])

-- unsaved markieren (wie nach einer Aenderung)
bm.modFlag = true

-- Teil 3: Wechsel zu einem noch nicht offenen Build fragt nach
local popup
local altOpen = m.OpenPopup
m.OpenPopup = function(self, w, h, t, c)
popup = { controls = c, titel = t }
return popup
end
tabs:oeffne(builds["Dual Savior"], "Dual Savior")
pruefe("Wechsel unsaved: Speichern-Dialog", popup ~= nil, true)
pruefe("Wechsel unsaved: Hinweis uebersetzt", popup and popup.controls.label.label, "^7Dieser Build hat ungespeicherte Änderungen.\n^7Vor dem Wechsel zu „Dual Savior“ speichern?")
if popup then
-- "Don't Save" -> Wechsel ohne Speichern
popup.controls.noSave.onClick()
end
frame()
pruefe("Wechsel unsaved: Build gewechselt", bm.dbFileName, builds["Dual Savior"])
pruefe("Wechsel unsaved: zwei Tabs", #tabs.liste, 2)
pruefe("Wechsel unsaved: aktiv = 2", tabs.aktiv, 2)
m.OpenPopup = altOpen

-- Teil 4: Wechsel ohne Aenderungen
tabs:wechseln(1)
frame()
pruefe("Wechsel: Build gewechselt", bm.dbFileName, builds["OccVortex"])
pruefe("Wechsel: aktiv = 1", tabs.aktiv, 1)

-- Teil 5: bereits offenen Build oeffnen -> nur wechseln, kein Duplikat
tabs:oeffne(builds["Dual Savior"], "Dual Savior")
frame()
pruefe("Duplikat: weiterhin zwei Tabs", #tabs.liste, 2)
pruefe("Duplikat: aktiv = 2", tabs.aktiv, 2)

-- Teil 6: inaktiven Tab schliessen
tabs:schliessen(1)
pruefe("Schliessen: ein Tab", #tabs.liste, 1)
pruefe("Schliessen: Build bleibt geladen", bm.dbFileName, builds["Dual Savior"])
pruefe("Schliessen: aktiv = 1", tabs.aktiv, 1)

-- Teil 7: weiteren Build oeffnen, aktiven Tab schliessen -> Wechsel
tabs:oeffne(builds["Mirage Archer Toxic Rain"], "Mirage Archer Toxic Rain")
frame()
pruefe("Oeffnen 2: zwei Tabs", #tabs.liste, 2)
pruefe("Oeffnen 2: aktiv = 2", tabs.aktiv, 2)
tabs:schliessen(2)
frame()
pruefe("Schliessen aktiv: ein Tab", #tabs.liste, 1)
pruefe("Schliessen aktiv: Wechsel zum anderen Build", bm.dbFileName, builds["Dual Savior"])

-- Teil 8: Persistenz (Settings.xml-Format)
m.OpenPopup = altOpen
local node = tabs:Speicherdaten()
pruefe("Speichern: Element", node.elem, "OffeneBuilds")
pruefe("Speichern: aktiv", node.attrib.aktiv, "1")
pruefe("Speichern: ein Build", #node, 1)
pruefe("Speichern: Datei", node[1].attrib.file, builds["Dual Savior"])
pruefe("Speichern: Name", node[1].attrib.name, "Dual Savior")

-- Laden: Vormerken mit anderem Start-Build
local neu = assert(loadfile("Modules/CharakterTabs.lua"))()
neu.liste = {}
neu:Vormerken({
	elem = "OffeneBuilds",
	attrib = { aktiv = "2" },
	{ elem = "Build", attrib = { file = "/b/A.xml", name = "A" } },
	{ elem = "Build", attrib = { file = "/b/B.xml", name = "B" } },
	{ elem = "Build", attrib = { file = "", name = "unbenannt" } },
})
pruefe("Laden: wartet auf Start-Build", neu.vorgemerkt, true)
neu:registriere("/b/B.xml", "B")
pruefe("Laden: zwei Datei-Builds", #neu.liste, 2)
pruefe("Laden: aktiver Tab aus Settings", neu.aktiv, 2)
pruefe("Laden: Name", neu.liste[2].name, "B")

-- Laden im LIST-Modus
local neu2 = assert(loadfile("Modules/CharakterTabs.lua"))()
neu2.liste = {}
m.newMode = "LIST"
neu2:Vormerken({ elem = "OffeneBuilds", attrib = { aktiv = "1" }, { elem = "Build", attrib = { file = "/b/A.xml", name = "A" } } })
m.newMode = nil
pruefe("Laden LIST: Liste direkt", #neu2.liste, 1)

-- Teil 8b: Tab-Ueberlauf (viele offene Builds)
do
	local altW = m.screenW
	local altListe = tabs.liste
	local viele = { }
	for i = 1, 30 do
		viele[i] = { datei = "/b/Build" .. i .. ".xml", name = "Build " .. i }
	end
	tabs.liste = viele
	tabs.aktiv = 1
	tabs:LayoutNeu()
	tabs.scroll = 0
	tabs:ErneuereControls()
	local l = tabs:layout()
	pruefe("Ueberlauf: 30 Tabs scrollbar", l.scrollbar, true)
	pruefe("Ueberlauf: Scrollbereich > 0", l.maxScroll > 0, true)
	pruefe("Ueberlauf: Pfeile vorhanden", bm.controls.ctScrollL ~= nil and bm.controls.ctScrollR ~= nil, true)
	pruefe("Ueberlauf: Pfeile sichtbar", bm.controls.ctScrollL:IsShown() and bm.controls.ctScrollR:IsShown(), true)
	pruefe("Ueberlauf: linker Pfeil am Anfang aus", bm.controls.ctScrollL:IsEnabled(), false)
	pruefe("Ueberlauf: erster Tab sichtbar", bm.controls.ctTab1:IsShown(), true)
	pruefe("Ueberlauf: letzter Tab ausgeblendet", bm.controls.ctTab30:IsShown(), false)
	pruefe("Ueberlauf: Scrollen", tabs:scrollen(1), true)
	pruefe("Ueberlauf: Scrollschritt", tabs.scroll, 60)
	for _ = 1, 100 do
		tabs:scrollen(1)
	end
	pruefe("Ueberlauf: begrenzt auf maxScroll", tabs.scroll, l.maxScroll)
	pruefe("Ueberlauf: rechter Pfeil am Ende aus", bm.controls.ctScrollR:IsEnabled(), false)
	pruefe("Ueberlauf: erster Tab links weg", bm.controls.ctTab1:IsShown(), false)
	pruefe("Ueberlauf: letzter Tab rechts sichtbar", bm.controls.ctTab30:IsShown(), true)
	tabs.aktiv = 30
	tabs:aktiviereAnsicht()
	local x30 = tabs:xVon(30)
	pruefe("Ueberlauf: aktiver Tab ganz sichtbar", x30 >= 4 and x30 + tabs:breiteVon(30) <= tabs:xEndeInhalt(), true)
	tabs.aktiv = 1
	tabs:aktiviereAnsicht()
	pruefe("Ueberlauf: Tab 1 wieder links", tabs:xVon(1), 4)
	pruefe("Ueberlauf: Scroll zurueckgesetzt", tabs.scroll, 0)
	pruefe("Ueberlauf: Plus-Knopf am rechten Rand", tabs:xPlus(), altW - 28)
	pruefe("Ueberlauf: zeichne laeuft", pcall(function() tabs:zeichne() end), true)
	tabs:LayoutNeu()
	-- wenig Tabs: keine Scrollknoepfe
	tabs.liste = altListe
	tabs.aktiv = 1
	tabs:ErneuereControls()
	pruefe("Ueberlauf: wenige Tabs ohne Scrollbar", tabs:layout().scrollbar, false)
	pruefe("Ueberlauf: Pfeile ausgeblendet", bm.controls.ctScrollL:IsShown(), false)
	pruefe("Ueberlauf: ohne Scroll kein Scrollen", tabs:scrollen(1), false)
	pruefe("Ueberlauf: Wunschbreite nicht ueberschritten", tabs:breiteVon(1) <= 190, true)
end

-- Teil 9: Rundlauf ueber Settings.xml
do
local altUser = m.userPath
m.userPath = "/tmp/buildschmiede_tabs/"
m:SaveSettings()
m.userPath = altUser
local datei = io.open("/tmp/buildschmiede_tabs/Settings.xml", "r")
pruefe("Settings: Datei geschrieben", datei ~= nil, true)
local inhalt = datei and datei:read("*a") or ""
datei:close()
pruefe("Settings: OffeneBuilds-Element", inhalt:find("<OffeneBuilds", 1, true) ~= nil, true)
pruefe("Settings: Datei im Eintrag", inhalt:find(builds["Dual Savior"]:gsub("&", "&amp;"), 1, true) ~= nil, true)
end

print(fehler == 0 and string.format("Alle %d Tests bestanden.", anzahl) or string.format("%d von %d Tests fehlgeschlagen.", fehler, anzahl))
os.exit(fehler == 0 and 0 or 1)
