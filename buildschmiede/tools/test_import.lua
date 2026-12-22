-- BuildSchmiede DE - Test des Build-Imports (headless)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_import.lua < /dev/null
--
-- Prueft Modules/BuildImport.lua (Erkennung, Name, Dialog, Download)
-- und den Import-Knopf im Startfenster (Modules/BuildList.lua).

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
local bi = require("Modules.BuildImport")

pruefe("Echter Inflate verfuegbar", hz.installiere(), true)
local XML = '<PathOfBuilding><Build level="86" targetVersion="3_0" className="Templar" ascendClassName="Guardian" mainSocketGroup="3"/><Tree/></PathOfBuilding>'
local CODE = hz.kodiere(XML)

-- Teil 1: Hilfsfunktionen
pruefe("Bereinige: Leerzeichen", bi.Bereinige("  eNqT \n"), "eNqT")
pruefe("Seite: pobb.in", (bi.Seite("https://pobb.in/abc123") or { }).label, "pobb.in")
pruefe("Seite: poe.ninja", (bi.Seite("https://poe.ninja/poe1/pob/xyz") or { }).label, "PoeNinja")
pruefe("Seite: maxroll", (bi.Seite("https://maxroll.gg/poe/pob/abc") or { }).label, "Maxroll")
pruefe("Seite: pob.codes", (bi.Seite("https://pob.codes/b/abc") or { }).label, "pob.codes")
pruefe("Seite: kein Link", bi.Seite("eNqT") ~= nil, false)
pruefe("XML aus Code", bi.XMLausCode(CODE) == XML, true)
pruefe("XML aus leerem Code", bi.XMLausCode(""), nil)
pruefe("XML aus Unsinn", bi.XMLausCode("kein code"), nil)
pruefe("Name: Aufstieg und Stufe", bi.BuildName(XML), "Guardian 86")
pruefe("Name: ohne Build-Abschnitt", bi.BuildName("<x/>"), "Importierter Build")
pruefe("Name: verbotene Zeichen", bi.BuildName('<Build level="5" ascendClassName="A/B:C*D"/>'), "ABCD 5")
local leer = "/tmp/buildschmiede_import/"
os.execute("rm -rf " .. leer .. " && mkdir -p " .. leer)
pruefe("Freier Name", bi.FreierName(leer, "Guardian 86"), "Guardian 86")
local f = io.open(leer .. "Guardian 86.xml", "w")
f:write(XML)
f:close()
pruefe("Freier Name: belegt", bi.FreierName(leer, "Guardian 86"), "Guardian 86 (2)")
f = io.open(leer .. "Guardian 86 (2).xml", "w")
f:close()
pruefe("Freier Name: zweimal belegt", bi.FreierName(leer, "Guardian 86"), "Guardian 86 (3)")

local LEER = ""
local LINK_OK = colorCodes.POSITIVE .. "Link erkannt: pobb.in"
local CODE_OK = colorCodes.POSITIVE .. "Build-Code erkannt"
local FEHLER = colorCodes.NEGATIVE .. "Ungültige Eingabe - bitte einen Build-Code oder einen Link einfügen"
pruefe("Status: leer", select(1, bi.Status("")), LEER)
pruefe("Status: Link", select(1, bi.Status("https://pobb.in/abc")), LINK_OK)
pruefe("Status: Code", select(1, bi.Status(CODE)), CODE_OK)
pruefe("Status: Unsinn", select(1, bi.Status("kein code")), FEHLER)
pruefe("Status: Unsinn nicht ok", select(2, bi.Status("kein code")), false)

-- Teil 2: Dialog mit echtem Ablauf und gestubbtem Download
local popup
local altOpen = m.OpenPopup
m.OpenPopup = function(self, w, h, titel, controls)
	popup = { w = w, h = h, titel = titel, controls = controls }
	return popup
end
local geschlossen = 0
local altClose = m.ClosePopup
m.ClosePopup = function()
	geschlossen = geschlossen + 1
end
local erg = { }
local downloadAntwort
local altDownload = buildSites.DownloadBuild
buildSites.DownloadBuild = function(link, seite, callback)
	erg.link = link
	erg.seite = seite.label
	callback(downloadAntwort[1], downloadAntwort[2])
end
bi.Dialog({
	titel = "Testimport",
	okText = "Uebernehmen",
	onImport = function(code, xmlText)
		erg.code, erg.xml = code, xmlText
	end,
})
pruefe("Dialog: Groesse", popup.w .. "x" .. popup.h, "460x124")
pruefe("Dialog: Titel", popup.titel, "Testimport")
-- Regression 0.3.0: Zustandsfelder (statusText, seite) duerfen nicht als
-- Control an das Popup gehen (Fehler "anchor nil" beim Oeffnen)
local alleKontrollen, fremdes = true, nil
for id, c in pairs(popup.controls) do
	if type(c) ~= "table" or c.anchor == nil then
		alleKontrollen, fremdes = false, id
	end
end
pruefe("Dialog: nur Controls uebergeben" .. (fremdes and (" (fremd: " .. tostring(fremdes) .. ")") or ""), alleKontrollen, true)
bi.Aktualisiere(bi.letztesDialog, "https://pobb.in/abcdef")
local alleKontrollen2 = true
for id, c in pairs(popup.controls) do
	if type(c) ~= "table" or c.anchor == nil then
		alleKontrollen2 = false
	end
