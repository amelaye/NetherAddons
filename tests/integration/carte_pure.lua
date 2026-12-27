-- Recalcule hors du moteur la carte vérifiée par netheraddons_itest. Usage : carte_pure.lua <racine> <graine>
local root, seed = arg[1], arg[2]
core = { get_translator = function() return function(s) return s end end } -- luacheck: ignore
local biomes = dofile(root .. "/src/biomes.lua")
local r = dofile(root .. "/src/regions.lua").new({ seed = seed, ceiling = -5000, floor = -10000, size = 700,
	weights = biomes.default_weights, biomes = biomes.order })
local out = {}
for i = 1, 200 do
	local x, y, z = (i * 7919) % 60000 - 30000, -5128 - (i * 613) % 4745, (i * 104729) % 60000 - 30000
	local l = r:locate(x, y, z)
	out[i] = ("%d%s%d,%d"):format(l.stage, l.biome, l.cell.x, l.cell.z)
end
io.write(table.concat(out, " "))
