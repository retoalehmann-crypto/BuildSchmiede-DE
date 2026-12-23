-- BuildSchmiede DE - Test der einfachen Ansicht (headless)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_einfach.lua < /dev/null
--
-- Prueft Umschalter, ausgeblendete Seitenleisten-Knoepfe, Reihenfolge,
-- "Build-Code kopieren", das Import-Popup und die Einstellung in Settings.xml.

local ordner = arg[0]:match("^(.*)[/\\]") or "."
if not ordner:find("/") then ordner = "." end
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")
local hz = dofile(ordner .. "/headless_zlib.lua")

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
local em = bm.einfachModus
local c = bm.controls
local frame = function() runCallback("OnFrame") end

-- Teil 1: Standard = einfache Ansicht
pruefe("Standard: einfache Ansicht", em.an, true)
pruefe("Umschalter vorhanden", c.emToggle ~= nil, true)
pruefe("Umschalter zeigt 'Experte'", c.emToggle.label(), "Experte")
pruefe("Code-Knopf sichtbar", c.emCode:IsShown(), true)
pruefe("Import-Knopf sichtbar", c.emImport:IsShown(), true)
pruefe("Import/Export versteckt", c.modeImport:IsShown(), false)
pruefe("Notizen versteckt", c.modeNotes:IsShown(), false)
pruefe("Party versteckt", c.modeParty:IsShown(), false)
pruefe("Vergleich versteckt", c.modeCompare:IsShown(), false)
pruefe("Ziel-Build versteckt", c.modeZielBuild:IsShown(), false)
for _, name in ipairs({ "modeTree", "modeSkills", "modeItems", "modeCalcs", "modeConfig" }) do
	pruefe("sichtbar: " .. name, c[name]:IsShown(), true)
