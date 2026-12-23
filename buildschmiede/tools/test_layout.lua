-- BuildSchmiede DE - Layout-Test des Build-Fensters (headless)
--
-- Nutzung aus pob_src/src:
--   luajit ../buildschmiede/tools/test_layout.lua < /dev/null
--
-- Prueft bei einer typischen Fenstergroesse (1922x1043), dass sich in der
-- einfachen und in der Expertenansicht keine Controls ueberlagern, dass die
-- Seitenleisten-Knoepfe in der Seitenleiste bleiben und dass die Fussleiste
-- des Startfensters im Build-Fenster ausgeblendet ist.

local ordner = arg[0]:match("^(.*)[/\\]") or "."
if not ordner:find("/") then ordner = "." end
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")

_G.GetVirtualScreenSize = function() return 1922, 1043 end
_G.DrawStringWidth = function(h, f, t)
	if type(t) ~= "string" then
		return 0
	end
	return #t * (h or 16) * 0.45
end

local fehler = 0
local anzahl = 0
local function pruefe(name, ist, soll)
	anzahl = anzahl + 1
	if ist == soll then
		print(string.format("  ok    %s", name))
	else
		fehler = fehler + 1
		print(string.format("  FEHLER %s: ist %s, soll %s", name, tostring(ist), tostring(soll)))
	end
end

local m = __mainObject__.main
local frame = function() runCallback("OnFrame") end

local function sichtbar(host)
	local liste = { }
	for name, c in pairs(host.controls) do
		if c.GetPos and c.GetSize and c:IsShown() then
			local x, y = c:GetPos()
			local w, h = c:GetSize()
			if type(x) == "number" and type(y) == "number" and (w or 0) > 0 and (h or 0) > 0 then
				liste[name] = { x, y, w, h }
			end
		end
	end
	return liste
end

