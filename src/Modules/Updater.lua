-- Path of Building
--
-- Module: Updater (BuildSchmiede DE)
-- Sucht ueber die GitHub-Releases des eigenen Projekts nach neuen
-- BuildSchmiede-DE-Versionen, laedt den Installer im Hintergrund herunter
-- und startet ihn nach dem Beenden des Programms.
--
-- Ablauf:
--   1. Startfenster/Programmstart: automatische Suche, hoechstens alle 24 h
--      (oder per Knopf "Check for updates").
--   2. Neues Release gefunden: Hinweis mit Version, Groesse und Neuerungen.
--   3. "Update now": Download im Hintergrund-Thread (Fortschritt in %).
--   4. Dateigroesse pruefen, Hinweis "installieren und neu starten".
--   5. Kurze Batch-Datei wartet auf das Ende des Programms, installiert den
--      Installer still (/S) in denselben Ordner und startet die App neu.
--
-- Nur unter Windows. Auf anderen Systemen (z. B. Raspberry Pi) wird nur
-- ein Hinweis mit Link zur Release-Seite gezeigt.
--
-- Einstellungen in Settings.xml: <Updater letztePruefung=".." verspaetung=".."/>
-- (Zeitstempel als os.time()).
--
local dkjson = require("dkjson")
local s_format = string.format
local t_insert = table.insert

local up = { }

up.REPO = "retoalehmann-crypto/BuildSchmiede-DE"
up.API_URL = "https://api.github.com/repos/" .. up.REPO .. "/releases?per_page=15"
up.SEITE = "https://github.com/" .. up.REPO .. "/releases"
up.USER_AGENT = "BuildSchmiedeDE-Updater"
up.ABSTAND = 24 * 60 * 60 -- Sekunden zwischen automatischen Suchen
up.START_WARTEN = 3000 -- ms nach Programmstart, bis die erste Suche beginnt
up.VERSPAETEN = 24 * 60 * 60 -- Sekunden nach "Spaeter" bis zum naechsten Hinweis

up.zustand = "leer" -- leer | prueft | laedt | bereit
up.neues = nil -- gefundenes Release (siehe Auswerten)
up.fortschritt = ""
up.melden = false -- Hinweis-Popup beim naechsten Tick zeigen
up.letztePruefung = 0
up.verspaetung = 0
up.gestartet = false
up.manuell = nil
up.windows = package.config:sub(1, 1) == "\\"

-- Versionsvergleich: -1, 0 oder 1. "v"-Praefix wird ignoriert,
-- "0.3.0" ist neuer als "0.3.0-beta2" (Vorabversion).
local function teile(v)
	v = (v or ""):gsub("^[vV]", "")
	local haupt, rest = v:match("^([^-+]*)[-+]?(.*)$")
	local zahlen = { }
	for zahl in haupt:gmatch("%d+") do
		t_insert(zahlen, tonumber(zahl))
	end
	return zahlen, rest or ""
end

