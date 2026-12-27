local T = ...
local Regions = dofile(T.root .. "/src/regions.lua")
local ORDER = { "classic", "sulfur", "titans", "obsidian", "mechanical", "entrails", "abyss" }
local WEIGHTS = {
	{ classic = 40, sulfur = 35, titans = 25 },
	{ classic = 25, titans = 20, obsidian = 25, mechanical = 15, abyss = 15 },
	{ classic = 20, obsidian = 10, mechanical = 20, entrails = 25, abyss = 25 },
}
local function make(seed, extra)
	local def = { seed = seed or "42", ceiling = -5000, floor = -10000, size = 700, weights = WEIGHTS, biomes = ORDER }
	for k, v in pairs(extra or {}) do def[k] = v end
	return Regions.new(def)
end

T.describe("déterminisme", function()
	T.it("même graine, même carte, quel que soit l'ordre d'exploration", function()
		local a, b = make("18446744073709551615"), make("18446744073709551615")
		local points = {}
		math.randomseed(7)
		for i = 1, 3000 do
			points[i] = { math.random(-30000, 30000), math.random(-9872, -5128), math.random(-30000, 30000) }
		end
		local seen = {}
		for i = 1, #points do
			local r = a:locate(unpack(points[i]))
			seen[i] = r.stage .. r.biome .. r.cell.x .. "," .. r.cell.z .. "," .. r.edge
		end
		for i = #points, 1, -1 do
			local r = b:locate(unpack(points[i]))
			T.eq(r.stage .. r.biome .. r.cell.x .. "," .. r.cell.z .. "," .. r.edge, seen[i])
		end
	end)
	T.it("deux graines 64 bits voisines donnent deux cartes différentes", function()
		local a, b, same = make("18446744073709551615"), make("18446744073709551614"), 0
		for i = -20, 20 do if a:cell(1, i, 3).x == b:cell(1, i, 3).x then same = same + 1 end end
		T.ok(same < 5, same .. " cellules identiques sur 41")
	end)
	T.it("valeurs figées : la carte ne change pas d'une version à l'autre du mod", function()
		local r, out = make("42"), {}
		for stage = 1, 3 do
			for i = -1, 1 do
				local c = r:cell(stage, i, i)
				out[#out + 1] = c.biome .. ":" .. c.x .. ":" .. c.z
			end
		end
		T.eq(table.concat(out, " "), "sulfur:-206:-438 classic:325:555 classic:961:1086 "
			.. "titans:-143:-511 classic:442:329 classic:847:1014 "
			.. "entrails:-259:-407 mechanical:205:423 entrails:854:1004")
	end)
end)

T.describe("étages", function()
	local r = make()
	T.it("rien dans la croûte ni hors du Nether", function()
		for _, y in ipairs({ 0, -4999, -5000, -5127, -9873, -10000, -10001 }) do T.eq(r:stage_at(0, y, 0), nil, y) end
		T.eq(r:stage_at(0, -5128, 0), 1)
		T.eq(r:stage_at(0, -9872, 0), 3)
	end)
	T.it("les altitudes annoncées par stage_bounds sont toujours dans le bon étage", function()
		for stage = 1, 3 do
			local low, high = r:stage_bounds(stage)
			for i = 1, 400 do
				local x, z = i * 173 - 30000, i * 97 - 20000
				T.eq(r:stage_at(x, low, z), stage)
				T.eq(r:stage_at(x, high, z), stage)
			end
		end
	end)
	T.it("single_stage n'annonce un étage que s'il est le seul, partout", function()
		local found = 0
		for y = -9830, -5170, 37 do
			local stage = r:single_stage(y - 40, y + 39)
			for i = 1, stage and 60 or 0 do
				T.eq(r:stage_at(i * 911, y - 40, i * 577), stage)
				T.eq(r:stage_at(i * 911, y + 39, i * 577), stage)
			end
			if stage then found = found + 1 end
		end
		T.ok(found > 90, found .. " tranches")
	end)
	T.it("suivent d'autres profondeurs", function()
		local d = make("42", { ceiling = -5000, floor = -11000 })
		T.eq(d:stage_at(0, -10800, 0), 3)
		T.eq(d:stage_at(0, -10900, 0), nil)
	end)
end)

T.describe("régions", function()
	T.it("le centre d'une région appartient toujours à cette région", function()
		for _, size in ipairs({ 400, 700, 2000 }) do
			local r = make("centre", { size = size })
			for stage = 1, 3 do
				for i = -12, 12 do for j = -12, 12 do
					local c = r:cell(stage, i, j)
					T.eq(r:cell_at(stage, c.x, c.z), c)
				end end
			end
		end
	end)
	T.it("la recherche 3x3 trouve toujours le centre le plus proche", function()
		local r = make("proche")
		for i = 1, 4000 do
			local x, z = (i * 7919) % 20000 - 10000, (i * 104729) % 20000 - 10000
			local cx, cz = math.floor(x / 700), math.floor(z / 700)
			local function best(radius)
				local b, bd
				for a = cx - radius, cx + radius do for c = cz - radius, cz + radius do
					local cell = r:cell(2, a, c)
					local d = (cell.x - x) ^ 2 + (cell.z - z) ^ 2
					if not b or d < bd then b, bd = cell, d end
				end end
				return b
			end
			T.eq(best(1), best(3))
		end
	end)
	T.it("la distance à la frontière est nulle quand on change de biome", function()
		local r, crossings = make("bord"), 0
		local prev, prev_edge
		for x = -8000, 8000 do
			local c, edge = r:cell_at(2, x, 1234)
			if prev and prev.biome ~= c.biome then
				crossings = crossings + 1
				T.ok(edge < 3 and prev_edge < 3, "saut à " .. x .. " : " .. prev_edge .. " / " .. edge)
			end
			prev, prev_edge = c, edge
		end
		T.ok(crossings > 5)
	end)
	T.it("le voisin annoncé près d'une frontière est bien le biome d'en face", function()
		local r, checked = make("voisin"), 0
		for x = -6000, 6000 do
			local c, edge, near = r:cell_at(3, x, 777)
			if edge < 2 then
				local found
				for d = -8, 8 do for e = -8, 8, 4 do
					if r:cell_at(3, x + d, 777 + e).biome == near.biome then found = true end
				end end
				T.ok(found and near.biome ~= c.biome, "à " .. x)
				checked = checked + 1
			end
		end
		T.ok(checked > 10)
	end)
	T.it("les proportions des specs sont respectées, sans biome interdit dans un étage", function()
		local r = make("proportions")
		for stage = 1, 3 do
			local count, total = {}, 0
			for i = -60, 60 do for j = -60, 60 do
				local b = r:cell(stage, i, j).biome
				count[b], total = (count[b] or 0) + 1, total + 1
			end end
			for _, id in ipairs(ORDER) do
				local got, want = 100 * (count[id] or 0) / total, WEIGHTS[stage][id] or 0
				T.ok(math.abs(got - want) < 2, ("étage %d, %s : %.1f %% au lieu de %d %%"):format(stage, id, got, want))
				if want == 0 then T.eq(count[id], nil) end
			end
		end
	end)
	T.it("find_nearest trouve la vraie région la plus proche", function()
		local r = make("recherche")
		local cell, d = r:find_nearest("sulfur", 100, -200, 8)
		T.eq(cell.biome, "sulfur")
		T.eq(cell.stage, 1)
		for i = -9, 9 do for j = -9, 9 do
			local c = r:cell(1, i, j)
			if c.biome == "sulfur" then T.ok(math.sqrt((c.x - 100) ^ 2 + (c.z + 200) ^ 2) >= d - 0.001) end
		end end
	end)
end)
