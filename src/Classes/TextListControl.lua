-- Path of Building
--
-- Class: Text List
-- Simple list control for displaying a block of text
--
---@class TextListControl: Control, ControlHost
local TextListClass = newClass("TextListControl", "Control", "ControlHost")

function TextListClass:TextListControl(anchor, rect, columns, list, sectionHeights)
	self:Control(anchor, rect)
	self:ControlHost()
	self.controls.scrollBar = new("ScrollBarControl"):ScrollBarControl({"RIGHT",self,"RIGHT"}, {-1, 0, 18, 0}, 40)
	self.controls.scrollBar.height = function()
		local width, height = self:GetSize()
		return height - 2
	end
	self.columns = columns or { { x = 0, align = "LEFT" } }
	self.list = list or { }
	self.sectionHeights = sectionHeights
	return self
end

function TextListClass:IsMouseOver()
	if not self:IsShown() then
		return
	end
	return self:IsMouseInBounds() or self:GetMouseOverControl()
end

function TextListClass:Draw(viewPort)
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	local scrollBar = self.controls.scrollBar
	local contentHeight = 0
	for _, lineInfo in pairs(self.list) do
		contentHeight = contentHeight + lineInfo.height
	end
	scrollBar:SetContentDimension(contentHeight, height - 4)
	if design then
		design.Setze("linie")
	else
		SetDrawColor(0.66, 0.66, 0.66)
	end
	DrawImage(nil, x, y, width, height)
	if design then
		design.Setze("tinte800")
	else
		SetDrawColor(0.05, 0.05, 0.05)
	end
	DrawImage(nil, x + 1, y + 1, width - 2, height - 2)
	self:DrawControls(viewPort)
	SetViewport(x + 2, y + 2, width - 20, height - 4)
	-- BuildSchmiede DE: Spaltenbreiten (naechste Spalte bzw. Listenrand)
	local spaltenX = {}
	for _, colInfo in pairs(self.columns) do
		table.insert(spaltenX, colInfo.x)
	end
	table.sort(spaltenX)
	local function naechsteSpalte(ab)
		for _, sx in ipairs(spaltenX) do
			if sx > ab + 1 then
				return sx
			end
		end
		return nil
	end
	-- BuildSchmiede DE: Wertzeilen nach Designstudie 2.0 (Property "wertzeilen" = true)
	-- Label links, Wert rechtsbuendig in Zahlen-Schrift, Trennlinie darunter
	if design and self:GetProperty("wertzeilen") then
		local breite = width - 24
		local lineY = -scrollBar.offset
		for _, lineInfo in ipairs(self.list) do
			local groesse = lineInfo.height or 14
			local label, wert = lineInfo[1], lineInfo[2]
			if label and groesse >= 14 then
				local farbe = "text"
				if lineInfo.align == "CENTER_X" then
					-- Hinweiszeile (z. B. Fertigkeitsteil, Quelle)
					design.Setze("textSchwach")
					DrawString(breite / 2, lineY, "CENTER_X", 12, "VAR", design.KuerzeFarbcode(label, breite - 4, 12, "VAR"))
				elseif wert then
					wert = tostring(wert)
					local wertBreite = DrawStringWidth(groesse - 1, "FIXED", wert)
					label = design.KuerzeFarbcode(label, breite - wertBreite - 10, groesse - 1, "VAR")
					design.Setze(farbe)
					DrawString(0, lineY + 1, "LEFT", groesse - 1, "VAR", label)
					design.Setze("text")
					DrawString(breite, lineY, "RIGHT_X", groesse - 1, "FIXED", wert)
				else
					-- Abschnittstitel
					design.Setze("goldHell")
					DrawString(0, lineY + 2, "LEFT", 14, "VAR", label)
				end
				design.Flaeche("linie", 0, lineY + groesse, breite, 1)
			end
			lineY = lineY + groesse
		end
		-- Hover-Zeile wie gehabt bestimmen
		self.hoveredLine = nil
		local cursorX, cursorY = GetCursorPos()
		if cursorX >= x + 2 and cursorX < x + width - 18 and cursorY >= y + 2 and cursorY < y + height - 2 then
			local rowY = y - scrollBar.offset + 2
			for _, lineInfo in ipairs(self.list) do
				if cursorY >= rowY and cursorY < rowY + (lineInfo.height or 14) then
					self.hoveredLine = { line = lineInfo, x = x, y = rowY, width = width }
					break
				end
				rowY = rowY + (lineInfo.height or 14)
			end
		end
		SetViewport()
		return
	end
	for colIndex, colInfo in pairs(self.columns) do
		local lineY = -scrollBar.offset
		for _, lineInfo in ipairs(self.list) do
			if lineInfo[colIndex] then
				local textX = lineInfo.x or colInfo.x
				local align = lineInfo.align or colInfo.align
				local text = lineInfo[colIndex]
				local groesse = lineInfo.height
				local font = lineInfo.font or "VAR"
				-- BuildSchmiede DE: deutsche Texte sind laenger. Laengere Labels in
				-- kleinerer Schrift, notfalls mit "..." kuerzen, damit sie weder den
				-- Wert daneben noch den Listenrand ueberdecken.
				if type(text) == "string" and type(KuerzeAufBreite) == "function" then
					local maxBreite
					if align == "LEFT" then
						local naechste = naechsteSpalte(textX)
						maxBreite = (naechste and (naechste - textX - 4) or (width - 22 - textX))
					elseif align == "RIGHT_X" or align == "CENTER_X" then
						maxBreite = align == "RIGHT_X" and (textX - 2) or (2 * textX - 4)
					end
					if maxBreite and maxBreite > 0 and DrawStringWidth(groesse, font, text) > maxBreite then
						local klein = KuerzeAufBreite(text, maxBreite, groesse, math.max(10, groesse - 2))
						if klein ~= text and DrawStringWidth(groesse - 2, font, klein) <= maxBreite then
							groesse = groesse - 2
						end
						text = klein
						if align == "RIGHT_X" or align == "CENTER_X" then
							local textW = DrawStringWidth(groesse, font, text)
							local links = align == "RIGHT_X" and (textX - textW) or (textX - textW / 2)
							if links < 2 then
								textX, align = 2, "LEFT"
							end
						end
					end
				end
				DrawString(textX, lineY, align, groesse, font, text)
				if lineInfo.underline and lineInfo.underline[colIndex] then
					local width = DrawStringWidth(lineInfo.height, "VAR", StripEscapes(lineInfo[colIndex]))
					-- note: not fully handled. this is currently only used for
					-- the side bar stats
					if align == "RIGHT_X" then
						textX = textX - width
					end
					if design then
						design.Setze("linieHell")
					else
						SetDrawColor(0.5, 0.5, 0.5)
					end
					DrawImage(nil, textX, lineY + lineInfo.height, width, 1)
				end
			end
			lineY = lineY + lineInfo.height
		end
	end
	-- determine which line the user is hovering over
	self.hoveredLine = nil
	local cursorX, cursorY = GetCursorPos()
	if cursorX >= x + 2 and cursorX < x + width - 18 and cursorY >= y + 2 and cursorY < y + height - 2 then
		local rowY = y - scrollBar.offset + 2
		-- suboptimal. should do binary search if this causes performance problems
		for _, lineInfo in ipairs(self.list) do
			if cursorY >= rowY and cursorY < rowY + lineInfo.height then
				self.hoveredLine = { line = lineInfo, x = x, y = rowY, width = width }
				break
			end
			rowY = rowY + lineInfo.height
		end
	end
	SetViewport()
