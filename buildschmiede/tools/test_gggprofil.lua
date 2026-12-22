-- BuildSchmiede DE - Test fuer das GGG-Profil-Modul (0.3.0, Punkt 3)
--
-- Prueft ohne Netzwerkzugriff (gemockte HTTP-Antworten):
--   1. Ligen-Erkennung (aktuelle Liga, Standard) aus api.pathofexile.com/leagues
--   2. Charakterliste, Gruppierung nach Liga, Rate-Limit und Zwischenspeicher
--   3. Fehlermeldungen (privat, Konto falsch, zu viele Anfragen)
--   4. Neu laden (F8): Items + Baum werden importiert, Quelle wird gemerkt
--   5. Startfenster-Import: anstehender Import und Moduswechsel
--
-- Aufruf (aus pob_src/src):
--   luajit ../buildschmiede/tools/test_gggprofil.lua

local ordner = arg[0]:match("^(.*)[/\\]") or "."
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")
require("Modules.Sprache")

local fehler = 0
local function pruefe(name, ist, soll)
	if ist == soll then
		print(("  ok    %s"):format(name))
	else
		fehler = fehler + 1
		print(("  FEHL  %s: '%s' statt '%s'"):format(name, tostring(ist), tostring(soll)))
	end
end

local t_insert = table.insert
local ggg = require("Modules.GggProfil")

-- HTTP-Mock: Antworten nach URL-Muster
local anfragen = { }
local antworten = { }
local function mock(urlMuster, body, errMsg)
	antworten[urlMuster] = { body = body, errMsg = errMsg }
end
ggg.abfrage = function(url, callback)
	t_insert(anfragen, url)
	for muster, antwort in pairs(antworten) do
		if url:find(muster, 1, true) then
			callback(antwort.body, antwort.errMsg)
			return
		end
	end
	callback(nil, "Response code: 404")
end
local jetzt = 1000000
ggg.jetzt = function() return jetzt end

mock("api.pathofexile.com/leagues", [[{"result":[
	{"id":"Standard","name":"Standard","rules":[{"id":"Standard"}]},
	{"id":"Sanctum","name":"Sanctum","rules":[{"id":"League"}]},
	{"id":"Hardcore","name":"Hardcore","rules":[{"id":"Hardcore"}]},
	{"id":"SSF Sanctum","name":"SSF Sanctum","rules":[{"id":"League"}]},
	{"id":"SSF Standard","name":"SSF Standard","rules":[{"id":"Standard"}]},
	{"id":"Ruthless Sanctum","name":"Ruthless Sanctum","rules":[{"id":"League"}]}
]}]])

