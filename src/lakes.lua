-- Lacs : où ils sont, et leur creusement dans un chunk.
--
-- Un lac couvre souvent plusieurs chunks. Sa place, son niveau et sa forme sont donc calculés sans lire la carte, à
-- partir de la graine et du bruit de caverne de nether : chaque chunk en creuse sa part et tout se raccorde.
-- Le niveau est pris au point le plus bas des environs, puis fond et bords sont bouchés : rien ne peut s'écouler.

local floor, min, max, sqrt = math.floor, math.min, math.max, math.sqrt
local CELL, CELL_Y = 56, 64 -- au plus un lac par cube de cette taille
local BANK = 10 -- largeur maximale des berges, taillées en pente douce
local REACH_MAX = 56 -- plus grande distance du centre à la fin d'une berge
local AROUND = {}
for i = 0, 7 do AROUND[i + 1] = { math.cos(i * math.pi / 4), math.sin(i * math.pi / 4) } end

return function(regions, palette)
	local M = {}
	local cave = nether.mapgen
	local raw, final = {}, {}

	local function noise_at(x, y, z) return cave.get_cave_perlin_at({ x = x, y = y, z = z }) end
	local function is_air(x, y, z) return noise_at(x, y, z) > cave.TCAVE + cave.get_mapgenblend_adjustments(y) end

	-- Premier sol sous y, en au plus `reach` blocs ; nil s'il n'y en a pas
	local function floor_below(x, y, z, reach)
		local bottom = y - reach
		while not is_air(x, y, z) do
			y = y - 3
			if y < bottom then return nil end
		end
		while is_air(x, y, z) do
			y = y - 3
			if y < bottom then return nil end
		end
		while not is_air(x, y + 1, z) do y = y + 1 end
		return y
	end

	-- Hauteur du sol près d'une altitude connue : un mur compte comme haut, un gouffre comme nil
	local function height_near(x, y, z)
		if not is_air(x, y + 6, z) then return y + 6 end
		return floor_below(x, y + 6, z, 20)
	end

	local function candidate(gx, gy, gz)
		local key = gx .. "," .. gy .. "," .. gz
		if raw[key] ~= nil then return raw[key] end
		raw[key] = false
		local salt = 100000 + gy * 16
		local function rnd(k) return regions:hash(salt + k, gx, gz) end
		local x, z = floor((gx + rnd(1)) * CELL), floor((gz + rnd(2)) * CELL)
		local top = floor((gy + rnd(3)) * CELL_Y)
		local here = regions:locate(x, top, z)
		local def = here and palette[here.biome] and palette[here.biome].lakes
		if not def or rnd(4) > def.chance then return false end
		local radius = def.min + (def.max - def.min) * rnd(5) ^ 1.4
		if here.edge < radius * 1.3 + BANK + 12 then return false end

		local ground = floor_below(x, top, z, CELL_Y)
		if not ground or not is_air(x, ground + 4, z) or not is_air(x, ground + 8, z) then return false end
		local stretch = 0.8 + 0.4 * rnd(6)
		local rx, rz = radius * stretch, radius / stretch
		local level = ground
		for _, reach in ipairs({ 0.55, 1.1 }) do
			for _, d in ipairs(AROUND) do
				local h = height_near(floor(x + d[1] * rx * reach), ground, floor(z + d[2] * rz * reach))
				if not h then return false end
				level = min(level, h)
			end
		end
		level = level - 1
		local depth = floor(def.depth * (0.6 + 0.4 * rnd(7)) + 0.5)
		-- Rester loin du manteau (bruit < 0,4) et des limites d'étage
		for _, d in ipairs(AROUND) do
			if noise_at(floor(x + d[1] * rx * 1.2), level - depth - 3, floor(z + d[2] * rz * 1.2)) < 0.45 then
				return false
			end
		end
		for _, y in ipairs({ level - depth - 3, level + 16 }) do
			local other = regions:locate(x, y, z)
			if not other or other.stage ~= here.stage then return false end
		end
		raw[key] = {
			x = x, z = z, level = level, rx = rx, rz = rz, depth = depth, biome = here.biome, rank = rnd(8),
			liquid = def.liquids[1 + floor(rnd(0) * #def.liquids)],
			reach_x = floor(rx * 1.15 + BANK * rx / min(rx, rz)) + 2, reach_z = floor(rz * 1.15 + BANK * rz / min(rx, rz)) + 2,
		}
		return raw[key]
	end

	-- Deux lacs qui se chevauchent se videraient l'un dans l'autre : seul le mieux classé reste
	local function dominated(l, gx, gy, gz)
		for i = gx - 2, gx + 2 do
			for j = gy - 1, gy + 1 do
				for k = gz - 2, gz + 2 do
					local o = candidate(i, j, k)
					if o and o.rank > l.rank and math.abs(o.x - l.x) < o.reach_x + l.reach_x
						and math.abs(o.z - l.z) < o.reach_z + l.reach_z and math.abs(o.level - l.level) < 28 then
						return true
					end
				end
			end
		end
		return false
	end

	local function lake(gx, gy, gz)
		local key = gx .. "," .. gy .. "," .. gz
		if final[key] == nil then
			local l = candidate(gx, gy, gz)
			final[key] = l and not dominated(l, gx, gy, gz) and l or false
		end
		return final[key]
	end

	-- Lacs qui touchent une zone
	function M.list(minp, maxp)
		local list, reach = {}, 2 * CELL_Y
		for gx = floor((minp.x - REACH_MAX) / CELL), floor((maxp.x + REACH_MAX) / CELL) do
			for gy = floor((minp.y - 80) / CELL_Y), floor((maxp.y + reach) / CELL_Y) do
				for gz = floor((minp.z - REACH_MAX) / CELL), floor((maxp.z + REACH_MAX) / CELL) do
					local l = lake(gx, gy, gz)
					if l and l.x + l.reach_x >= minp.x and l.x - l.reach_x <= maxp.x and l.z + l.reach_z >= minp.z
						and l.z - l.reach_z <= maxp.z and l.level + 14 >= minp.y and l.level - l.depth - 3 <= maxp.y then
						list[#list + 1] = l
					end
				end
			end
		end
		return list
	end

	-- 0 au centre, 1 sur la rive ; contour irrégulier
	function M.distance(l, x, z)
		return sqrt(((x - l.x) / l.rx) ^ 2 + ((z - l.z) / l.rz) ^ 2) + 0.14 * regions:noise(203, x / 9, z / 9)
	end

	-- `mine[id]` : blocs que nous avons le droit de remplacer
	function M.dig(l, ids, mine, c_air, data, area, minp, maxp, y0, y1)
		local radius = min(l.rx, l.rz)
		local rim = 1 + 3.6 / radius -- digue pleine jusqu'au niveau du lac
		local bottom, high = l.level - l.depth - 2, l.level + 13
		for z = max(minp.z, l.z - l.reach_z), min(maxp.z, l.z + l.reach_z) do
			for x = max(minp.x, l.x - l.reach_x), min(maxp.x, l.x + l.reach_x) do
				local d = M.distance(l, x, z)
				local bank = (d - 1) * radius -- distance à la rive, en nœuds : négative dans le lac
				if bank < BANK then
					local deep = l.level - max(1, floor(l.depth * (1 - d * d) + 1)) -- premier bloc du fond
					local islet = d > 0.25 and regions:noise(205, x / 6, z / 6) + 0.4 * regions:noise(206, x / 2.5, z / 2.5) > 0.62
					-- au-dessus de l'eau : dégagé en dôme ; sur la berge : pente d'environ un pour un
					local ground = d < 1 and l.level + (islet and 1 or 0) or l.level + floor(bank * 0.9)
					local clear = d < 1 and l.level + 1 + floor(11 * (1 - d * d)) or l.level + BANK
					for y = max(y0, bottom), min(y1, high) do
						local vi = area:index(x, y, z)
						local id = data[vi]
						if id == c_air or mine[id] then
							if y > ground then
								if y <= clear then data[vi] = c_air end
							elseif d < 1 and not islet and y > deep then
								data[vi] = ids.liquid[l.liquid]
							elseif d < 1 and (islet or y > deep - 2 or id == c_air) or d < rim and y <= l.level then
								data[vi] = ids.shore
							elseif id ~= c_air and bank < 3.5 and y >= l.level - 1 then
								data[vi] = ids.shore
							end
						end
					end
				end
			end
		end
	end

	-- Vrai si un point est au-dessus d'un lac ou sur sa berge
	function M.covers(x, y, z)
		local p = { x = x, y = y, z = z }
		for _, l in ipairs(M.list(p, p)) do
			if M.distance(l, x, z) < 1.4 then return true end
		end
		return false
	end

	return M
end
