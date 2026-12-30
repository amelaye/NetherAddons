-- LES BAINS DE L'OUBLI. Des thermes ouverts sur la brume : quatre bassins de couleur autour d'une piscine blanche.
-- Chaque vanne envoie son eau au centre. Deux couleurs, et elles seules, dissolvent le calcaire qui cache la mosaïque.
-- L'indice est sur le linteau de l'entrée, que l'on franchit sans le lire.
--
-- La mosaïque dessine une partition de huit notes : c'est celle de l'Orgue des Geysers (merveille du marais).

local abs, floor = math.abs, math.floor
local POOL = 5.2 -- rayon de la piscine
local BASINS = { { -7, 7 }, { 7, 7 }, { -7, -7 }, { 7, -7 } }
local SCORE = { 5, 3, 6, 5, 8, 7, 5, 3 }

return function(kit)
	local S, cave = kit.S, kit.cave
	local M = { biome = "sulfur", SCORE = SCORE }

	function M.fit(x, top, z, rnd)
		local y = cave.floor_below(x, top, z, 90)
		if not y or not cave.is_air(x, y + 13, z) then return nil end
		local sum, low, high = 0, 0, 0
		for i = 0, 7 do
			local a = i * math.pi / 4
			local px, pz = floor(x + 11 * math.cos(a)), floor(z + 11 * math.sin(a))
			local h = cave.height_near(px, y, pz)
			if not h or not cave.is_air(px, y + 7, pz) then return nil end
			sum, low, high = sum + h - y, math.min(low, h - y), math.max(high, h - y)
		end
		if low < -7 or high > 5 then return nil end
		y = y + floor(sum / 8 + 0.5) + 1
		local minp, maxp = { x = x - 14, y = y - 8, z = z - 14 }, { x = x + 14, y = y + 14, z = z + 14 }
		if not kit.is_clear(minp, maxp, y, y + 9) then return nil end
		return { x = x, y = y, z = z, turn = floor(rnd(4) * 4), minp = minp, maxp = maxp }
	end

	-- Les deux couleurs qui marchent ensemble : 1 à 4, dans l'ordre de kit.colors
	function M.secret(site)
		local first = site.seed % 4 + 1
		local second = (first + floor(site.seed / 4) % 3) % 4 + 1
		return first, second
	end

	local function in_hall(x, z) return abs(x) <= 12 and abs(z) <= 12 and abs(x) + abs(z) <= 19 end
	local function in_pool(x, z) return x * x + z * z <= POOL * POOL end

	-- Rigole d'un bassin vers la piscine : deux segments, le long de z puis en diagonale vers le centre
	local function channel(i)
		local bx, bz = BASINS[i][1], BASINS[i][2]
		local sx, sz, cells = bx > 0 and 1 or -1, bz > 0 and 1 or -1, {}
		-- du bord du bassin (|x| = 5) au bord de la piscine
		for step = 0, 6 do
			local x, z = sx * (5 - floor(step / 2)), sz * (5 - floor((step + 1) / 2))
			if in_pool(x, z) then break end
			cells[#cells + 1] = { x, z }
		end
		return cells
	end

	function M.build(p, site)
		-- Socle, dallage à deux tons, vide au-dessus
		p:draw(-12, -7, -12, 12, 0, 12, function(x, y, z)
			if not in_hall(x, z) then return end
			if y == 0 then
				local r = math.max(abs(x), abs(z))
				return (r == 9 or r == 12) and "vermilion_brick" or (x + z) % 2 == 0 and "travertine_polished" or "travertine_brick"
			end
			-- le socle s'amincit vers le bas, comme une falaise de calcaire
			if abs(x) + abs(z) <= 19 + y * 0.7 + 2 * p:dice(x, y, z) then return "travertine" end
		end)
		p:draw(-12, 1, -12, 12, 12, 12, function(x, _, z) if in_hall(x, z) then return "air" end end)

		-- Marches de l'entrée, côté +z
		for step = 0, 3 do
			for x = -3, 3 do
				p:set(x, -step, 13 + step, "stairs:stair_netheraddons_travertine_polished", 2)
				for y = -step - 1, -7, -1 do p:set(x, y, 13 + step, "travertine") end
				for y = 1 - step, 6 do p:set(x, y, 13 + step, "air") end
			end
		end

		-- Piscine centrale : trois marches d'eau, calcaire au fond
		p:draw(-6, -3, -6, 6, 0, 6, function(x, y, z)
			if in_pool(x, z) then return y > -3 and "mineral_water_source" or "limescale" end
			if y < 0 then return "travertine_polished" end
			if (x * x + z * z) <= 6.4 * 6.4 then return "vermilion_brick" end
		end)

		-- Bassins d'angle, vannes et rigoles
		for i, b in ipairs(BASINS) do
			local bx, bz = b[1], b[2]
			for x = -2, 2 do for z = -2, 2 do
				local corner = abs(x) == 2 and abs(z) == 2
				if not corner then
					p:set(bx + x, 0, bz + z, kit.waters[kit.colors[i]])
					p:set(bx + x, -1, bz + z, "mosaic_" .. kit.colors[i])
				end
			end end
			for _, c in ipairs(channel(i)) do
				p:set(c[1], 0, c[2], "air")
				p:set(c[1], -1, c[2], "mosaic_" .. kit.colors[i])
			end
			local gate = channel(i)[1]
			p:set(gate[1], 0, gate[2], "travertine_brick")
			local sx, sz = bx > 0 and 1 or -1, bz > 0 and 1 or -1
			p:set(sx * 3, 1, sz * 6, "bath_valve", bz > 0 and 2 or 0)
			-- lampe du bassin : une colonnette basse
			p:set(sx * 10, 1, sz * 10 - sz * 1, "travertine_brick")
			p:set(sx * 10, 2, sz * 10 - sz * 1, "bile_lantern")
		end

		-- Colonnade : douze fûts, certains brisés, et l'architrave qui tient encore à l'arrière
		for i = 0, 11 do
			local a = (i + 0.5) * math.pi / 6
			local x, z = floor(11 * math.sin(a) + 0.5), floor(11 * math.cos(a) + 0.5)
			local back = -z / 11 -- 1 au fond, -1 à l'entrée
			local height = back > -0.3 and 8 or 3 + floor(p:dice(x, 0, z) * 6)
			p:set(x, 1, z, "vermilion_brick")
			for y = 2, height do p:set(x, y, z, "travertine_brick") end
			if height == 8 then
				for dx = -1, 1 do for dz = -1, 1 do
					if abs(dx) + abs(dz) == 1 and in_hall(x + dx, z + dz) then
						p:set(x + dx, 8, z + dz, "stairs:slab_netheraddons_travertine_polished", 20)
					end
				end end
			else
				p:set(x, height + 1, z, "stairs:slab_netheraddons_travertine_brick")
				-- un tambour tombé
				local fx, fz = x - (x > 0 and 2 or -2), z
				if not in_pool(fx, fz) and p:get(fx, 0, fz) and not p:get(fx, 0, fz):find("source") then
					p:set(fx, 1, fz, "travertine_brick")
				end
			end
		end

		-- Coupole crevée : une demi-coquille côté fond, dont les bords s'effritent
		p:draw(-12, 8, -12, 12, 14, 12, function(x, y, z)
			local r = math.sqrt(x * x + z * z + ((y - 8) * 1.75) ^ 2)
			if r > 12.4 or r < 11.2 then return end
			local edge = z + 1 + 5 * (p:dice(x, 1, 0) - 0.5) + (y - 8) * 0.8
			if edge > 2 then return end
			if y == 8 then return "travertine_polished" end
			if edge > -0.5 and p:dice(x, y, z) < 0.45 then return end
			return (y - 8) % 3 == 1 and "vermilion_brick" or "travertine_brick"
		end)
		for x = -4, 4, 2 do -- barbes de soufre sous la coupole
			if p:get(x, 12, -7) then
				p:set(x, 11, -7, "sulfur_beard")
				p:set(x, 10, -7, "sulfur_beard_tip")
			end
		end

		-- Portique d'entrée : le linteau porte les deux couleurs du secret
		local first, second = M.secret(site)
		for _, x in ipairs({ -4, 4 }) do
			p:set(x, 1, 12, "vermilion_brick")
			for y = 2, 5 do p:set(x, y, 12, "travertine_brick") end
		end
		for x = -4, 4 do
			p:set(x, 6, 12, abs(x) > 1 and "travertine_polished" or "travertine_brick")
			p:set(x, 7, 12, abs(x) == 4 and "bile_lantern" or "stairs:slab_netheraddons_travertine_polished")
		end
		p:set(-1, 6, 12, "mosaic_" .. kit.colors[first])
		p:set(0, 6, 12, "mosaic_white")
		p:set(1, 6, 12, "mosaic_" .. kit.colors[second])

		-- Derrière la paroi du fond de la piscine : une niche
		p:box(-1, -3, -8, 1, 0, -6, "travertine_polished")
		p:set(0, 0, -6, "vermilion_brick")
		p:set(0, -2, -6, "travertine_seal")
		p:set(0, -1, -6, "travertine_seal")
		p:set(0, -1, -7, "bile_lantern")
		p:chest(0, -2, -7, 0, { { "netheraddons:sulfur_crystal", 5, 12 }, { "netheraddons:mosaic_azure", 4, 9 },
			{ "netheraddons:mosaic_ochre", 4, 9, 0.7 }, { "netheraddons:mosaic_violet", 4, 9, 0.7 },
			{ "netheraddons:antiacid_mucus", 2, 4 }, { "netheraddons:steam_bladder", 1, 2, 0.6 },
			{ "default:gold_ingot", 2, 5, 0.8 }, { "default:mese_crystal", 1, 2, 0.3 } })

		-- Bancs, herbes dans les joints
		for _, x in ipairs({ -11, 11 }) do for z = -2, 2 do
			p:set(x, 1, z, "stairs:stair_netheraddons_travertine_polished", x > 0 and 1 or 3)
		end end
		p:draw(-12, 1, -12, 12, 1, 12, function(x, y, z)
			local under = p:get(x, 0, z)
			local joint = p:get(x, 1, z) == "air" and under and under:find("travertine")
			if joint and p:dice(x, y, z) < 0.05 then return "amber_grass" end
		end)
	end

	-- Le mécanisme -----------------------------------------------------------------------------------------------------
	local function basin_of(site, pos)
		for i, b in ipairs(BASINS) do
			local w = kit.world(site, b[1] > 0 and 3 or -3, 1, b[2] > 0 and 6 or -6)
			if vector.equals(w, pos) then return i, w end
		end
	end
	M.valve_index = basin_of
	local function valve_at(site, i)
		return kit.world(site, BASINS[i][1] > 0 and 3 or -3, 1, BASINS[i][2] > 0 and 6 or -6)
	end
	local function is_open(site, i) return core.get_node(valve_at(site, i)).name == "netheraddons:bath_valve_open" end
	function M.is_revealed(site)
		return core.get_node(kit.world(site, 0, -3, 0)).name ~= "netheraddons:limescale"
	end

	local function fill_channel(site, i, open)
		for k, c in ipairs(channel(i)) do
			local dry = k == 1 and "netheraddons:travertine_brick" or "air"
			core.swap_node(kit.world(site, c[1], 0, c[2]), { name = open and kit.waters[kit.colors[i]] or dry })
		end
	end
	local function fill_pool(site, name)
		local cells = {}
		for x = -5, 5 do for z = -5, 5 do
			if in_pool(x, z) then for y = -2, 0 do cells[#cells + 1] = kit.world(site, x, y, z) end end
		end end
		core.bulk_set_node(cells, { name = name })
	end

	-- Case de la mosaïque : fond azur, notes ocre, portée blanche, bordure violette
	function M.tile(x, z)
		if x * x + z * z > 4.6 * 4.6 then return "violet" end
		local column, height = x + (x < 0 and 5 or 4), z + 5
		if x ~= 0 and SCORE[column] == height then return "ochre" end
		return (x == 0 or height % 2 == 1) and "white" or "azure"
	end

	local function reveal(site)
		local center = kit.world(site, 0, 0, 0)
		core.sound_play("netheraddons_drain", { pos = center, gain = 1, max_hear_distance = 48 }, true)
		core.add_particlespawner({ amount = 200, time = 3, minpos = vector.offset(center, -5, 0.5, -5),
			maxpos = vector.offset(center, 5, 0.6, 5), minvel = { x = 0, y = 0.6, z = 0 }, maxvel = { x = 0, y = 2, z = 0 },
			minexptime = 1, maxexptime = 2, minsize = 3, maxsize = 7, texture = "netheraddons_steam.png" })
		core.after(3, function()
			-- les vannes se referment d'elles-mêmes, puis la piscine se vide
			for i = 1, 4 do
				if is_open(site, i) then
					local v = valve_at(site, i)
					core.swap_node(v, { name = "netheraddons:bath_valve", param2 = core.get_node(v).param2 })
				end
				fill_channel(site, i, false)
			end
			fill_pool(site, "air")
			for x = -5, 5 do for z = -5, 5 do
				if in_pool(x, z) then
					core.set_node(kit.world(site, x, -3, z), { name = "netheraddons:mosaic_" .. M.tile(x, z) })
				end
			end end
			for y = -2, -1 do core.set_node(kit.world(site, 0, y, -6), { name = "air" }) end
			core.sound_play("netheraddons_seal", { pos = center, gain = 1, max_hear_distance = 48 }, true)
			if netheraddons.on_discovery then netheraddons.on_discovery("baths", center) end
		end)
	end

	function M.turn_valve(site, i, pos)
		local open = not is_open(site, i)
		core.swap_node(pos, { name = "netheraddons:bath_valve" .. (open and "_open" or ""),
			param2 = core.get_node(pos).param2 })
		core.sound_play("netheraddons_valve", { pos = pos, gain = 0.8, max_hear_distance = 16 }, true)
		if M.is_revealed(site) then return "dry" end
		fill_channel(site, i, open)
		local opened = {}
		for k = 1, 4 do if is_open(site, k) then opened[#opened + 1] = k end end
		local first, second = M.secret(site)
		if #opened == 0 then fill_pool(site, kit.waters.azure)
		elseif #opened == 1 then fill_pool(site, kit.waters[kit.colors[opened[1]]])
		else
			fill_pool(site, kit.waters.murky)
			if #opened == 2 and opened[1] == math.min(first, second) and opened[2] == math.max(first, second) then
				reveal(site)
				return "revealed"
			end
		end
		return open and "open" or "closed"
	end

	local function on_valve(pos, _, player)
		local site = kit.site_at(pos, "baths")
		local i = site and basin_of(site, pos)
		if not i then return end
		local result = M.turn_valve(site, i, pos)
		if result == "dry" and player then
			core.chat_send_player(player:get_player_name(), S("Le volant tourne à vide : les bains ont livré leur secret."))
		end
	end
	core.override_item("netheraddons:bath_valve", { on_rightclick = on_valve })
	core.override_item("netheraddons:bath_valve_open", { on_rightclick = on_valve })

	M.views = {
		outside = { orbit = { 0, 3, 0 }, from = { 0.6, 1 }, reach = { 22, 26, 30 }, up = { 7, 11, 15 } },
		inside = { eye = { 5, 7.5, 9.5 }, target = { -1, 0, -2 }, zoom = 1.05 },
	}
	return M
end
