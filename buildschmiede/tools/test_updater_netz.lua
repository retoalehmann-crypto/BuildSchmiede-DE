-- BuildSchmiede DE - Netzwerk-Test der Updater-Skripte (nicht in der CI)
--
-- Nutzung aus pob_src/src (benoetigt lcurl v3, z. B. Lua-cURLv3):
--   luajit ../buildschmiede/tools/test_updater_netz.lua < /dev/null
--
-- Fuehrt PruefSkript und DownloadSkript aus Modules/Updater.lua echt aus:
-- Abfrage der GitHub-Releases und Download eines kleinen Release-Assets.

package.path = "../runtime/lua/?.lua;" .. package.path
package.preload["lcurl.safe"] = function()
	return require("lcurl")
end

L = function(t) return t end
launch = { buildschmiede = true, buildschmiedeVersion = "0.2.0" }
GetScriptPath = function() return "/tmp/buildschmiede_netz" end
os.execute("mkdir -p /tmp/buildschmiede_netz/Update")

local up = dofile("Modules/Updater.lua")

local fortschritte = 0
UpdateProgress = function(fmt, ...)
	fortschritte = fortschritte + 1
	if fortschritte <= 3 or fortschritte % 10 == 0 then
		print("  Fortschritt: " .. string.format(fmt, ...))
	end
end
ConPrintf = function() end

-- Repository ist derzeit privat: fuer den Test optional ein Token
local token = os.getenv("BS_TOKEN")
local function mitToken(skript)
	if token then
		-- Token in dieselbe Header-Tabelle wie Accept (sonst ueberschreibt der zweite Header den ersten)
		skript = skript:gsub('"Accept: ([^"]*)"', '"Accept: %1", "Authorization: Bearer '..token..'"', 1)
	end
	return skript
end

local fehler = 0
local function pruefe(name, ist, soll)
	if ist == soll then
		print("  ok    " .. name)
	else
		fehler = fehler + 1
		print(string.format("  FEHLER %s: ist %s, soll %s", name, tostring(ist), tostring(soll)))
	end
end

-- 1. Update-Suche
print("Suche nach Updates ...")
local f = assert(load(mitToken(up.PruefSkript()), "=PruefSkript"))
local body, errMsg = f(up.API_URL, up.USER_AGENT)
pruefe("API-Abfrage erfolgreich", errMsg, nil)
pruefe("API-Antwort nicht leer", body ~= nil and #body > 100, true)
-- gegen die aktuelle Version aus buildschmiede/version.txt
local vf = io.open("../buildschmiede/version.txt", "r")
local aktuelle = vf and vf:read("*l") or "0.0.0"
if vf then vf:close() end
local neues, meldung = up.Auswerten(body, aktuelle)
pruefe("Keine neuere Version als v" .. aktuelle, neues, nil)
pruefe("Keine Fehlermeldung", meldung == nil or meldung == "", true)

-- 2. Download des kleinen Pruefsummen-Assets des neuesten Releases
local daten, _, err = require("dkjson").decode(body)
pruefe("Releases gelesen", type(daten), "table")
local asset
for _, a in ipairs(daten[1].assets) do
	if a.name == "SHA256SUMS.txt" then
		asset = a
	end
end
if not asset then
	print("  uebersprungen: kein SHA256SUMS.txt im neuesten Release")
else
	print("Lade " .. asset.name .. " ...")
	local g = assert(load(mitToken(up.DownloadSkript()), "=DownloadSkript"))
	local ziel = "/tmp/buildschmiede_netz/Update/" .. asset.name
	local erg, dlErr = g(asset.url, ziel, up.USER_AGENT)
	pruefe("Download erfolgreich", erg, "ok")
	pruefe("Download ohne Fehler", dlErr, nil)
	local datei = io.open(ziel, "rb")
	local groesse = datei and datei:seek("end") or -1
	if datei then datei:close() end
	pruefe("Groesse wie im Release", groesse, asset.size)
	local inhalt = io.open(ziel, "rb"):read("*a")
	pruefe("Pruefsummen-Datei enthaelt Setup.exe", inhalt:find("Setup.exe", 1, true) ~= nil, true)
	pruefe("Fortschritt gemeldet", fortschritte > 0, true)
end

-- 3. Fehlerfall: unbekannte URL
local g = assert(load(mitToken(up.DownloadSkript()), "=DownloadSkript"))
local erg, dlErr = g("https://api.github.com/repos/retoalehmann-crypto/BuildSchmiede-DE/releases/gibtsnicht", "/tmp/buildschmiede_netz/Update/x.txt", up.USER_AGENT)
pruefe("Fehlender Download liefert Fehler", erg, nil)
pruefe("Fehlermeldung vorhanden", dlErr ~= nil, true)
pruefe("Teil-Datei entfernt", io.open("/tmp/buildschmiede_netz/Update/x.txt", "rb"), nil)

print(fehler == 0 and "Netzwerk-Test bestanden." or string.format("%d Fehler.", fehler))
os.exit(fehler == 0 and 0 or 1)
