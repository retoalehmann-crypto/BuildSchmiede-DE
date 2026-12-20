-- BuildSchmiede DE - Lua-Lader fuer den Headless-Betrieb
--
-- Einige PoB-Dateien beginnen mit dem Engine-Header "#@ SimpleGraphic".
-- Die SimpleGraphic-Engine ueberspringt diese Zeile, LuaJIT nicht.
-- Dieses Skript installiert einen require-Hook und ein dofile, das die
-- Kopfzeile beim Laden ignoriert. Quelldateien bleiben unveraendert.
--
-- Nutzung aus einem Testskript (Arbeitsverzeichnis muss pob_src/src sein):
--   local ordner = arg[0]:match("^(.*)[/\\]") or "."
--   dofile(ordner .. "/lua_lader.lua")

local function stripHeader(src)
	if src:sub(1, 1) == "#" then
		return (src:gsub("^#[^\r\n]*\r?\n", "", 1))
	end
	return src
end

local function loadWithHeader(path)
	local f = io.open(path, "rb")
	if not f then
		return nil, "no file '" .. path .. "'"
	end
	local src = f:read("*a")
	f:close()
	local chunk, err = loadstring(stripHeader(src), "@" .. path)
	if not chunk then
		error(err, 0)
	end
	return chunk
end

table.insert(package.loaders, 1, function(name)
	local path = name:gsub("%.", "/") .. ".lua"
	local chunk, err = loadWithHeader(path)
	if chunk then
		return chunk
	end
	return "\n\t" .. err
end)

dofile = function(path)
	local chunk, err = loadWithHeader(path)
	if not chunk then
		error("cannot open " .. path .. " (" .. err .. ")", 2)
	end
	return chunk()
end
