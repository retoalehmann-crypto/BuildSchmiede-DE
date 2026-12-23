-- Path of Building
--
-- Module: NaechsteSchritte (BuildSchmiede DE 0.3.7)
-- Karte "Naechste Schritte" unter den Kennwerten der einfachen Ansicht.
-- Prueft die wichtigsten Werte und gibt kurze Hinweise:
--   rot    Elementarwiderstaende unter dem eigenen Maximum,
--          zu wenig Leben fuer die Stufe, keine Hauptfertigkeit (kein Schaden)
--   orange Chaos-Widerstand im Minus, Leben unter dem Richtwert
--   gruen  alles in Ordnung
-- Die Werte stammen aus der normalen PoB-Berechnung (calcsTab.mainOutput).
--
-- Sichtbarkeit: der EinfachModus setzt kasten.IsShown().

local ipairs = ipairs
local s_format = string.format
local m_max = math.max
local m_floor = math.floor

local hub = require("Modules.StartHub")

local ns = { }

ns.TITEL_HOEHE = 26 -- Titel + Abstand
ns.ZEILEN_HOEHE = 20 -- je Hinweis
ns.ZIEL_LEBEN_PRO_STUFE = 45 -- Richtwert ca. 45 Leben je Stufe (Stufe 90 -> 4.050)
ns.MINDEST_LEBEN_PRO_STUFE = 30 -- darunter rot
ns.MINDEST_STUFE = 20 -- darunter keine Lebensbewertung (Levelphase)

local function prozent(v)
	return s_format("%d%%", m_floor((v or 0) + 0.5))
end
ns.prozent = prozent

-- Liste der Hinweise: { status = "rot"|"orange"|"gruen"|"textSchwach", text = ..., wert = optional }
function ns.hinweise(output, level)
	level = level or 0
	if not output then
		return { { status = "textSchwach", text = L("Load a build to get suggestions") } }
	end
	local h = { }
	local schaden = output.CombinedDPS
	if not schaden or schaden <= 0 then
		schaden = (output.TotalDPS or 0) + (output.TotalDotDPS or 0)
	end
	if schaden <= 0 then
		h[#h + 1] = { status = "rot", text = L("Choose a main skill to deal damage") }
	end
	local fehlt = 0
	for _, e in ipairs({ "Fire", "Cold", "Lightning" }) do
		fehlt = m_max(fehlt, output["Missing" .. e .. "Resist"] or 0)
	end
	if fehlt > 0 then
		h[#h + 1] = { status = "rot", text = L("Elemental resistances"), wert = "-" .. prozent(fehlt) }
	end
	local chaos = output.ChaosResist or 0
	if chaos < 0 then
		h[#h + 1] = { status = "orange", text = L("Chaos resistance"), wert = prozent(chaos) }
	end
	local leben = output.Life or 0
	if level >= ns.MINDEST_STUFE and leben > 0 then
		local ziel = ns.ZIEL_LEBEN_PRO_STUFE * level
		local mindest = ns.MINDEST_LEBEN_PRO_STUFE * level
		local anzeige = hub.zahl(leben) .. " / " .. hub.zahl(ziel)
		if leben < mindest then
			h[#h + 1] = { status = "rot", text = L("Life is too low"), wert = anzeige }
		elseif leben < ziel then
			h[#h + 1] = { status = "orange", text = L("More life recommended"), wert = anzeige }
		end
	end
	if #h == 0 then
		h[1] = { status = "gruen", text = L("Everything looks good") }
	end
	return h
end

function ns.hoeheAus(anzahl)
	return ns.TITEL_HOEHE + m_max(1, anzahl) * ns.ZEILEN_HOEHE + 8
end

ns.STATUSFARBE = { rot = "rot", orange = "orange", gruen = "gruen", textSchwach = "textSchwach" }

local NaechsteSchritteClass = newClass("NaechsteSchritteControl", "Control", "TooltipHost")

function NaechsteSchritteClass:NaechsteSchritteControl(anchor, rect, bm)
	self:Control(anchor, rect)
	self:TooltipHost()
	self.bm = bm
	self.tooltipText = L("Tips based on the most important values of your build")
	self.height = function(control)
		return ns.hoeheAus(#ns.hinweise(control:Ausgabe(), control:Level()))
	end
	return self
end

function NaechsteSchritteClass:Ausgabe()
	local build = self.bm
	return build and build.calcsTab and build.calcsTab.mainOutput or nil
end

function NaechsteSchritteClass:Level()
	local build = self.bm
	return build and build.characterLevel or 0
end

function NaechsteSchritteClass:Draw(viewPort)
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	-- Hintergrund und goldene Oberkante wie der Kennwerte-Kasten
	design.SetzeGrau(0.08)
	DrawImage(nil, x, y, width, height)
	SetDrawColor(0.78, 0.64, 0.36)
	DrawImage(nil, x, y, width, 3)
	design.SetzeGrau(1)
	DrawString(x + 8, y + 8, "LEFT", 14, "VAR", L("^7Next steps"))
	local yy = y + ns.TITEL_HOEHE
	for _, z in ipairs(ns.hinweise(self:Ausgabe(), self:Level())) do
		local farbe = ns.STATUSFARBE[z.status] or "textSchwach"
		-- Statuspunkt als kleine Raute (Symbol der Navigationsleiste, einfache Form)
		local sx, sy = x + 10, yy + 8
		design.Flaeche(farbe, sx + 3, sy, 1, 1)
		design.Flaeche(farbe, sx + 2, sy + 1, 3, 1)
		design.Flaeche(farbe, sx + 1, sy + 2, 5, 1)
		design.Flaeche(farbe, sx + 2, sy + 3, 3, 1)
		design.Flaeche(farbe, sx + 3, sy + 4, 1, 1)
		design.SetzeGrau(1)
		DrawString(x + 22, yy, "LEFT", 12, "VAR", "^7" .. z.text)
		if z.wert then
			design.Setze(farbe)
			DrawString(x + width - 8, yy, "RIGHT_X", 12, "VAR", z.wert)
		end
		yy = yy + ns.ZEILEN_HOEHE
	end
	if self:IsShown() and self:IsMouseInBounds() then
		SetDrawLayer(nil, 100)
		self:DrawTooltip(x, y, width, height, viewPort)
		SetDrawLayer(nil, 0)
	end
end

ns.Control = NaechsteSchritteClass

function ns.kasten(anchor, rect, bm)
	return new("NaechsteSchritteControl"):NaechsteSchritteControl(anchor, rect, bm)
end

return ns
