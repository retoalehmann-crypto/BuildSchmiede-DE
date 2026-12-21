-- Path of Building
--
-- Module: GggProfil (BuildSchmiede DE, 0.3.0 Punkt 3)
--
-- Echte Charakterdaten ueber die offizielle GGG-Webseite:
--   * Charakterliste:  character-window/get-characters?accountName=...
--   * Items/Skills:    character-window/get-items?accountName=...&character=...
--   * Fertigkeitsbaum: character-window/get-passive-skills?accountName=...&character=...
--   * Ligen:           api.pathofexile.com/leagues?realm=pc&type=main (offene API)
--
-- GGG-Nutzungsregeln: eigene User-Agent-Angabe mit Kontakt, hoechstens eine
-- Abfrage je Konto und Art im Mindestabstand, Antworten werden zwischen-
-- gespeichert (Startfenster, Ligen 60 Minuten). Es werden keine Spiel-
-- dateien gelesen; alles stammt aus der oeffentlichen Webseite.
--
-- Fuer Tests laesst sich der HTTP-Aufruf ersetzen:
--   gggProfil.abfrage = function(url, callback) callback(body, errMsg) end

local dkjson = require("dkjson")
local t_insert = table.insert

local gggProfil = { }

gggProfil.KONTAKT = "buildschmiede-de@users.noreply.github.com"
gggProfil.HOST = "https://www.pathofexile.com/"
gggProfil.REALM = "pc"
gggProfil.MINDESTABSTAND = 20 -- Sekunden je Konto und Abfrageart
gggProfil.LIGEN_GUELTIG = 3600

gggProfil.ligen = nil
gggProfil.ligenZeit = 0
gggProfil.charaktere = nil    -- Liste {name, level, class, league}
gggProfil.charakterKonto = nil
gggProfil.charakterZeit = 0
gggProfil.quelle = nil        -- zuletzt importierter Charakter
gggProfil.anstehenderImport = nil
gggProfil.status = ""
gggProfil.fehler = nil
gggProfil.jetzt = os.time

function gggProfil:userAgent()
	return string.format("BuildSchmiedeDE/%s (Kontakt: %s) PathOfBuilding/%s",
		tostring(launch and launch.buildschmiedeVersion or "0.3"),
		self.KONTAKT,
		tostring(launch and launch.versionNumber or "2.69.0"))
end

-- Standard-HTTP-Aufruf ueber PoB (asynchron, lcurl im Sub-Skript)
function gggProfil:abfragen(url, callback)
	if self.abfrage then
		return self.abfrage(url, callback)
	end
	launch:DownloadPage(url, function(response, errMsg)
		callback(response and response.body, errMsg)
	end, { userAgent = self:userAgent() })
end

function gggProfil:dekodiere(text)
	-- wie PoB (ProcessSiteJSON): Array-Metatabelle, damit #liste funktioniert
	local ok, daten, _, errMsg = pcall(dkjson.decode, text, 1, dkjson.null)
	if ok and not errMsg then
		return daten
	end
	return nil
end

function gggProfil:fehlerText(errMsg, art)
	if errMsg == "Response code: 401" or errMsg == "Response code: 403" then
		return L("^xAF6025Profile is private or does not exist.")
	end
	if errMsg == "Response code: 404" then
		return L("^xAF6025Account or character not found.")
	end
	if errMsg == "Response code: 429" then
		return L("^xAF6025Too many requests. Please wait a few minutes.")
	end
	if art then
		return L("^xAF6025Error retrieving %s, try again", art) .. " (" .. tostring(errMsg):gsub("\n", " ") .. ")"
	end
	return L("^xAF6025Error retrieving character data, try again") .. " (" .. tostring(errMsg):gsub("\n", " ") .. ")"
end

