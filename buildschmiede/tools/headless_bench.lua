-- BuildSchmiede DE - Baseline-Test fuer den PoB-Kern im Headless-Modus
--
-- Laedt die PoB-Testbuilds, rechnet sie durch und schreibt eine CSV mit
-- Ladezeit, Rechenzeit und den wichtigsten Ergebnissen. Die Testbuilds
-- enthalten erwartete Werte (PlayerStat), die zum Vergleich mitgeliefert werden.
--
-- Aufruf (aus dem PoB-src-Verzeichnis):
--   cd pob_src/src
--   LUA_PATH="../runtime/lua/?.lua;../runtime/lua/?/init.lua;./?.lua;;" \
--   luajit ../../buildschmiede/tools/headless_bench.lua [buildordner] [ausgabe.csv]
--
-- Standardordner: ../spec/TestBuilds/3.13, Standardausgabe: baseline.csv

-- Header-toleranter Lader fuer "#@ SimpleGraphic" (siehe lua_lader.lua)
local ordner = arg[0]:match("^(.*)[/\\]") or "."
dofile(ordner .. "/lua_lader.lua")
dofile("HeadlessWrapper.lua")

local buildDir = arg[1] or "../spec/TestBuilds/3.13"
local outFile = arg[2] or "baseline.csv"

local function readAll(path)
	local h = io.open(path, "rb")
	if not h then return nil end
	local t = h:read("*a")
	h:close()
	return t
end

local function expectedValue(xmlText, statName)
	local v = xmlText:match('<PlayerStat stat="' .. statName .. '" value="([%d%.%-]+)"')
	return v and tonumber(v) or nil
end

local function listXml(dir)
	local files = {}
	local p = io.popen('ls "' .. dir .. '"/*.xml 2>/dev/null')
	for line in p:lines() do
		table.insert(files, line)
	end
	p:close()
	table.sort(files)
	return files
end

local out = assert(io.open(outFile, "w"))
out:write("build;ladezeit_s;rechenzeit_s;Life;EnergyShield;Mana;TotalDPS;CombinedDPS;erwartet_CombinedDPS;abweichung_%\n")

local files = listXml(buildDir)
print(("%d Testbuilds in %s"):format(#files, buildDir))

local totalLoad, totalCalc = 0, 0
for _, path in ipairs(files) do
	local xmlText = readAll(path)
	if xmlText then
		local t0 = os.clock()
		loadBuildFromXML(xmlText, path)
		local t1 = os.clock()
		build.calcsTab:BuildOutput()
		local t2 = os.clock()

		local o = build.calcsTab.mainOutput
		local name = path:match("([^/]+)%.xml$")
		local expected = expectedValue(xmlText, "CombinedDPS")
		local got = o.CombinedDPS or 0
		local dev = (expected and expected > 0) and (math.abs(got - expected) / expected * 100) or 0

		totalLoad = totalLoad + (t1 - t0)
		totalCalc = totalCalc + (t2 - t1)

		out:write(("%s;%.3f;%.3f;%d;%d;%d;%.1f;%.1f;%s;%.3f\n"):format(
			name, t1 - t0, t2 - t1,
			o.Life or 0, o.EnergyShield or 0, o.Mana or 0,
			o.TotalDPS or 0, got,
			expected and ("%.1f"):format(expected) or "", dev))
		print(("  %-32s laden %6.2fs  rechnen %5.3fs  CombinedDPS %12.1f"):format(name, t1 - t0, t2 - t1, got))
	end
end
out:close()

print(("Gesamt: Laden %.1fs, Rechnen %.2fs -> %s"):format(totalLoad, totalCalc, outFile))
