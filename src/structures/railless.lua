-- LA GARE SANS RAILS. Un wagon suspendu à son câble, en route depuis mille ans. Il avance de deux blocs par jour. Le
-- panneau annonce son arrivée, et il finit par arriver : ce jour-là seulement, on monte de plain-pied.
return function(kit)
	local S = kit.S
	local abs, floor = math.abs, math.floor
	local M = { biome = "mechanical", now = os.time }
	local CABLE = 14 -- hauteur du câble
	local FROM, TO, PER_DAY = -15, 5, 2 -- z du wagon au départ et à quai ; blocs par jour
	local TRIP = (TO - FROM) / PER_DAY + 2 -- jours d'un voyage : le trajet, puis deux jours à quai

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 17, tall = 21, drop = 9, rise = 6, below = 7 })
	end

	-- Le wagon, autour de son milieu : { x, y, z, nom, param2 }
	local wagon = {}
	for x = -2, 2 do for z = -4, 4 do for y = 6, 11 do
		local wall, tip = abs(x) == 2, abs(z) == 4
		local name
		if y == 6 then name = (wall or tip) and "brass_trim" or "old_wood"
		elseif y == 11 then name = abs(x) < 2 and "copper_scales" or nil
		elseif y == 10 then name = (wall or tip) and "copper_scales" or nil
		elseif wall and tip then name = "brass_plate"
		elseif wall or tip then
			-- fenêtres hautes ; une porte à chaque bout
			name = tip and x == 0 and y < 9 and "air" or y == 7 and "old_wood" or (z % 2 == 0 and wall) and "brass_plate"
				or "opal_glass"
		end
		if name and name ~= "air" then wagon[#wagon + 1] = { x, y, z, name, 0 } end
	end end end
	for _, c in ipairs({ { -1, 7, -2, "work_stool", 1 }, { -1, 7, 0, "work_stool", 1 }, { 1, 7, -1, "work_stool", 3 },
		{ 1, 7, 2, "punch_cards", 0 }, { -1, 7, 2, "work_bench", 0 }, { -1, 8, 2, "cold_cup", 0 }, { 0, 10, 0, "bulb_on", 0 },
		{ 0, 12, 0, "spring_steel", 0 }, { 0, 13, 0, "rail_bogie", 0 } }) do wagon[#wagon + 1] = c end

	core.register_node("netheraddons:rail_bogie", { description = S("Chariot de câble"),
		tiles = { { name = "netheraddons_brass_trim.png" } }, paramtype = "light", light_source = 8,
		is_ground_content = false, diggable = false, drop = "", groups = { unbreakable = 1, not_in_creative_inventory = 1 },
		sounds = kit.base.snd.metal })
	core.register_node("netheraddons:timetable", { description = S("Panneau des départs"), paramtype2 = "facedir",
		tiles = { { name = "netheraddons_iron_frame.png" }, { name = "netheraddons_iron_frame.png" },
			{ name = "netheraddons_iron_frame.png" }, { name = "netheraddons_iron_frame.png" },
			{ name = "netheraddons_iron_frame.png" }, { name = "netheraddons_punch_clock.png" } }, paramtype = "light",
		light_source = 10, is_ground_content = false, groups = { cracky = 3 }, sounds = kit.base.snd.metal,
		on_rightclick = function(pos, _, player)
			local site = player and kit.site_at(pos, "railless")
			if not site then return end
			local days = M.days_left(site)
			core.chat_send_player(player:get_player_name(), days > 0
				and S("Un train, un seul. Retard : mille ans. Arrivée prévue dans @1 jour(s).", days)
				or S("À quai. Les voyageurs sont priés de monter. Départ prochainement."))
		end })

	-- Où le wagon doit être aujourd'hui, et jours avant l'arrivée
	local function trip(site) return (floor(M.now() / 86400) + site.seed) % TRIP end
	function M.goal(site) return math.min(TO, FROM + trip(site) * PER_DAY) end
	function M.days_left(site) return math.max(0, (TO - M.goal(site)) / PER_DAY) end
	function M.where(site)
		for z = FROM, TO do
			if core.get_node(kit.world(site, 0, CABLE - 1, z)).name == "netheraddons:rail_bogie" then return z end
		end
	end
	-- Un pas de `way` blocs. Qui est à bord voyage avec lui.
	function M.shift(site, from, way)
		local riders = {}
		for _, player in ipairs(core.get_connected_players()) do
			local x, y, z = kit.unworld(site, player:get_pos())
			if abs(x) < 2 and y > 6 and y < 10.5 and abs(z - from) < 4.4 then riders[#riders + 1] = player end
		end
		local gone, set = {}, {}
		for _, c in ipairs(wagon) do
			local p = kit.world(site, c[1], c[2], from + c[3])
			if core.get_node(p).name == "netheraddons:" .. c[4] then gone[#gone + 1] = p end
		end
		core.bulk_set_node(gone, { name = "air" })
		for _, c in ipairs(wagon) do
			local p = kit.world(site, c[1], c[2], from + way + c[3])
			if core.get_node(p).name == "air" then
				local def = core.registered_nodes["netheraddons:" .. c[4]]
				set[#set + 1] = { p, { name = "netheraddons:" .. c[4],
					param2 = def.paramtype2 == "facedir" and (c[5] + site.turn) % 4 or 0 } }
			end
		end
		for _, s in ipairs(set) do core.set_node(s[1], s[2]) end
		local a, b = kit.world(site, 0, 0, 0), kit.world(site, 0, 0, way)
		for _, player in ipairs(riders) do
			player:set_pos(vector.add(vector.offset(player:get_pos(), 0, 0.02, 0), vector.subtract(b, a)))
		end
	end
	kit.upkeep("railless", 60, function(site, _, turn)
		if turn % 2 ~= 0 then return end
		local here, goal = M.where(site), M.goal(site)
		if not here or here == goal then return end
		-- le voyage recommence : il ne revient en arrière que si personne ne le regarde partir
		if goal < here then
			for _, player in ipairs(core.get_connected_players()) do
				if vector.distance(player:get_pos(), kit.world(site, 0, 8, 0)) < 24 then return end
			end
		end
		M.shift(site, here, goal > here and 1 or -1)
		core.sound_play("netheraddons_clank", { pos = kit.world(site, 0, CABLE, here), gain = 0.6, pitch = 0.7,
			max_hear_distance = 30 }, true)
	end)

	function M.build(p)
		-- assises, puis deux pylônes et le câble
		p:draw(-13, -7, -22, 13, 0, 18, function(x, y, z)
			local d = math.sqrt((x / 1.1) ^ 2 + (z / 1.6) ^ 2)
			if d < 10.5 - y * 0.2 and y < 0 then return "slag_rock" end
			if d < 10.5 and y == 0 then return (x + z * 2) % 7 < 2 and "oil_gravel" or "cog_gravel" end
		end)
		for _, z in ipairs({ -21, 15 }) do
			for y = -6, CABLE + 3 do
				local w = y > 9 and 1 or y > 4 and 2 or 3
				for _, x in ipairs({ -w, w }) do
					p:set(x, y, z, "iron_frame")
					p:set(x, y, z + 1, y % 4 == 0 and "brass_trim" or "iron_frame")
				end
				if y % 4 == 0 and y > 0 then for x = -w, w do p:set(x, y, z, "rusted_plate") end end
			end
			for x = -2, 2 do p:set(x, CABLE + 3, z, "brass_plate") end
			p:set(0, CABLE + 4, z, "amber_lamp")
			for y = 1, CABLE + 2 do p:set(0, y, z, "chain_link") end
		end
		for z = -21, 16 do p:set(0, CABLE, z, z % 5 == 0 and "brass_trim" or "spring_steel") end
		for _, c in ipairs(wagon) do p:set(c[1], c[2], FROM + c[3], c[4], c[5]) end
		-- le quai : une tour à hauteur du wagon, un escalier, un toit
		for x = -4, 6 do for z = 10, 14 do
			for y = 1, 5 do
				if (x == -4 or x == 6) and (z == 10 or z == 14) then p:set(x, y, z, "iron_frame")
				elseif y == 5 then p:set(x, y, z, "rusted_plate") end
			end
			p:set(x, 6, z, (x + z) % 3 == 0 and "brass_plate" or "old_wood")
			if z == 14 and x ~= 0 then p:set(x, 7, z, "brass_rail", 0) end
		end end
		for z = 10, 14 do p:set(-4, 7, z, "brass_rail", 1) end
		for k = 0, 5 do for z = 8, 9 do
			p:set(6 - k + 3, 1 + k, z, "rusted_plate")
			for y = 1, k do p:set(6 - k + 3, y, z, "iron_frame") end
		end end
		for z = 8, 9 do for x = 3, 5 do p:set(x - 1, 6, z, "old_wood") end end
		for z = 8, 9 do p:set(3, 6, z, "old_wood") end
		for x = -5, 7 do for z = 11, 15 do
			local h = 12 - floor(abs(z - 13) * 0.5)
			p:set(x, h, z, x % 4 == 1 and "brass_trim" or "copper_scales")
		end end
		for _, x in ipairs({ -4, 6 }) do for y = 7, 11 do p:set(x, y, 13, "brass_trim") end end
		p:set(4, 7, 13, "timetable", 0)
		p:set(4, 8, 13, "amber_lamp")
		p:set(-2, 7, 13, "work_stool") p:set(-3, 7, 13, "work_stool")
		p:set(2, 11, 13, "bulb_on")
		p:chest(5, 7, 12, 1, { { "netheraddons:ancient_alloy", 2, 6 }, { "netheraddons:rivets", 3, 9 },
			{ "netheraddons:brass_ladder", 4, 10 }, { "netheraddons:ancient_component", 1, 1, 0.5 }, { "default:apple", 2, 7 },
			{ "default:book", 1, 2, 0.6 }, { "default:mese_crystal", 1, 3, 0.35 } })
	end

	M.views = { outside = { orbit = { 0, 9, -2 }, from = { 1, 0.45 }, reach = { 26, 30, 34 }, up = { 2, 5 } },
		inside = { eye = { -3, 9, 13 }, target = { 1, 9, -12 }, zoom = 1.1 } }
	return M
end
