-- Path of Building
--
-- Class: Button Control
-- Basic button control.
--
---@class ButtonControl: Control, TooltipHost
local ButtonClass = newClass("ButtonControl", "Control", "TooltipHost")

function ButtonClass:ButtonControl(anchor, rect, label, onClick, onHover, forceTooltip)
	self:Control(anchor, rect)
	self:TooltipHost()
	self.label = label
	self.onClick = onClick
	self.onHover = onHover
	self.forceTooltip = forceTooltip
	return self
end

function ButtonClass:Click()
	if self:IsShown() and self:IsEnabled() then
		self.onClick()
	end
end

function ButtonClass:SetImage(path)
	if path then
		self.image = NewImageHandle()
		self.image:Load(path)
	else
		self.image = nil
	end
end

function ButtonClass:IsMouseOver()
	if not self:IsShown() then
		return false
	end
	return self:IsMouseInBounds()
end

function ButtonClass:Draw(viewPort, noTooltip)
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	local enabled = self:IsEnabled()
	local mOver = self:IsMouseOver()
	local locked = self:GetProperty("locked")
	-- BuildSchmiede DE: Designstudie 2.0 - Knopfzustaende aus Modules/Design.lua
	local aktiv = design and self:GetProperty("aktiv")
	local zustand
	if aktiv and enabled and not mOver and not self.clicked then
		zustand = "aktiv"
	elseif not enabled then
		zustand = "gesperrt"
	elseif self.clicked and mOver then
		zustand = "gedrueckt"
	elseif mOver or locked then
		zustand = "hover"
	else
		zustand = "normal"
	end
	local rahmenFarbe, fuellFarbe, textFarbe, dunklerText
	if design then
		rahmenFarbe, fuellFarbe, textFarbe, dunklerText = design.KnopfFarben(zustand, self:GetProperty("primaer"))
	end
	if rahmenFarbe then
		-- BuildSchmiede DE (0.3.7): moderner Knopf mit Verlauf, Schatten und runden Ecken
		if not design.ModernKnopf(rahmenFarbe, fuellFarbe, x, y, width, height, aktiv or self:GetProperty("navEintrag")) then
			design.Flaeche(rahmenFarbe, x, y, width, height)
			design.Flaeche(fuellFarbe, x + 1, y + 1, width - 2, height - 2)
		end
		if aktiv then
			-- linker Goldkante wie in der Navigationsleiste der Designstudie
			design.Flaeche("gold", x, y + 1, 3, height - 2)
		end
	else
		-- Rueckfallebene (altes Aussehen), falls das Design-Modul fehlt
		if not enabled then
			design.SetzeGrau(0.33)
		elseif mOver or locked then
			design.SetzeGrau(1)
		else
			design.SetzeGrau(0.5)
		end
		DrawImage(nil, x, y, width, height)
		if not enabled then
			design.SetzeGrau(0)
		elseif self.clicked and mOver then
			design.SetzeGrau(0.5)
		elseif mOver or locked then
			design.SetzeGrau(0.33)
		else
			design.SetzeGrau(0)
		end
		DrawImage(nil, x + 1, y + 1, width - 2, height - 2)
	end
	if self.image then
		if enabled then
			design.SetzeGrau(1)
		elseif textFarbe then
			design.Setze(textFarbe)
		else
			design.SetzeGrau(0.33)
		end
		DrawImage(self.image, x + 2, y + 2, width - 4, height - 4)
		if self.clicked and mOver then
			design.SetzeGrau(1, 0.5)
			DrawImage(nil, x + 1, y + 1, width - 2, height - 2)
		end
	end
	if enabled then
		if dunklerText then
			design.Setze("tinte900")
		elseif textFarbe then
			design.Setze(textFarbe)
		else
			design.SetzeGrau(1)
		end
	elseif textFarbe then
		design.Setze(textFarbe)
	else
		design.SetzeGrau(0.33)
	end
	local label = self:GetProperty("label")
	if label == "+" then
		DrawImage(nil, x + width * 0.2, y + height * 0.45, width * 0.6, height * 0.1)
		DrawImage(nil, x + width * 0.45, y + height * 0.2, width * 0.1, height * 0.6)
	elseif label == "-" then
		DrawImage(nil, x + width * 0.2, y + height * 0.45, width * 0.6, height * 0.1)
	elseif label == "x" then
		DrawImageQuad(nil, x + width * 0.2, y + height * 0.3, x + width * 0.3, y + height * 0.2, x + width * 0.8, y + height * 0.7, x + width * 0.7, y + height * 0.8)
		DrawImageQuad(nil, x + width * 0.7, y + height * 0.2, x + width * 0.8, y + height * 0.3, x + width * 0.3, y + height * 0.8, x + width * 0.2, y + height * 0.7)
	elseif design and self:GetProperty("navEintrag") and type(label) == "string" then
		-- BuildSchmiede DE: Eintrag der Navigationsleiste nach Designstudie 2.0
		-- kleine Raute als Symbol (einfache Form, keine Spielgrafik), Text linksbuendig
		local overSize = self.overSizeText or 0
		local textX = x + 26 + (aktiv and 3 or 0)
		local symbolX = x + 15 + (aktiv and 3 or 0)
		local mitteY = y + height / 2
		design.Setze(aktiv and "gold" or (mOver and "goldHell" or "goldDunkel"))
		DrawImageQuad(nil, symbolX, mitteY - 3, symbolX + 3, mitteY, symbolX, mitteY + 3, symbolX - 3, mitteY)
		if enabled then
			if dunklerText then
				design.Setze("tinte900")
			elseif textFarbe then
				design.Setze(textFarbe)
			else
				design.SetzeGrau(1)
			end
		elseif textFarbe then
			design.Setze(textFarbe)
		else
			design.SetzeGrau(0.33)
		end
		if design.KuerzeFarbcode then
			label = design.KuerzeFarbcode(label, width - 34 - (aktiv and 3 or 0), height - 4 + overSize * 2, "VAR")
		end
		DrawString(textX, y + 2 - overSize, "LEFT", height - 4 + overSize * 2, "VAR", label)
	else
		local overSize = self.overSizeText or 0
		DrawString(x + width / 2, y + 2 - overSize, "CENTER_X", height - 4 + overSize * 2, "VAR", label)
	end
	if mOver then
		if not noTooltip or self.forceTooltip then
			SetDrawLayer(nil, 100)
			self:DrawTooltip(x, y, width, height, viewPort)
			SetDrawLayer(nil, 0)
		end
		if self.onHover ~= nil then
			return self.onHover()
		end
	end
end

function ButtonClass:OnKeyDown(key)
	if not self:IsShown() or not self:IsEnabled() then
		return
	end
	if key == "LEFTBUTTON" then
		self.clicked = true
	elseif self.enterFunc then
		self.enterFunc()
	end
	return self
end

function ButtonClass:OnKeyUp(key)
	if not self:IsShown() or not self:IsEnabled() then
		return
	end
	if key == "LEFTBUTTON" and self.clicked then
		self.clicked = false
		if self:IsMouseOver() then
			return self.onClick()
		end
	end
	self.clicked = false
end
