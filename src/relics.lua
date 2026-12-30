-- Grands ossements du relief : une grille, au plus un par cube, posés au sol des cavernes. Même méthode que les lacs :
-- place calculée sans lire la carte, forme bâtie une fois en mémoire, chaque chunk en recopie sa part.
-- aim : le relief tourne son axe +z vers le lieu le plus proche.
-- Un biome les déclare dans sa palette : relics = { chance, kinds = { { poids, rayon, hauteur, dessin }, ... } }

local floor = math.floor
local CELL, CELL_Y = 58, 70
local TRIES = 3
local REACH, UP, DOWN = 30, 38, 10 -- emprise maximale autour du point de pose

return function(dir, regions, palette, cave)
	local Plan = dofile(dir .. "structures/plan.lua")(regions)
	local M = { structures = nil } -- structures : donné après coup, elles ont la priorité
	local raw, final = {}, {}
	local likely = 0
	for _, p in pairs(palette) do likely = math.max(likely, p.relics and p.relics.chance or 0) end

	local function attempt(gx, gy, gz, try)
		local salt = 1100000 + (gy * TRIES + try) * 16
		local function rnd(k) return regions:hash(salt + k, gx, gz) end
		if rnd(4) > likely then return false end
		local x, z = floor((gx + rnd(1)) * CELL), floor((gz + rnd(2)) * CELL)
		local top = floor((gy + rnd(3)) * CELL_Y)
		local here = regions:locate(x, top, z)
		local def = here and palette[here.biome] and palette[here.biome].relics
		if not def or rnd(4) > def.chance or here.edge < 45 then return false end
		local total, pick = 0, nil
		for _, k in ipairs(def.kinds) do total = total + k.weight end
		local roll = rnd(5) * total
		for i, k in ipairs(def.kinds) do
			roll = roll - k.weight
			if roll < 0 then pick = i break end
		end
		local kind = def.kinds[pick or 1]
		local ground = cave.floor_below(x, top, z, CELL_Y)
		if not ground or not cave.is_air(x, ground + math.min(kind.height, 24), z) then return false end
		-- le sol ne doit pas trop se dérober : l'os s'y enfonce au plus bas
		local low = ground
		for i = 0, 5 do
			local a = i * math.pi / 3
			local h = cave.height_near(floor(x + kind.radius * 0.7 * math.cos(a)), ground,
				floor(z + kind.radius * 0.7 * math.sin(a)))
			if not h or ground - h > kind.radius * 0.8 then return false end
			low = math.min(low, h)
		end
		local y = floor((ground + low) / 2)
		if not cave.can_carve(x, y - 1, z) then return false end
		for _, yy in ipairs({ y - DOWN, y + UP }) do
			local other = regions:locate(x, yy, z)
			if not other or other.stage ~= here.stage then return false end
		end
		return { x = x, y = y, z = z, turn = floor(rnd(6) * 4), seed = floor(rnd(7) * 1000000), rank = rnd(8),
			biome = here.biome,
			kind = pick, reach = kind.radius, span = kind.span or kind.radius, minp = { x = x - REACH, y = y - DOWN,
				z = z - REACH },
			maxp = { x = x + REACH, y = y + UP, z = z + REACH } }
	end

	local function candidate(gx, gy, gz)
		local key = gx .. "," .. gy .. "," .. gz
		if raw[key] == nil then
			raw[key] = false
			for try = 0, TRIES - 1 do raw[key] = raw[key] or attempt(gx, gy, gz, try) end
		end
		return raw[key]
	end

	local function relic(gx, gy, gz)
		local key = gx .. "," .. gy .. "," .. gz
		if final[key] ~= nil then return final[key] end
		local r = candidate(gx, gy, gz)
		for i = gx - 1, r and gx + 1 or gx - 2 do for j = gy - 2, gy + 2 do for k = gz - 1, gz + 1 do
			local o = candidate(i, j, k)
			if r and o and o.rank > r.rank and (o.x - r.x) ^ 2 + (o.z - r.z) ^ 2 < (o.reach + r.reach) ^ 2
				and math.abs(o.y - r.y) < 40 then
				r = false
			end
		end end end
		if r and #M.structures.list(r.minp, r.maxp) > 0 then r = false end
		-- un relief qui vise (tuyaux) tourne son axe vers le lieu le plus proche de sa région
		if r and palette[r.biome].relics.kinds[r.kind].aim then
			local here, best = regions:locate(r.x, r.y, r.z), nil
			for _, s in ipairs(here and M.structures.sites(here.cell) or {}) do
				local d = (s.x - r.x) ^ 2 + (s.z - r.z) ^ 2
				if not best or d < best then
					best, r.goal = d, s
					local dx, dz = s.x - r.x, s.z - r.z
					r.turn = math.abs(dx) > math.abs(dz) and (dx > 0 and 1 or 3) or (dz > 0 and 0 or 2)
				end
			end
		end
		final[key] = r
		return r
	end

	function M.list(minp, maxp)
		local list = {}
		if likely == 0 then return list end
		for gx = floor((minp.x - REACH) / CELL), floor((maxp.x + REACH) / CELL) do
			for gy = floor((minp.y - UP) / CELL_Y), floor((maxp.y + DOWN + CELL_Y * 2) / CELL_Y) do
				for gz = floor((minp.z - REACH) / CELL), floor((maxp.z + REACH) / CELL) do
					local r = relic(gx, gy, gz)
					if r and r.minp.x <= maxp.x and r.maxp.x >= minp.x and r.minp.y <= maxp.y and r.maxp.y >= minp.y
						and r.minp.z <= maxp.z and r.maxp.z >= minp.z then
						list[#list + 1] = r
					end
				end
			end
		end
		return list
	end

	local plans, order = {}, {}
	function M.plan(r)
		local key = r.x .. "," .. r.y .. "," .. r.z
		if not plans[key] then
			local plan = Plan.new(r)
			palette[r.biome].relics.kinds[r.kind].build(plan, r)
			plan:finish()
			plans[key] = plan
			order[#order + 1] = key
			if #order > 24 then plans[table.remove(order, 1)] = nil end
		end
		return plans[key]
	end

	-- mine : blocs remplaçables ; les ossements s'enfoncent dans la roche sans la vider autour d'eux
	function M.place(r, mine, c_air, data, area, minp, maxp)
		for _, c in ipairs(M.plan(r).cells) do
			local x, y, z = c[1], c[2], c[3]
			if x >= minp.x and x <= maxp.x and y >= minp.y and y <= maxp.y and z >= minp.z and z <= maxp.z then
				local vi = area:index(x, y, z)
				if data[vi] == c_air or mine[data[vi]] then data[vi] = c[4] end
			end
		end
	end

	function M.covers(x, y, z)
		local p = { x = x, y = y, z = z }
		for _, r in ipairs(M.list(p, p)) do
			if (r.x - x) ^ 2 + (r.z - z) ^ 2 < (r.span + 3) ^ 2 then return true end
		end
		return false
	end

	return M
end