-- Seitenleiste (x < 308)
local function ueberlappungen(liste, linksGrenze)
	local treffer = { }
	local namen = { }
	for name in pairs(liste) do
		namen[#namen + 1] = name
	end
	table.sort(namen)
	for i = 1, #namen do
		local a = liste[namen[i]]
		for j = i + 1, #namen do
			local b = liste[namen[j]]
			if linksGrenze == nil or (a[1] < linksGrenze and b[1] < linksGrenze) then
				local x1, x2 = math.max(a[1], b[1]), math.min(a[1] + a[3], b[1] + b[3])
				local y1, y2 = math.max(a[2], b[2]), math.min(a[2] + a[4], b[2] + b[4])
				if x2 > x1 and y2 > y1 then
					treffer[#treffer + 1] = namen[i] .. "/" .. namen[j]
				end
			end
		end
	end
	return table.concat(treffer, ", ")
end

m:SetMode("BUILD", false, "Unnamed build")
frame()
frame()
frame()
local bm = m.modes.BUILD
local em = bm.einfachModus

-- Teil 1: einfache Ansicht
pruefe("Start: einfache Ansicht", em.an, true)
local s1 = sichtbar(bm)
pruefe("Einfach: Seitenleiste ohne Ueberlappung", ueberlappungen(s1, 308), "")
pruefe("Einfach: Kennwerte-Kasten sichtbar", s1.emStats ~= nil, true)
pruefe("Einfach: Original-Kennwertliste versteckt", s1.statBox, nil)
local rechts = 0
for _, name in ipairs({ "modeTree", "modeSkills", "modeItems", "modeCalcs", "modeConfig", "emCode", "emImport" }) do
	local c = s1[name]
	pruefe("Einfach: Knopf vorhanden " .. name, c ~= nil, true)
	if c then
		rechts = math.max(rechts, c[1] + c[3])
	end
end
pruefe("Einfach: Knoepfe enden vor dem Baum", rechts <= 308, true)
local letztesY = 0
if s1.mainSkillLabel then
	letztesY = s1.mainSkillLabel[2]
end
local karteUnter = 0
if s1.emNaechste then
	pruefe("Einfach: Naechste Schritte unter dem Kasten", s1.emNaechste[2], s1.emStats[2] + s1.emStats[4] + 8)
	karteUnter = s1.emNaechste[4] + 8
end
pruefe("Einfach: Hauptfertigkeit unter dem Kasten", letztesY, s1.emStats[2] + s1.emStats[4] + 8 + karteUnter)

-- Teil 2: Experte (Original-Layout)
em:Umschalten()
frame()
local s2 = sichtbar(bm)
-- modeConfig und modeNotes beruehren sich im Original-PoB um 2 px
local ohneAlt = { }
for k, v in pairs(s2) do
	ohneAlt[k] = v
end
ohneAlt.modeNotes = nil
if os.getenv("DBG_POS") then for k,v in pairs(s2) do if k:find("ctTab") or k:find("nav") or k:find("statBox") then print("DBG", k, v[1], v[2], v[3], v[4]) end end end
	pruefe("Experte: Seitenleiste ohne neue Ueberlappung", ueberlappungen(ohneAlt, 308), "")
pruefe("Experte: Original-Kennwertliste sichtbar", s2.statBox ~= nil, true)
-- BuildSchmiede DE (0.3.6): einspaltige Navigationsleiste links (208 px inkl. Trennlinie)
if s2.modeNotes and s2.modeConfig then
pruefe("Experte: Konfiguration ueber Notizen", s2.modeConfig[2] + s2.modeConfig[4] <= s2.modeNotes[2], true)
pruefe("Experte: Notizen endet vor der Trennlinie", s2.modeNotes[1] + s2.modeNotes[3] <= 208, true)
end
if s2.mainSkillLabel and s2.modeNotes then
pruefe("Experte: Hauptfertigkeit unter Notizen", s2.mainSkillLabel[2] >= s2.modeNotes[2] + s2.modeNotes[4], true)
end
pruefe("Experte: Kasten versteckt", s2.emStats, nil)

-- Teil 2b (0.3.2): Baum-Leiste und Fertigkeiten-Set-Auswahl mit deutschen Texten
do
	local tt = bm.treeTab and bm.treeTab.controls
	if tt and tt.findTimelessJewel and tt.treeHeatMap then
		local jx, _ = tt.findTimelessJewel:GetPos()
		local jw = tt.findTimelessJewel:GetSize()
		local hx, _ = tt.treeHeatMap:GetPos()
		pruefe("Baum-Leiste: Knotenstaerke rechts vom Juwel-Knopf", hx >= jx + jw - 1, true)
		pruefe("Baum-Leiste: Juwel-Knopf breit genug", jw >= DrawStringWidth(16, "VAR", L("Find Timeless Jewel")) + 20, true)
	end
	local st = bm.skillsTab and bm.skillsTab.controls
	if st and st.setSelect then
		pruefe("Fertigkeiten: Set-Auswahl rechts vom Label",
			st.setSelect.x >= DrawStringWidth(16, "VAR", L("^7Skill set:")) + 8, true)
	end
	-- Kuerzen auf Pixelbreite (Sprache.lua)
	pruefe("Kuerzen: kurzer Text unveraendert", KuerzeAufBreite("ok", 100, 16, 14), "ok")
	local lang = "Fertigkeitenbaum-Set:"
	local kurz = KuerzeAufBreite(lang, 60, 16, 14)
	pruefe("Kuerzen: endet mit Auslassung", kurz:sub(-3), "...")
	pruefe("Kuerzen: passt in Breite", DrawStringWidth(14, "VAR", kurz) <= 60, true)
	pruefe("Kuerzen: Anfang bleibt", kurz:sub(1, 4), "Fert")
	pruefe("Kuerzen: zu wenig Platz", KuerzeAufBreite(lang, 5, 16, 14), "")
	pruefe("Kuerzen: Nicht-String", KuerzeAufBreite(42, 60, 16, 14), 42)
end

-- Teil 3: Kopfleiste und Fussleiste
em:Umschalten()
frame()
local s3 = sichtbar(bm)
local toggleKopf = { }
for k, v in pairs(s3) do
	toggleKopf[k] = v
end
toggleKopf.emCode, toggleKopf.emImport, toggleKopf.emStats, toggleKopf.emStatus, toggleKopf.emNaechste = nil, nil, nil, nil, nil
toggleKopf.mainSkillLabel, toggleKopf.mainSocketGroup, toggleKopf.mainSkill, toggleKopf.mainSkillPart = nil, nil, nil, nil
toggleKopf.modeTree, toggleKopf.modeSkills, toggleKopf.modeItems, toggleKopf.modeCalcs, toggleKopf.modeConfig = nil, nil, nil, nil
pruefe("Kopfleiste: keine Ueberlappung", ueberlappungen(toggleKopf), "")
local m2 = sichtbar(m)
pruefe("Startfenster: Fussleiste im Build-Fenster versteckt", m2.options, nil)
pruefe("Startfenster: Version im Build-Fenster versteckt", m2.versionLabel, nil)

-- Teil 4: Fenster "Baum/Tattoos zuruecksetzen" (experte Ansicht)
local tt = bm.treeTab
pruefe("Baum: Zuruecksetzen-Knopf vorhanden", tt ~= nil and tt.controls.reset ~= nil, true)
if tt then
	tt:OpenResetTreePopup()
	frame()
	local pc = { }
	-- Positionen relativ zum Popup messen (PopupDialog verschiebt sie absolut)
	local popup = m.popups[1]
	local popX, popY = popup:GetPos()
	local popW, popH = popup:GetSize()
	for _, name in ipairs({ "cancel", "reset", "removeTattoo", "warningLabel" }) do
		local c = popup.controls[name]
		if c then
			local x, y = c:GetPos()
			local w, h = c:GetSize()
			pc[name] = { x - popX, y - popY, w, h }
		end
	end
	local c0 = popup.controls.reset
	local a1 = popup.controls.cancel.anchor
	pruefe("Reset-Fenster: drei Knoepfe", pc.cancel ~= nil and pc.reset ~= nil and pc.removeTattoo ~= nil, true)
	if pc.cancel and pc.reset and pc.removeTattoo then
		pruefe("Reset-Fenster: Abbrechen vor Baum", pc.cancel[1] + pc.cancel[3] <= pc.reset[1], true)
		pruefe("Reset-Fenster: Baum vor Tattoos", pc.reset[1] + pc.reset[3] <= pc.removeTattoo[1], true)
		pruefe("Reset-Fenster: Knoepfe bleiben im Fenster",
			pc.removeTattoo[1] + pc.removeTattoo[3] <= popW, true)
		pruefe("Reset-Fenster: gleiche Hoehe", pc.cancel[2], pc.reset[2])
	end
	main:ClosePopup()
	frame()
end

-- Speichern-Dialog (0.3.1): Knoepfe nach Textbreite, kein Ueberlappen
do
	local bm = main.modes.BUILD
	main:OpenMessagePopup("x", "y")
	main:ClosePopup()
	local altOpen = main.OpenPopup
	local gespeichert
	main.OpenPopup = function(self, w, h, titel, controls)
		gespeichert = { w = w, h = h, titel = titel, controls = controls }
		return gespeichert
	end
	bm:OpenSavePopup("LIST")
	main.OpenPopup = altOpen
	local s, n, c = gespeichert.controls.save, gespeichert.controls.noSave, gespeichert.controls.close
	pruefe("Speichern-Dialog: drei Knoepfe", s ~= nil and n ~= nil and c ~= nil, true)
	if s and n and c then
		pruefe("Speichern-Dialog: Abstand Speichern/Nicht speichern", s.x + s.width <= n.x, true)
		pruefe("Speichern-Dialog: Abstand Nicht speichern/Abbrechen", n.x + n.width <= c.x, true)
		pruefe("Speichern-Dialog: Knoepfe im Fenster", c.x + c.width <= gespeichert.w / 2, true)
		pruefe("Speichern-Dialog: Knopfbreite fuer Nicht speichern", n.width >= 80, true)
	end
	main:ClosePopup()
end

if fehler == 0 then
	print(string.format("Alle %d Tests bestanden.", anzahl))
	os.exit(0)
end
print(string.format("%d von %d Tests fehlgeschlagen.", fehler, anzahl))
os.exit(1)