function up.Vergleiche(a, b)
	local za, ra = teile(a)
	local zb, rb = teile(b)
	for i = 1, math.max(#za, #zb) do
		local x, y = za[i] or 0, zb[i] or 0
		if x ~= y then
			return x < y and -1 or 1
		end
	end
	if ra == rb then
		return 0
	elseif ra == "" then
		return 1
	elseif rb == "" then
		return -1
	end
	return ra < rb and -1 or 1
end

-- Wertet die GitHub-Antwort der Releases aus (ohne Netz, testbar).
-- Liefert das neueste Release neuer als "lokal" oder nil und eine Meldung:
--   nil, ""      -> keine neue Version
--   nil, text    -> Fehler
function up.Auswerten(jsonText, lokal)
	local daten, _, errMsg = dkjson.decode(jsonText)
	if type(daten) ~= "table" or errMsg then
		return nil, L("The update server response could not be read")
	end
	local bestes
	for _, r in ipairs(daten) do
		if type(r) == "table" and r.tag_name and not r.prerelease and not r.draft
			and up.Vergleiche(r.tag_name, lokal) > 0 then
			if not bestes or up.Vergleiche(r.tag_name, bestes.tag_name) > 0 then
				bestes = r
			end
		end
	end
	if not bestes then
		return nil, ""
	end
	local installer, summen
	for _, a in ipairs(bestes.assets or { }) do
		if type(a) == "table" and a.name then
			if a.name:match("%-Setup%.exe$") then
				installer = a
			elseif a.name == "SHA256SUMS.txt" then
				summen = a
			end
		end
	end
	if not installer then
		return nil, s_format(L("The release %s does not contain an installer"), bestes.tag_name)
	end
	return {
		version = bestes.tag_name:gsub("^[vV]", ""),
		tag = bestes.tag_name,
		titel = bestes.name or bestes.tag_name,
		notizen = bestes.body or "",
		seite = bestes.html_url or up.SEITE,
		-- API-Adresse des Assets: funktioniert auch bei privaten Repositories
		url = installer.url or installer.browser_download_url,
		dateiname = installer.name,
		groesse = installer.size or 0,
		summenUrl = summen and summen.browser_download_url or nil,
	}
end

-- Erste Zeilen der Release-Notizen fuer das Hinweis-Fenster
function up.KurzNotizen(text, maxZeilen, maxLaenge)
	maxZeilen = maxZeilen or 8
	maxLaenge = maxLaenge or 62
	local zeilen = { }
	for zeile in (text or ""):gmatch("[^\r\n]+") do
		zeile = zeile:gsub("^%s*[#%*%-]+%s*", ""):gsub("%*%*", ""):gsub("`", ""):gsub("%s+$", "")
		if #zeile > 0 and #zeilen < maxZeilen then
			if #zeile > maxLaenge then
				zeile = zeile:sub(1, maxLaenge - 3) .. "..."
			end
			t_insert(zeilen, zeile)
		end
	end
	return zeilen
end

function up:GB(groesse)
	if not groesse or groesse <= 0 then
		return ""
	end
	if groesse >= 1048576 then
		return s_format(" (%.0f MB)", groesse / 1048576)
	end
	return s_format(" (%.0f kB)", groesse / 1024)
end

function up:LokaleVersion()
	local v = launch and launch.buildschmiedeVersion or "?"
	if not v or v == "" then
		v = "?"
	end
	return v
end

-- Skripte fuer den Hintergrund-Thread (laufen ueber LaunchSubScript)
function up.PruefSkript()
	return [==[
		local url, userAgent = ...
		local curl = require("lcurl.safe")
		local body = ""
		local easy = curl.easy()
		easy:setopt_url(url)
		easy:setopt(curl.OPT_USERAGENT, userAgent)
		easy:setopt(curl.OPT_HTTPHEADER, { "Accept: application/vnd.github+json" })
		easy:setopt(curl.OPT_FOLLOWLOCATION, 1)
		easy:setopt_writefunction(function(data)
			body = body .. data
			return true
		end)
		local _, err = easy:perform()
		local code = easy:getinfo(curl.INFO_RESPONSE_CODE)
		easy:close()
		if err then
			return nil, err:msg()
		end
		if code ~= 200 then
			return nil, "HTTP " .. tostring(code)
		end
		return body
	]==]
end

function up.DownloadSkript()
	return [==[
		local url, ziel, userAgent = ...
		local curl = require("lcurl.safe")
		local datei = io.open(ziel, "wb")
		if not datei then
			return nil, "Could not open file: " .. tostring(ziel)
		end
		local easy = curl.easy()
		easy:setopt_url(url)
		easy:setopt(curl.OPT_USERAGENT, userAgent)
		easy:setopt(curl.OPT_FOLLOWLOCATION, 1)
		easy:setopt(curl.OPT_HTTPHEADER, { "Accept: application/octet-stream" })
		easy:setopt(curl.OPT_NOPROGRESS, 0)
		-- Lua-cURLv3: progressfunction bekommt (dltotal, dlnow, ultotal, ulnow)
		easy:setopt_progressfunction(function(dlGesamt, dlJetzt)
			if dlGesamt and dlGesamt > 0 and dlJetzt then
				if dlGesamt >= 1048576 then
					UpdateProgress("%d / %d MB (%d %%)", math.floor(dlJetzt / 1048576), math.floor(dlGesamt / 1048576 + 0.5), math.floor(dlJetzt * 100 / dlGesamt))
				else
					UpdateProgress("%d / %d kB (%d %%)", math.floor(dlJetzt / 1024), math.ceil(dlGesamt / 1024), math.floor(dlJetzt * 100 / dlGesamt))
				end
			end
			return true
		end)
		easy:setopt_writefunction(function(data)
			if datei:write(data) then
				return true
			end
			return false
		end)
		local _, err = easy:perform()
		local code = easy:getinfo(curl.INFO_RESPONSE_CODE)
		easy:close()
		datei:close()
		if err then
			os.remove(ziel)
			return nil, err:msg()
		end
		if code ~= 200 then
			os.remove(ziel)
			return nil, "HTTP " .. tostring(code)
		end
		return "ok"
	]==]
end

-- Startet ein Hintergrund-Skript; fertig(erg, fehler) wird danach im
-- Haupt-Thread aufgerufen (im Test ersetzt).
function up:StarteSkript(skript, args, fertig)
	if not launch.subScripts then
		launch.subScripts = { }
	end
	local id = LaunchSubScript(skript, "", "ConPrintf,UpdateProgress", unpack(args))
	if not id then
		return false
	end
	launch.subScripts[id] = {
		type = "DOWNLOAD",
		callback = function(...)
			fertig(...)
		end,
	}
	return true
end

function up:ZielOrdner()
	return GetScriptPath() .. "/Update"
end

-- Suche starten (manuell = true: Ergebnis immer melden, auch Fehler)
function up:Prufen(manuell)
	-- BuildSchmiede DE (0.3.7): Testhaken fuer den Rauchtest; der automatische
	-- Update-Hinweis beim Start wuerde die Testklicks abfangen. "Update" im
	-- Startfenster prueft weiterhin.
	if not manuell and os.getenv("BUILDSCHMIEDE_KEIN_UPDATE") == "1" then
		return false
	end
	if self.zustand == "prueft" or self.zustand == "laedt" then
		return false
	end
	self.manuell = manuell
	self.zustand = "prueft"
	self.fortschritt = L("Checking for updates...")
	self.letztePruefung = os.time()
	local gestartet = self:StarteSkript(self.PruefSkript(), { self.API_URL, self.USER_AGENT }, function(body, errMsg)
		self:PruefungFertig(body, errMsg)
	end)
	if not gestartet then
		self.manuell = nil
		self.zustand = "leer"
		if manuell then
			main:OpenMessagePopup(L("Update"), L("The update check could not be started."))
		end
		return false
	end
	return true
end

function up:PruefungFertig(body, errMsg)
	local warManuell = self.manuell
	self.manuell = nil
	self.fortschritt = ""
	self.zustand = "leer"
	if errMsg or not body then
		if warManuell then
			main:OpenMessagePopup(L("Update"), s_format(L("No connection to the update server (%s)."), tostring(errMsg or "?")))
		end
		return
	end
	self.neues = nil
	local neues, meldung = up.Auswerten(body, self:LokaleVersion())
	if not neues then
		if warManuell then
			if meldung ~= "" then
				main:OpenMessagePopup(L("Update"), meldung .. "\n\n" .. s_format(L("Download: %s"), up.SEITE))
			else
				main:OpenMessagePopup(L("Update"), s_format(L("You are using the latest version (v%s)."), self:LokaleVersion()))
			end
		end
		return
	end
	self.neues = neues
	if warManuell or os.time() >= self.verspaetung then
		self.melden = true
	end
	if warManuell and not (main.popups and main.popups[1]) then
		self:UpdatePopup()
	end
end

-- Hinweis "neue Version verfuegbar"
function up:UpdatePopup()
	local n = self.neues
	if not n then
		return
	end
	self.melden = false
	local zeilen = up.KurzNotizen(n.notizen, 8, 62)
	local k = { }
	k.titel = new("LabelControl"):LabelControl(nil, {0, 18, 0, 18}, L("^7A new version is available:"))
	k.version = new("LabelControl"):LabelControl(nil, {0, 42, 0, 18}, s_format(L("^7Installed: v%s    New: ^x50E050v%s%s"), self:LokaleVersion(), n.version, self:GB(n.groesse)))
	k.notizen = new("LabelControl"):LabelControl(nil, {0, 70, 0, #zeilen * 16}, table.concat(zeilen, "\n"))
	k.aktualisieren = new("ButtonControl"):ButtonControl(nil, {-160, 94 + #zeilen * 16, 150, 20}, L("Update now"), function()
		main:ClosePopup()
		up:Herunterladen()
	end)
	k.seite = new("ButtonControl"):ButtonControl(nil, {0, 94 + #zeilen * 16, 150, 20}, L("What's new?"), function()
		OpenURL(n.seite)
	end)
	k.spaeter = new("ButtonControl"):ButtonControl(nil, {160, 94 + #zeilen * 16, 80, 20}, L("Later"), function()
		main:ClosePopup()
		up.verspaetung = os.time() + up.VERSPAETEN
	end)
	main:OpenPopup(520, 124 + #zeilen * 16, L("Update available"), k, "aktualisieren", "aktualisieren", "spaeter")
end

function up:FortschrittPopup()
	local k = { }
	k.label = new("LabelControl"):LabelControl(nil, {0, 18, 0, 18}, "")
	k.label.label = function()
		return "^7" .. tostring(up.fortschritt)
	end
	k.info = new("LabelControl"):LabelControl(nil, {0, 42, 0, 16}, "")
	k.info.label = function()
		local n = up.neues
		if not n then
			return ""
		end
		return s_format(L("^8Version v%s%s - restarts automatically"), n.version, up:GB(n.groesse))
	end
	main:OpenPopup(540, 76, L("Downloading update"), k, nil, nil, nil)
end

-- Download starten
function up:Herunterladen()
	local n = self.neues
	if not n or self.zustand == "laedt" or self.zustand == "bereit" then
		return false
	end
	if not self.windows then
		-- Raspberry Pi und andere Systeme: kein automatischer Installer
		main:OpenMessagePopup(L("Update"), s_format(L("A new version (v%s) is available. You can download it here: %s"), n.version, up.SEITE))
		OpenURL(n.seite)
		return false
	end
	MakeDir("Update")
	self.zielDatei = s_format("%s/%s", self:ZielOrdner(), n.dateiname)
	-- schon geladen (z. B. nach "Spaeter"): nicht erneut herunterladen
	if n.groesse > 0 and self:DateiGroesse(self.zielDatei) == n.groesse then
		self.zustand = "bereit"
		self:InstallPopup()
		return true
	end
	self.zustand = "laedt"
	self.fortschritt = L("Downloading...")
	self:FortschrittPopup()
	local gestartet = self:StarteSkript(self.DownloadSkript(), { n.url, self.zielDatei, self.USER_AGENT }, function(erg, errMsg)
		self:DownloadFertig(erg, errMsg)
	end)
	if not gestartet then
		self:DownloadFertig(nil, L("The download could not be started."))
		return false
	end
	return true
end

function up:DateiGroesse(pfad)
	local f = io.open(pfad, "rb")
	if not f then
		return -1
	end
	local groesse = f:seek("end")
	f:close()
	return groesse
end

function up:DownloadFertig(erg, errMsg)
	self.fortschritt = ""
	self.zustand = "leer"
	if main.popups and main.popups[1] then
		main:ClosePopup()
	end
	if erg ~= "ok" then
		main:OpenMessagePopup(L("Update"), s_format(L("The download failed: %s"), tostring(errMsg or erg)))
		return
	end
	local n = self.neues
	local groesse = self:DateiGroesse(self.zielDatei)
	if not n or groesse < 0 or (n.groesse > 0 and groesse ~= n.groesse) then
		os.remove(self.zielDatei)
		main:OpenMessagePopup(L("Update"), L("The downloaded file is incomplete or damaged. Please try again."))
		return
	end
	self.zustand = "bereit"
	self:InstallPopup()
end

-- Hinweis "installieren"
function up:InstallPopup()
	local n = self.neues
	if not n then
		return
	end
	local k = { }
	k.text = new("LabelControl"):LabelControl(nil, {0, 18, 0, 52},
		s_format(L("^7BuildSchmiede DE v%s has been downloaded.\nThe program now closes, installs the update\nand starts again automatically."), n.version))
	k.ok = new("ButtonControl"):ButtonControl(nil, {-70, 90, design.KnopfBreite(L("Install now"), 130), 20}, L("Install now"), function()
		up:Installieren()
	end)
	k.spaeter = new("ButtonControl"):ButtonControl(nil, {70, 90, 80, 20}, L("Later"), function()
		main:ClosePopup()
		up.zustand = "leer"
		up.verspaetung = os.time() + up.VERSPAETEN
	end)
	main:OpenPopup(460, 120, L("Install update"), k, "ok", "ok", "spaeter")
end

-- Batch-Datei: wartet auf das Programmende, installiert still (/S) in den
-- aktuellen Programmordner und startet die App wieder.
function up:BatchInhalt()
	local setup = self.neues and self.neues.dateiname or "Setup.exe"
	local zeilen = {
		"@echo off",
		"rem BuildSchmiede DE - Update installieren (automatisch erstellt)",
		"cd /d \"%~dp0..\"",
		"set \"ZIEL=%CD%\"",
		"cd /d \"%~dp0\"",
		":warte",
		"timeout /t 1 /nobreak >nul 2>&1",
		"tasklist /FI \"IMAGENAME eq Path of Building.exe\" 2>nul | find /I \"of Building.exe\" >nul",
		"if not errorlevel 1 goto warte",
		s_format("start \"\" /wait \"%%~dp0%s\" /S /D=%%ZIEL%%", setup),
		"timeout /t 3 /nobreak >nul 2>&1",
		"tasklist /FI \"IMAGENAME eq Path of Building.exe\" 2>nul | find /I \"of Building.exe\" >nul",
		"if errorlevel 1 start \"\" \"%ZIEL%\\Path of Building.exe\"",
		s_format("del \"%%~dp0%s\" >nul 2>&1", setup),
		"del \"%~dp0bs_update.vbs\" >nul 2>&1",
		"del \"%~f0\" >nul 2>&1",
	}
	return table.concat(zeilen, "\r\n") .. "\r\n"
end

-- VBScript: startet die Batch-Datei ohne sichtbares Konsolenfenster
-- (SpawnProcess zeigt Fenster maximiert, deshalb der Umweg).
function up:VbsInhalt(cmdPfad)
	return s_format("CreateObject(\"WScript.Shell\").Run \"\"\"%s\"\"\", 0, False\r\n", cmdPfad)
end

-- Update installieren: Batch und VBS schreiben, Batch starten, Programm beenden
function up:Installieren()
	if not self.windows or not self.zielDatei then
		return false
	end
	local ordner = self:ZielOrdner()
	local cmdPfad = ordner .. "/bs_update.cmd"
	local vbsPfad = ordner .. "/bs_update.vbs"
	local f = io.open(cmdPfad, "wb")
	if not f then
		main:OpenMessagePopup(L("Update"), L("The installation could not be prepared (Update folder not writable)."))
		return false
	end
	f:write(self:BatchInhalt())
	f:close()
	f = io.open(vbsPfad, "wb")
	if not f then
		main:OpenMessagePopup(L("Update"), L("The installation could not be prepared (Update folder not writable)."))
		return false
	end
	f:write(self:VbsInhalt(cmdPfad))
	f:close()
	self.letztePruefung = os.time()
	SpawnProcess(vbsPfad, "")
	Exit()
	return true
end

-- Wird bei jedem Frame von main:OnFrame aufgerufen
function up:Tick()
	if not launch or not launch.buildschmiede then
		return
	end
	if self.zustand == "laedt" and launch.updateProgress then
		self.fortschritt = tostring(launch.updateProgress)
	end
	if not self.gestartet then
		if GetTime() < self.START_WARTEN then
			return
		end
		self.gestartet = true
		local jetzt = os.time()
		if self:LokaleVersion() ~= "?" and jetzt - self.letztePruefung >= self.ABSTAND and jetzt >= self.verspaetung then
			self:Prufen(false)
		end
		return
	end
	if self.melden and not (main.popups and main.popups[1]) then
		self:UpdatePopup()
	end
end

-- Knopf im Startfenster (statt PoB-Update-Knopf)
function up:KnopfAktion()
	if self.neues then
		self:UpdatePopup()
	else
		self:Prufen(true)
	end
end

-- Settings.xml
function up:Vormerken(node)
	if node and node.attrib then
		if node.attrib.letztePruefung then
			self.letztePruefung = tonumber(node.attrib.letztePruefung) or 0
		end
		if node.attrib.verspaetung then
			self.verspaetung = tonumber(node.attrib.verspaetung) or 0
		end
	end
end

function up:Speicherdaten()
	return { elem = "Updater", attrib = {
		letztePruefung = tostring(math.floor(self.letztePruefung)),
		verspaetung = tostring(math.floor(self.verspaetung)),
	} }
end

return up
