-- BuildSchmiede DE - Test fuer den Ziel-Build-Vergleich (Issue #14)
--
-- Prueft Vergleichsmodul und Reiter ohne Oberflaeche:
--   * Build-Code erzeugen, erkennen, dekodieren und laden
--   * Fehleingaben ablehnen
--   * gleicher Build: keine Abweichung im Fertigkeitenbaum
--   * ein entbelegter Zielknoten: genau 1 fehlender Knoten mit Kosten 1
--   * ein zusaetzlicher eigener Knoten: genau 1 ueberzaehliger Knoten
--   * Gemmen und Kennwerte
--   * Reiter: Laden, Vergleichen, Speichern, Loesen
--
-- Aufruf (aus dem PoB-src-Verzeichnis):
--   LUA_PATH="../runtime/lua/?.lua;../runtime/lua/?/init.lua;./?.lua;;" \
--   luajit ../buildschmiede/tools/test_zielbuild.lua [build.xml] </dev/null
--
-- Voraussetzung: lua-zlib (Debian/Ubuntu: apt-get install lua-zlib), da der
-- Headless-Modus kein zlib mitbringt. Deflate/Inflate werden hier im gleichen
-- Format wie im PoB-Client (zlib mit Header) nachgebaut.
--
-- Standard-Build: ../spec/TestBuilds/3.13/OccVortex.xml

local ordner = arg[0]:match("^(.*)[/\\]") or "."
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")

package.cpath = "/usr/lib/aarch64-linux-gnu/lua/5.1/?.so;/usr/lib/x86_64-linux-gnu/lua/5.1/?.so;/usr/lib64/lua/5.1/?.so;/usr/lib/lua/5.1/?.so;" .. package.cpath
package.path = "/usr/share/lua/5.1/?.lua;/usr/share/lua/5.1/?/init.lua;" .. package.path
local okZlib, zlib = pcall(require, "zlib")
if not okZlib then
	print("lua-zlib fehlt. Installation: sudo apt-get install lua-zlib")
	os.exit(2)
end

local function adler32(s)
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + s:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end
local function adlerBytes(s)
	local a = adler32(s)
	return string.char(math.floor(a / 16777216) % 256, math.floor(a / 65536) % 256, math.floor(a / 256) % 256, a % 256)
end
function Deflate(data)
	return "\120\156" .. zlib.deflate()(data, "finish") .. adlerBytes(data)
end
function Inflate(data)
	return zlib.inflate()(data:sub(3, -5))
end

local zielBuild = require("Modules.ZielBuildVergleich")

local fehler, anzahl = 0, 0
local function pruefe(bedingung, text)
	anzahl = anzahl + 1
	if bedingung then
		print("  ok    " .. text)
	else
		fehler = fehler + 1
		print("  FEHL  " .. text)
	end
end

local function lies(path)
	local h = io.open(path, "rb")
	if not h then
		return nil
	end
	local t = h:read("*a")
	h:close()
	return t
end

local function alsCode(xml)
	return common.base64.encode(Deflate(xml)):gsub("+", "-"):gsub("/", "_")
end

local function ladeZiel(xml)
	return new("CompareEntry"):CompareEntry(xml, L("Target Build"))
end

local function ueberpruefeBaum(eigen, ziel)
	local t0 = os.clock()
	local baum = zielBuild.BaumVergleich(eigen, ziel)
	baum.dauer = os.clock() - t0
	return baum
end

-- Die Testbuilds (3.13) haben mit der aktuellen Gem-Datenbank keine
-- Gem-Namen; fuer den Vergleich bekommen sie hier gleiche Namen.
local function benenneGemmen(skillsTab)
	local n = 0
	for _, gruppe in ipairs(skillsTab.socketGroupList) do
		for _, gem in ipairs(gruppe.gemList) do
			n = n + 1
			if gem.enabled and not gem.name then
				gem.name = "Gemme " .. n
			end
		end
	end
end

local buildPfad = arg[1] or "../spec/TestBuilds/3.13/OccVortex.xml"
local quellXml = lies(buildPfad)
assert(quellXml, "Testbuild nicht gefunden: " .. buildPfad)
print("Testbuild: " .. buildPfad)
loadBuildFromXML(quellXml, buildPfad)
build.calcsTab:BuildOutput()

local eigenerXml = build:SaveDB("code")
local code = zielBuild.AlsCode(eigenerXml)
local dekodiert = zielBuild.Dekodiere(code)

print("\nLaden")
pruefe(zielBuild.IstCode(code), "Build-Code wird erkannt")
pruefe(zielBuild.IstCode("pob:" .. code), "Build-Code mit 'pob:'-Praefix wird erkannt")
pruefe(zielBuild.IstCode("  " .. code .. "\n"), "Build-Code mit Leerzeichen wird erkannt")
pruefe(not zielBuild.IstCode("https://example.com/abc"), "Kurzlink wird nicht als Code gewertet")
pruefe(dekodiert and dekodiert:match("<PathOfBuilding") ~= nil, "Build-Code wird dekodiert")
pruefe(dekodiert == eigenerXml, "Dekodierter Code entspricht gespeichertem Build")

local ergebnis
local function merke(ok, inhalt)
	ergebnis = { ok = ok, inhalt = inhalt }
end
zielBuild.Laden(" " .. code .. "\n", merke)
pruefe(ergebnis and ergebnis.ok and ergebnis.inhalt == eigenerXml, "Laden liefert den Build")
zielBuild.Laden("", merke)
pruefe(ergebnis and not ergebnis.ok, "Leere Eingabe wird abgelehnt")
zielBuild.Laden("pob:kaputt", merke)
pruefe(ergebnis and not ergebnis.ok, "Ungueltiger Build-Code wird abgelehnt")
zielBuild.Laden("https://example.com/irgendwas", merke)
pruefe(ergebnis and not ergebnis.ok, "Unbekannter Link wird abgelehnt")
pruefe(buildSites.ParseImportLinkFromURI("pob://poeninja/poe/1234") ~= nil, "poe.ninja-Importlink wird erkannt")

-- Links: Download ohne Netzwerk nachstellen
local echterDownload = buildSites.DownloadBuild
local angefragt
buildSites.DownloadBuild = function(link, info, cb)
angefragt = link
cb(true, "\n " .. code .. "\n", link)
end
zielBuild.Laden("https://poe.ninja/poe1/pob/abcDEF12", merke)
pruefe(ergebnis and ergebnis.ok and ergebnis.inhalt == eigenerXml, "poe.ninja-Link: Build geladen")
pruefe(angefragt ~= nil and angefragt:match("poe%.ninja") ~= nil, "poe.ninja-Link an DownloadBuild uebergeben")
buildSites.DownloadBuild = function(link, info, cb)
cb(false, "Netzwerkfehler", link)
end
zielBuild.Laden("https://pobb.in/abcdef", merke)
local erwarteterFehler = L("The target build could not be downloaded: %s", "Netzwerkfehler")
pruefe(ergebnis and not ergebnis.ok and ergebnis.inhalt == erwarteterFehler, "Downloadfehler wird gemeldet (" .. tostring(ergebnis and ergebnis.inhalt) .. ")")
buildSites.DownloadBuild = function(link, info, cb)
cb(true, "<html>kein Code</html>", link)
end
zielBuild.Laden("https://pobb.in/abcdef", merke)
pruefe(ergebnis and not ergebnis.ok, "Seite ohne Build-Code wird abgelehnt")
buildSites.DownloadBuild = echterDownload

print("\nFertigkeitenbaum")
local ziel = ladeZiel(eigenerXml)
local baum = ueberpruefeBaum(build.spec, ziel.spec)
pruefe(#baum.fehlend == 0 and #baum.ueberzaehlig == 0, "gleicher Build: keine Abweichung")
pruefe(baum.anzahlZiel > 0 and baum.anzahlEigen == baum.anzahlZiel,
	("Punkte gleich (%d = %d)"):format(baum.anzahlEigen, baum.anzahlZiel))
pruefe(not baum.hinweis, "gleiche Baumversion: kein Hinweis")
print(("        Dauer Vergleich: %.3f s"):format(baum.dauer))

-- Ziel-Build: eigenem Build fehlt ein Blattknoten (genau 1 belegter Nachbar),
-- den der Ziel-Build hat
local ziel2 = ladeZiel(eigenerXml)
local blattId
for id, node in pairs(ziel2.spec.nodes) do
	if node.alloc and not node.ascendancyName and node.type == "Normal" then
		local belegt = 0
		for _, nb in ipairs(node.linkedId) do
			if ziel2.spec.nodes[nb] and ziel2.spec.nodes[nb].alloc then
				belegt = belegt + 1
			end
		end
		if belegt == 1 then
			blattId = id
			break
		end
	end
end
pruefe(blattId ~= nil, "Blattknoten im Baum gefunden")
if blattId then
	local blattName = ziel2.spec.nodes[blattId].dn
	build.spec.nodes[blattId].alloc = false
	local b2 = ueberpruefeBaum(build.spec, ziel2.spec)
	build.spec.nodes[blattId].alloc = true
	pruefe(#b2.fehlend == 1, "eigener Build ohne Knoten: genau 1 fehlender Knoten (" .. #b2.fehlend .. ")")
	pruefe(#b2.fehlend == 1 and b2.fehlend[1].id == blattId, "fehlender Knoten ist der entbelegte")
	pruefe(#b2.fehlend == 1 and b2.fehlend[1].kosten == 1, "fehlender Knoten kostet 1 Punkt")
	pruefe(#b2.fehlend == 1 and b2.fehlend[1].name == blattName, "Name des Knotens wird uebernommen")
	pruefe(#b2.ueberzaehlig == 0, "kein ueberzaehliger Knoten")
	pruefe(b2.anzahlEigen == baum.anzahlEigen - 1, "eigener Build hat 1 Punkt weniger")
end

-- Eigener Build: ein zusaetzlicher Knoten, der an genau einen belegten
-- Knoten grenzt und im Ziel nicht belegt ist
local zusatzId
for id, node in pairs(build.spec.nodes) do
	if not node.alloc and not node.ascendancyName and node.type == "Normal" then
		local belegt = 0
		for _, nb in ipairs(node.linkedId) do
			if build.spec.nodes[nb] and build.spec.nodes[nb].alloc then
				belegt = belegt + 1
			end
		end
		if belegt == 1 then
			zusatzId = id
			break
		end
	end
end
pruefe(zusatzId ~= nil, "freier Nachbarknoten gefunden")
if zusatzId then
	build.spec.nodes[zusatzId].alloc = true
	local b3 = ueberpruefeBaum(build.spec, ziel.spec)
	build.spec.nodes[zusatzId].alloc = false
	pruefe(#b3.ueberzaehlig == 1, "zusaetzlicher Knoten: genau 1 ueberzaehliger Knoten (" .. #b3.ueberzaehlig .. ")")
	pruefe(#b3.ueberzaehlig == 1 and b3.ueberzaehlig[1].id == zusatzId, "ueberzaehliger Knoten ist der zusaetzliche")
	pruefe(#b3.ueberzaehlig == 1 and b3.ueberzaehlig[1].kosten == 1, "ueberzaehliger Knoten kostet 1 Punkt")
	pruefe(#b3.fehlend == 0, "kein fehlender Knoten")
end

-- Anderer Baum (Hinweis auf abweichende Version)
local eigenOhneKnoten = { nodes = { } }
for id, node in pairs(build.spec.nodes) do
	eigenOhneKnoten.nodes[id] = node
end
if blattId then
	eigenOhneKnoten.nodes[blattId] = nil
	local b4 = ueberpruefeBaum(eigenOhneKnoten, ziel.spec)
	pruefe(b4.hinweis ~= nil, "fehlender Knoten im eigenen Baum: Hinweis auf Baumversion")
end

print("\nGemmen und Kennwerte")
benenneGemmen(build.skillsTab)
benenneGemmen(ziel.skillsTab)
local gemmen = zielBuild.GemmenVergleich(build.skillsTab, ziel.skillsTab)
pruefe(#gemmen == 0, "gleiche Gemmen: keine Abweichung")
local ziel3 = ladeZiel(eigenerXml)
benenneGemmen(ziel3.skillsTab)
local stufeGeaendert
for _, gruppe in ipairs(ziel3.skillsTab.socketGroupList) do
	for _, gem in ipairs(gruppe.gemList) do
		if gem.enabled and not stufeGeaendert then
			gem.level = (gem.level or 1) + 1
			stufeGeaendert = gem.name
		end
	end
end
pruefe(stufeGeaendert ~= nil, "aktive Gemme im Ziel-Build gefunden")
if stufeGeaendert then
	local g3 = zielBuild.GemmenVergleich(build.skillsTab, ziel3.skillsTab)
	pruefe(#g3 == 1 and g3[1].name == stufeGeaendert and g3[1].status == "abweichung", "hoehere Ziel-Stufe: Abweichung")
	local eigenGruppe = build.skillsTab.socketGroupList[1]
	pruefe(eigenGruppe ~= nil, "eigene Fertigkeitsgruppe vorhanden")
end
local fehlendGemmen = zielBuild.GemmenVergleich(nil, ziel.skillsTab)
pruefe(#fehlendGemmen > 0 and fehlendGemmen[1].status == "fehlt", "ohne eigene Gemmen: alle fehlen")
-- So legt PoB Gemmen beim Laden an: Name nur in gemData, gem.name bleibt leer
local gemDataGleich = { socketGroupList = { { gemList = { { enabled = true, level = 20, quality = 20, gemData = { name = "Vortex" } } } } } }
local gemDataEigen = { socketGroupList = { { gemList = { { enabled = true, level = 19, quality = 20, gemData = { name = "Vortex" } } } } } }
local gemDataZiel = { socketGroupList = { { gemList = { { enabled = true, level = 20, quality = 20, gemData = { name = "Vortex" } } } } } }
local gGemData = zielBuild.GemmenVergleich(gemDataEigen, gemDataZiel)
pruefe(#gGemData == 1 and gGemData[1].name == "Vortex" and gGemData[1].status == "abweichung" and gGemData[1].stufeEigen == 19,
	"Gemmen-Name aus gemData wird erkannt")
pruefe(zielBuild.GemName(gemDataGleich.socketGroupList[1].gemList[1]) == "Vortex", "GemName liefert gemData.name")
local gGemGleich = zielBuild.GemmenVergleich(gemDataGleich, gemDataZiel)
pruefe(#gGemGleich == 0, "gleiche Gemme ueber gemData: keine Abweichung")
-- PoB-unbekannte Gemme (nur skillId, kein gemData) wird gezaehlt, nicht verglichen
local gemUnbekannt = { socketGroupList = { { gemList = { { enabled = true, level = 20, skillId = "SummonElementalRelic" } } } } }
local gUnbekannt, infoUnbekannt = zielBuild.GemmenVergleich(gemDataGleich, gemUnbekannt)
pruefe(#gUnbekannt == 0 and infoUnbekannt.unbekanntZiel == 1 and infoUnbekannt.unbekanntEigen == 0,
	"unbekannte Gemme im Ziel wird gezaehlt")
local gUnbekanntEigen, infoUnbekanntEigen = zielBuild.GemmenVergleich(gemUnbekannt, gemDataZiel)
pruefe(infoUnbekanntEigen.unbekanntEigen == 1 and infoUnbekanntEigen.unbekanntZiel == 0,
	"unbekannte Gemme im eigenen Build wird gezaehlt")
-- DPS-Hinweis ohne Hauptfertigkeit
pruefe(zielBuild.DpsHinweis(100, 0) == L("^x7FB0E0No main skill selected in the target build: DPS is not compared."),
	"DPS-Hinweis: Ziel ohne Hauptfertigkeit")
pruefe(zielBuild.DpsHinweis(0, 100) == L("^x7FB0E0No main skill selected in your build: right-click a skill group in the Skills tab."),
	"DPS-Hinweis: eigener Build ohne Hauptfertigkeit")
pruefe(zielBuild.DpsHinweis(100, 50) == nil, "DPS-Hinweis: kein Hinweis mit DPS")
pruefe(L("^x7FB0E0No main skill selected in the target build: DPS is not compared.") ~= "^x7FB0E0No main skill selected in the target build: DPS is not compared.",
	"DPS-Hinweis ist uebersetzt")

local kennEigen = zielBuild.Kennwerte(build.calcsTab.mainOutput)
local kennZiel = zielBuild.Kennwerte(ziel:GetOutput())
pruefe(kennEigen[1].name == L("Life") and kennZiel[1].wert == kennEigen[1].wert, "Kennwert Leben gleich")
pruefe(kennEigen[4].wert == (kennZiel[4].wert or 0) + 0, "Kennwert Gesamt-DPS gleich")

print("\nReiter")
pruefe(build.zielBuildTab ~= nil, "Reiter Ziel-Build vorhanden")
pruefe(build.controls.modeZielBuild ~= nil, "Reiter-Knopf vorhanden")
local tab = build.zielBuildTab
tab.controls.editCode:SetText("")
tab:Vergleichen()
pruefe(tab.status == L("^7Enter a target build first."), "Vergleichen ohne Ziel: Hinweis")
tab.controls.editCode:SetText(code)
tab:Laden()
pruefe(tab.zielEntry ~= nil, "Reiter laedt Ziel-Build")
pruefe(tab.targetCode == code, "Reiter merkt sich den Code")
pruefe(tab.status:match("Verglichen mit:") ~= nil, "Status zeigt Vergleich (" .. tab.status .. ")")
pruefe(#tab.liste > 0, "Ergebnisliste gefuellt (" .. #tab.liste .. " Zeilen)")
pruefe(#tab.zeilen > 0 and #tab.zeilen <= 22, "Ergebnisliste sichtbar (" .. #tab.zeilen .. " Zeilen)")
local function hatZeile(liste, muster)
	for _, z in ipairs(liste) do
		if z.text and z.text:find(muster, 1, true) then
			return true
		end
	end
	return false
end
local zielDps = zielBuild.Kennwerte(tab.zielEntry:GetOutput())[4].wert or 0
if zielDps > 0 then
	pruefe(not hatZeile(tab.liste, "keine Hauptfertigkeit"), "mit Hauptfertigkeit: kein DPS-Hinweis")
else
	pruefe(hatZeile(tab.liste, "keine Hauptfertigkeit"), "ohne Hauptfertigkeit: DPS-Hinweis in der Liste")
end
local gemZeile = false
for _, z in ipairs(tab.liste) do
	if z.text and z.text:find("PoB unbekannt", 1, true) then
		gemZeile = true
	end
end
local _, gv = zielBuild.GemmenVergleich(build.skillsTab, tab.zielEntry.skillsTab)
pruefe(gemZeile == ((gv.unbekanntZiel or 0) > 0), "Hinweis zu unbekannten Gemmen passt zur Datenlage")
if #tab.liste > 22 then
	pruefe(tab.controls.weitere.shown, "Knopf 'Alle Knoten anzeigen' sichtbar")
	tab.controls.weitere.onClick()
	pruefe(#tab.zeilen == #tab.liste, "alle Zeilen nach Klick")
	tab.controls.weitere.onClick()
	pruefe(#tab.zeilen == 22, "wieder eingeklappt")
end
tab:Scrollen(2)
pruefe(tab.scroll == 2 or #tab.liste <= 22, "Scrollen funktioniert")
tab.scroll = 0
tab:ZeilenBauen()

-- Speichern und erneut laden
local gespeichert = build:SaveDB("code")
pruefe(gespeichert:match("<ZielBuild targetCode=\"") ~= nil, "Ziel-Code wird im Build gespeichert")
loadBuildFromXML(gespeichert, "gespeichert")
build.calcsTab:BuildOutput()
pruefe(build.zielBuildTab.targetCode == code, "Ziel-Code wird beim Laden wiederhergestellt")
pruefe(build.zielBuildTab.controls.editCode.buf == code, "Eingabefeld zeigt gespeicherten Code")

buildSites.DownloadBuild = function(link, info, cb)
cb(true, code, link)
end
build.zielBuildTab.controls.editCode:SetText("https://poe.ninja/poe1/pob/abcDEF12")
build.zielBuildTab:Laden()
buildSites.DownloadBuild = echterDownload
pruefe(build.zielBuildTab.zielEntry ~= nil and build.zielBuildTab.targetCode == code, "Link wird als stabiler Build-Code verknuepft")
pruefe(build.zielBuildTab.controls.editCode.buf == code, "Eingabefeld zeigt den aufgeloesten Code")
build.zielBuildTab:Loesen()
pruefe(build.zielBuildTab.targetCode == nil and build.zielBuildTab.zielEntry == nil, "Ziel loesen entfernt die Verknuepfung")
pruefe(not build:SaveDB("code"):match("<ZielBuild targetCode="), "nach dem Loesen kein Ziel-Code im Build")

-- Optionaler Vergleich mit einem zweiten, anderen Build (Sichtpruefung)
if arg[2] then
	print("\nVergleich mit " .. arg[2])
	local fremdXml = lies(arg[2])
	if fremdXml then
		local fremd = ladeZiel(fremdXml)
		local b5 = ueberpruefeBaum(build.spec, fremd.spec)
		pruefe(#b5.fehlend > 0 and #b5.ueberzaehlig > 0, "anderer Build: fehlende und ueberzaehlige Knoten")
		pruefe(b5.dauer < 1, ("Vergleich schnell (%.3f s)"):format(b5.dauer))
		local maxKosten = 0
		local ohneAnschluss = 0
		for _, k in ipairs(b5.fehlend) do
			if k.kosten then
				maxKosten = math.max(maxKosten, k.kosten)
			else
				ohneAnschluss = ohneAnschluss + 1
			end
		end
		print(("        Punkte %d/%d, fehlend %d (hoechste Kosten %d, ohne Anschluss %d), ueberzaehlig %d"):format(
			b5.anzahlEigen, b5.anzahlZiel, #b5.fehlend, maxKosten, ohneAnschluss, #b5.ueberzaehlig))
		for i = 1, math.min(5, #b5.fehlend) do
			print(("        fehlt: %-40s %d"):format(b5.fehlend[i].name .. " (" .. b5.fehlend[i].art .. ")", b5.fehlend[i].kosten))
		end
	end
end

print(("\n%d Pruefungen, %d Fehler"):format(anzahl, fehler))
os.exit(fehler == 0 and 0 or 1)
