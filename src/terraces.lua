-- Terrasses : des vasques en escalier qui débordent l'une dans l'autre, le long d'une pente de la caverne.
--
-- Comme les lacs, elles sont calculées sans lire la carte : départ, direction de la pente et niveau de chaque marche
-- viennent de la graine et du bruit de caverne. Chaque chunk en taille sa part.
-- Une vasque est fermée par un rebord calculé case par case ; seul le déversoir laisse passer l'eau vers la suivante.

local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local CELL, CELL_Y = 72, 80 -- au plus une cascade de vasques par cube de cette taille
local TRIES = 3 -- endroits essayés dans chaque cube : les bonnes pentes sont rares
local STEP, STEPS = 6, 6 -- largeur et nombre de marches
local LENGTH = STEP * STEPS
local FOOTING = 12 -- épaisseur de roche assurée sous une vasque
local HEADROOM = 8

return function(regions, palette, cave, lakes)
	local M = {}
	local raw, final = {}, {}
	local likely = 0 -- la plus forte des chances : écarte la plupart des cubes avant tout calcul
	for _, p in pairs(palette) do likely = math.max(likely, p.terraces and p.terraces.chance or 0) end

	-- Descente régulière depuis un point dans une direction : hauteur du sol au milieu de chaque marche, ou nil
	local function descent(x, y, z, ax, az)
		local heights = {}
		for k = 1, STEPS do
			local s = (k - 0.5) * STEP
			y = cave.floor_below(floor(x + ax * s), y + 5, floor(z + az * s), 14)
			if not y then return nil end
			heights[k] = y
		end
		return heights
	end

	local function attempt(gx, gy, gz, try)
		local salt = 500000 + (gy * TRIES + try) * 16
		local function rnd(k) return regions:hash(salt + k, gx, gz) end
		if rnd(4) > likely then return false end
		local x, z = floor((gx + rnd(1)) * CELL), floor((gz + rnd(2)) * CELL)
		local top = floor((gy + rnd(3)) * CELL_Y)
		local here = regions:locate(x, top, z)
		local def = here and palette[here.biome] and palette[here.biome].terraces
		if not def or rnd(4) > def.chance or here.edge < 75 then return false end
		local ground = cave.floor_below(x, top, z, CELL_Y)
		if not ground or not cave.is_air(x, ground + 9, z) then return false end

		local ax, az, heights, best = nil, nil, nil, 0
		for i = 0, 7 do
			local a = (i + rnd(5)) * math.pi / 4
			local dx, dz = math.cos(a), math.sin(a)
			local h = descent(x, ground, z, dx, dz)
			local drop = h and h[1] - h[STEPS] or 0
			if drop >= 6 and drop <= 20 and drop > best then ax, az, heights, best = dx, dz, h, drop end
		end
		if not heights then return false end

		local level = {}
		for k = 1, STEPS do
			level[k] = heights[k] + 1
			if k > 1 then
				level[k] = min(level[k], level[k - 1] - 1)
				if level[k - 1] - level[k] > 5 then return false end
			end
		end
		local width = 6.5 + 4 * rnd(6)
		for k = 1, STEPS do
			for side = -1, 1, 2 do
				local s, t = (k - 0.5) * STEP, side * width
				local px, pz = floor(x + ax * s - az * t), floor(z + az * s + ax * t)
				local h = cave.height_near(px, level[k], pz)
				if not h or level[k] - h > 7 or not cave.can_carve(px, level[k], pz)
					or not cave.can_carve(px, level[k] + HEADROOM, pz) then
					return false
				end
			end
		end
		for _, y in ipairs({ level[STEPS] - FOOTING, level[1] + HEADROOM }) do
			local other = regions:locate(x, y, z)
			if not other or other.stage ~= here.stage then return false end
		end
		local mx, mz = x + ax * LENGTH / 2, z + az * LENGTH / 2
		local reach = floor(math.sqrt((LENGTH / 2 + 3) ^ 2 + (width + 3) ^ 2)) + 1
		local t = {
			x = x, z = z, ax = ax, az = az, level = level, width = width, biome = here.biome, rank = rnd(8),
			seed = floor(rnd(7) * 1000), notch = {},
			minp = { x = floor(mx - reach), y = level[STEPS] - FOOTING, z = floor(mz - reach) },
			maxp = { x = floor(mx + reach), y = level[1] + HEADROOM, z = floor(mz + reach) },
		}
		for k = 1, STEPS - 1 do t.notch[k] = (rnd(8 + k) - 0.5) * width end
		-- Un lac tout près : il a la priorité
		if #lakes.list(t.minp, t.maxp) > 0 then return false end
		return t
	end

	local function candidate(gx, gy, gz)
		local key = gx .. "," .. gy .. "," .. gz
		if raw[key] == nil then
			raw[key] = false
			for try = 0, TRIES - 1 do raw[key] = raw[key] or attempt(gx, gy, gz, try) end
		end
		return raw[key]
	end

	local function touches(a, b)
		return a.minp.x <= b.maxp.x and a.maxp.x >= b.minp.x and a.minp.y <= b.maxp.y and a.maxp.y >= b.minp.y
			and a.minp.z <= b.maxp.z and a.maxp.z >= b.minp.z
	end
	M.touches = touches

	local function site(gx, gy, gz)
		local key = gx .. "," .. gy .. "," .. gz
		if final[key] == nil then
			local t = candidate(gx, gy, gz)
			for i = gx - 1, t and gx + 1 or gx - 2 do
				for j = gy - 1, gy + 1 do
					for k = gz - 1, gz + 1 do
						local o = candidate(i, j, k)
						if t and o and o.rank > t.rank and touches(o, t) then t = false end
					end
				end
			end
			final[key] = t
		end
		return final[key]
	end

	-- Cascades de vasques qui touchent une zone
	function M.list(minp, maxp)
		local list, reach = {}, LENGTH + 30
		for gx = floor((minp.x - reach) / CELL), floor((maxp.x + reach) / CELL) do
			for gy = floor((minp.y - 40) / CELL_Y), floor((maxp.y + CELL_Y + 40) / CELL_Y) do
				for gz = floor((minp.z - reach) / CELL), floor((maxp.z + reach) / CELL) do
					local t = site(gx, gy, gz)
					if t and touches(t, { minp = minp, maxp = maxp }) then list[#list + 1] = t end
				end
			end
		end
		return list
	end

	-- Marche (1 à STEPS) d'une colonne, ou nil ; second résultat : position en travers de la pente
	local function step_at(t, x, z)
		local dx, dz = x - t.x, z - t.z
		local s, across = dx * t.ax + dz * t.az, dz * t.ax - dx * t.az
		-- rebords en festons, comme de vraies vasques de travertin
		s = s + 1.5 * math.cos(across * 0.75 + t.seed) + 1.8 * regions:noise(207, x / 5, z / 5)
		if s < 0 or s >= LENGTH then return nil end
		local k = floor(s / STEP) + 1
		if abs(across) > t.width + 1.6 * math.cos(k * 2.1 + t.seed) + 1.5 * regions:noise(208, x / 6, z / 6) then
			return nil
		end
		return k, across
	end
	M.step_at = step_at

	-- "water", "notch" (déversoir) ou "rim" ; et le niveau
	function M.kind_at(t, x, z, look)
		look = look or step_at
		local k, across = look(t, x, z)
		if not k then return nil end
		local rim, lower = false, false
		for i = 1, 4 do
			local n = look(t, x + (i == 1 and 1 or i == 2 and -1 or 0), z + (i == 3 and 1 or i == 4 and -1 or 0))
			if not n or n > k then rim = true end
			if n and n > k then lower = true end
		end
		if not rim then return "water", t.level[k] end
		if lower and t.notch[k] and abs(across - t.notch[k]) < 0.8 then return "notch", t.level[k] end
		return "rim", t.level[k]
	end

	-- Pendant le creusement, la marche d'une colonne sert aussi à ses quatre voisines : on la garde
	local function remembered(t)
		local steps, spots = {}, {}
		return function(_, x, z)
			local key = (x - t.minp.x + 1) * 256 + z - t.minp.z + 1
			local k = steps[key]
			if k == nil then
				local step, across = step_at(t, x, z)
				k, spots[key] = step or false, across
				steps[key] = k
			end
			return k or nil, spots[key]
		end
	end

	function M.dig(t, ids, mine, c_air, data, area, minp, maxp, y0, y1)
		local look = remembered(t)
		for z = max(minp.z, t.minp.z), min(maxp.z, t.maxp.z) do
			for x = max(minp.x, t.minp.x), min(maxp.x, t.maxp.x) do
				local kind, level = M.kind_at(t, x, z, look)
				if kind then
					local pool = kind ~= "rim"
					for y = max(y0, level - FOOTING), min(y1, level + HEADROOM) do
						local vi = area:index(x, y, z)
						local id = data[vi]
						if id == c_air or mine[id] then
							if y > level then
								data[vi] = c_air
							elseif y == level and pool then
								data[vi] = ids.spring
							elseif id == c_air or y >= level - 2 then
								data[vi] = ids.shore
							end
						end
					end
				end
			end
		end
	end

	function M.covers(x, y, z)
		local p = { x = x, y = y, z = z }
		for _, t in ipairs(M.list(p, p)) do
			-- un portail fait quatre blocs de large : regarder aussi autour
			for d = -3, 3, 3 do if step_at(t, x + d, z) or step_at(t, x, z + d) then return true end end
		end
		return false
	end

	return M
end
