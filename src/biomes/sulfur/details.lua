-- Petits décors du marais, posés après la roche et les lacs : flore, cristaux, geysers, nappes de gaz.
--
-- Chacun tient entièrement dans son chunk. Un décor de plusieurs blocs garde une marge avec les bords : le chunk voisin
-- n'a rien à savoir. Tout est tiré de la position : le résultat ne dépend pas de l'ordre d'exploration.

local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local CELL = 10 -- un grand décor au plus par carré de cette taille
local MARGIN = 5
local GAS_REACH, GAS_RISE = 6, 3 -- rayon et épaisseur maximaux d'une nappe (voir basin.lua)

return function(regions, lakes, basin, palette)
	local function id(name) return core.get_content_id("netheraddons:" .. name) end
	local c = {}
	for _, name in ipairs({ "amber_grass", "lampion_mushroom", "lampion_stem", "lampion_cap", "hollow_reed",
		"hollow_reed_tip", "sulfur_beard", "sulfur_beard_tip", "petrified_log", "sulfur_cluster",
		"sulfur_cluster_down", "sulfur_lily", "sulfur_gas", "gas_vent", "geyser_vent", "travertine", "acid_source",
		"sulfur_mud", "sulfur_crust" }) do
		c[name] = id(name)
	end
	local c_air = core.get_content_id("air")
	-- Nos sols et nos roches seulement : un autre biome aura ses propres décors
	local mine = {}
	for _, name in ipairs({ palette.rock, palette.floor, palette.floor2, palette.roof, palette.shore, palette.light }) do
		mine[core.get_content_id(name)] = true
	end
	for _, layer in ipairs(palette.layers) do mine[core.get_content_id(layer.node)] = true end

	return function(data, area, dice, floors, floor_count, roofs, roof_count, minp, maxp)
		local ystride = area.ystride
		local x0, y0, z0, x1, y1, z1 = minp.x, minp.y, minp.z, maxp.x, maxp.y, maxp.z

		local function free_above(vi, height)
			for i = 1, height do if data[vi + i * ystride] ~= c_air then return false end end
			return true
		end

		-- Colonne de `n` blocs vers le haut (step = 1) ou vers le bas (-1), terminée par une pointe
		local function stalk(vi, n, step, body, tip)
			for i = 1, n do data[vi + step * i * ystride] = i == n and tip or body end
		end

		local function geyser(x, y, z, vi)
			if y + 10 > y1 or not free_above(vi, 9) then return end
			for dx = -2, 2 do for dz = -2, 2 do
				local r = abs(dx) + abs(dz)
				if r > 0 and r < 4 and (r < 3 or dice(x + dx, y, z + dz, 41) < 0.5) then
					for dy = 0, -1, -1 do
						local v = area:index(x + dx, y + dy, z + dz)
						if mine[data[v]] or data[v] == c_air and r < 3 then data[v] = c.travertine end
					end
				end
			end end
			data[vi] = c.geyser_vent
			data[vi - ystride] = c.travertine
		end

		local function put(x, y, z, what)
			local v = area:index(x, y, z)
			if data[v] == c_air then data[v] = what end
		end

		local function lampion(x, y, z, vi)
			local height = 4 + floor(dice(x, y, z, 42) * 4)
			if y + height + 4 > y1 or not free_above(vi, height + 3) then return end
			for i = 1, height do data[vi + i * ystride] = c.lampion_stem end
			local r = height > 5 and 3 or 2
			for dx = -r, r do for dz = -r, r do
				local d = dx * dx + dz * dz
				if d <= r * r + 1 then
					put(x + dx, y + height + 1, z + dz, c.lampion_cap)
					if d <= (r - 1) * (r - 1) + 1 then put(x + dx, y + height + 2, z + dz, c.lampion_cap) end
					-- la frange, qui retombe par endroits
					if d > (r - 1) * (r - 1) + 1 and dice(x + dx, y, z + dz, 43) < 0.45 then
						put(x + dx, y + height, z + dz, c.lampion_cap)
					end
				end
			end end
		end

		-- Arbre pétrifié : un tronc tordu, trois ou quatre branches nues qui montent, des barbes de soufre
		local function tree(x, y, z, vi)
			local height = 5 + floor(dice(x, y, z, 44) * 4)
			if y + height + 5 > y1 or not free_above(vi, height + 3) then return end
			for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				if dice(x + d[1], y, z + d[2], 45) < 0.6 then put(x + d[1], y + 1, z + d[2], c.petrified_log) end
			end
			for i = 1, height do data[vi + i * ystride] = c.petrified_log end
			local branches = 3 + floor(dice(x, y, z, 46) * 2)
			local turn = dice(x, y, z, 47) * 6.28
			for b = 1, branches do
				local a, len = turn + b * 6.28 / branches, 2 + floor(dice(x + b, y, z, 48) * 2)
				local by = y + height - floor(dice(x, y, z + b, 49) * 4)
				for i = 1, len do
					local bx, bz = floor(x + math.cos(a) * i + 0.5), floor(z + math.sin(a) * i + 0.5)
					put(bx, by + i - 1, bz, c.petrified_log)
					put(bx, by + i, bz, c.petrified_log)
					if i == len and dice(bx, by, bz, 50) < 0.7 then
						put(bx, by + i - 2, bz, c.sulfur_beard)
						put(bx, by + i - 3, bz, c.sulfur_beard_tip)
					end
				end
			end
		end

		-- Le gaz est plus lourd que l'air : on descend au plus bas, puis on remplit le creux tant qu'il ne déborde pas
		local function gas(x, y, z)
			local moved = true
			for _ = 1, 8 do
				if not moved then break end
				moved = false
				for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
					local nx, nz = x + d[1], z + d[2]
					if nx < x0 + 1 or nx > x1 - 1 or nz < z0 + 1 or nz > z1 - 1 or y <= y0 + 1 then return end
					local v = area:index(nx, y, nz)
					if data[v] == c_air and data[v + ystride] == c_air then
						x, z, moved = nx, nz, true
						while data[v] == c_air do
							y, v = y - 1, v - ystride
							if y <= y0 + 1 then return end
						end
						break
					end
				end
			end
			if x < x0 + GAS_REACH + 1 or x > x1 - GAS_REACH - 1 or z < z0 + GAS_REACH + 1 or z > z1 - GAS_REACH - 1
				or y + GAS_RISE + 1 > y1 or not mine[data[area:index(x, y, z)]] then return end
			local cells = basin(x, y, z, function(px, py, pz)
				local v = area:index(px, py, pz)
				return data[v] == c_air, v
			end)
			if not cells then return end
			for i = 1, #cells do data[cells[i]] = c.sulfur_gas end
			data[area:index(x, y, z)] = c.gas_vent
		end

		-- Flore basse et cristaux, colonne par colonne
		local chosen_x, chosen_z = {}, {}
		for i = 1, floor_count, 3 do
			local x, y, z = floors[i], floors[i + 1], floors[i + 2]
			if y < y1 then
				local vi = area:index(x, y, z)
				local ground = data[vi]
				if mine[ground] and data[vi + ystride] == c_air then
					local gx, gz = floor(x / CELL), floor(z / CELL)
					local g = (gx % 64) * 64 + gz % 64
					if not chosen_x[g] then
						chosen_x[g] = gx * CELL + floor(dice(gx, 7, gz, 30) * CELL)
						chosen_z[g] = gz * CELL + floor(dice(gx, 8, gz, 30) * CELL)
					end
					if x == chosen_x[g] and z == chosen_z[g] then
						if x - x0 >= MARGIN and x1 - x >= MARGIN and z - z0 >= MARGIN and z1 - z >= MARGIN
							and y - y0 >= 2 then
							local kind = dice(x, y, z, 31)
							if kind < 0.24 then geyser(x, y, z, vi)
							elseif kind < 0.40 then lampion(x, y, z, vi)
							elseif kind < 0.60 then tree(x, y, z, vi)
							else gas(x, y, z) end
						end
					elseif ground ~= c.travertine then
						local d = dice(x, y, z, 32)
						-- trois sols sur quatre restent nus : inutile d'aller plus loin
						local grows = d < 0.22 or d > 0.955
						local meadow = grows and regions:noise(210, x / 13, z / 13) or 0
						local reeds = grows and regions:noise(211, x / 9, z / 9) or 0
						if reeds > 0.5 and ground == c.sulfur_mud and d < 0.22 then
							local n = 2 + floor(dice(x, y, z, 33) * 3)
							if y + n <= y1 and free_above(vi, n) then
								stalk(vi, n, 1, c.hollow_reed, c.hollow_reed_tip)
							end
						elseif meadow > 0.1 and d < 0.16 then
							data[vi + ystride] = c.amber_grass
						elseif meadow < -0.35 and d > 0.955 then
							data[vi + ystride] = c.lampion_mushroom
						elseif d > 0.9965 then
							data[vi + ystride] = c.sulfur_cluster
						end
					end
				end
			end
		end

		-- Plafonds : grappes de cristaux et rideaux de barbes
		for i = 1, roof_count, 3 do
			local x, y, z = roofs[i], roofs[i + 1], roofs[i + 2]
			local vi = area:index(x, y, z)
			if y > y0 and mine[data[vi]] and data[vi - ystride] == c_air then
				local d = dice(x, y, z, 35)
				if d < 0.012 then
					data[vi - ystride] = c.sulfur_cluster_down
				elseif d < 0.10 and regions:noise(212, x / 8, z / 8) > 0.45 then
					local n = 1 + floor(dice(x, y, z, 36) * 4)
					if y - n >= y0 and data[vi - n * ystride] == c_air and data[vi - floor(n / 2 + 0.5) * ystride] == c_air
						and (n < 4 or data[vi - 3 * ystride] == c_air) then
						stalk(vi, n, -1, c.sulfur_beard, c.sulfur_beard_tip)
					end
				end
			end
		end

		-- Lacs d'acide : nénuphars en chapelets, cristaux et roseaux sur la rive
		for _, l in ipairs(lakes.list({ x = x0, y = y0, z = z0 }, { x = x1, y = y1, z = z1 })) do
			if l.biome == "sulfur" and l.level + 7 <= y1 and l.level - 1 >= y0 then
				for z = max(z0, l.z - l.reach_z), min(z1, l.z + l.reach_z) do
					for x = max(x0, l.x - l.reach_x), min(x1, l.x + l.reach_x) do
						local vi = area:index(x, l.level, z)
						local d = dice(x, l.level, z, 37)
						if data[vi] == c.acid_source then
							if d < 0.3 and abs(regions:noise(213, x / 11, z / 11)) < 0.16 and data[vi + ystride] == c_air then
								data[vi + ystride] = c.sulfur_lily
							end
						elseif d < 0.16 and mine[data[vi]] and lakes.distance(l, x, z) < 1.5 then
							local v = vi
							for _ = 1, 3 do if data[v + ystride] ~= c_air then v = v + ystride end end
							if data[v + ystride] == c_air and mine[data[v]] then
								if d < 0.05 then
									data[v + ystride] = c.sulfur_cluster
								elseif d > 0.07 and data[v + 2 * ystride] == c_air
									and data[v + 3 * ystride] == c_air then
									stalk(v, d > 0.12 and 3 or 2, 1, c.hollow_reed, c.hollow_reed_tip)
								end
							end
						end
					end
				end
			end
		end
	end
end
