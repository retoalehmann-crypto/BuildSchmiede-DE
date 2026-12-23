-- BuildSchmiede DE - Test des Updaters (headless)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_updater.lua < /dev/null
--
-- Prueft Versionsvergleich, Auswertung der GitHub-Releases, Such- und
-- Download-Ablauf (mit gestubbtem Hintergrund-Thread), Groessenpruefung,
-- Installations-Batch, Startfenster-Knopf und Settings.xml.
-- Netzwerk wird nicht verwendet.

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
local function enthaelt(name, text, teil)
	pruefe(name, tostring(text):find(teil, 1, true) ~= nil, true)
end

local m = __mainObject__.main
local up = require("Modules.Updater")

-- Teil 1: Versionsvergleich
pruefe("0.3.0 neuer als 0.2.0", up.Vergleiche("0.3.0", "0.2.0"), 1)
pruefe("0.2.0 aelter als 0.3.0", up.Vergleiche("0.2.0", "0.3.0"), -1)
pruefe("v-Praefix ignoriert", up.Vergleiche("v0.2.0", "0.2.0"), 0)
pruefe("0.2.10 neuer als 0.2.9", up.Vergleiche("0.2.10", "0.2.9"), 1)
pruefe("0.10.0 neuer als 0.9.0", up.Vergleiche("0.10.0", "0.9.0"), 1)
pruefe("1.0.0 neuer als 0.99.99", up.Vergleiche("1.0.0", "0.99.99"), 1)
pruefe("Vorabversion aelter als Release", up.Vergleiche("0.3.0-beta1", "0.3.0"), -1)
pruefe("Release neuer als Vorabversion", up.Vergleiche("0.3.0", "0.3.0-beta1"), 1)
pruefe("beta2 neuer als beta1", up.Vergleiche("0.3.0-beta2", "0.3.0-beta1"), 1)
pruefe("0.2.0 aelter als 0.3.0-beta1", up.Vergleiche("0.2.0", "0.3.0-beta1"), -1)

-- Teil 2: Auswertung der GitHub-Antwort
local json = [[
[
	{
		"tag_name": "v0.4.0",
		"name": "BuildSchmiede DE 0.4.0 (beta)",
		"body": "Vorabversion",
		"html_url": "https://github.com/x/y/releases/tag/v0.4.0",
		"prerelease": true,
		"draft": false,
		"assets": [ { "name": "BuildSchmiede-DE-0.4.0-Setup.exe", "browser_download_url": "https://x/0.4.0.exe", "size": 1 } ]
	},
	{
		"tag_name": "v0.3.0",
		"name": "BuildSchmiede DE 0.3.0",
		"body": "**Neu**\n- Einfache Ansicht\n---\n- Tabs\n",
		"html_url": "https://github.com/x/y/releases/tag/v0.3.0",
		"prerelease": false,
		"draft": false,
		"assets": [
			{ "name": "BuildSchmiede-DE-0.3.0-windows.zip", "browser_download_url": "https://x/0.3.0.zip", "size": 2 },
			{ "name": "BuildSchmiede-DE-0.3.0-Setup.exe", "browser_download_url": "https://x/0.3.0.exe", "size": 300000000 },
			{ "name": "SHA256SUMS.txt", "browser_download_url": "https://x/SHA256SUMS.txt", "size": 100 }
		]
	},
	{
		"tag_name": "v0.2.0",
		"name": "BuildSchmiede DE 0.2.0",
		"prerelease": false,
		"draft": false,
		"assets": [ { "name": "BuildSchmiede-DE-0.2.0-Setup.exe", "browser_download_url": "https://x/0.2.0.exe", "size": 1 } ]
	}
]
]]
local n, meldung = up.Auswerten(json, "0.2.0")
pruefe("Auswertung: Release gefunden", n ~= nil, true)
pruefe("Auswertung: neueste stabile Version (Vorabversion ignoriert)", n and n.version, "0.3.0")
pruefe("Auswertung: Installer statt Zip", n and n.url, "https://x/0.3.0.exe")
pruefe("Auswertung: Dateiname", n and n.dateiname, "BuildSchmiede-DE-0.3.0-Setup.exe")
pruefe("Auswertung: Groesse", n and n.groesse, 300000000)
pruefe("Auswertung: Pruefsummen-URL", n and n.summenUrl, "https://x/SHA256SUMS.txt")
pruefe("Auswertung: Release-Seite", n and n.seite, "https://github.com/x/y/releases/tag/v0.3.0")
pruefe("Auswertung: keine Fehlermeldung bei Erfolg", meldung, nil)

