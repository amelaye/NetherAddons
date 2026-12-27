-- Tests SIMULÉS : luajit tests/run.lua [nom …]   (sans argument : tous les tests/test_*.lua)
local ROOT = arg[0]:match("^(.*)/tests/run%.lua$") or "."
package.path = ROOT .. "/?.lua;" .. package.path
local T = require("tests.harness")
T.root = ROOT
local files = {}
if #arg > 0 then
	for _, a in ipairs(arg) do files[#files + 1] = ROOT .. "/tests/test_" .. a .. ".lua" end
else
	local p = io.popen('ls -1 "' .. ROOT .. '"/tests/test_*.lua')
	for line in p:lines() do files[#files + 1] = line end
	p:close()
end
io.write("Tests SIMULÉS (LuaJIT, faux moteur). Ils ne remplacent pas « make itest » (moteur réel).\n")
for _, f in ipairs(files) do
	io.write("\n# ", f:match("[^/]+$"), "\n")
	assert(loadfile(f))(T)
end
io.write(("\n%d réussi(s), %d échec(s)\n"):format(T.passed, #T.failures))
for _, f in ipairs(T.failures) do io.write("\n--- ÉCHEC : ", f, "\n") end
os.exit(#T.failures == 0 and 0 or 1)
