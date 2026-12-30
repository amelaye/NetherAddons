local T = ...

T.describe("nappe de gaz", function()
	local basin = dofile(T.root .. "/src/biomes/sulfur/basin.lua")
	-- cuvette ronde de rayon r et de profondeur h, creusée dans une plaine
	local function bowl(r, h)
		return function(x, y, z) return y > h or (y > 0 and x * x + z * z <= r * r), { x, y, z } end
	end
	T.it("remplit un creux fermé sans jamais déborder", function()
		local cells = T.ok(basin(0, 0, 0, bowl(3, 2)))
		for _, c in ipairs(cells) do T.ok(c[2] >= 1 and c[2] <= 2 and c[1] ^ 2 + c[3] ^ 2 <= 9) end
		T.eq(#cells, 29 * 2)
	end)
	T.it("rien sur une plaine, ni dans un trou trop petit", function()
		T.eq(basin(0, 0, 0, bowl(9, 0)), nil)
		T.eq(basin(0, 0, 0, bowl(1, 2)), nil)
	end)
end)

-- Une caverne d'essai : un sol en pente vers +x, un plafond quarante blocs plus haut, tous les 160 blocs de haut
local function slope(p)
	local h = (p.y + 0.35 * (p.x % 400)) % 160
	return (h > 60 and h < 104) and 0.8 or 0.55
end

T.describe("terrasses", function()
	T.env({ cave = slope, seed = "7" })
	local na = netheraddons
	local list, cell = {}, na.regions:find_nearest("sulfur", 0, 0, 8)
	for i = -1, 1 do
		local c = na.regions:cell(1, cell.cx + i, cell.cz)
		local low, high = { x = c.x - 150, y = -6500, z = c.z - 150 }, { x = c.x + 150, y = -5400, z = c.z + 150 }
		for _, t in ipairs(na.terraces.list(low, high)) do
			list[#list + 1] = t
		end
	end
	T.it("chaque marche est plus basse que la précédente", function()
		T.ok(#list > 0, "aucune terrasse trouvée")
		for _, t in ipairs(list) do for k = 2, #t.level do T.ok(t.level[k] < t.level[k - 1]) end end
	end)
	T.it("une vasque ne touche jamais le vide, sauf par son déversoir", function()
		local water, notches = 0, 0
		for _, t in ipairs(list) do
			for x = t.minp.x, t.maxp.x do for z = t.minp.z, t.maxp.z do
				local kind, level = na.terraces.kind_at(t, x, z)
				if kind == "notch" then notches = notches + 1 end
				if kind == "water" then
					water = water + 1
					for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
						local _, beside = na.terraces.kind_at(t, x + d[1], z + d[2])
						T.ok(beside and beside >= level, "fuite en " .. x .. ", " .. z)
					end
				end
			end end
		end
		T.ok(water > 100 and notches > 0, water .. " cases d'eau, " .. notches .. " déversoirs")
	end)
end)

T.describe("structures", function()
	T.it("mêmes lieux, quel que soit l'ordre de visite des régions", function()
		local function survey(order)
			T.env({ cave = slope, seed = "11" })
			local na, out = netheraddons, {}
			for k = 1, 49 do
				local i = order > 0 and k or 50 - k
				local cell = na.regions:cell(1, (i - 1) % 7 - 3, math.floor((i - 1) / 7) - 3)
				local keys = {}
				for _, s in ipairs(na.structures.sites(cell)) do keys[#keys + 1] = s.key .. "/" .. s.turn .. "/" .. s.seed end
				out[i] = table.concat(keys, " ")
			end
			return table.concat(out, "|")
		end
		local a, b = survey(1), survey(-1)
		T.eq(a, b)
		T.ok(#a > 200, "trop peu de lieux : " .. a)
	end)
	T.it("prêt dès que les régions qui touchent le joueur sont cherchées ; dans la croûte, rien à attendre", function()
		T.env({ cave = slope, seed = "11" })
		local na = netheraddons
		local regions, list = na.regions, na.structures
		T.ok(list.is_ready({ x = 0, y = regions.ceiling - 40, z = 0 }), "croûte du haut")
		T.ok(list.is_ready({ x = 0, y = regions.floor + 40, z = 0 }), "croûte du bas")
		local home = regions:find_nearest("sulfur", 0, 0, 8)
		local low, high = regions:stage_bounds(home.stage)
		local pos = { x = home.x, y = math.floor((low + high) / 2), z = home.z }
		T.ok(not list.is_ready(pos), "rien n'est encore cherché")
		local cells, left = {}, 0
		for i = -1, 1 do for j = -1, 1 do
			local cell = regions:cell(home.stage, math.floor(pos.x / regions.size) + i, math.floor(pos.z / regions.size) + j)
			local far = math.max(math.abs(cell.x - pos.x), math.abs(cell.z - pos.z))
			if far <= 0.35 * regions.size + 61 then list.sites(cell) else cells[#cells + 1] = cell end
		end end
		T.ok(list.is_ready(pos), "les régions proches suffisent")
		for _, cell in ipairs(cells) do if not cell.sites then left = left + 1 end end
		T.ok(left > 0, "ce test ne prouve rien : tout était cherché")
		-- et la lecture qui suit n'en cherche pas d'autre
		list.site_at(pos)
		for _, cell in ipairs(cells) do if not cell.sites then left = left - 1 end end
		T.eq(left, 0)
	end)
	T.it("un lieu est vu depuis tous ses coins, et loin des lieux des régions voisines", function()
		T.env({ cave = slope, seed = "11" })
		local na, all = netheraddons, {}
		for i = -8, 8 do for j = -8, 8 do
			for _, s in ipairs(na.structures.sites(na.regions:cell(1, i, j))) do all[#all + 1] = s end
		end end
		T.ok(#all > 40, #all .. " lieux")
		for a, s in ipairs(all) do
			for _, x in ipairs({ s.minp.x, s.maxp.x }) do for _, z in ipairs({ s.minp.z, s.maxp.z }) do
				T.ok(na.structures.covers(x, s.y, z), s.key .. " invisible depuis " .. x .. ", " .. z)
			end end
			for b = a + 1, #all do
				T.ok((s.x - all[b].x) ^ 2 + (s.y - all[b].y) ^ 2 + (s.z - all[b].z) ^ 2 >= 65 ^ 2, s.key .. " et " .. all[b].key)
			end
		end
	end)
	T.it("bains : deux couleurs différentes ; gueule : cinq notes, jamais deux fois la même de suite", function()
		T.env()
		local kinds, pairs_seen = netheraddons.structures.kinds, {}
		for seed = 0, 4000, 37 do
			local a, b = kinds.baths.secret({ seed = seed })
			T.ok(a ~= b and a >= 1 and a <= 4 and b >= 1 and b <= 4, a .. " et " .. b)
			pairs_seen[math.min(a, b) * 10 + math.max(a, b)] = true
			local tune = kinds.maw.tune({ seed = seed })
			T.eq(#tune, 5)
			for i = 1, 5 do T.ok(tune[i] >= 1 and tune[i] <= 8 and tune[i] ~= tune[i - 1]) end
		end
		local count = 0
		for _ in pairs(pairs_seen) do count = count + 1 end
		T.eq(count, 6)
	end)
	T.it("la mosaïque porte la partition : huit notes, toutes dans le cercle", function()
		local baths, notes = netheraddons.structures.kinds.baths, 0
		for x = -5, 5 do for z = -5, 5 do
			if x * x + z * z <= 5.2 * 5.2 and baths.tile(x, z) == "ochre" then notes = notes + 1 end
		end end
		T.eq(notes, #baths.SCORE)
	end)
end)
