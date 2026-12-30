-- LA CARAVANE VITRIFIÉE. Deux chariots, leurs bêtes, leurs conducteurs. La foudre est tombée au milieu du convoi et
-- tout est devenu verre, d'un seul coup, en marche. Le coffre-fort du premier chariot a fondu avec le reste : son
-- verre ne s'amollit que lorsque la tempête revient.
return function(kit)
	local S = kit.S
	local sin, cos, pi, sqrt, abs, floor = math.sin, math.cos, math.pi, math.sqrt, math.abs, math.floor
	local M = { biome = "obsidian" }
	local SEAL = "netheraddons:storm_glass"

	core.register_node(SEAL, { description = S("Verre de tempête"), drawtype = "glasslike", use_texture_alpha = "blend",
		tiles = { { name = "netheraddons_violet_glass.png" } }, paramtype = "light", light_source = 7,
			sunlight_propagates = true,
		is_ground_content = false, diggable = false, drop = "", on_blast = function() end,
		groups = { unbreakable = 1, not_in_creative_inventory = 1 }, sounds = kit.base.snd.glass,
		on_rightclick = function(pos, _, player)
			local site = kit.site_at(pos, "glass_caravan")
			if site then M.touch(site, player) end
		end })

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 15, tall = 20, drop = 7, rise = 5, below = 7 })
	end
	-- Le convoi suit une légère courbe
	local function lane(z) return floor(2.4 * sin(z * 0.12) + 0.5) end

	local function wheel(p, x, y, z)
		for dy = -2, 2 do for dz = -2, 2 do
			local d = sqrt(dy * dy + dz * dz)
			if d < 2.4 and (d > 1.5 or dy == 0 or dz == 0) then p:set(x, y + dy, z + dz, d > 1.5 and "quartz_rib"
				or "vitrified_plank") end
		end end
	end
	local function cart(p, z0, index)
		local cx = lane(z0)
		for z = -3, 3 do for x = -2, 2 do
			p:set(cx + x, 3, z0 + z, "vitrified_plank")
			if abs(x) == 2 or abs(z) == 3 then p:set(cx + x, 4, z0 + z, "vitrified_plank") end
		end end
		for _, side in ipairs({ -3, 3 }) do for _, z in ipairs({ -2, 2 }) do wheel(p, cx + side, 2, z0 + z) end end
		-- arceaux et bâche de verre ; celle du second chariot s'est envolée à moitié
		for z = -3, 3 do for a = 0, 16 do
			local t = a / 16 * pi
			local x, y = floor(2.4 * cos(t) + 0.5), 5 + floor(3 * sin(t) + 0.5)
			if z % 3 == 0 then p:set(cx + x, y, z0 + z, "quartz_rib")
			elseif index == 1 or z < 0 then p:set(cx + x, y, z0 + z, "violet_glass") end
		end end
		p:set(cx, 7, z0 + 3, "ember_glass") -- la lanterne est restée allumée
		p:set(cx - 1, 4, z0 + 2, "glass_statue", 0)
	end
	local GLASS = { bone = "glass_beast", marrow = "glass_beast" }
	-- Une grande bête à long cou, arrêtée en plein pas
	local function beast(p, z0, stride)
		local cx, craft = lane(z0), kit.craft
		craft.blob(p, cx, 6, z0, 2.2, 2.1, 3.6, "glass_beast")
		for i, leg in ipairs({ { -1.5, 2.2 }, { 1.5, 2.2 }, { -1.5, -2.2 }, { 1.5, -2.2 } }) do
			local step = (i % 3 == 1 and 1 or -1) * stride
			craft.limb(p, { { cx + leg[1], 5, z0 + leg[2] }, { cx + leg[1] * 1.1, 3, z0 + leg[2] + step * 0.7 },
				{ cx + leg[1] * 1.1, 1, z0 + leg[2] + step * 1.6 } }, 0.75, 0.55, GLASS)
		end
		craft.limb(p, { { cx, 7, z0 + 2.5 }, { cx, 10, z0 + 4 }, { cx, 13, z0 + 4.4 } }, 1.1, 0.7, GLASS)
		p:box(cx, 13, z0 + 4, cx, 14, z0 + 7, "glass_beast")
		for _, side in ipairs({ -1, 1 }) do
			p:set(cx + side, 14, z0 + 5, "ember_glass")
			p:set(cx + side, 15, z0 + 4, "quartz_rib")
		end
		for y = 3, 6 do p:set(cx, y, z0 - 4, "glass_beast") end
		-- le harnais, jusqu'au chariot de derrière
		for z = -7, -4 do p:set(cx, 4, z0 + z, "glass_chain") end
	end

	function M.build(p, site)
		p:draw(-10, -7, -19, 10, 0, 19, function(x, y, z)
			local d = (x / 10) ^ 2 + (z / 19) ^ 2
			if d > 1 + math.min(0, y + 1) * 0.03 then return end -- le sable ne déborde jamais du grès
			if y < 0 then return "black_sandstone" end
			-- le verre rayonne depuis l'impact
			local r = sqrt((x - 7) ^ 2 + (z + 5) ^ 2)
			local ray = (math.atan2(z + 5, x - 7) / (2 * pi) * 9) % 1
			return r < 4 + 7 * abs(ray - 0.5) and (r < 3 and "fulgurite" or "volcanic_glass") or "black_sand"
		end)
		p:draw(-10, 1, -19, 10, 15, 19, function(x, _, z) if (x / 10) ^ 2 + (z / 19) ^ 2 < 1 then return "air" end end)
		cart(p, 3, 1)
		cart(p, -15, 2)
		beast(p, 12, 1)
		beast(p, -6, -1)
		-- l'éclair, encore debout
		local x, z, a = 7, -5, 1
		for y = 1, 17 do
			if y % 3 == 0 then a = a + (p:dice(y, 5, 1) - 0.5) * 4 end
			x, z = x + 0.6 * cos(a), z + 0.6 * sin(a)
			p:set(floor(x), y, floor(z), "quartz_rib")
			if y < 9 or y % 4 == 0 then p:set(floor(x) + (y % 2 == 0 and 1 or 0), y, floor(z) + y % 2, "fulgurite") end
			if y == 8 then for k = 1, 5 do p:set(floor(x) - k, y + k, floor(z) + floor(k / 2), "fulgurite") end end
		end
		-- chargement
		local mid, last = lane(3), lane(-15)
		p:chest(mid + 1, 4, 5, 3, { { "netheraddons:night_glass", 6, 16 }, { "default:apple", 2, 8 }, { "wool:violet", 2,
			6 },
			{ "netheraddons:quartz_rib", 4, 10 }, { "default:gold_ingot", 1, 5, 0.6 } })
		p:chest(last, 4, -15, 0, { { "netheraddons:violet_glass", 6, 16 }, { "netheraddons:fulgurite", 6, 14 },
			{ "netheraddons:goblet", 2, 6 }, { "default:steel_ingot", 2, 8 }, { "netheraddons:glass_harp", 1, 1, 0.25 } })
		p.tag = "seal"
		p:box(mid - 1, 4, 1, mid + 1, 6, 3, "storm_glass")
		p.tag = nil
		p:chest(mid, 4, 2, 0, { { "default:gold_ingot", 4, 12 }, { "default:diamond", 1, 3, 0.7 },
			{ "netheraddons:pure_obsidian", 3, 8 },
			{ "netheraddons:live_ash", 2, 5 }, { "netheraddons:glass_rose", 2, 6 }, { "netheraddons:ash_cloak", 1, 1, 0.3 },
			{ "default:mese_crystal", 2, 6, 0.6 } })
		return site
	end

	function M.is_open(site) return core.get_node(kit.world(site, lane(3) - 1, 4, 1)).name ~= SEAL end
	function M.touch(site, player)
		if M.is_open(site) then return true end
		local pos = kit.world(site, lane(3), 5, 2)
		if not netheraddons.storms.is_raging() then
			core.sound_play("netheraddons_glass_note", { pos = pos, gain = 0.7, pitch = 0.8, max_hear_distance = 16 }, true)
			if player then
				core.chat_send_player(player:get_player_name(),
					S("Le verre est froid. Il s'est refermé dans une tempête ; il attend la prochaine."))
			end
			return false
		end
		kit.structures.repaint(site, function(c, here) return c.what == "seal" and here == SEAL and "air" or nil end)
		core.sound_play("netheraddons_glass_open", { pos = pos, gain = 1, max_hear_distance = 40 }, true)
		if netheraddons.on_discovery then netheraddons.on_discovery("glass_caravan", pos) end
		return true
	end

	M.views = { outside = { orbit = { 0, 5, 0 }, from = { 1, 0.35 }, reach = { 22, 26, 30 }, up = { 5, 9 } },
		inside = { eye = { 8.5, 4, 17 }, target = { 0, 6, 4 }, zoom = 0.8 } }
	return M
end
