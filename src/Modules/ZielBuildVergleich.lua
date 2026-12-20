-- Path of Building
--
-- Module: Ziel-Build-Vergleich (BuildSchmiede DE, Issue #14)
-- Laedt einen Ziel-Build aus Build-Code oder Link (poe.ninja, pobb.in,
-- pob.codes, maxroll) und vergleicht ihn mit dem aktuellen Build.
-- Schwerpunkt ist der Fertigkeitenbaum: fehlende und ueberzaehlige Knoten
-- mit Punktekosten. Dazu Gemmen und Kennwerte.
--
-- Der Ziel-Build wird als CompareEntry geladen und danach nur gelesen.
local t_insert = table.insert
local t_remove = table.remove
local m_max = math.max

local zielBuild = { }

local maxKnotenDistanz = 999

local function schneide(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Build-Code (z. B. "pob:eNq...", auch mit "https://pobb.in/eNq..." am Ende) ?
function zielBuild.IstCode(text)
	text = schneide(text)
	text = text:gsub("^pob:", ""):gsub("^https?://%S+/", "")
	return #text >= 30 and text:match("^[-_%w%=]+$") ~= nil
end

function zielBuild.Dekodiere(text)
	local code = schneide(text):gsub("^pob:", ""):gsub("^https?://%S+/", "")
	code = code:gsub("-", "+"):gsub("_", "/")
	while #code % 4 ~= 0 do
		code = code .. "="
	end
	local ok, xmlText = pcall(Inflate, common.base64.decode(code))
	if ok then
		return xmlText
	end
	return nil
end

-- Build-XML in einen Build-Code umwandeln (Format wie in Build.lua)
function zielBuild.AlsCode(xmlText)
	return common.base64.encode(Deflate(xmlText)):gsub("+", "-"):gsub("/", "_")
end

local function findeSeite(text)
	for _, info in ipairs(buildSites.websiteList) do
		if text:match(info.matchURL) then
			return info
		end
	end
	return nil
end

-- text: Build-Code oder Link. callback(erfolg, xmlTextOderFehlertext)
function zielBuild.Laden(text, callback)
	text = schneide(text)
	if text == "" then
		callback(false, L("Enter a build code or a link."))
		return
	end
	if zielBuild.IstCode(text) then
		local xmlText = zielBuild.Dekodiere(text)
		if xmlText then
			callback(true, xmlText)
		else
			callback(false, L("The build code could not be read."))
		end
		return
	end
	-- pob://poeninja/... in eine Webadresse umwandeln
	local webLink = buildSites.ParseImportLinkFromURI(text) or text
	local info = findeSeite(webLink)
	if not info then
		callback(false, L("This link is not supported yet. Supported are build codes and links from poe.ninja, pobb.in, pob.codes, Maxroll and similar sites."))
		return
	end
	buildSites.DownloadBuild(webLink, info, function(ok, body, url)
		if not ok then
			callback(false, L("The target build could not be downloaded: %s", body or url or ""))
			return
		end
		local code = schneide(body):gsub("%s", "")
		local xmlText = zielBuild.IstCode(code) and zielBuild.Dekodiere(code) or nil
		if not xmlText then
			callback(false, L("The page did not provide a valid build code."))
			return
		end
		callback(true, xmlText)
	end)
end

-- Kuerzeste Wege ab einer Startmenge (Kosten 0) ueber erlaubte Knoten
-- (Kosten 1 je Schritt). Liefert dist[id] nur fuer erlaubte Knoten.
-- Laeuft nur ueber den belegten Teil des Baums, also schnell genug.
local function pfadkosten(nodes, start, erlaubt)
	local dist = { }
	local offen = { }
	for id in pairs(start) do
		dist[id] = 0
		t_insert(offen, id)
	end
	while #offen > 0 do
		-- einfache Prioritaetsschlange (Listen klein genug)
		local bestIdx, best = 1, dist[offen[1]]
		for i = 2, #offen do
			if dist[offen[i]] < best then
				bestIdx, best = i, dist[offen[i]]
			end
		end
		local id = t_remove(offen, bestIdx)
		local node = nodes[id]
		for _, nb in ipairs(node and node.linkedId or { }) do
			local d = best + 1
			if nodes[nb] and erlaubt(nb) and d < (dist[nb] or maxKnotenDistanz) then
				if not dist[nb] then
					t_insert(offen, nb)
				end
				dist[nb] = d
			end
		end
	end
	return dist
end

-- Kosten eines Knotens ausserhalb des Laufgraphen: 1 Schritt ab dem
-- naechsten erlaubten Nachbarn.
local function kostenDaneben(dist, nodes, id)
	local best = maxKnotenDistanz
	for _, nb in ipairs(nodes[id] and nodes[id].linkedId or { }) do
		if dist[nb] and dist[nb] < best then
			best = dist[nb]
		end
	end
	if best >= maxKnotenDistanz then
		-- kein Anschluss an die gemeinsame Basis (z. B. ganz anderer Build)
		return nil
	end
	return best + 1
end

local function knotenName(spec, id)
	local node = spec.nodes[id]
	return node and (node.dn or id) or id
end

local function knotenArt(spec, id)
	local node = spec.nodes[id]
	if not node then
		return ""
	end
	local art
	if node.isJewelSocket then
		art = L("Jewel Socket")
	elseif node.type == "Keystone" then
		art = L("Keystone")
	elseif node.type == "Notable" then
		art = L("Notable")
	elseif node.isMastery then
		art = L("Mastery")
	elseif node.type == "Normal" then
		art = L("Small Passive")
	else
		return ""
	end
	if node.ascendancyName then
		art = art .. ", " .. L("Ascendancy")
	end
	return art
end

local function sortiereNachKosten(liste)
	table.sort(liste, function(a, b)
		if a.kosten ~= b.kosten then
			if not a.kosten then
				return false
			elseif not b.kosten then
				return true
			end
			return a.kosten < b.kosten
		end
		return a.name < b.name
	end)
	return liste
end

-- Fertigkeitenbaum vergleichen. Liefert fehlend, ueberzaehlig (sortiert nach
-- Kosten), anzahlZiel, anzahlEigen und einen Hinweis bei abweichender Version.
function zielBuild.BaumVergleich(eigenSpec, zielSpec)
	local ergebnis = { fehlend = { }, ueberzaehlig = { }, anzahlZiel = 0, anzahlEigen = 0, hinweis = nil }
	if not eigenSpec or not zielSpec then
		ergebnis.hinweis = L("No passive tree loaded.")
		return ergebnis
	end
	local eigen = { }
	for id, node in pairs(eigenSpec.nodes) do
		if node.alloc then
			if zielSpec.nodes[id] then
				eigen[id] = true
			else
				ergebnis.hinweis = ergebnis.hinweis or L("Your build and the target build use different tree versions. Nodes that exist in only one of the trees are skipped.")
			end
		end
	end
	local ziel = { }
	for id, node in pairs(zielSpec.nodes) do
		if node.alloc then
			ziel[id] = true
			if eigenSpec.nodes[id] then
				ergebnis.anzahlZiel = ergebnis.anzahlZiel + 1
			else
				ergebnis.hinweis = ergebnis.hinweis or L("The target build uses a different tree version. Nodes that do not exist in your tree are skipped.")
			end
		end
	end
	for id in pairs(eigen) do
		ergebnis.anzahlEigen = ergebnis.anzahlEigen + 1
	end
	-- fehlend: Ziel belegt, eigen nicht; Kosten = Pfad ab gemeinsam belegten Knoten
	local gemeinsam = { }
	for id in pairs(eigen) do
		if ziel[id] then
			gemeinsam[id] = true
		end
	end
	local dist = pfadkosten(zielSpec.nodes, gemeinsam, function(nb) return ziel[nb] end)
	for id in pairs(ziel) do
		if not eigen[id] and zielSpec.nodes[id] then
			t_insert(ergebnis.fehlend, { id = id, name = knotenName(zielSpec, id), art = knotenArt(zielSpec, id), kosten = kostenDaneben(dist, zielSpec.nodes, id) })
		end
	end
	sortiereNachKosten(ergebnis.fehlend)
	-- ueberzaehlig: eigen belegt, Ziel nicht; Kosten des Blocks ab gemeinsamer Basis
	local nurEigene = function(nb)
		return eigen[nb] and not ziel[nb]
	end
	local distEigen = pfadkosten(eigenSpec.nodes, gemeinsam, nurEigene)
	for id in pairs(eigen) do
		if not ziel[id] then
			t_insert(ergebnis.ueberzaehlig, { id = id, name = knotenName(eigenSpec, id), art = knotenArt(eigenSpec, id), kosten = kostenDaneben(distEigen, eigenSpec.nodes, id) })
		end
	end
	sortiereNachKosten(ergebnis.ueberzaehlig)
	return ergebnis
end

-- PoB setzt gem.name beim Laden nicht, der Name steht in den Gem-Daten (gemData.name)
local function gemName(gem)
	return gem.name or (gem.gemData and gem.gemData.name)
end
zielBuild.GemName = gemName

-- Rueckgabe: Zuordnung Name -> { Stufe, Qualitaet } und Anzahl PoB-unbekannter Gemmen
local function gemListe(skillsTab)
	local liste, unbekannt = { }, 0
	if not skillsTab or not skillsTab.socketGroupList then
		return liste, unbekannt
	end
	for _, gruppe in ipairs(skillsTab.socketGroupList) do
		for _, gem in ipairs(gruppe.gemList) do
			local name = gemName(gem)
			-- Gemmen ohne Namen sind noch nicht zugeordnet (z. B. aeltere Daten)
			if gem.enabled and name then
				local eintrag = liste[name] or { name = name, zielStufe = 0, zielQualitaet = 0 }
				eintrag.zielStufe = m_max(eintrag.zielStufe, gem.level or 0)
				eintrag.zielQualitaet = m_max(eintrag.zielQualitaet, gem.quality or 0)
				liste[name] = eintrag
			elseif gem.enabled and not name then
				-- PoB kennt die Gemme nicht (z. B. Gemmen einer neuen Liga)
				unbekannt = unbekannt + 1
			end
		end
	end
	return liste, unbekannt
end

-- Gemmen: Ziel-Gemme, die fehlen oder niedrigere Stufe/Qualität haben.
-- Rueckgabe: Liste der Abweichungen, Infotabelle mit Zaehlern PoB-unbekannter Gemmen
-- (Zaehler nicht in die Liste legen, sonst stimmt der #-Operator nicht mehr)
function zielBuild.GemmenVergleich(eigenSkills, zielSkills)
	local ergebnis = { }
	local eigenGemmen, eigenUnbekannt = gemListe(eigenSkills)
	local zielGemmen, zielUnbekannt = gemListe(zielSkills)
	local info = { unbekanntEigen = eigenUnbekannt, unbekanntZiel = zielUnbekannt }
	for _, ziel in pairs(zielGemmen) do
		local eigen = eigenGemmen[ziel.name]
		local status
		if not eigen then
			status = "fehlt"
		elseif eigen.zielStufe < ziel.zielStufe or eigen.zielQualitaet < ziel.zielQualitaet then
			status = "abweichung"
		end
		if status then
			t_insert(ergebnis, {
				name = ziel.name, status = status,
				stufeZiel = ziel.zielStufe, qualitaetZiel = ziel.zielQualitaet,
				stufeEigen = eigen and eigen.zielStufe or 0, qualitaetEigen = eigen and eigen.zielQualitaet or 0,
			})
		end
	end
	table.sort(ergebnis, function(a, b)
		if a.status ~= b.status then
			return a.status == "fehlt"
		end
		return a.name < b.name
	end)
	return ergebnis, info
end

-- Kennwerte nebeneinander
function zielBuild.Kennwerte(output)
	output = output or { }
	return {
		{ name = L("Life"), wert = output.Life },
		{ name = L("Energy Shield"), wert = output.EnergyShield },
		{ name = L("Mana"), wert = output.Mana },
		{ name = L("Total DPS"), wert = output.FullDPS or output.CombinedDPS },
	}
end

-- Hinweis, wenn ohne Hauptfertigkeit kein DPS verglichen werden kann (sonst nil)
function zielBuild.DpsHinweis(eigenDps, zielDps)
	if (zielDps or 0) <= 0 then
		return L("^x7FB0E0No main skill selected in the target build: DPS is not compared.")
	elseif (eigenDps or 0) <= 0 then
		return L("^x7FB0E0No main skill selected in your build: right-click a skill group in the Skills tab.")
	end
end

return zielBuild
