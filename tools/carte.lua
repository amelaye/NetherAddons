-- Dessine la carte des biomes, un panneau par étage, sur la zone atteinte par les portails (|x|, |z| <= 3862).
-- Usage : luajit tools/carte.lua <graine> <dossier de sortie>   -> <dossier>/carte-<graine>.png
local seed, outdir = arg[1] or "20261227", arg[2] or "."
core = { get_translator = function() return function(s) return s end end } -- luacheck: ignore
local biomes = dofile("src/biomes.lua")
local r = dofile("src/regions.lua").new({ seed = seed, ceiling = -5000, floor = -10000, size = 700,
	weights = biomes.default_weights, biomes = biomes.order })

local COLOR = { classic = { 92, 40, 40 }, sulfur = { 232, 190, 60 }, titans = { 226, 216, 190 },
	obsidian = { 74, 58, 110 }, mechanical = { 176, 104, 56 }, entrails = { 214, 92, 120 }, abyss = { 96, 200, 40 } }
local HALF, PANEL, GAP = 3862, 480, 12
local width, height = 3 * PANEL + 2 * GAP, PANEL
local rows = {}
for py = 0, height - 1 do
	local row = { "\0" } -- filtre PNG : aucun
	for px = 0, width - 1 do
		local stage, col = math.floor(px / (PANEL + GAP)) + 1, px % (PANEL + GAP)
		local c = { 20, 20, 20 }
		if col < PANEL then
			local x, z = (col / PANEL * 2 - 1) * HALF, (1 - py / PANEL * 2) * HALF
			local cell, edge = r:cell_at(stage, x, z)
			c = COLOR[cell.biome]
			if edge < 12 then c = { c[1] * 0.4, c[2] * 0.4, c[3] * 0.4 } end
			if (cell.x - x) ^ 2 + (cell.z - z) ^ 2 < 36 ^ 2 then c = { 255, 255, 255 } end
		end
		row[#row + 1] = string.char(math.floor(c[1]), math.floor(c[2]), math.floor(c[3]))
	end
	rows[#rows + 1] = table.concat(row)
end

-- Écriture PNG sans dépendance : blocs « deflate » non compressés
local raw = table.concat(rows)
local crc_table = {}
for n = 0, 255 do
	local c = n
	for _ = 1, 8 do c = bit.band(c, 1) == 1 and bit.bxor(0xedb88320, bit.rshift(c, 1)) or bit.rshift(c, 1) end
	crc_table[n] = c
end
local function be32(n) n = n % 4294967296
	return string.char(math.floor(n / 16777216), math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256) end
local function chunk(kind, data)
	local body, c = kind .. data, -1
	for i = 1, #body do c = bit.bxor(crc_table[bit.band(bit.bxor(c, body:byte(i)), 255)], bit.rshift(c, 8)) end
	return be32(#data) .. body .. be32(bit.bnot(c))
end
local z, a, b = { "\120\1" }, 1, 0
for i = 1, #raw, 65535 do
	local part = raw:sub(i, i + 65534)
	local n, last = #part, i + 65534 >= #raw
	z[#z + 1] = (last and "\1" or "\0") .. string.char(n % 256, math.floor(n / 256), 255 - n % 256,
		255 - math.floor(n / 256)) .. part
end
for i = 1, #raw do a = (a + raw:byte(i)) % 65521; b = (b + a) % 65521 end
z[#z + 1] = be32(b * 65536 + a)
local path = outdir .. "/carte-" .. seed .. ".png"
local f = assert(io.open(path, "wb"))
f:write("\137PNG\r\n\26\n", chunk("IHDR", be32(width) .. be32(height) .. "\8\2\0\0\0"), chunk("IDAT", table.concat(z)),
	chunk("IEND", ""))
f:close()
print(path)
