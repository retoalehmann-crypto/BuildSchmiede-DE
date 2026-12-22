-- Path of Building
--
-- Module: BuildImport (BuildSchmiede DE)
-- Gemeinsamer Import-Dialog fuer Build-Code oder Link (pobb.in, poe.ninja,
-- maxroll, ...) mit deutschen Statustexten.
--
-- Verwendung:
--   buildImport.Dialog({
--       titel = L("Import build"),
--       okText = L("Import"),
--       onImport = function(code, xmlText) ... end,
--   })
--
-- Die Websiteliste und der Download stammen aus Modules/BuildSiteTools.lua.
--
local s_format = string.format

local bi = { }

function bi.Bereinige(text)
	return (text or ""):gsub("^[%s?]+", ""):gsub("[%s?]+$", "")
end

-- Liefert eine Website-Angabe, wenn der Text ein Link ist
function bi.Seite(text)
	local urlText = bi.Bereinige(text)
	if buildSites and buildSites.websiteList then
		for j = 1, #buildSites.websiteList do
			if urlText:match(buildSites.websiteList[j].matchURL) then
				return buildSites.websiteList[j], j, urlText
			end
		end
	end
	return nil
end

-- Entpackt einen PoB-Code (base64 + zlib). Liefert XML-Text oder nil.
function bi.XMLausCode(code)
	if not code or #code == 0 then
		return nil
	end
	local xmlText = Inflate(common.base64.decode(code:gsub("-", "+"):gsub("_", "/")))
	if xmlText and xmlText:find("<PathOfBuilding", 1, true) then
		return xmlText
	end
	return nil
end

-- Klassenname und Stufe aus dem Build-Abschnitt: "Guardian 86"
function bi.BuildName(xmlText)
	local klasse = xmlText and (xmlText:match('<Build[^>]*ascendClassName="([^"]+)"')
		or xmlText:match('<Build[^>]*className="([^"]+)"'))
	local stufe = xmlText and xmlText:match('<Build[^>]*level="(%d+)"')
	if klasse then
		klasse = klasse:gsub('[\\/:*?"<>|%%]', ""):sub(1, 60)
		return stufe and (klasse .. " " .. stufe) or klasse
	end
	return L("Imported build")
end

-- Freier Dateiname ohne Endung: "Guardian 86", bei Belegung "Guardian 86 (2)" ...
function bi.FreierName(ordner, basis)
	local name, nr = basis, 1
	while io.open(ordner .. name .. ".xml", "r") do
		nr = nr + 1
		name = s_format("%s (%d)", basis, nr)
	end
	return name
end

-- Statustext zu einer Eingabe (nil = leer)
function bi.Status(text)
	local t = bi.Bereinige(text)
	if t == "" then
		return "", false, nil
	end
	local seite, _, urlText = bi.Seite(text)
	if seite then
		return colorCodes.POSITIVE .. s_format(L("Link detected: %s"), seite.label), true, seite
	end
	if bi.XMLausCode(t) then
		return colorCodes.POSITIVE .. L("Build code detected"), true, nil
	end
	return colorCodes.NEGATIVE .. L("Invalid input - paste a build code or a link"), false, nil
end

	-- Statustext im Dialog aktualisieren
	function bi.Aktualisiere(k, buf)
	local text, ok, seite = bi.Status(buf)
	k.statusText = text
	k.ok.enabled = ok
	k.seite = seite
	end

	-- Popup "Build importieren"
	-- opts.titel, opts.okText, opts.onImport(code, xmlText)
	-- opts.importiere ersetzt den Ablauf beim Klick (fuer Tests)
	function bi.Dialog(opts)
	opts = opts or { }
	local k = { statusText = "" }
	local einbau = opts.importiere or bi.Importiere

	k.label = new("LabelControl"):LabelControl(nil, {0, 18, 0, 16}, L("^7Paste a build code or a link to a build (e.g. pobb.in):"))
	k.eingabe = new("EditControl"):EditControl(nil, {0, 40, 420, 20}, "", nil, nil, nil, function(buf)
	bi.Aktualisiere(k, buf)
	end, nil, nil, true)
	k.status = new("LabelControl"):LabelControl(nil, {0, 64, 0, 16}, "")
	k.status.label = function()
	return k.statusText
	end
	k.ok = new("ButtonControl"):ButtonControl(nil, {-45, 92, 120, 20}, opts.okText or L("Import"), function()
	einbau(opts, k)
	end)
	k.ok.enabled = false
	k.cancel = new("ButtonControl"):ButtonControl(nil, {45, 92, 80, 20}, L("Cancel"), function()
	main:ClosePopup()
	end)
	k.eingabe.enterFunc = function()
	einbau(opts, k)
	end
	bi.Aktualisiere(k, "")
	bi.letztesDialog = k
	-- nur die Bedienelemente uebergeben; k enthaelt zusaetzlich Zustand
	-- (statusText, seite), der kein Control ist
	main:OpenPopup(460, 124, opts.titel or L("Import build"), {
		label = k.label,
		eingabe = k.eingabe,
		status = k.status,
		ok = k.ok,
		cancel = k.cancel,
	}, "ok", "eingabe")
	return k
	end

function bi.setzeStatus(k, text)
k.statusText = text
k.ok.enabled = false
end

-- Standardablauf: Code direkt importieren, Link erst herunterladen
function bi.Importiere(opts, k)
	local buf = bi.Bereinige(k.eingabe.buf)
	local seite = bi.Seite(buf)
	if seite then
		bi.setzeStatus(k, s_format(L("^7Downloading from %s ..."), seite.label))
		buildSites.DownloadBuild(buf, seite, function(erfolg, daten)
			if not erfolg then
				bi.setzeStatus(k, colorCodes.NEGATIVE .. s_format(L("Download failed: %s"), tostring(daten)))
				return
			end
			local xmlText = bi.XMLausCode(daten)
			if not xmlText then
				bi.setzeStatus(k, colorCodes.NEGATIVE .. L("Invalid input - paste a build code or a link"))
				return
			end
			main:ClosePopup()
			opts.onImport(daten, xmlText)
		end)
		return
	end
	local xmlText = bi.XMLausCode(buf)
	if not xmlText then
		bi.setzeStatus(k, colorCodes.NEGATIVE .. L("Invalid input - paste a build code or a link"))
		return
	end
	main:ClosePopup()
	opts.onImport(buf, xmlText)
end

return bi