-- 1. Ligen
ggg:Ligen(function(ligen)
	pruefe("Ligen geladen", type(ligen) == "table" and #ligen, 6)
end)
pruefe("Hauptliga", ggg.hauptliga, "Sanctum")
pruefe("Standardliga", ggg.standardliga, "Standard")
pruefe("LigaArt Sanctum", ggg:LigaArt("Sanctum"), "aktuell")
pruefe("LigaArt Standard", ggg:LigaArt("Standard"), "standard")
pruefe("LigaArt Hardcore", ggg:LigaArt("Hardcore"), nil)
local n = #anfragen
ggg:Ligen(function() end)
pruefe("Ligen-Zwischenspeicher", #anfragen, n)

-- 2. Charaktere
mock("get-characters", "[" .. [[
	{"name":"ThunderPontifex","level":92,"class":"Witch","league":"Sanctum"},
	{"name":"ZweiterHeld","level":70,"class":"Ranger","league":"Sanctum"},
	{"name":"AlterBuild","level":85,"class":"Marauder","league":"Standard"},
	{"name":"SoloKerl","level":99,"class":"Templar","league":"SSF Sanctum"}
]] .. "]")
local erhalten, erhaltenFehler
ggg:Charaktere("Testkonto", function(liste, fehlerText)
	erhalten, erhaltenFehler = liste, fehlerText
end)
pruefe("Charaktere geladen", erhalten and #erhalten, 4)
pruefe("kein Fehler", erhaltenFehler, nil)
local gruppen = ggg:Gruppiert(erhalten)
pruefe("Gruppen", #gruppen, 3)
pruefe("1. Gruppe aktuell", gruppen[1].liga, "Sanctum")
pruefe("1. Gruppe Art", gruppen[1].art, "aktuell")
pruefe("2. Gruppe Standard", gruppen[2].liga, "Standard")
pruefe("3. Gruppe SSF", gruppen[3].liga, "SSF Sanctum")
pruefe("Sortierung nach Stufe", gruppen[1].charaktere[1].name, "ThunderPontifex")
pruefe("Beschriftung aktuell", ggg:LigaBeschriftung(gruppen[1]), "Sanctum  ^8(aktuelle Liga)")
pruefe("Beschriftung Standard", ggg:LigaBeschriftung(gruppen[2]), "Standard")

-- Rate-Limit: erneuter Abruf im Mindestabstand kommt aus dem Zwischenspeicher
n = #anfragen
ggg:Charaktere("Testkonto", function() end)
pruefe("Rate-Limit (Zwischenspeicher)", #anfragen, n)

-- 3. Fehlermeldungen
mock("get-characters", nil, "Response code: 403")
ggg.charaktere, ggg.charakterKonto = nil, nil
local fehlerText
ggg:Charaktere("Privat", function(_, text) fehlerText = text end)
pruefe("403 Hinweis", fehlerText, L("^xAF6025Profile is private or does not exist."))
mock("get-characters", nil, "Response code: 404")
ggg.charaktere, ggg.charakterKonto = nil, nil
ggg:Charaktere("Falsch", function(_, text) fehlerText = text end)
pruefe("404 Hinweis", fehlerText, L("^xAF6025Account or character not found."))
mock("get-characters", nil, "Response code: 429")
ggg.charaktere, ggg.charakterKonto = nil, nil
ggg:Charaktere("Viel", function(_, text) fehlerText = text end)
pruefe("429 Hinweis", fehlerText, L("^xAF6025Too many requests. Please wait a few minutes."))
mock("get-characters", [[{"error":{"code":2,"message":"Invalid account name"}}]])
ggg.charaktere, ggg.charakterKonto = nil, nil
local fehlerObj
ggg:Charaktere("Fehlerkonto", function(_, text) fehlerObj = text end)
pruefe("GGG-Fehlerobjekt", fehlerObj and fehlerObj:find("Invalid account name", 1, true) ~= nil, true)
mock("get-characters", "kaputt")
ggg.charaktere, ggg.charakterKonto = nil, nil
local fehlerJson
ggg:Charaktere("Kaputt", function(_, text) fehlerJson = text end)
pruefe("kaputtes JSON", fehlerJson, L("^xAF6025Error processing character list, try again later"))
local leerFehler
ggg:Charaktere("  ", function(_, text) leerFehler = text end)
pruefe("leerer Kontoname", leerFehler ~= nil, true)
local benutzerAgent = ggg:userAgent()
pruefe("User-Agent mit Kontakt", benutzerAgent:find("Kontakt:", 1, true) ~= nil, true)

-- 4. Neu laden (F8)
local ergebnisOk, ergebnisText
ggg:NeuLaden(nil, function(ok, text)
	ergebnisOk, ergebnisText = ok, text
end)
pruefe("ohne Quelle", ergebnisOk, false)

mock("get-items", [[{"items":[{"name":"Testitem"}],"guardian":null}]])
mock("get-passive-skills", [[{"hashes":[5,10],"bandit_choice":null,"pantheon_major":null,"pantheon_minor":null,"items":{}}]])
local aufrufe = { }
local importTabMock = {
	build = { configTab = { input = { bandit = "None", pantheonMajorGod = "None", pantheonMinorGod = "None" } } },
	ImportItemsAndSkills = function(self, charData, clearItems, clearSkills)
		t_insert(aufrufe, { art = "items", name = charData.name, clearItems = clearItems, clearSkills = clearSkills })
	end,
	ImportPassiveTreeAndJewels = function(self, charData, deleteJewels)
		t_insert(aufrufe, { art = "baum", name = charData.name, deleteJewels = deleteJewels, hashes = #charData.passives.hashes })
	end,
}
main.modes.BUILD.importTab = importTabMock
ggg.quelle = nil
ggg:NeuLaden({ account = "Testkonto", character = "Thunder Pontifex", league = "Sanctum", realm = "pc" }, function(ok, text)
	ergebnisOk, ergebnisText = ok, text
end)
pruefe("neu laden ok", ergebnisOk, true)
pruefe("zwei Importe", #aufrufe, 2)
pruefe("Items importiert", aufrufe[1].art, "items")
pruefe("Items ersetzen", aufrufe[1].clearItems, true)
pruefe("Skills ersetzen", aufrufe[1].clearSkills, true)
pruefe("Baum importiert", aufrufe[2].art, "baum")
pruefe("Baum-Nodes", aufrufe[2].hashes, 2)
pruefe("Charaktername mit Leerzeichen kodiert", anfragen[#anfragen - 1]:find("character=Thunder%20Pontifex", 1, true) ~= nil, true)
pruefe("Quelle gemerkt", ggg.quelle and ggg.quelle.character, "Thunder Pontifex")

-- 5. Startfenster-Import
local modusAufruf
main.SetMode = function(self, modus, neu, name)
	modusAufruf = modus
end
ggg:StarteImport({ name = "ZweiterHeld", league = "Sanctum" }, "Testkonto")
pruefe("Modus BUILD", modusAufruf, "BUILD")
pruefe("anstehender Import", ggg.anstehenderImport and ggg.anstehenderImport.character, "ZweiterHeld")
pruefe("Konto uebernommen", ggg.anstehenderImport.account, "Testkonto")

-- Main.lua-Anbindung
local buildQuelle = io.open("Modules/Build.lua"):read("*a")
pruefe("F8 in Build.lua", buildQuelle:find('event.key == "F8"', 1, true) ~= nil, true)
local importQuelle = io.open("Classes/ImportTab.lua"):read("*a")
pruefe("Quelle im Import-Tab", importQuelle:find("QuelleMerken(accountName", 1, true) ~= nil, true)
pruefe("Liga-Kennzeichnung", importQuelle:find('gggProfil:LigaArt(eintrag.league)', 1, true) ~= nil, true)
local hub = require("Modules.StartHub")
local altH = main.screenH
main.screenH = 1080
pruefe("Startfenster: Zeilen bei 1080", hub:maxZeilen(), 22)
main.screenH = 720
pruefe("Startfenster: Zeilen bei 720", hub:maxZeilen(), 2)
main.screenH = altH

-- 6. Settings.xml: GggProfil laden, Misc-Zweig bleibt vollstaendig
local altUser = main.userPath
local testPfad = "/tmp/buildschmiede_ggg/settings/"
os.execute("mkdir -p " .. testPfad)
local settingsDatei = io.open(testPfad .. "Settings.xml", "w")
settingsDatei:write('<?xml version="1.0" encoding="UTF-8"?>\n<PathOfBuilding>\n'
	.. '\t<GggProfil account="Konto" character="Held" league="Standard" realm="pc"/>\n'
	.. '\t<Misc buildSortMode="LEVEL" proxyURL="http://proxy.test:1"/>\n'
	.. '</PathOfBuilding>\n')
settingsDatei:close()
main.userPath = testPfad
main.gggQuelle = nil
main.buildSortMode = "NAME"
main:LoadSettings(true)
main.userPath = altUser
pruefe("Settings: gggQuelle geladen", main.gggQuelle and main.gggQuelle.character, "Held")
pruefe("Settings: gggQuelle Konto", main.gggQuelle and main.gggQuelle.account, "Konto")
pruefe("Settings: Misc buildSortMode", main.buildSortMode, "LEVEL")
pruefe("Settings: Misc proxyURL", launch.proxyURL, "http://proxy.test:1")
main.userPath = testPfad
main:SaveSettings()
main.userPath = altUser
local gespeichert = io.open(testPfad .. "Settings.xml"):read("*a")
pruefe("Settings: GggProfil gespeichert",
	gespeichert:find('<GggProfil account="Konto" character="Held"', 1, true) ~= nil, true)
pruefe("Settings: Misc gespeichert", gespeichert:find("<Misc ", 1, true) ~= nil, true)

if fehler > 0 then
	print(("FEHLER: %d"):format(fehler))
	os.exit(1)
end
print("Alle GGG-Profil-Tests bestanden.")