local aktuell, meldung2 = up.Auswerten(json, "0.3.0")
pruefe("Auswertung: keine neue Version", aktuell, nil)
pruefe("Auswertung: keine Meldung", meldung2, "")

local neuer, _ = up.Auswerten(json, "0.1.0")
pruefe("Auswertung: von 0.1.0 auf 0.3.0 (nicht 0.2.0)", neuer and neuer.version, "0.3.0")

local kaputt, meldung3 = up.Auswerten("{ kein json", "0.2.0")
pruefe("Auswertung: kaputte Antwort", kaputt, nil)
pruefe("Auswertung: Fehlermeldung", meldung3 ~= "", true)

local nurZip, meldung4 = up.Auswerten([[ [ { "tag_name": "v9.0.0", "prerelease": false, "draft": false, "assets": [ { "name": "x.zip", "browser_download_url": "u", "size": 1 } ] } ] ]], "0.2.0")
pruefe("Auswertung: Release ohne Installer", nurZip, nil)
enthaelt("Auswertung: Hinweis auf fehlenden Installer", meldung4, "v9.0.0")

-- Teil 3: Kurznotizen und Groessenangabe
local zn = up.KurzNotizen("**Neu seit 0.1.0**\n- Einfache Ansicht\n\n### Tabs\n-- Text\n", 8, 62)
pruefe("Notizen: Anzahl", #zn, 4)
pruefe("Notizen: Fett entfernt", zn[1], "Neu seit 0.1.0")
pruefe("Notizen: Aufzaehlung", zn[2], "Einfache Ansicht")
pruefe("Notizen: Ueberschrift", zn[3], "Tabs")
pruefe("Notizen: Begrenzung", #up.KurzNotizen("a\nb\nc\nd", 2, 62), 2)
pruefe("Notizen: Laenge begrenzt", #up.KurzNotizen(string.rep("x", 100), 8, 20)[1], 20)
pruefe("Groesse: MB", up:GB(300000000), " (286 MB)")
pruefe("Groesse: kB", up:GB(5000), " (5 kB)")
pruefe("Groesse: leer", up:GB(0), "")

-- Teil 4: Suchablauf (StarteSkript gestubbt)
local echteStarte = up.StarteSkript
local letzte
up.StarteSkript = function(self, skript, args, fertig)
	letzte = { skript = skript, args = args, fertig = fertig }
	return true
end
up.windows = true
up.letztePruefung = 0
up.verspaetung = 0
up.neues = nil
up.zustand = "leer"

pruefe("Suche starten", up:Prufen(true), true)
pruefe("Suche: Zustand 'prueft'", up.zustand, "prueft")
pruefe("Suche: API-Adresse", letzte.args[1], "https://api.github.com/repos/retoalehmann-crypto/BuildSchmiede-DE/releases?per_page=15")
pruefe("Suche: Zeitstempel gesetzt", up.letztePruefung > 0, true)
enthaelt("Suchskript: User-Agent", letzte.skript, "OPT_USERAGENT")
enthaelt("Suchskript: GitHub-Medientyp", letzte.skript, "application/vnd.github+json")
pruefe("Keine doppelte Suche", up:Prufen(true), false)

launch.buildschmiedeVersion = "0.2.0"
letzte.fertig(json, nil)
pruefe("Suche fertig: Zustand", up.zustand, "leer")
pruefe("Suche fertig: Update gemerkt", up.neues and up.neues.version, "0.3.0")
pruefe("Hinweis sofort geoeffnet (manuell)", m.popups[1] ~= nil, true)
pruefe("Manuell: kein doppelter Hinweis geplant", up.melden, false)
m:ClosePopup()

up.neues = nil
up.melden = false
launch.buildschmiedeVersion = "0.3.0"
up:Prufen(true)
letzte.fertig(json, nil) -- gleiche Version
pruefe("Aktuell: kein Update", up.neues, nil)
launch.buildschmiedeVersion = "0.2.0"
pruefe("Aktuell: Meldung geoeffnet", m.popups[1] ~= nil, true)
m:ClosePopup()

up:Prufen(true)
letzte.fertig(nil, "HTTP 503")
pruefe("Fehler: Meldung geoeffnet", m.popups[1] ~= nil, true)
pruefe("Fehler: Zustand zurueck", up.zustand, "leer")
m:ClosePopup()

up:Prufen(false)
letzte.fertig(nil, "HTTP 503")
pruefe("Hintergrundfehler: keine Meldung", m.popups[1], nil)

-- 0.3.7: Testhaken BUILDSCHMIEDE_KEIN_UPDATE (Rauchtest)
do
	local altGetenv = os.getenv
	os.getenv = function(name)
		if name == "BUILDSCHMIEDE_KEIN_UPDATE" then
			return "1"
		end
		return altGetenv(name)
	end
	up.zustand = "leer"
	letzte = nil
	pruefe("Testhaken: Hintergrundsuche aus", up:Prufen(false), false)
	pruefe("Testhaken: kein Suchstart", letzte, nil)
	pruefe("Testhaken: Zustand unveraendert", up.zustand, "leer")
	pruefe("Testhaken: manuelle Suche weiterhin", up:Prufen(true), true)
	os.getenv = altGetenv
	if letzte then
		letzte.fertig(nil, "HTTP 503")
	end
	if m.popups[1] then
		m:ClosePopup()
	end
	up.zustand = "leer"
end

-- Teil 5: Download
up.neues = n
local echteZiel = up.ZielOrdner
up.ZielOrdner = function() return "/tmp/buildschmiede_updater" end
os.execute("mkdir -p /tmp/buildschmiede_updater")

up.windows = false
pruefe("Nicht-Windows: kein Download", up:Herunterladen(), false)
pruefe("Nicht-Windows: Hinweis geoeffnet", m.popups[1] ~= nil, true)
m:ClosePopup()
up.windows = true

pruefe("Download starten", up:Herunterladen(), true)
pruefe("Download: Zustand", up.zustand, "laedt")
pruefe("Download: Zieldatei", up.zielDatei, "/tmp/buildschmiede_updater/BuildSchmiede-DE-0.3.0-Setup.exe")
pruefe("Download: URL", letzte.args[1], "https://x/0.3.0.exe")
pruefe("Download: Fortschrittsfenster", m.popups[1] ~= nil, true)
enthaelt("Downloadskript: Fortschritt", letzte.skript, "UpdateProgress")
enthaelt("Downloadskript: Redirects", letzte.skript, "OPT_FOLLOWLOCATION")

letzte.fertig(nil, "HTTP 404")
pruefe("Download fehlgeschlagen: Zustand", up.zustand, "leer")
pruefe("Download fehlgeschlagen: Meldung", m.popups[1] ~= nil, true)
m:ClosePopup()

up:Herunterladen()
local f = io.open(up.zielDatei, "wb")
f:write("abc")
f:close()
letzte.fertig("ok", nil)
pruefe("Download unvollstaendig: Zustand", up.zustand, "leer")
pruefe("Download unvollstaendig: Datei geloescht", io.open(up.zielDatei, "rb"), nil)
pruefe("Download unvollstaendig: Meldung", m.popups[1] ~= nil, true)
m:ClosePopup()

up.neues = { version = "0.3.0", dateiname = "BuildSchmiede-DE-0.3.0-Setup.exe", url = "https://x/0.3.0.exe", groesse = 3, seite = "s" }
up:Herunterladen()
f = io.open(up.zielDatei, "wb")
f:write("abc")
f:close()
letzte.fertig("ok", nil)
pruefe("Download fertig: Zustand 'bereit'", up.zustand, "bereit")
pruefe("Download fertig: Installationsfenster", m.popups[1] ~= nil, true)
m:ClosePopup()

up.neues = n
up.zustand = "leer" -- wie nach "Spaeter"
pruefe("Download: bereits geladen wird wiederverwendet", up:Herunterladen(), true)
pruefe("Download: bereits geladen -> Installationsfenster", m.popups[1] ~= nil, true)
m:ClosePopup()

-- Teil 6: Installations-Batch
local batch = up:BatchInhalt()
enthaelt("Batch: stiller Installer", batch, "/S /D=%ZIEL%")
enthaelt("Batch: Installationsordner", batch, 'set "ZIEL=%CD%"')
enthaelt("Batch: wartet auf Programmende", batch, "if not errorlevel 1 goto warte")
enthaelt("Batch: Installer-Datei", batch, "BuildSchmiede-DE-0.3.0-Setup.exe")
enthaelt("Batch: App neu starten", batch, 'start "" "%ZIEL%\\Path of Building.exe"')
enthaelt("Batch: raeumt auf", batch, 'del "%~f0"')
local vbs = up:VbsInhalt("C:\\x\\bs_update.cmd")
enthaelt("VBS: verstecktes Fenster", vbs, '0, False')
enthaelt("VBS: Batch-Pfad", vbs, '"""C:\\x\\bs_update.cmd"""')

-- Teil 7: Installieren (SpawnProcess/Exit gestubbt)
local gestartet
local echteSpawn, echteExit = SpawnProcess, Exit
SpawnProcess = function(pfad, args) gestartet = pfad end
local beendet = false
Exit = function() beendet = true end
pruefe("Installieren", up:Installieren(), true)
pruefe("Installieren: VBS gestartet", gestartet, "/tmp/buildschmiede_updater/bs_update.vbs")
pruefe("Installieren: Programm beendet", beendet, true)
local datei = io.open("/tmp/buildschmiede_updater/bs_update.cmd", "rb")
local cmdInhalt = datei and datei:read("*a") or ""
if datei then datei:close() end
enthaelt("Installieren: Batch geschrieben", cmdInhalt, "/D=%ZIEL%")
SpawnProcess, Exit = echteSpawn, echteExit

-- Teil 8: Tick (automatische Suche)
up.StarteSkript = function(self, skript, args, fertig)
	letzte = { skript = skript, args = args, fertig = fertig }
	return true
end
up.windows = true
local WARTEN = up.START_WARTEN
up.START_WARTEN = 0
up.gestartet = false
up.zustand = "leer"
up.letztePruefung = os.time() - 3600
up.verspaetung = 0
launch.buildschmiedeVersion = "0.2.0"
up:Tick()
pruefe("Tick: Suche nach 1 Stunde nicht faellig", up.zustand, "leer")
up.gestartet = false
up.letztePruefung = os.time() - 25 * 3600
up:Tick()
pruefe("Tick: Suche nach 25 Stunden", up.zustand, "prueft")
letzte.fertig("[]", nil)
up.gestartet = false
up.letztePruefung = os.time() - 25 * 3600
up.verspaetung = os.time() + 3600
up:Tick()
pruefe("Tick: nach 'Spaeter' keine Suche", up.zustand, "leer")
up.verspaetung = 0
up.gestartet = false
launch.buildschmiedeVersion = "?"
up.letztePruefung = 0
up:Tick()
pruefe("Tick: ohne bekannte Version keine Suche", up.zustand, "leer")
launch.buildschmiedeVersion = "0.2.0"
up.gestartet = true
up.melden = true
up.neues = n
up:Tick()
pruefe("Tick: geplanter Hinweis geoeffnet", m.popups[1] ~= nil, true)
m:ClosePopup()
up.START_WARTEN = WARTEN

-- Teil 9: Startfenster-Knopf
local k = m.controls.bsUpdate
pruefe("Startfenster: Knopf vorhanden", k ~= nil, true)
pruefe("Startfenster: Beschriftung bei Update", k.label(), "^x50E050Update verfügbar")
pruefe("Startfenster: Beschriftung ohne Update", (function() local alt = up.neues; up.neues = nil; local t = k.label(); up.neues = alt; return t end)(), "Nach Updates suchen")
up.zustand = "prueft"
pruefe("Startfenster: Knopf waehrend Suche gesperrt", k:IsEnabled(), false)
up.zustand = "leer"
pruefe("Startfenster: Knopf ohne Suche frei", k:IsEnabled(), true)
launch.buildschmiede = true
launch.devMode = false
-- BuildSchmiede DE: Fussleiste nur im Startfenster (MAIN), im Build-Fenster ausgeblendet
	local mitModus = function(modus) local alt = m.mode; m.mode = modus; local r = k:IsShown(); m.mode = alt; return r end
	pruefe("Startfenster: Knopf sichtbar", mitModus("MAIN"), true)
	pruefe("Build-Fenster: Updater-Knopf versteckt", mitModus("BUILD"), false)

-- Teil 10: Settings.xml
local neu = require("Modules.Updater")
pruefe("Settings: Element", neu:Speicherdaten().elem, "Updater")
pruefe("Speichern: Vormerken Zeitstempel", (function() up:Vormerken({ attrib = { letztePruefung = "123", verspaetung = "456" } }) return up.letztePruefung end)(), 123)
pruefe("Speichern: Vormerken Spaeter", up.verspaetung, 456)
pruefe("Speichern: Attribut", up:Speicherdaten().attrib.letztePruefung, "123")
do
	local altUser = m.userPath
	m.userPath = "/tmp/buildschmiede_updater/settings/"
	os.execute("mkdir -p " .. m.userPath)
	m:SaveSettings()
	m.userPath = altUser
	local sf = io.open("/tmp/buildschmiede_updater/settings/Settings.xml", "r")
	local inhalt = sf and sf:read("*a") or ""
	if sf then sf:close() end
	enthaelt("Settings.xml: Updater gespeichert", inhalt, '<Updater letztePruefung="123" verspaetung="456"/>')
end
up.ZielOrdner = echteZiel

print(fehler == 0 and string.format("Alle %d Tests bestanden.", anzahl) or string.format("%d von %d Tests fehlgeschlagen.", fehler, anzahl))
os.exit(fehler == 0 and 0 or 1)