-- Ligen der aktuellen Liga-Serie (offene API, ohne Login)
function gggProfil:Ligen(callback)
	local jetzt = self.jetzt()
	if self.ligen and (jetzt - self.ligenZeit) < self.LIGEN_GUELTIG then
		callback(self.ligen)
		return
	end
	self:abfragen("https://api.pathofexile.com/leagues?realm=pc&type=main", function(body, errMsg)
		local daten = not errMsg and self:dekodiere(body)
		if type(daten) ~= "table" or type(daten.result) ~= "table" then
			-- ohne Ligaliste geht es weiter, nur ohne Kennzeichnung
			callback(self.ligen)
			return
		end
		local ligen = { }
		for _, liga in ipairs(daten.result) do
			local regel = liga.rules and liga.rules[1] and liga.rules[1].id or "League"
			t_insert(ligen, {
				name = liga.name or liga.id,
				standard = regel == "Standard",
				variante = liga.name and (liga.name:find("SSF") or liga.name:find("Ruthless") or liga.name:find("Hardcore")) and true or false,
			})
		end
		-- aktuelle Challenge-Liga: erste Nicht-Standard-Liga ohne Variante
		for _, liga in ipairs(ligen) do
			if not liga.standard and not liga.variante then
				gggProfil.hauptliga = liga.name
				break
			end
		end
		for _, liga in ipairs(ligen) do
			if liga.standard and not liga.variante then
				gggProfil.standardliga = liga.name
			end
		end
		self.ligen = ligen
		self.ligenZeit = jetzt
		callback(ligen)
	end)
end

-- Kennzeichnung einer Liga: "aktuell", "standard" oder nil
function gggProfil:LigaArt(liga)
	if not liga then
		return nil
	end
	if self.hauptliga and liga == self.hauptliga then
		return "aktuell"
	end
	if liga == "Standard" or (self.standardliga and liga == self.standardliga) then
		return "standard"
	end
	if not self.hauptliga then
		-- ohne Ligaliste: heuristisch wie PoB (FindMatchingStandardLeague)
		if liga == "Standard" then
			return "standard"
		end
	end
	return nil
end

-- Charakterliste des Kontos (mit 20-Sekunden-Sperre und Zwischenspeicher)
function gggProfil:Charaktere(accountName, callback, erzwingen)
	accountName = (accountName or ""):gsub("%s+", "")
	if accountName == "" then
		callback(nil, L("^xAF6025Please enter your account name."))
		return
	end
	local jetzt = self.jetzt()
	if not erzwingen and self.charaktere and self.charakterKonto == accountName
		and (jetzt - self.charakterZeit) < self.MINDESTABSTAND then
		callback(self.charaktere)
		return
	end
	self:Ligen(function()
		self:abfragen(self.HOST .. "character-window/get-characters?accountName=" .. urlEncode(accountName) .. "&realm=" .. self.REALM,
			function(body, errMsg)
				if errMsg then
					callback(nil, self:fehlerText(errMsg))
					return
				end
				local liste = self:dekodiere(body)
					if type(liste) ~= "table" then
						callback(nil, L("^xAF6025Error processing character list, try again later"))
						return
					end
					if liste.error then
						-- GGG liefert Fehler als {"error":{"code":..,"message":".."}}
						local meldung = type(liste.error) == "table" and liste.error.message or liste.error
						callback(nil, L("^xAF6025Error retrieving %s, try again", L("character list")) .. " (" .. tostring(meldung):gsub("\n", " ") .. ")")
						return
					end
					if #liste == 0 then
					callback(nil, L("^xAF6025The account has no characters to import."))
					return
				end
				-- GGG liefert den Kontonamen in echter Schreibweise im Profil;
				-- hier reicht die eingegebene Form fuer Anzeige und URL.
				local charaktere = { }
				for _, c in ipairs(liste) do
					t_insert(charaktere, {
						name = c.name,
						level = c.level,
						class = c.classId or c.class or "",
						league = c.league,
					})
				end
				gggProfil.charaktere = charaktere
				gggProfil.charakterKonto = accountName
				gggProfil.charakterZeit = jetzt
				callback(charaktere)
			end)
	end)
end

-- Charaktere nach Liga gruppiert: { {liga=, art=, charaktere={...}}, ... }
-- Reihenfolge: aktuelle Liga, Standard, uebrige nach Name.
function gggProfil:Gruppiert(charaktere)
	local gruppen, index = { }, { }
	for _, c in ipairs(charaktere or { }) do
		local liga = c.league or "?"
		if not index[liga] then
			index[liga] = { liga = liga, art = self:LigaArt(liga), charaktere = { } }
			t_insert(gruppen, index[liga])
		end
		t_insert(index[liga].charaktere, c)
	end
	local rang = function(g)
		if g.art == "aktuell" then
			return 1
		elseif g.art == "standard" then
			return 2
		end
		return 3
	end
	table.sort(gruppen, function(a, b)
		if rang(a) ~= rang(b) then
			return rang(a) < rang(b)
		end
		return a.liga < b.liga
	end)
	for _, g in ipairs(gruppen) do
		table.sort(g.charaktere, function(a, b)
			if (a.level or 0) ~= (b.level or 0) then
				return (a.level or 0) > (b.level or 0)
			end
			return a.name < b.name
		end)
	end
	return gruppen
