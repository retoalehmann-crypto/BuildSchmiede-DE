-- Path of Building
--
-- Class: Section Control
-- Section box with label
--

---@class SectionControl: Control
local SectionClass = newClass("SectionControl", "Control")

function SectionClass:SectionControl(anchor, rect, label)
	self:Control(anchor, rect)
	self.label = label
	return self
end

function SectionClass:Draw()
	local x, y = self:GetPos()
	local width, height = self:GetSize()
	SetDrawLayer(nil, -10)
	local label = self:GetProperty("label")
	if design then
		-- BuildSchmiede DE: Karte nach Designstudie 2.0 (Tinte 800, Linienrahmen, Gold-Titel)
		design.Flaeche("tinte800", x, y, width, height)
		design.Rahmen("linie", x, y, width, height)
		SetDrawLayer(nil, 0)
		local labelWidth = DrawStringWidth(14, "VAR", label)
		design.Flaeche("tinte700", x + 6, y - 8, labelWidth + 6, 18)
		design.Rahmen("goldDunkel", x + 6, y - 8, labelWidth + 6, 18)
		design.Setze("goldHell")
		DrawString(x + 9, y - 6, "LEFT", 14, "VAR", label)
		return
	end
	design.SetzeGrau(0.66)
	DrawImage(nil, x, y, width, height)
	design.SetzeGrau(0.1)
	DrawImage(nil, x + 2, y + 2, width - 4, height - 4)
	SetDrawLayer(nil, 0)
	local labelWidth = DrawStringWidth(14, "VAR", label)
	design.SetzeGrau(0.66)
	DrawImage(nil, x + 6, y - 8, labelWidth + 6, 18)
	design.SetzeGrau(0)
	DrawImage(nil, x + 7, y - 7, labelWidth + 4, 16)
	design.SetzeGrau(1)
	DrawString(x + 9, y - 6, "LEFT", 14, "VAR", label)
end