end
pruefe("Dialog: nur Controls nach Statusupdate", alleKontrollen2, true)
bi.Aktualisiere(bi.letztesDialog, "")
local popupOk = pcall(function()
	return new("PopupDialog"):PopupDialog(460, 124, "Test", popup.controls, "ok", "eingabe")
end)
pruefe("Dialog: PopupDialog baut ohne Fehler", popupOk, true)
local tolerantOk = pcall(function()
	return new("PopupDialog"):PopupDialog(460, 124, "Test", { statusText = "x", ok = popup.controls.ok }, "ok")
end)
pruefe("Dialog: PopupDialog ueberspringt Zustand", tolerantOk, true)
pruefe("Dialog: Knopf", popup.controls.ok.label, "Uebernehmen")
pruefe("Dialog: leer ohne Meldung", popup.controls.status.label(), "")
pruefe("Dialog: leer, Import aus", popup.controls.ok:IsEnabled(), false)
popup.controls.eingabe:SetText("kein code", true)
pruefe("Dialog: Unsinn", popup.controls.status.label(), FEHLER)
popup.controls.eingabe:SetText("  https://pobb.in/abc123 \n", true)
pruefe("Dialog: Link", popup.controls.status.label(), LINK_OK)
downloadAntwort = { false, "HTTP 404" }
popup.controls.ok.onClick()
pruefe("Download: Link weitergereicht", erg.link, "https://pobb.in/abc123")
pruefe("Download: Seite", erg.seite, "pobb.in")
pruefe("Download: Fehlertext", popup.controls.status.label(), colorCodes.NEGATIVE .. "Download fehlgeschlagen: HTTP 404")
pruefe("Download: Fehler, Import aus", popup.controls.ok:IsEnabled(), false)
downloadAntwort = { true, CODE }
popup.controls.eingabe.enterFunc() -- Eingabetaste
pruefe("Download: onImport Code", erg.code, CODE)
pruefe("Download: onImport XML", erg.xml, XML)
pruefe("Download: Popup geschlossen", geschlossen, 1)
popup.controls.eingabe:SetText(CODE, true)
pruefe("Dialog: Code", popup.controls.status.label(), CODE_OK)
popup.controls.ok.onClick()
pruefe("Code: onImport XML", erg.xml, XML)
pruefe("Code: kein Download", erg.link, "https://pobb.in/abc123")
pruefe("Code: Popup geschlossen", geschlossen, 2)
popup.controls.cancel.onClick()
pruefe("Abbrechen schliesst", geschlossen, 3)

-- Teil 3: Startfenster
m.buildPath = leer
-- Headless kennt NewFileSearch nicht: Ordner per ls auflisten
local helpers = require("Modules.BuildListHelpers")
local altScan = helpers.ScanFolder
helpers.ScanFolder = function(subPath)
	local l = { }
	subPath = subPath or ""
	for name in io.popen('ls -1 "' .. m.buildPath .. subPath .. '"'):lines() do
		if name:match("%.xml$") then
			l[#l + 1] = { fullFileName = m.buildPath .. subPath .. name, buildName = (name:gsub("%.xml$", "")), subPath = subPath }
		end
	end
	return l
end
local liste = m.modes.LIST
liste:Init(nil, "")
pruefe("Startfenster: Import-Knopf", liste.controls.importBtn.label, "Build importieren")
local impAnker = liste.controls.importBtn.anchor
pruefe("Startfenster: Import links von Neu", impAnker.point, "RIGHT")
pruefe("Startfenster: Import rechtsbuendig an Neu", impAnker.otherPoint, "LEFT")
pruefe("Startfenster: Import verweist auf Neu", impAnker.other == liste.controls.new, true)
local modus = { }
local altSet = m.SetMode
m.SetMode = function(self, mode, fileName, buildName)
	modus.mode, modus.datei, modus.name = mode, fileName, buildName
end
liste:Importiere(CODE, XML)
m.SetMode = altSet
pruefe("Import: Datei gespeichert", (io.open(leer .. "Guardian 86 (3).xml", "r") or { }) ~= nil, true)
pruefe("Import: Dateiinhalt", (function()
	local h = io.open(leer .. "Guardian 86 (3).xml", "r")
	local t = h and h:read("*a")
	if h then h:close() end
	return t
end)(), XML)
pruefe("Import: Build geoeffnet", modus.mode, "BUILD")
pruefe("Import: Pfad", modus.datei, leer .. "Guardian 86 (3).xml")
pruefe("Import: Name", modus.name, "Guardian 86 (3)")
pruefe("Import: in Liste gewaehlt", liste.controls.buildList.selValue and liste.controls.buildList.selValue.buildName, "Guardian 86 (3)")

-- Aufraeumen
helpers.ScanFolder = altScan
m.ClosePopup = altClose
m.OpenPopup = altOpen
buildSites.DownloadBuild = altDownload
os.execute("rm -rf " .. leer)

if fehler == 0 then
	print(string.format("Alle %d Tests bestanden.", anzahl))
	os.exit(0)
end
print(string.format("%d von %d Tests fehlgeschlagen.", fehler, anzahl))
os.exit(1)