end

function gggProfil:LigaBeschriftung(gruppe)
	local art = gruppe.art == "aktuell" and L("current league") or (gruppe.art == "standard" and L("Standard") or nil)
	if art then
		return gruppe.liga .. "  ^8(" .. art .. ")"
	end
	return gruppe.liga
end

-- Quelle fuer F8 merken (beim Import im Import-Tab aufgerufen)
function gggProfil:QuelleMerken(accountName, character, league, realmId)
	self.quelle = {
		account = accountName,
		character = character,
		league = league,
		realm = realmId or self.REALM,
	}
	if main then
		main.gggQuelle = self.quelle
	end
end

-- Laedt Items+Skills und den Fertigkeitsbaum des gemerkten Charakters neu
-- (F8 bzw. Klick im Startfenster). quelle ohne Angabe = gemerkte Quelle.
function gggProfil:NeuLaden(quelle, callback)
	quelle = quelle or self.quelle or (main and main.gggQuelle)
	if not quelle or not quelle.account or not quelle.character then
		local text = L("^xAF6025No character imported yet. Please import one first (Import/Export Build).")
		if callback then
			callback(false, text)
		else
			launch:ShowErrMsg(text)
		end
		return
	end
	local buildMode = main and main.modes and main.modes.BUILD
	local importTab = buildMode and buildMode.importTab
	if not importTab or not importTab.build then
		local text = L("^xAF6025Please open a build first.")
		if callback then
			callback(false, text)
		end
		return
	end
	local realm = {
		realmCode = quelle.realm or self.REALM,
		hostName = self.HOST,
	}
	self.status = L("Reloading character %s...", quelle.character)
	local charName = urlEncode(quelle.character)
	local account = urlEncode(quelle.account)
	self:abfragen(self.HOST .. "character-window/get-items?accountName=" .. account .. "&character=" .. charName .. "&realm=" .. realm.realmCode,
		function(body, errMsg)
			if errMsg or body == "false" then
				self.status = ""
				local text = errMsg and self:fehlerText(errMsg) or L("^xAF6025Failed to retrieve character data, try again.")
				if callback then
					callback(false, text)
				else
					launch:ShowErrMsg(text)
				end
				return
			end
			local items = self:dekodiere(body)
			self:abfragen(self.HOST .. "character-window/get-passive-skills?accountName=" .. account .. "&character=" .. charName .. "&realm=" .. realm.realmCode,
				function(body2, errMsg2)
					self.status = ""
					if errMsg2 or body2 == "false" then
						local text = errMsg2 and self:fehlerText(errMsg2) or L("^xAF6025Failed to retrieve character data, try again.")
						if callback then
							callback(false, text)
						else
							launch:ShowErrMsg(text)
						end
						return
					end
					local passives = self:dekodiere(body2)
					local charData = {
						name = quelle.character,
						league = quelle.league,
						equipment = items.items,
						guardian = items.guardian,
						passives = passives,
						jewels = passives.items,
					}
					-- Quest-Entscheidungen fehlen im Konto-Import: Werte behalten
					passives.bandit_choice = passives.bandit_choice or importTab.build.configTab.input.bandit
					passives.pantheon_major = passives.pantheon_major or importTab.build.configTab.input.pantheonMajorGod
					passives.pantheon_minor = passives.pantheon_minor or importTab.build.configTab.input.pantheonMinorGod
					importTab:ImportItemsAndSkills(charData, true, true, false)
					importTab:ImportPassiveTreeAndJewels(charData, true)
					self:QuelleMerken(quelle.account, quelle.character, quelle.league, quelle.realm)
					local text = L("^x50E050Character %s reloaded.", quelle.character)
					if callback then
						callback(true, text)
					else
						launch:ShowErrMsg(text)
					end
				end)
		end)
end

-- Startfenster: Charakter als neuen Build importieren
function gggProfil:StarteImport(charakter, konto)
	if not charakter then
		return
	end
	self.anstehenderImport = {
		account = konto or self.charakterKonto,
		character = charakter.name,
		league = charakter.league,
		realm = self.REALM,
	}
	main:SetMode("BUILD", false, L("Unnamed build"))
end

return gggProfil
