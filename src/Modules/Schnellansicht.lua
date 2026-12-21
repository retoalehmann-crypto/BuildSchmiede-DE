-- Path of Building
--
-- Module: Schnellansicht (BuildSchmiede DE)
-- Kennwerte-Kasten in der Seitenleiste der einfachen Ansicht:
-- Lebensbalken (Leben, Energie-Schild, Mana) und die wichtigsten
-- Kennwerte (Schaden der Hauptfertigkeit, effektive Lebenspunkte).
-- Die Werte stammen aus der normalen PoB-Berechnung (calcsTab.mainOutput).
--
-- Sichtbarkeit: der EinfachModus setzt kasten.IsShown().

local ipairs = ipairs
local s_format = string.format
local m_max = math.max
local m_floor = math.floor
local m_min = math.min

local hub = require("Modules.StartHub")

local sa = { }

-- Farben der Ressourcen (Werte 0..1)
sa.RESSOURCEN = {
	{ stat = "Life", label = L("Life"), farbe = { 0.78, 0.08, 0.08 } },
	{ stat = "EnergyShield", label = L("Energy Shield"), farbe = { 0.45, 0.82, 0.95 } },
	{ stat = "Mana", label = L("Mana"), farbe = { 0.30, 0.36, 0.90 } },
}

sa.TITEL_HOEHE = 26 -- Titel + Abstand
sa.BALKEN_HOEHE = 26 -- je Ressource (Label, Zahl, Balken)
sa.TRENNER = 10
sa.ZEILEN_HOEHE = 20

local function hex(farbe)
	return s_format("^x%02X%02X%02X", m_floor(farbe[1] * 255 + 0.5), m_floor(farbe[2] * 255 + 0.5), m_floor(farbe[3] * 255 + 0.5))
end
sa.hex = hex

-- Ressourcen mit Wert > 0
function sa.ressourcen(output)
	local liste = { }
	for _, r in ipairs(sa.RESSOURCEN) do
		local wert = output and output[r.stat] or 0
		if wert and wert > 0 then
			liste[#liste + 1] = { stat = r.stat, label = r.label, farbe = r.farbe, wert = wert }
		end
	end
	return liste
end

-- Schaden: ab 100 wie im Startfenster, darunter mit einer Nachkommastelle
local function schadenText(v)
	if v >= 100 then
		return hub.zahl(v)
	end
	return (s_format("%.1f", v):gsub("%.", ","))
end
sa.schadenText = schadenText

-- Hauptkennwerte: Schaden (Treffer + Schaden ueber Zeit) und Ueberleben
function sa.kennwerte(output)
	if not output then
		return { }
	end
	local schaden = output.CombinedDPS
	if not schaden or schaden <= 0 then
		schaden = (output.TotalDPS or 0) + (output.TotalDotDPS or 0)
	end
	local zeilen = {
		{ label = L("Damage per second"), text = schadenText(schaden) },
		{ label = L("Effective Hit Pool"), text = hub.zahl(output.TotalEHP) },
	}
	-- kleinster Elementarwiderstand; fehlende Widerstaende zaehlen als 0
	if output.FireResist or output.ColdResist or output.LightningResist then
		local minRes = m_min(output.FireResist or 0, output.ColdResist or 0, output.LightningResist or 0)
		local farbe = minRes >= 0 and colorCodes.POSITIVE or colorCodes.NEGATIVE
		zeilen[#zeilen + 1] = { label = L("Resistances"), text = farbe .. s_format("%+d%%", m_floor(minRes + 0.5)) }
	end
	return zeilen
end

-- Hoehe des Kastens fuer eine Kennwertliste
function sa.hoeheAus(anzahlBalken, anzahlZeilen)
	return sa.TITEL_HOEHE + anzahlBalken * sa.BALKEN_HOEHE + sa.TRENNER + anzahlZeilen * sa.ZEILEN_HOEHE + 8
end

-- Hoehe eines Kastens: sa.hoehe(kasten) oder sa.hoehe(anzahlBalken, anzahlZeilen)
function sa.hoehe(a, b)
	if type(a) == "table" then
		return sa.hoeheAus(#a:Balken(), #a:Zeilen())
	end
	return sa.hoeheAus(a or 0, b or 0)
end

local SchnellansichtClass = newClass("SchnellansichtControl", "Control", "TooltipHost")

function SchnellansichtClass:SchnellansichtControl(anchor, rect, bm)
	self:Control(anchor, rect)
	self:TooltipHost()
	self.bm = bm
	self.tooltipText = L("The most important values of your build. Hover over the bars for details.")
	self.height = function(control)
		return sa.hoehe(control, true)
	end
	return self
end

function SchnellansichtClass:Ausgabe()
	local build = self.bm
	return build and build.calcsTab and build.calcsTab.mainOutput or nil
end

function SchnellansichtClass:Balken()
	return sa.ressourcen(self:Ausgabe())
end

function SchnellansichtClass:Zeilen()
	return sa.kennwerte(self:Ausgabe())
end

function SchnellansichtClass:Draw(viewPort)
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	-- Hintergrund und goldene Oberkante wie die Karte im Startfenster
	SetDrawColor(0.08, 0.08, 0.08)
	DrawImage(nil, x, y, width, height)
	SetDrawColor(0.78, 0.64, 0.36)
	DrawImage(nil, x, y, width, 3)
	SetDrawColor(1, 1, 1)
	DrawString(x + 8, y + 8, "LEFT", 14, "VAR", L("^7Stats at a glance"))

	local innen = width - 16
	local balken = self:Balken()
	local hoeheBalken = m_max(0, (height - sa.TITEL_HOEHE - sa.TRENNER - 8 - #self:Zeilen() * sa.ZEILEN_HOEHE) / m_max(1, #balken))
	local groesster = 0
	for _, r in ipairs(balken) do
		groesster = m_max(groesster, r.wert)
	end
	local yy = y + sa.TITEL_HOEHE
	for _, r in ipairs(balken) do
		SetDrawColor(1, 1, 1)
		DrawString(x + 8, yy, "LEFT", 12, "VAR", hex(r.farbe) .. r.label)
		DrawString(x + width - 8, yy, "RIGHT_X", 12, "VAR", "^7" .. hub.zahl(r.wert))
		SetDrawColor(0.2, 0.2, 0.2)
		DrawImage(nil, x + 8, yy + 15, innen, 7)
		local anteil = groesster > 0 and (r.wert / groesster) or 0
		SetDrawColor(r.farbe[1], r.farbe[2], r.farbe[3])
		DrawImage(nil, x + 8, yy + 15, m_max(2, innen * anteil), 7)
		yy = yy + hoeheBalken
	end
	SetDrawColor(0.5, 0.5, 0.5)
	DrawImage(nil, x + 8, yy + 4, innen, 1)
	yy = yy + sa.TRENNER + 2
	for _, z in ipairs(self:Zeilen()) do
		SetDrawColor(1, 1, 1)
		DrawString(x + 8, yy, "LEFT", 12, "VAR", "^7" .. z.label)
		DrawString(x + width - 8, yy, "RIGHT_X", 12, "VAR", z.text)
		yy = yy + sa.ZEILEN_HOEHE
	end
	if self:IsShown() and self:IsMouseInBounds() then
		SetDrawLayer(nil, 100)
		self:DrawTooltip(x, y, width, height, viewPort)
		SetDrawLayer(nil, 0)
	end
end

sa.Control = SchnellansichtClass

function sa.kasten(anchor, rect, bm)
	return new("SchnellansichtControl"):SchnellansichtControl(anchor, rect, bm)
end

return sa
