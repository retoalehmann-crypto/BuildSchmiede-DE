-- BuildSchmiede DE - Headless-Hilfe fuer PoB-Build-Codes
--
-- Der Headless-Modus bringt kein zlib mit (Inflate/Deflate sind Stubs).
-- Dieses Modul setzt echte Fassungen im Format des PoB-Clients
-- (zlib mit Header, siehe Modules/Launch.lua) und kann Code erzeugen.
--
-- Verwendung nach dofile("HeadlessWrapper.lua"):
--   local hz = dofile(ordner .. "/headless_zlib.lua")
--   if not hz.installiere() then ... end
--   local code = hz.kodiere("<PathOfBuilding>...</PathOfBuilding>")

local hz = { }

local function zlibLaden()
	package.cpath = "/usr/lib/aarch64-linux-gnu/lua/5.1/?.so;/usr/lib/x86_64-linux-gnu/lua/5.1/?.so;/usr/lib64/lua/5.1/?.so;/usr/lib/lua/5.1/?.so;" .. package.cpath
	package.path = "/usr/share/lua/5.1/?.lua;/usr/share/lua/5.1/?/init.lua;" .. package.path
	local ok, zlib = pcall(require, "zlib")
	if ok then
		return zlib
	end
	return nil
end

local function adler32(s)
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + s:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return b * 65536 + a
end

local function adlerBytes(s)
	local a = adler32(s)
	return string.char(math.floor(a / 16777216) % 256, math.floor(a / 65536) % 256, math.floor(a / 256) % 256, a % 256)
end

local ZEICHEN = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function hz.base64(s)
	local out = { }
	for i = 1, #s, 3 do
		local b1, b2, b3 = s:byte(i, i + 2)
		local n = b1 * 65536 + (b2 or 0) * 256 + (b3 or 0)
		local c = { math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64 }
		out[#out + 1] = ZEICHEN:sub(c[1] + 1, c[1] + 1) .. ZEICHEN:sub(c[2] + 1, c[2] + 1)
		out[#out + 1] = b2 and ZEICHEN:sub(c[3] + 1, c[3] + 1) or "="
		out[#out + 1] = b3 and ZEICHEN:sub(c[4] + 1, c[4] + 1) or "="
	end
	return table.concat(out)
end
-- PoB-Code erzeugen (Base64 mit URL-sicheren Zeichen)
function hz.kodiere(xmlText)
	local zlib = zlibLaden()
	if not zlib then
		return nil
	end
	local deflatiert = "\120\156" .. zlib.deflate()(xmlText, "finish") .. adlerBytes(xmlText)
	return (hz.base64(deflatiert):gsub("/", "_"):gsub("%+", "-"))
end

function hz.installiere()
	local zlib = zlibLaden()
	if not zlib then
		return false
	end
	function Deflate(data)
		return "\120\156" .. zlib.deflate()(data, "finish") .. adlerBytes(data)
	end
	function Inflate(data)
		return zlib.inflate()(data:sub(3, -5))
	end
	return true
end

return hz
