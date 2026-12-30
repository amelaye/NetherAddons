-- LE JARDIN DE FULGURITES. La foudre est tombée cent fois au même endroit. Il en reste un labyrinthe de tubes de verre
-- autour d'un arbre d'éclairs. Les allées sont en sable, et le Ver-foudre y chasse : on y marche, on n'y court pas.
return function(kit)
	local sin, cos, pi, sqrt, floor = math.sin, math.cos, math.pi, math.sqrt, math.floor
	local M = { biome = "obsidian" }
	local RINGS = { 15, 11.5, 8 }
	local WORM_EVERY = 600 -- secondes entre deux vers appelés par le même jardin

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 15, tall = 24, drop = 7, rise = 5, below = 7 })
	end

	function M.build(p, site)
		p:draw(-17, -7, -17, 17, 0, 17, function(x, y, z)
			local d = sqrt(x * x + z * z)
			if d > 17.4 + math.min(0, y + 2) * 0.3 then return end -- le sable ne déborde jamais du grès
			if y < -1 then return "black_sandstone" end
			return d < 3.4 and "volcanic_glass" or "black_sand"
		end)
		p:draw(-17, 1, -17, 17, 12, 17, function(x, _, z) if x * x + z * z < 270 then return "air" end end)
		-- trois anneaux de tubes ; dans chacun une ouverture, jamais en face de la précédente
		local gap = pi / 2
		for i, r in ipairs(RINGS) do
			local count = floor(2 * pi * r / 1.5)
			for k = 0, count - 1 do
				local a = k / count * 2 * pi
				local off = math.abs((a - gap + pi) % (2 * pi) - pi)
				if off * r > 1.6 then
					local x, z = floor(r * cos(a) + 0.5), floor(r * sin(a) + 0.5)
					local h = 3 + floor(3.6 * p:dice(k, i, 3))
					for y = 1, h do p:set(x, y, z, y == h and p:dice(k, i, 9) < 0.09 and "spire_tip" or (y + k) % 7 == 3
						and "quartz_rib"
						or "fulgurite") end
					if h > 4 and k % 2 == 0 then p:set(x + (cos(a) > 0 and 1 or -1), h - 1, z, "fulgurite") end
				end
			end
			-- une cloison par allée : on ne fait pas le tour dans les deux sens
			local wall = gap + (site.seed % 2 == 0 and 0.45 or -0.45)
			if i < 3 then for d = RINGS[i + 1] + 0.5, r - 0.5, 0.5 do
				local x, z = floor(d * cos(wall) + 0.5), floor(d * sin(wall) + 0.5)
				for y = 1, 3 + i % 2 do p:set(x, y, z, "fulgurite") end
			end end
			gap = gap + (site.seed % 2 == 0 and 1 or -1) * (2.3 + 0.5 * p:dice(i, 4, 4))
		end
		-- l'arbre d'éclairs
		local function branch(x, y, z, a, steps, thick, k)
			for i = 1, steps do
				if i % 3 == 0 then a = a + (p:dice(k, i, 7) - 0.5) * 2.6 end
				x, z = x + (thick and 0.25 or 0.8) * cos(a), z + (thick and 0.25 or 0.8) * sin(a)
				y = y + (thick and 1 or 0.6)
				local bx, by, bz = floor(x + 0.5), floor(y + 0.5), floor(z + 0.5)
				p:set(bx, by, bz, "quartz_rib")
				if thick then
					for _, o in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
						if i < 9 or p:dice(i, o[1], o[2]) < 0.4 then p:set(bx + o[1], by, bz + o[2], "fulgurite") end
					end
					if i > 5 and i % 2 == 0 then branch(x, y, z, i * 1.9, 6 + floor(5 * p:dice(i, 8, 8)), false, k + i * 7) end
				elseif i == steps then
					p:set(bx, by, bz, "spire_tip")
				end
			end
		end
		branch(0, 0, 0, 1, 16, true, 40)
		p:set(0, 0, 0, "ember_vein")
		p:chest(2, 1, 0, 1, { { "netheraddons:fulgurite", 6, 16 }, { "netheraddons:pure_obsidian", 2, 6 },
			{ "netheraddons:glass_sting", 1, 3 },
			{ "netheraddons:glass_rose", 2, 6 }, { "default:mese_crystal", 1, 4, 0.7 }, { "default:diamond", 1, 2, 0.4 },
			{ "netheraddons:glass_blade", 1, 1, 0.15 } })
		for k = 0, 13 do
			local a, r = k * 2.4, 5.6 + 8 * p:dice(k, 2, 2)
			local x, z = floor(r * cos(a) + 0.5), floor(r * sin(a) + 0.5)
			if p:get(x, 1, z) == "air" then p:set(x, 1, z, "glass_rose") end
		end
	end

	-- Le maître des lieux : un seul, appelé par la présence de quelqu'un
	local called = {}
	function M.call(site)
		local now = core.get_us_time() / 1000000
		if called[site.key] and now - called[site.key] < WORM_EVERY then return nil end
		for _, obj in ipairs(core.get_objects_inside_radius(site, 40)) do
			local entity = obj:get_luaentity()
			if entity and entity.name == "netheraddons:thunder_worm" then return nil end
		end
		called[site.key] = now
		local a = math.random() * 2 * pi
		return core.add_entity(kit.world(site, floor(13 * cos(a)), 0.5, floor(13 * sin(a))), "netheraddons:thunder_worm")
	end
	function M.live(players)
		players.register_watcher(function(_, state)
			if state.biome ~= "obsidian" or state.count % 8 ~= 0 then return end
			local site = kit.site_at(state.pos, "fulgurite_garden")
			if not site then return end
			local x, y, z = kit.unworld(site, state.pos)
			if sqrt(x * x + z * z) < 15 and y > -1 and y < 5 then M.call(site) end
		end)
	end

	M.views = { outside = { orbit = { 0, 6, 0 }, from = { 0.4, 1 }, reach = { 24, 28 }, up = { 9, 13 } },
		inside = { eye = { 0, 3, 19 }, target = { 0, 6, 0 }, zoom = 0.8 } }
	return M
end