end

function TextListClass:OnKeyDown(key, doubleClick)
	if not self:IsShown() or not self:IsEnabled() then
		return
	end
	if key == "LEFTBUTTON" and self.onClick then
		self.onClick(self.hoveredLine)
	end
	local mOverControl = self:GetMouseOverControl()
	if mOverControl and mOverControl.OnKeyDown then
		return mOverControl:OnKeyDown(key)
	end
end

function TextListClass:OnKeyUp(key)
	if not self:IsShown() or not self:IsEnabled() then
		return
	end
	local scrollBar = self.controls.scrollBar
	if IsKeyDown("SHIFT") and self.sectionHeights then
		for i, height in ipairs(self.sectionHeights) do
			if height >= scrollBar.offset then
				if key == "WHEELDOWN" then
					scrollBar:SetOffset((i==#self.sectionHeights and self.sectionHeights[i] or self.sectionHeights[i + 1]))
					return self
				elseif key == "WHEELUP" then
					scrollBar:SetOffset(i==1 and self.sectionHeights[i] or self.sectionHeights[i - 1])
					return self
				end
			end
		end
		scrollBar.offset = scrollBar.offsetMax
		return self
	end
	if key == "WHEELDOWN" then
		scrollBar:Scroll(1)
		return self
	elseif key == "WHEELUP" then
		scrollBar:Scroll(-1)
		return self
	end
end