end
do
	local sideX, sideY = bm.anchorSideBar:GetPos()
	local _, ty = c.modeTree:GetPos()
	pruefe("Einfach: Baum in erster Reihe", ty, sideY)
	local calcX, calcY = c.modeCalcs:GetPos()
	pruefe("Einfach: Berechnungen in zweiter Reihe links", calcX, sideX)
	pruefe("Einfach: Berechnungen unter dem Baum", calcY, sideY + 26)
	local cx, cy = c.modeConfig:GetPos()
	pruefe("Einfach: Konfiguration rechts neben Berechnungen", cx, calcX + 100 + 4)
	pruefe("Einfach: Konfiguration in zweiter Reihe", cy, sideY + 26)
	local codeX, codeY = c.emCode:GetPos()
	pruefe("Einfach: Code-Knopf in dritter Reihe", codeY, sideY + 52)
	pruefe("Einfach: Code-Knopf links", codeX, sideX)
	local impX, _ = c.emImport:GetPos()
	pruefe("Einfach: Import rechts vom Code-Knopf", impX, codeX + 140 + 4)
	-- alle Knoepfe bleiben in der Seitenleiste (Breite 300)
	local rechtes = 0
	for _, name in ipairs({ "modeTree", "modeSkills", "modeItems", "modeCalcs", "modeConfig", "emCode", "emImport" }) do
		local px, _ = c[name]:GetPos()
		local w, _ = c[name]:GetSize()
		rechtes = math.max(rechtes, px - sideX + w)
	end
	pruefe("Einfach: kein Knopf ragt aus der Seitenleiste", rechtes <= 300, true)
	local ns = require("Modules.NaechsteSchritte")
	local _, ny = c.emNaechste:GetPos()
	pruefe("Einfach: Naechste Schritte unter dem Kasten", ny, sideY + 80 + 156 + 8)
	pruefe("Einfach: Naechste Schritte sichtbar", c.emNaechste:IsShown(), true)
	local nsHoehe = ns.hoeheAus(#ns.hinweise(c.emNaechste:Ausgabe(), c.emNaechste:Level()))
	local _, my = c.mainSkillLabel:GetPos()
	pruefe("Einfach: Hauptfertigkeit unter den Naechsten Schritten", my, sideY + em.KASTEN_Y + 156 + 8 + nsHoehe + 8)
	local _, sy = c.emStats:GetPos()
	pruefe("Einfach: Kasten unter dritter Reihe", sy, sideY + 80)
	pruefe("Einfach: Original-Kennwertliste versteckt", c.statBox:IsShown(), false)
	local okZ = pcall(function() frame() end)
	pruefe("Einfach: Bild zeichnen laeuft", okZ, true)
end

-- Teil 2: Umschalten auf Experte
c.emToggle.onClick()
pruefe("Experte: an = false", em.an, false)
pruefe("Experte: Umschalter zeigt 'Einfach'", c.emToggle.label(), "Einfach")
pruefe("Experte: Import/Export sichtbar", c.modeImport:IsShown(), true)
pruefe("Experte: Notizen sichtbar", c.modeNotes:IsShown(), true)
pruefe("Experte: Party sichtbar", c.modeParty:IsShown(), true)
pruefe("Experte: Vergleich sichtbar", c.modeCompare:IsShown(), true)
pruefe("Experte: Ziel-Build sichtbar", c.modeZielBuild:IsShown(), true)
pruefe("Experte: Code-Knopf versteckt", c.emCode:IsShown(), false)
pruefe("Experte: Import-Knopf versteckt", c.emImport:IsShown(), false)
do
	local sideX, sideY = bm.anchorSideBar:GetPos()
	local _, ty = c.modeTree:GetPos()
	-- BuildSchmiede DE 0.3.6: einspaltige Navigationsleiste (Baum unter der Gruppenueberschrift BUILD)
	pruefe("Experte: Baum in Navigationsleiste", ty, sideY + bm.einfachModus.NAVI.eintraege.modeTree)
	local cx, cw = c.modeConfig:GetPos(), c.modeConfig:GetSize()
	pruefe("Experte: Konfiguration linksbuendig", cx, sideX + bm.einfachModus.NAVI.X)
	local _, my = c.mainSkillLabel:GetPos()
	pruefe("Experte: Hauptfertigkeit unter der Navigationsleiste", my, sideY + bm.einfachModus.NAVI.mainSkill)
	pruefe("Experte: Original-Kennwertliste sichtbar", c.statBox:IsShown(), true)
-- BuildSchmiede DE 0.3.4: Navigationsleiste
pruefe("Nav: Baum ist aktiver Eintrag", c.modeTree.aktiv and c.modeTree.aktiv(), true)
pruefe("Nav: Items nicht aktiv", c.modeItems.aktiv and c.modeItems.aktiv(), false)
pruefe("Nav: Knopfhoehe 24", select(2, c.modeTree:GetSize()), 24)
pruefe("Nav: Gruppenueberschrift Build", c.navLabelBuild:IsShown(), true)
pruefe("Nav: Disclaimer unten", select(2, c.navDisclaimer:GetPos()) > main.screenH - 40, true)
-- BuildSchmiede DE 0.3.6: einspaltige Navigationsleiste nach Designstudie
pruefe("Nav: Gruppenueberschrift Einstellungen", c.navLabelSettings ~= nil and c.navLabelSettings:IsShown(), true)
pruefe("Nav: Baum als Navigationseintrag", c.modeTree.navEintrag, true)
local alleEintraege = true
for name, _ in pairs(bm.einfachModus.NAVI.eintraege) do
	if not c[name] or not c[name].navEintrag then
		alleEintraege = false
	end
end
pruefe("Nav: alle Eintraege als Navigationseintrag", alleEintraege, true)
local reihenfolge = { "modeTree", "modeSkills", "modeItems", "modeCalcs", "modeParty", "modeImport", "modeCompare", "modeZielBuild", "modeConfig", "modeNotes" }
local reihenfolgeOk, letzteY = true, 0
for _, name in ipairs(reihenfolge) do
	local _, ey = c[name]:GetPos()
	if ey <= letzteY then
		reihenfolgeOk = false
	end
	letzteY = ey
end
pruefe("Nav: 10 Eintraege untereinander", reihenfolgeOk, true)
pruefe("Nav: Breite 196", select(1, c.modeNotes:GetSize()), 196)
pruefe("Nav: Notizen unter Konfiguration", select(2, c.modeNotes:GetPos()) > select(2, c.modeConfig:GetPos()), true)
pruefe("Nav: Einstellungen ueber Konfiguration", select(2, c.navLabelSettings:GetPos()) < select(2, c.modeConfig:GetPos()), true)
	pruefe("Experte: Kasten versteckt", c.emStats:IsShown(), false)
end

-- Teil 3: Umschalten blendet verdeckten Bereich aus
bm.viewMode = "NOTES"
c.emToggle.onClick()
pruefe("Notizen + einfache Ansicht: zurueck zum Baum", bm.viewMode, "TREE")
bm.viewMode = "CONFIG"
c.emToggle.onClick()
pruefe("Experte: Ansicht bleibt", bm.viewMode, "CONFIG")
c.emToggle.onClick()
pruefe("Einfach: Konfiguration bleibt", bm.viewMode, "CONFIG")
pruefe("Wieder einfach", em.an, true)

-- Teil 4: Build-Code kopieren (Headless: Deflate ist ein Stub, deshalb ersetzt)
local altDeflate = Deflate
Deflate = function(text)
	return "gepackt"
end
pruefe("Kopieren liefert Code", em:KopiereCode(), true)
Deflate = altDeflate
pruefe("Kopierzeit gesetzt", em.kopierZeit > 0, true)
pruefe("Status 'Code kopiert'", c.emStatus.label():find("kopiert", 1, true) ~= nil, true)
pruefe("Exportfeld danach leer", bm.importTab.controls.generateCodeOut.buf, "")

-- Teil 5: Import-Popup (mit echtem Build-Code, echte Inflate/Deflate)
local popup
local zlibOk = hz.installiere()
local testCode = zlibOk and hz.kodiere('<PathOfBuilding><Build className="Templar" ascendClassName="Guardian" level="86"/></PathOfBuilding>')
pruefe("Testcode erzeugt", testCode ~= nil and #testCode > 20, true)
local altOpen = m.OpenPopup
m.OpenPopup = function(self, w, h, titel, controls)
	popup = { controls = controls, titel = titel }
	return popup
end
em:ImportPopup()
pruefe("Popup: Titel", popup.titel, "Build importieren")
pruefe("Popup: leer ohne Meldung", popup.controls.status.label(), "")
pruefe("Popup: leer, Import aus", popup.controls.ok:IsEnabled(), false)
popup.controls.eingabe:SetText("kein code", true)
pruefe("Popup: Unsinn abgelehnt", popup.controls.status.label(), "^xDD0022Ungültige Eingabe - bitte einen Build-Code oder einen Link einfügen")
pruefe("Popup: Unsinn, Import aus", popup.controls.ok:IsEnabled(), false)
popup.controls.eingabe:SetText("https://pobb.in/abc123", true)
pruefe("Popup: Link erkannt", popup.controls.status.label(), "^x33FF77Link erkannt: pobb.in")
pruefe("Popup: Link, Import an", popup.controls.ok:IsEnabled(), true)
popup.controls.eingabe:SetText(testCode, true)
pruefe("Popup: Code erkannt", popup.controls.status.label(), "^x33FF77Build-Code erkannt")
pruefe("Popup: Code, Import an", popup.controls.ok:IsEnabled(), true)
-- den eigentlichen Import (Download/Init) nicht ausloesen, sondern pruefen,
-- dass er mit "als neuer Build" aufgerufen wird
local importGo = bm.importTab.controls.importCodeGo
local altGo = importGo.onClick
local gestartet = 0
importGo.onClick = function() gestartet = gestartet + 1 end
local geschlossen = false
local altClose = m.ClosePopup
m.ClosePopup = function() geschlossen = true end
popup.controls.ok.onClick()
importGo.onClick = altGo
m.ClosePopup = altClose
m.OpenPopup = altOpen
pruefe("Import: Import ausgeloest", gestartet, 1)
pruefe("Import: als neuer Build", bm.importTab.controls.importCodeMode.selIndex, 2)
pruefe("Import: Popup geschlossen", geschlossen, true)
pruefe("Import: Modus bleibt einfach", bm.einfachModus.an, true)

-- Teil 6: Kennwerte-Kasten (Schnellansicht)
local sa = require("Modules.Schnellansicht")
local kasten = c.emStats
pruefe("Kennwerte: Kasten vorhanden", kasten ~= nil, true)
pruefe("Kennwerte: in der einfachen Ansicht sichtbar", kasten:IsShown(), true)
pruefe("Kennwerte: Kasten-Y", kasten.y, 80)
local nsK = require("Modules.NaechsteSchritte")
pruefe("Kennwerte: Hauptfertigkeit unter Kasten und Naechsten Schritten", c.mainSkillLabel.y,
	80 + 156 + 8 + nsK.hoeheAus(#nsK.hinweise(c.emNaechste:Ausgabe(), c.emNaechste:Level())) + 8)
pruefe("Kennwerte: Umschalter nicht auf Klassenliste", c.emToggle.anchor.other == c.buildLoadouts, true)
local r = sa.ressourcen({ Life = 6728, EnergyShield = 0, Mana = 1391 })
pruefe("Kennwerte: leere Ressource uebersprungen", #r, 2)
pruefe("Kennwerte: Label Leben", r[1].label, "Leben")
pruefe("Kennwerte: Label Mana", r[2].label, "Mana")
pruefe("Kennwerte: Energie-Schild-Label", sa.ressourcen({ EnergyShield = 5 })[1].label, "Energieschild")
pruefe("Kennwerte: ohne Ausgabe", #sa.ressourcen(nil), 0)
pruefe("Kennwerte: Kleinstwert", sa.schadenText(0.06), "0,1")
pruefe("Kennwerte: Tausender", sa.schadenText(1234567), "1,23 Mio")
local kw = sa.kennwerte({ CombinedDPS = 567005, TotalEHP = 20000 })
pruefe("Kennwerte: Schaden-Label", kw[1].label, "Schaden (DPS)")
pruefe("Kennwerte: Schaden-Wert", kw[1].text, "567,0 k")
pruefe("Kennwerte: Ueberleben-Label", kw[2].label, "Verkraftbarer Schaden")
pruefe("Kennwerte: Ueberleben-Wert", kw[2].text, "20,0 k")
	local kwRes = sa.kennwerte({ FireResist = -60, ColdResist = 10, LightningResist = 75 })
	pruefe("Kennwerte: Widerstaende-Zeile", #kwRes, 3)
	pruefe("Kennwerte: kleinster Widerstand rot", kwRes[3].text, "^xDD0022-60%")
	local kwRes2 = sa.kennwerte({ FireResist = 75, ColdResist = 80, LightningResist = 75 })
	pruefe("Kennwerte: Widerstand positiv gruen", kwRes2[3].text, "^x33FF77+75%")
	local kw2 = sa.kennwerte({ TotalDPS = 1000, TotalDotDPS = 500 })
pruefe("Kennwerte: ohne CombinedDPS", kw2[1].text, "1,5 k")
pruefe("Kennwerte: Hoehe", sa.hoehe(2, 2), 136)
pruefe("Kennwerte: Hoehe mit Widerstaenden", sa.hoehe(kasten), 156)
pruefe("Kennwerte: Kasten-Hoehe", select(2, kasten:GetSize()), 156)
pruefe("Kennwerte: Breite", select(1, kasten:GetSize()), 300)
pruefe("Kennwerte: echter Build-Wert", kasten:Balken()[1].wert, bm.calcsTab.mainOutput.Life)
local altDraw = kasten.Draw
kasten.Draw = function(self, viewPort) altDraw(self, viewPort) end
kasten:Draw(nil)
kasten.Draw = altDraw
pruefe("Kennwerte: Zeichnen ohne Fehler", true, true)
do
	-- 0.3.7: Naechste Schritte - Zeichnen und Sichtbarkeit
	local karte = c.emNaechste
	local altDrawNs = karte.Draw
	karte.Draw = function(self, viewPort) altDrawNs(self, viewPort) end
	local okNs = pcall(function() karte:Draw(nil) end)
	pruefe("Naechste Schritte: Zeichnen ohne Fehler", okNs, true)
end
em:Umschalten()
pruefe("Kennwerte: Experte versteckt", kasten:IsShown(), false)
pruefe("Naechste Schritte: Experte versteckt", c.emNaechste:IsShown(), false)
em:Umschalten()
pruefe("Kennwerte: einfach wieder sichtbar", kasten:IsShown(), true)
pruefe("Naechste Schritte: einfach wieder sichtbar", c.emNaechste:IsShown(), true)

-- Teil 8 (0.3.7): Hinweis-Logik der Naechsten Schritte
do
	local ns = require("Modules.NaechsteSchritte")
	local h = ns.hinweise({ CombinedDPS = 1000, MissingFireResist = 10, MissingColdResist = 0, MissingLightningResist = 4, ChaosResist = -20, Life = 2000 }, 90)
	pruefe("Hinweise: Widerstaende rot", h[1].status, "rot")
	pruefe("Hinweise: groesster Fehlbetrag", h[1].wert, "-10%")
	pruefe("Hinweise: Chaoswiderstand orange", h[2].status, "orange")
	pruefe("Hinweise: wenig Leben rot", h[3].status, "rot")
	local o = ns.hinweise({ CombinedDPS = 1000, ChaosResist = 20, Life = 3000 }, 90)
	pruefe("Hinweise: Leben unter Richtwert orange", o[1].status, "orange")
	local g = ns.hinweise({ CombinedDPS = 1000, MissingFireResist = 0, ChaosResist = 20, Life = 5000 }, 90)
	pruefe("Hinweise: alles gut gruen", g[1].status, "gruen")
	local k = ns.hinweise({ CombinedDPS = 0, Life = 5000 }, 90)
	pruefe("Hinweise: keine Hauptfertigkeit", k[1].status, "rot")
	pruefe("Hinweise: ohne Build", ns.hinweise(nil, 90)[1].status, "textSchwach")
	pruefe("Hinweise: Hoehe je Zeile", ns.hoeheAus(2), ns.TITEL_HOEHE + 40 + 8)
end

-- 0.3.7: Testhaken BUILDSCHMIEDE_ANSICHT (Rauchtest)
do
	local altGet = os.getenv
	os.getenv = function(name)
		if name == "BUILDSCHMIEDE_ANSICHT" then
			return "experte"
		end
		return altGet(name)
	end
	em.an = true
	em:Aktiviere(bm)
	pruefe("Testhaken: Experte erzwungen", em.an, false)
	os.getenv = function(name)
		if name == "BUILDSCHMIEDE_ANSICHT" then
			return "einfach"
		end
		return altGet(name)
	end
	em:Aktiviere(bm)
	pruefe("Testhaken: Einfach erzwungen", em.an, true)
	os.getenv = altGet
	em:Aktiviere(bm)
	pruefe("Testhaken: ohne Variable unveraendert", em.an, true)
end

-- Teil 7: Einstellung merken
local neu = assert(loadfile("Modules/EinfachModus.lua"))()
pruefe("Neue Instanz: Standard einfach", neu.an, true)
neu:Vormerken({ elem = "EinfacheAnsicht", attrib = { an = "false" } })
pruefe("Laden: Experte", neu.an, false)
pruefe("Speichern: Attribut", neu:Speicherdaten().attrib.an, "false")
pruefe("Speichern: Element", neu:Speicherdaten().elem, "EinfacheAnsicht")
do
	local altUser = m.userPath
	m.userPath = "/tmp/buildschmiede_einfach/"
	os.execute("mkdir -p " .. m.userPath)
	m:SaveSettings()
	m.userPath = altUser
	local datei = io.open("/tmp/buildschmiede_einfach/Settings.xml", "r")
	local inhalt = datei and datei:read("*a") or ""
	if datei then datei:close() end
	pruefe("Settings.xml: EinfacheAnsicht gespeichert", inhalt:find("<EinfacheAnsicht an=\"true\"", 1, true) ~= nil, true)
end

print(fehler == 0 and string.format("Alle %d Tests bestanden.", anzahl) or string.format("%d von %d Tests fehlgeschlagen.", fehler, anzahl))
os.exit(fehler == 0 and 0 or 1)
