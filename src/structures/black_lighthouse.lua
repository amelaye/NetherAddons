-- LE PHARE NOIR. Personne ne l'allume. Quand la tempête se lève, son feu prend tout seul, et tourne jusqu'à ce qu'elle
-- retombe. Pour qui marche dans la cendre, c'est le seul point fixe du désert, et un toit.
return function(kit)
	local sqrt, pi, atan2 = math.sqrt, math.pi, math.atan2
	local S = kit.S
	local M = { biome = "obsidian" }
	local WALL, LAMP = 17, 20 -- hauteur du fût, hauteur du feu
	local LIT, COLD = "netheraddons:beacon_lit", "netheraddons:beacon_cold"

	core.register_node(COLD, { description = S("Feu de phare éteint"),
		tiles = { { name = "netheraddons_beacon_cold.png" } },
		paramtype = "light", light_source = 3, is_ground_content = false, groups = { cracky = 2 },
			sounds = kit.base.snd.glass })
	core.register_node(LIT, { description = S("Feu de phare"), tiles = { { name = "netheraddons_beacon_lit.png" } },
		paramtype = "light", light_source = 14, is_ground_content = false, groups = { cracky = 2,
			not_in_creative_inventory = 1 },
		drop = COLD, sounds = kit.base.snd.glass })
	-- posé ailleurs, il garde son habitude : allumé pendant les tempêtes, et seulement là
	core.register_lbm({ name = "netheraddons:beacons", label = "Feux de phare", nodenames = { LIT, COLD },
		run_at_every_load = true,
		action = function(pos, node)
			local want = netheraddons.storms.is_raging() and LIT or COLD
			if node.name ~= want then core.swap_node(pos, { name = want }) end
		end })

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 9, tall = 30, drop = 7, rise = 5, below = 7 })
	end

	local function radius(y) return 5.2 - 1.7 * math.min(1, math.max(0, y) / WALL) end
	function M.build(p)
		p:draw(-9, -7, -9, 9, 0, 9, function(x, y, z)
			local d = sqrt(x * x + z * z)
			if d < 7.6 - y * 0.25 then return y == 0 and d > 6.2 and "black_sand" or y == 0 and "mirror_obsidian"
				or "black_sandstone" end
		end)
		p:draw(-8, 1, -8, 8, 6, 12, function(x, _, z) if x * x + z * z < 72 then return "air" end end)
		-- le fût : deux rubans de quartz qui montent en vis
		for y = 1, WALL do
			local r = radius(y)
			p:draw(-6, y, -6, 6, y, 6, function(x, _, z)
				local d = sqrt(x * x + z * z)
				if d > r + 0.2 then return end
				if d < r - 1 then return "air" end
				local s = (atan2(z, x) / (2 * pi) * 2 + y * 0.075) % 1
				if s < 0.13 then return "quartz_rib" end
				if y > 5 and y % 5 < 3 and s > 0.5 and s < 0.62 then return "violet_glass" end
				return "volcanic_glass"
			end)
		end
		-- planchers, et la chaîne qui les traverse
		for _, y in ipairs({ 5, 11 }) do p:draw(-5, y, -5, 5, y, 5, function(x, _, z)
			if sqrt(x * x + z * z) < radius(y) - 1 then return "mirror_obsidian" end
		end) end
		-- galerie, chambre du feu, bulbe
		p:draw(-6, WALL, -6, 6, WALL + 1, 6, function(x, y, z)
			local d = sqrt(x * x + z * z)
			if y == WALL then return d < 5.7 and (d > 4.8 and "quartz_rib" or "mirror_obsidian") or nil end
			if d < 5.7 and d > 4.8 then return (x + z) % 2 == 0 and "quartz_rib" or "air" end
		end)
		p:draw(-5, WALL + 1, -5, 5, WALL + 6, 5, function(x, y, z)
			local d = sqrt(x * x + z * z)
			if d < 2.6 then return "air" end
			if d < 3.5 then
				local s = (atan2(z, x) / (2 * pi) * 6 + 0.08) % 1
				return s < 0.2 and "quartz_rib" or y < WALL + 3 and s > 0.4 and s < 0.7 and x > 0 and "air" or "night_glass"
			end
		end)
		for y = 0, 9 do
			local u = y / 9
			local r = math.max(0.4, 4.4 * (1 - u) ^ 1.9 * (1 + 0.5 * math.sin(pi * u)))
			p:draw(-5, WALL + 7 + y, -5, 5, WALL + 7 + y, 5, function(x, _, z)
				local d = sqrt(x * x + z * z)
				if d > r + 0.2 then return end
				if y < 4 and d < r - 1.3 then return "air" end
				return y >= 7 and "spire_tip" or (atan2(z, x) / (2 * pi) * 6 + 0.08 + y * 0.05) % 1 < 0.2 and "quartz_rib"
					or "volcanic_glass"
			end)
		end
		p:box(-1, WALL + 1, -1, 1, WALL + 1, 1, "mirror_obsidian")
		p.tag = "fire"
		p:draw(-1, WALL + 2, -1, 1, WALL + 5, 1, function(x, y, z)
			local edge = math.abs(x) + math.abs(z)
			if edge == 0 or edge == 1 and y > WALL + 2 and y < WALL + 5 then return "beacon_cold" end
		end)
		p.tag = nil
		for y = 1, WALL + 1 do p:set(-2, y, -1, "glass_chain") end
		-- le rez-de-chaussée : deux paillasses, un établi, de quoi attendre
		for x = -1, 1 do for y = 1, 3 do for z = 3, 7 do
			if y < 3 or x == 0 then p:set(x, y, z, "air") end
		end end end
		for _, x in ipairs({ -2, 2 }) do for y = 1, 3 do p:set(x, y, 5, "quartz_rib") end end
		p:set(-1, 3, 5, "quartz_rib")
		p:set(1, 3, 5, "quartz_rib")
		p:set(2, 1, -2, "glass_table")
		p:set(2, 2, -2, "candelabrum")
		p:set(3, 1, 0, "glass_chair", 3)
		p:chest(0, 1, -3, 0, { { "default:apple", 3, 9 }, { "netheraddons:live_ash", 1, 4 }, { "netheraddons:glass_rose", 1,
			4 },
			{ "netheraddons:ember_glass", 4, 10 }, { "netheraddons:glass_chain", 6, 16 }, { "default:book", 1, 2, 0.6 },
			{ "netheraddons:ash_cloak", 1, 1, 0.15 }, { "default:mese_crystal", 1, 3, 0.4 } })
		p:set(0, 6, -2, "lectern_open", 0)
		p:set(1, 6, -1, "glass_chair", 3)
		p:set(0, 12, -2, "glass_globe")
	end

	-- Le feu suit la tempête : seulement dans les phares déjà chargés, les autres s'en chargeront à leur chargement
	local function near(pos, reach)
		local found = {}
		local far = vector.new(reach, reach, reach)
		for _, s in ipairs(kit.structures.list(vector.subtract(pos, far), vector.add(pos, far))) do
			if s.kind == "black_lighthouse" then found[#found + 1] = s end
		end
		return found
	end
	function M.set_fire(site, lit)
		local from, to = lit and COLD or LIT, lit and LIT or COLD
		kit.structures.repaint(site, function(c, here) return c.what == "fire" and here == from and to or nil end)
	end
	local function switch(lit)
		local done = {}
		for name, state in pairs(netheraddons.players.state) do
			if state.biome == "obsidian" then
				for _, s in ipairs(near(state.pos, 100)) do
					if not done[s.key] then
						done[s.key] = true
						M.set_fire(s, lit)
						if lit then
							core.sound_play("netheraddons_blower", { to_player = name, pos = kit.world(s, 0, LAMP, 0), gain = 1, pitch = 0.5,
								max_hear_distance = 100 }, true)
						end
					end
				end
			end
		end
	end
	function M.live(players)
		netheraddons.storms.register_on_start(function() switch(true) end)
		netheraddons.storms.register_on_stop(function() switch(false) end)
		-- son rayon tourne dans la cendre
		players.register_watcher(function(_, state)
			if state.biome ~= "obsidian" or not netheraddons.storms.is_raging() or state.count % 2 ~= 0 then return end
			if state.count % 20 == 0 or not state.beacons then state.beacons = near(state.pos, 70) end
			local turn = core.get_us_time() / 1000000 * 0.7
			for _, s in ipairs(state.beacons) do
				local lamp = kit.world(s, 0, LAMP, 0)
				for side = 0, 1 do
					local dir = vector.new(math.cos(turn + side * pi), 0, math.sin(turn + side * pi))
					for i = 1, 5 do
						local at = vector.add(lamp, vector.multiply(dir, i * 6))
						core.add_particlespawner({ amount = 7, time = 0.4, playername = state.name, glow = 14,
							minpos = vector.offset(at, -2, -0.4, -2), maxpos = vector.offset(at, 2, 0.4, 2), minexptime = 0.3,
								maxexptime = 0.5,
							minsize = 3, maxsize = 6, texture = "netheraddons_spark.png" })
					end
				end
			end
		end)
	end

	M.views = { outside = { orbit = { 0, 14, 0 }, from = { 0.4, 1 }, reach = { 22, 26, 30 }, up = { 4, 8 } },
		inside = { eye = { -1.5, 3, 2 }, target = { 1.5, 1.6, -3 }, zoom = 1 } }
	return M
end
