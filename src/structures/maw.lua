-- LA GUEULE DE TRAVERTIN. Une tête de pierre à demi sortie du sol, bouche ouverte. Le vent y joue toujours le même air
-- dans huit stalactites creuses. Qui le lui rejoue, note pour note, fait céder la dalle du fond.

local floor, abs = math.floor, math.abs
local SCALE = { 0, 2, 4, 7, 9, 12, 14, 16 } -- demi-tons : gamme à cinq notes, juste quel que soit l'ordre
local TUNE_LENGTH = 5
local WIND_EVERY = 14

return function(kit)
	local cave = kit.cave
	local M = { biome = "sulfur" }

	function M.fit(x, top, z, rnd)
		local y = cave.floor_below(x, top, z, 90)
		if not y or not cave.is_air(x, y + 12, z) then return nil end
		local first, turn = floor(rnd(4) * 4), nil
		for i = 0, 3 do
			local t = (first + i) % 4
			local dx, dz = t == 1 and 1 or t == 3 and -1 or 0, t == 0 and 1 or t == 2 and -1 or 0
			-- devant la bouche : du vide et un sol à peu près de niveau
			local h = cave.height_near(x + dx * 15, y, z + dz * 15)
			if h and abs(h - y) <= 4 and cave.is_air(x + dx * 20, y + 5, z + dz * 20) then turn = t break end
		end
		if not turn then return nil end
		for i = 0, 7 do
			local a = i * math.pi / 4
			local h = cave.height_near(floor(x + 9 * math.cos(a)), y, floor(z + 9 * math.sin(a)))
			if not h or h - y < -7 then return nil end
		end
		local minp, maxp = { x = x - 16, y = y - 7, z = z - 16 }, { x = x + 16, y = y + 13, z = z + 16 }
		if not kit.is_clear(minp, maxp, y + 1, y + 7) then return nil end
		return { x = x, y = y, z = z, turn = turn, minp = minp, maxp = maxp }
	end

	-- L'air du lieu : cinq notes entre 1 et 8, jamais deux fois la même de suite
	function M.tune(site)
		local notes, seed = {}, site.seed
		for i = 1, TUNE_LENGTH do
			local n = seed % 8 + 1
			if n == notes[i - 1] then n = n % 8 + 1 end
			notes[i], seed = n, floor(seed / 7) + i * 31
		end
		return notes
	end

	-- Place des huit stalactites : un arc, de la plus longue (grave) à la plus courte (aiguë)
	local function pipe(i)
		local a = (i - 4.5) * 0.36
		return floor(6.4 * math.sin(a) + 0.5), 3 + floor((i - 1) / 3), floor(-1 - 4.6 * math.cos(a) + 0.5)
	end

	local function rough(p, x, y, z) return 0.09 * (p:dice(floor(x / 2), floor(y / 2), floor(z / 2)) - 0.5) end

	function M.build(p)
		-- Crâne : coquille épaisse, creusée ; la gueule est ouverte vers +z
		p:draw(-13, -6, -15, 13, 13, 15, function(x, y, z)
			local outer = (x / 11.5) ^ 2 + ((y - 1) / 11) ^ 2 + (z / 13.5) ^ 2 + rough(p, x, y, z)
			if outer > 1 then return end
			local inner = (x / 8.2) ^ 2 + ((y - 0.5) / 8.2) ^ 2 + ((z - 1) / 10.2) ^ 2
			local mouth = z > 4 and (x / 6.6) ^ 2 + ((y - 3) / 4.6) ^ 2 < 1
			if y <= 0 then return y == 0 and (inner < 1 or mouth) and "sulfur_crust" or "travertine" end
			if inner < 1 then return "air" end
			if mouth then return "air" end
			-- les gencives
			if z > 6 and (x / 7.9) ^ 2 + ((y - 3) / 5.9) ^ 2 < 1 then return "vermilion_rock" end
			-- arcades : deux yeux creux où brille la bile
			local ex, ey = abs(x) - 5, y - 9
			if z > 3 and ex * ex + ey * ey < 5 then return ex * ex + ey * ey < 2.2 and "bile_lantern" or "air" end
			return (y + floor(x / 5)) % 6 == 0 and "travertine_polished" or "travertine"
		end)
		-- Langue : un tapis de roche rouge qui sort de la bouche
		p:draw(-2, 0, 2, 2, 0, 15, function(x, _, z)
			if abs(x) <= (z > 13 and 1 or 2) then return "vermilion_rock" end
		end)
		p:draw(-6, 1, 9, 6, 7, 15, function(x, y, z)
			if (x / 6.6) ^ 2 + ((y - 3) / 4.6) ^ 2 < 1 and not p:get(x, y, z) then return "air" end
		end)

		-- Dents : en haut comme en bas, un passage au milieu
		for x = -6, 6 do
			for _, z in ipairs({ 10, 11 }) do
				if (x + z) % 2 == 0 then
					local y = 8
					while y > 1 and p:get(x, y, z) ~= "air" do y = y - 1 end
					if y > 3 then
						local long = 1 + floor(p:dice(x, 3, z) * 2.4)
						for i = 0, long - 1 do p:set(x, y - i, z, i == long - 1 and "stalactite_tip" or "stalactite") end
					end
					if abs(x) > 2 and p:get(x, 1, z) == "air" then p:set(x, 1, z, "stalagmite") end
				end
			end
		end

		-- Les tuyaux : du plafond jusqu'à la pointe chantante
		for i = 1, 8 do
			local x, y, z = pipe(i)
			p:set(x, y, z, "singing_stalactite")
			local up = y + 1
			while p:get(x, up, z) == "air" and up < 12 do
				p:set(x, up, z, "stalactite")
				up = up + 1
			end
		end

		-- Deux veines de bile au plafond : assez pour voir, pas assez pour tout voir
		for _, side in ipairs({ -1, 1 }) do for z = -5, 1, 3 do
			local y = 12
			while y > 5 and p:get(side * 4, y, z) ~= "air" do y = y - 1 end
			p:set(side * 4, y + 1, z, "bile_lantern")
		end end

		-- Vasque au centre, cristaux, brins d'herbe
		for x = -1, 1 do for z = 0, 2 do
			p:set(x, 0, z, "mineral_water_source")
			p:set(x, -1, z, "travertine_polished")
		end end
		p:draw(-7, 1, -8, 7, 1, 9, function(x, _, z)
			if p:get(x, 1, z) ~= "air" or p:get(x, 0, z) ~= "sulfur_crust" then return end
			local d = p:dice(x, 1, z)
			return d < 0.05 and "sulfur_cluster" or d < 0.13 and "amber_grass" or d < 0.17 and "lampion_mushroom" or nil
		end)

		-- Le gosier : une dalle scellée, une niche
		p:box(-1, 0, -13, 1, 3, -10, "travertine_polished")
		p:box(0, 1, -12, 0, 2, -8, "air")
		p:set(0, 1, -10, "travertine_seal")
		p:set(0, 2, -10, "travertine_seal")
		p:set(0, 3, -11, "bile_lantern")
		p:chest(0, 1, -12, 0, { { "netheraddons:sulfur_crystal", 6, 14 }, { "netheraddons:sulfur_geode", 1, 3 },
			{ "netheraddons:hollow_reed", 3, 8 }, { "netheraddons:steam_bladder", 1, 3 },
			{ "netheraddons:blue_torch", 4, 12 }, { "netheraddons:smoke_charge", 1, 4, 0.7 },
			{ "default:gold_ingot", 1, 4, 0.7 }, { "default:mese_crystal", 1, 3, 0.35 } })
	end

	-- La musique -------------------------------------------------------------------------------------------------------
	local PIPE, LIT = "netheraddons:singing_stalactite", "netheraddons:singing_stalactite_lit"
	local heard = {} -- dernières notes jouées par les joueurs, par lieu

	function M.pipe_at(site, i) return kit.world(site, pipe(i)) end

	function M.play(site, i, gain)
		local pos = M.pipe_at(site, i)
		core.sound_play("netheraddons_flute", { pos = pos, gain = gain or 1, pitch = 2 ^ (SCALE[i] / 12 - 0.5),
			max_hear_distance = 40 }, true)
		core.add_particlespawner({ amount = 8, time = 0.3, minpos = vector.offset(pos, -0.1, -0.6, -0.1),
			maxpos = vector.offset(pos, 0.1, -0.5, 0.1), minvel = { x = -0.2, y = -1, z = -0.2 },
			maxvel = { x = 0.2, y = -0.4, z = 0.2 }, minexptime = 0.5, maxexptime = 1, minsize = 1, maxsize = 2,
			texture = "netheraddons_steam.png" })
		if core.get_node(pos).name == PIPE then
			core.swap_node(pos, { name = LIT })
			core.get_node_timer(pos):start(0.7)
		end
	end
	core.override_item(LIT, { on_timer = function(pos) core.swap_node(pos, { name = PIPE }) end })

	function M.is_open(site) return core.get_node(kit.world(site, 0, 1, -10)).name ~= "netheraddons:travertine_seal" end

	-- Un joueur souffle dans un tuyau. Renvoie vrai si l'air est complet.
	function M.sing(site, i)
		M.play(site, i)
		if M.is_open(site) then return false end
		local notes, tune = heard[site.key] or {}, M.tune(site)
		heard[site.key] = notes
		notes[#notes + 1] = i
		if #notes > TUNE_LENGTH then table.remove(notes, 1) end
		for k = 1, TUNE_LENGTH do if notes[k] ~= tune[k] then return false end end
		heard[site.key] = nil
		core.after(1.2, function()
			for y = 1, 2 do core.set_node(kit.world(site, 0, y, -10), { name = "air" }) end
			core.sound_play("netheraddons_seal", { pos = kit.world(site, 0, 1, -10), gain = 1, max_hear_distance = 40 }, true)
			if netheraddons.on_discovery then netheraddons.on_discovery("maw", kit.world(site, 0, 1, 0)) end
		end)
		return true
	end

	local function on_touch(pos)
		local site = kit.site_at(pos, "maw")
		if not site then return end
		for i = 1, 8 do if vector.equals(M.pipe_at(site, i), pos) then return M.sing(site, i) end end
	end
	for _, name in ipairs({ PIPE, LIT }) do
		core.override_item(name, { on_punch = function(pos) on_touch(pos) end,
			on_rightclick = function(pos) on_touch(pos) end })
	end

	-- Le vent : tant que la dalle tient, il rejoue l'air pour qui s'approche
	local last_wind = {}
	function M.live(players)
		players.register_watcher(function(_, state)
			if state.biome ~= "sulfur" or state.count % 8 ~= 0 then return end
			local site = kit.site_at(state.pos, "maw")
			local now = core.get_us_time() / 1000000
			if not site or now - (last_wind[site.key] or -99) < WIND_EVERY or M.is_open(site) then return end
			last_wind[site.key] = now
			for k, i in ipairs(M.tune(site)) do core.after(1 + k * 0.75, function() M.play(site, i, 0.6) end) end
		end)
	end

	M.views = {
		outside = { orbit = { 0, 4, 4 }, from = { 0.35, 1 }, reach = { 18, 22, 26 }, up = { 2, 5, 8 } },
		inside = { eye = { 2, 2.2, 8 }, target = { 0, 3.4, -5 }, zoom = 1.1 },
	}
	return M
end
