local ordner = arg[0]:match("^(.*)[/\\]") or "."
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")
local main = require("Modules.Main")
main:LoadSettings(true)
local x = { attrib = {}, elem = "" }
local function lade(elem, attrib)
x.elem = elem; x.attrib = attrib
local save = launch.ShowErrMsg
main:LoadSettingsFromXMLNode and main:LoadSettingsFromXMLNode(x)
end
print("buildSortMode vorher", main.buildSortMode)
print("Funktionen:", type(main.LoadSettings))
