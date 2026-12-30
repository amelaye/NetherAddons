-- LE MANÈGE ROUILLÉ, merveille des Terres mécaniques. Au milieu des machines, une fête foraine : les ouvriers avaient
-- bien droit à un dimanche. Une ampoule sur dix brille encore, et trois notes tournent, toujours les mêmes.
--
-- Trois composants relancent le moteur. On monte pour de vrai sur les bêtes du Nether. À chaque tour, une rangée
-- d'ampoules se rallume ; au septième, toute la fête brille, et les Numéros 7 des environs viennent regarder.
--
-- L'état vit dans le bloc du moteur : allumé ou non, et sa date dans ses métadonnées. Sept jours, puis tout se rendort.
return function(kit)
	local S = kit.S
	local abs, floor, sqrt, cos, sin, pi, atan2 = math.abs, math.floor, math.sqrt, math.cos, math.sin, math.pi, math.atan2
	local M = { biome = "mechanical", wonder = true, chance = 0.82, half = 27, tries = 1500, now = os.time }
	local TURN, ROWS, DAYS, COST = 12, 7, 7, 3 -- secondes par tour ; rangées d'ampoules ; durée ; composants
	local STAGE = 9 -- rayon du plateau
	local PART, OFF, ON = "netheraddons:ancient_component", "netheraddons:fair_engine", "netheraddons:fair_engine_on"
	M.TURN = TURN
	-- Montures : modèle, peau, échelle, hauteur des pattes, selle, rayon, image. Les bêtes de tout le Nether.
	local MOUNTS = {
		{ "steam_toad", "steam_toad", 1.05, 0, 1.0, 7.2 }, { "filings_rat", "filings_rat", 3, 0, 1.1, 4.4 },
		{ "skull_bearer", "skull_bearer", 1, 0, 1.4, 7.2 }, { "shade_slug", "shade_slug_light", 1.5, 0, 1.15, 7.2 },
		{ "marrow_cruncher", "marrow_cruncher", 1.7, 0, 1.15, 4.4 }, { "glass_scorpion", "glass_scorpion_ashen", 1.5, 0, 0.95,
			7.2 },
		{ "steam_toad", "steam_toad", 1.05, 0, 1.0, 7.2 }, { "filings_rat", "filings_rat", 3, 0, 1.1, 4.4 },
		{ "skull_bearer", "skull_bearer", 1, 0, 1.4, 7.2 }, { "shade_slug", "shade_slug_ice", 1.5, 0, 1.15, 7.2 },
		{ "marrow_cruncher", "marrow_cruncher", 1.7, 0, 1.15, 4.4 }, { "glass_scorpion", "glass_scorpion_ashen", 1.5, 0, 0.95,
			7.2 },
	}
	M.MOUNTS = MOUNTS

	-- Blocs --------------------------------------------------------------------------------------------------------
	local function engine_node(name, title, light, face)
		core.register_node(name, { description = title, paramtype2 = "facedir", tiles = {
				{ name = "netheraddons_brass_plate.png" }, { name = "netheraddons_iron_frame.png" },
				{ name = "netheraddons_iron_frame.png" }, { name = "netheraddons_iron_frame.png" },
				{ name = "netheraddons_iron_frame.png" }, { name = "netheraddons_" .. face .. ".png" } }, paramtype = "light",
			light_source = light, diggable = false, drop = "", is_ground_content = false,
			groups = { unbreakable = 1, not_in_creative_inventory = 1 }, sounds = kit.base.snd.metal,
			on_rightclick = function(pos, _, player) M.touch_engine(pos, player) end })
	end
	engine_node(OFF, S("Moteur de manège, grippé"), 5, "mainspring")
	engine_node(ON, S("Moteur de manège"), 13, "mainspring_wound")
	core.register_node("netheraddons:ticket_booth", { description = S("Guichet"), paramtype2 = "facedir", tiles = {
			{ name = "netheraddons_brass_trim.png" }, { name = "netheraddons_old_wood.png" },
			{ name = "netheraddons_fair_canvas_red.png" }, { name = "netheraddons_fair_canvas_red.png" },
			{ name = "netheraddons_fair_canvas_red.png" }, { name = "netheraddons_punch_clock.png" } }, paramtype = "light",
		light_source = 11, diggable = false, drop = "", is_ground_content = false,
		groups = { unbreakable = 1, not_in_creative_inventory = 1 }, sounds = kit.base.snd.wood,
		on_rightclick = function(pos, _, player) M.buy_ticket(pos, player) end })
	-- le souvenir : une monture de laiton, à poser chez soi
	core.register_node("netheraddons:toy_mount", { description = S("Monture de manège"), drawtype = "nodebox",
		tiles = { { name = "netheraddons_brass_trim.png" } }, paramtype = "light", paramtype2 = "facedir", light_source = 6,
		is_ground_content = false, node_box = { type = "fixed", fixed = { { -0.4, -0.5, -0.4, 0.4, -0.42, 0.4 },
			{ -0.04, -0.42, -0.04, 0.04, 0.5, 0.04 }, { -0.16, -0.12, -0.3, 0.16, 0.12, 0.26 },
			{ -0.1, 0.06, 0.2, 0.1, 0.3, 0.44 }, { -0.14, 0.28, 0.24, -0.06, 0.4, 0.3 }, { 0.06, 0.28, 0.24, 0.14, 0.4, 0.3 },
			{ -0.16, -0.34, 0.12, -0.06, -0.12, 0.22 }, { 0.06, -0.34, 0.12, 0.16, -0.12, 0.22 },
			{ -0.16, -0.34, -0.26, -0.06, -0.12, -0.16 }, { 0.06, -0.34, -0.26, 0.16, -0.12, -0.16 },
			{ -0.03, 0, -0.46, 0.03, 0.06, -0.3 } } }, groups = { cracky = 3, oddly_breakable_by_hand = 3 },
		sounds = kit.base.snd.metal })
	core.register_craftitem("netheraddons:fair_token", { description = S("Jeton de manège") .. "\n"
			.. S("Bon pour un dimanche"), inventory_image = "netheraddons_fair_token.png" })

	-- Place et plan --------------------------------------------------------------------------------------------------
	-- Les deux stands et le train fantôme, un bloc plus large, lus tous les trois blocs : là, le plan creuse. Jamais
	-- contre de la roche à lave.
	local ROOMS = { { -20, 0, -4, -14, 6, 5 }, { 14, 0, -4, 20, 6, 5 }, { -9, 0, -23, 9, 9, -14 } }
	function M.fit(x, top, z, rnd)
		local site = kit.fit_flat(x, top, z, rnd, { radius = 21, tall = 23, drop = 9, rise = 6, below = 9, round = 24 })
		if not site then return nil end
		for _, b in ipairs(ROOMS) do
			for lx = b[1], b[4], 3 do for ly = b[2], b[5], 3 do for lz = b[3], b[6], 3 do
				local w = kit.world(site, lx, ly, lz)
				if not kit.cave.can_carve(w.x, w.y, w.z) then return nil end
			end end end
		end
		return site
	end
	-- Une ampoule de la rangée n : une sur dix brille encore
	local function bulb(p, x, y, z, row, string_f)
		local alive = p:dice(x, y, z) < 0.1
		if string_f then p:set(x, y, z, alive and "bulb_string" or "bulb_string_off", string_f, "bulb" .. row)
		else p:set(x, y, z, alive and "bulb_on" or "bulb_off", 0, "bulb" .. row) end
	end
	local LIGHT = { ["netheraddons:bulb_off"] = "netheraddons:bulb_on",
		["netheraddons:bulb_string_off"] = "netheraddons:bulb_string" }

	local function booth(p, cx, cz, dx, stripes)
		-- dx : côté ouvert (vers le manège) ; 5 de large le long de z
		for z = -3, 3 do for x = -2, 2 do
			p:set(cx + x, 0, cz + z, "old_wood")
			local back = x == -2 * dx
			for y = 1, 4 do
				if back or abs(z) == 3 and x ~= 2 * dx then p:set(cx + x, y, cz + z, y == 1 and "old_wood" or stripes)
				else p:set(cx + x, y, cz + z, "air") end
			end
			-- auvent rayé, qui descend vers les clients
			local slope = 5 + (x * dx < 1 and 1 or 0)
			p:set(cx + x, slope, cz + z, z % 2 == 0 and "fair_canvas_red" or "fair_canvas_cream")
		end
			p:set(cx + 3 * dx, 5, cz + z, z % 2 == 0 and "fair_canvas_red" or "fair_canvas_cream")
			bulb(p, cx + 3 * dx, 4, cz + z, 6, 1)
			if abs(z) < 3 then p:set(cx + 2 * dx, 1, cz + z, "brass_plate") end
		end
	end

	function M.build(p)
		for x = -24, 24 do for z = -24, 24 do
			local d = sqrt(x * x + z * z)
			for y = 1, d < 24 and kit.footing(p.site, x, z, 8) or 0 do
				if y > 3 or d < 23 then p:set(x, -y, z, "slag_rock") end
			end
			local ray = atan2(z, x) / (2 * pi) * 16 % 1
			if d < 21 then p:set(x, 0, z, d % 5 < 1 and "hour_plate" or ray < 0.5 and "clock_floor" or "old_wood")
			elseif d <= 23 then p:set(x, 0, z, "cog_gravel") end
		end end
		-- plateau : deux marches, une couronne d'ampoules
		p:draw(-11, 1, -11, 11, 1, 11, function(x, _, z)
			local d = sqrt(x * x + z * z)
			if d <= STAGE + 0.3 then
				if d > STAGE - 0.7 then return "brass_trim" end
				return (atan2(z, x) / (2 * pi) * 12) % 1 < 0.5 and "fair_canvas_cream" or "fair_canvas_red"
			elseif d <= STAGE + 1.3 then
				local a = floor(atan2(z, x) / (2 * pi) * 40)
				if a % 2 == 0 then bulb(p, x, 1, z, 1) else return "brass_plate" end
			end
		end)
		-- le pilier aux miroirs
		p:draw(-3, 2, -3, 3, 13, 3, function(x, y, z)
			local d = sqrt(x * x + z * z)
			if d > 2.4 then return end
			if d < 1.4 then return "iron_frame" end
			return (y == 2 or y == 7 or y == 12) and "brass_trim" or (x == 0 or z == 0) and y < 12 and "fair_mirror"
				or "fair_canvas_red"
		end)
		-- la toile : un cône rayé, sa frange, sa couronne d'ampoules, et un fanion
		for x = -12, 12 do for z = -12, 12 do
			local d, a = sqrt(x * x + z * z), atan2(z, x) / (2 * pi)
			if d <= 11.6 then
				local y = 9 + floor((11.6 - d) * 0.62 + 0.5)
				local ray = a * 8 % 1
				local lit = d > 3 and d < 10.4 and math.min(ray, 1 - ray) * d * 2 * pi / 8 < 0.5
				if lit then bulb(p, x, y, z, 3 + floor(d) % 2)
				else p:set(x, y, z, floor(a * 24) % 2 == 0 and "fair_canvas_red" or "fair_canvas_cream") end
				if d > 10.6 then
					p:set(x, y - 1, z, "brass_trim")
					if floor(a * 48) % 2 == 0 then bulb(p, x, y - 2, z, 2) end
				elseif d > 9.6 then p:set(x, y - 1, z, "fair_canvas_cream") end
			end
		end end
		for y = 16, 20 do p:set(0, y, 0, "brass_trim") end
		p:set(0, 21, 0, "bulb_off", 0, "bulb7")
		p:set(1, 19, 0, "fair_canvas_red") p:set(2, 19, 0, "fair_canvas_red") p:set(1, 20, 0, "fair_canvas_red")
		for k = 0, 7 do
			local a = (k + 0.5) * pi / 4
			local x, z = floor(10.4 * cos(a) + 0.5), floor(10.4 * sin(a) + 0.5)
			for y = 1, 8 do p:set(x, y, z, y % 3 == 0 and "brass_plate" or "brass_trim") end
		end
		-- mâts et guirlandes, de la toile aux bords de la place
		for k = 0, 7 do
			local a = k * pi / 4 + pi / 8
			local mx, mz = floor(19 * cos(a) + 0.5), floor(19 * sin(a) + 0.5)
			for y = 1, 8 do p:set(mx, y, mz, "iron_frame") end
			p:set(mx, 9, mz, "bulb_off", 0, "bulb7")
			for i = 1, 14 do
				local t = i / 15
				local r = 19 - 8 * t
				local x, z = floor(r * cos(a) + 0.5), floor(r * sin(a) + 0.5)
				local y = floor(8.4 + 0.6 * t - 2.6 * sin(pi * t) + 0.5)
				if not p:get(x, y, z) then bulb(p, x, y, z, 5, abs(cos(a)) > abs(sin(a)) and 0 or 1) end
			end
		end
		-- l'arche d'entrée
		for i = 0, 24 do
			local a = i / 24 * pi
			local x, y = floor(5 * cos(a) + 0.5), 1 + floor(7 * sin(a) + 0.5)
			p:set(x, y, 21, i % 2 == 0 and "fair_canvas_red" or "brass_trim")
			if i % 2 == 0 and y > 1 then bulb(p, x, y, 22, 4) end
		end
		-- à gauche, le tir ; à droite, les pommes de laiton
		booth(p, -17, 0, 1, "fair_canvas_cream")
		for z = -2, 2 do
			p:set(-18, 2, z, "old_wood")
			if z % 2 == 0 then p:set(-18, 3, z, "toy_mount", 1) else p:set(-18, 3, z, "cold_cup", 1) end
		end
		booth(p, 17, 0, -1, "fair_canvas_red")
		for z = -2, 2 do
			p:set(18, 1, z, "work_bench")
			p:set(18, 2, z, z % 2 == 0 and "cog_wheel" or "flower_pot", 1)
		end
		-- au fond, le train fantôme. Il n'y a pas de fantôme. Il n'y en a jamais eu.
		for x = -8, 8 do for z = -21, -16 do for y = 1, 8 do
			local arch = 8 - (abs(x) / 8) ^ 2 * 3.4
			if y <= arch then
				local shell = z == -16 or z == -21 or abs(x) == 8 or y > arch - 1
				local mouth = z == -16 and ((abs(x) - 4) ^ 2 + (y - 1.5) ^ 2 < 5.2)
				local eye = z == -16 and (abs(x) - 2) ^ 2 + (y - 5.6) ^ 2 < 1.2
				if mouth then p:set(x, y, z, "air")
				elseif eye then bulb(p, x, y, z, 6)
				elseif shell then p:set(x, y, z, z == -16 and (abs(x) == 8 or y > arch - 1) and "brass_trim" or "night_enamel")
				else p:set(x, y, z, "air") end
			end
		end end end
		for x = -4, 4 do p:set(x, 1, -18, "iron_track", 1) end
		for _, x in ipairs({ -4, 4 }) do p:set(x, 1, -17, "iron_track", 0) p:set(x, 1, -16, "iron_track", 0) end
		for y = 1, 3 do for x = -1, 1 do p:set(x, y, -20, "fair_mirror") end end
		p:chest(0, 1, -19, 2, { { "netheraddons:bulb_on", 4, 10 }, { "netheraddons:fair_canvas_red", 6, 14 },
			{ "netheraddons:fair_canvas_cream", 6, 14 }, { PART, 1, 3 }, { "default:apple", 3, 9 },
			{ "netheraddons:ancient_alloy", 2, 6 }, { "default:gold_ingot", 1, 4, 0.5 } })
		-- le guichet, et le moteur sous sa lampe
		p:set(3, 1, 13, "ticket_booth", 2, "booth")
		p:set(3, 2, 13, "brass_trim") p:set(3, 3, 13, "amber_lamp")
		p:set(-3, 1, 13, "fair_engine", 2, "engine")
		p:set(-3, 2, 13, "brass_gauge", 2)
		p:set(-4, 1, 13, "iron_frame") p:set(-4, 2, 13, "cog_wheel", 2)
	end

	-- En jeu ---------------------------------------------------------------------------------------------------------
	local function engine_pos(site) return kit.world(site, -3, 1, 13) end
	function M.is_running(site) return core.get_node(engine_pos(site)).name == ON end
	-- Tours faits depuis le démarrage
	function M.turns(site)
		if not M.is_running(site) then return 0 end
		return math.max(0, (M.now() - core.get_meta(engine_pos(site)):get_int("since")) / TURN)
	end
	function M.start(site)
		local pos = engine_pos(site)
		core.swap_node(pos, { name = ON, param2 = core.get_node(pos).param2 })
		core.get_meta(pos):set_int("since", M.now())
		core.sound_play("netheraddons_winding", { pos = pos, gain = 1, max_hear_distance = 40 }, true)
		if netheraddons.on_discovery then netheraddons.on_discovery("carousel", pos) end
	end
	function M.stop(site)
		local pos = engine_pos(site)
		core.swap_node(pos, { name = OFF, param2 = core.get_node(pos).param2 })
		kit.structures.repaint(site, function(c, here)
			return c.what:find("^bulb") and here ~= c[6] and (here == "netheraddons:bulb_on"
				or here == "netheraddons:bulb_string") and c[6] or nil
		end)
	end
	function M.touch_engine(pos, player)
		local site = player and kit.site_at(pos, "carousel")
		if not site then return end
		local name, stack = player:get_player_name(), player:get_wielded_item()
		if M.is_running(site) then
			core.chat_send_player(name, S("Il tourne rond. Il y a un guichet, juste à côté."))
		elseif stack:get_name() == PART and stack:get_count() >= COST then
			stack:take_item(COST)
			player:set_wielded_item(stack)
			M.start(site)
			core.chat_send_player(name, S("Le moteur tousse, crache, et se souvient. Le manège repart."))
		else
			core.chat_send_player(name, S("Un moteur de manège, grippé. Trois composants anciens, peut-être."))
		end
	end

	-- Pièces : un axe que le moteur du jeu fait tourner, douze mâts, douze bêtes
	local function entity(name, more)
		local props = { visual = "mesh", mesh = "netheraddons_fair_pole.b3d", textures = { "netheraddons_fair_pole.png" },
			physical = false, pointable = false, static_save = false, backface_culling = false, glow = 6,
			collisionbox = { 0, 0, 0, 0, 0, 0 } }
		for k, v in pairs(more or {}) do props[k] = v end
		core.register_entity("netheraddons:" .. name, { initial_properties = props })
	end
	entity("fair_axle", { visual = "sprite", textures = { "blank.png" } })
	entity("fair_pole")
	entity("fair_mount")
	local riders = {} -- [joueur] = { site, mât }
	M.riders = riders
	function M.dismount(player)
		local name = player:get_player_name()
		local ride = riders[name]
		if not ride then return end
		riders[name] = nil
		player:set_detach()
		if core.global_exists("player_api") then
			player_api.player_attached[name] = false
			player_api.set_animation(player, "stand", 30)
		end
		-- côté serveur, un cavalier est au centre du manège : on le repose à l'entrée
		player:set_pos(kit.world(ride.site, 0, 1, 14))
	end
	function M.buy_ticket(pos, player)
		local site = player and kit.site_at(pos, "carousel")
		if not site or riders[player:get_player_name()] then return end
		local name, pieces = player:get_player_name(), kit.pieces_of(site)
		if not M.is_running(site) then
			core.chat_send_player(name, S("« Fermé jusqu'à dimanche. » Le moteur, à côté, est froid."))
			return
		end
		local taken = {}
		for _, r in pairs(riders) do if r.site.key == site.key then taken[r.mount] = true end end
		for i, m in ipairs(MOUNTS) do
			local pole = pieces["pole" .. i]
			if pole and pole:get_pos() and not taken[i] and m[6] > 5 then
				riders[name] = { site = site, mount = i }
				player:set_attach(pole, "seat", { x = 0, y = (m[5] + 0.35) * 10, z = 0 }, { x = 0, y = 0, z = 0 })
				if core.global_exists("player_api") then
					player_api.player_attached[name] = true
					core.after(0.2, function() if riders[name] and core.get_player_by_name(name) then
						player_api.set_animation(player, "sit", 30) end end)
				end
				core.chat_send_player(name, S("En selle. Sauter, c'est descendre."))
				return i
			end
		end
		core.chat_send_player(name, S("Toutes les montures sont prises. Au prochain tour."))
	end
	core.register_on_leaveplayer(function(player) riders[player:get_player_name()] = nil end)
	core.register_on_dieplayer(function(player) M.dismount(player) end)

	-- Les Numéros 7 des environs : ils arrivent, et ils regardent
	core.register_entity("netheraddons:fair_guest", { initial_properties = { visual = "mesh",
			mesh = "netheraddons_number_seven.b3d", textures = { "netheraddons_number_seven.png" }, physical = false,
			pointable = false, static_save = false, backface_culling = false, glow = 5 },
		on_step = function(self, dtime)
			if not self.goal then
				self.idle = (self.idle or 0) + dtime
				if self.idle > 1 then self.object:remove() end
				return
			end
			if self.there then return end
			local pos = self.object:get_pos()
			local dx, dz = self.goal.x - pos.x, self.goal.z - pos.z
			local d = sqrt(dx * dx + dz * dz)
			if d < 0.2 then
				self.there = true
				self.object:set_velocity(vector.zero())
				self.object:set_animation({ x = 87, y = 88 }, 1, 0.4, true)
				return
			end
			if not self.walking then
				self.walking = true
				self.object:set_animation({ x = 62, y = 86 }, 24, 0.1, true)
				self.object:set_yaw(atan2(-dx, dz))
			end
			self.object:set_velocity({ x = dx / d * 1.6, y = 0, z = dz / d * 1.6 })
		end })

	-- L'air du manège : les trois notes, puis la suite, qu'on n'avait plus entendue depuis longtemps
	local TUNE = { 1, 1.122, 1, 0.891, 1, 1.335, 1.122, 0.749 }
	kit.upkeep("carousel", 60, function(site, pieces, tick)
		local running, turns = M.is_running(site), M.turns(site)
		if running and turns * TURN > DAYS * 86400 then M.stop(site) return end
		local center = kit.world(site, 0, 1.5, 0)
		local axle, new = kit.ensure(pieces, "axle", "netheraddons:fair_axle", center)
		if not axle then return end
		if new then pieces.speed = nil end
		-- il part doucement : quatre vitesses en huit secondes
		local speed = running and 2 * pi / TURN * math.min(1, 0.25 + floor(turns * TURN / 2) * 0.25) or 0
		if pieces.speed ~= speed then
			pieces.speed = speed
			axle:set_properties({ automatic_rotate = speed })
		end
		for i, m in ipairs(MOUNTS) do
			local a = (i - 1) / #MOUNTS * 2 * pi
			local pole, fresh = kit.ensure(pieces, "pole" .. i, "netheraddons:fair_pole", center)
			if pole and (fresh or new) then
				-- l'attache tourne à l'envers du lacet (moteur : setRotationDegrees), d'où le signe
				pole:set_attach(axle, "", { x = m[6] * cos(a) * 10, y = 0, z = m[6] * sin(a) * 10 },
					{ x = 0, y = -math.deg(a), z = 0 })
				pieces["bob" .. i] = nil
			end
			if pole and pieces["bob" .. i] ~= running then
				pieces["bob" .. i] = running
				local from = i % 2 == 0 and 1 or 62
				pole:set_animation({ x = from, y = from + 60 }, running and 24 or 0, 0.2, true)
			end
			local mount, born = kit.ensure(pieces, "mount" .. i, "netheraddons:fair_mount", center, function(obj)
				obj:set_properties({ mesh = "netheraddons_" .. m[1] .. ".b3d", textures = { "netheraddons_" .. m[2] .. ".png" },
					visual_size = { x = m[3], y = m[3], z = m[3] } })
			end)
			if mount and pole and (born or fresh) then
				mount:set_attach(pole, "seat", { x = 0, y = 3.5, z = 0 }, { x = 0, y = 0, z = 0 })
			end
		end
		if not running then
			if tick % 9 == 0 then
				core.sound_play("netheraddons_barrel_organ", { pos = center, gain = 0.35, pitch = 0.82,
					max_hear_distance = 60 }, true)
			end
			return
		end
		if tick % 2 == 0 then
			core.sound_play("netheraddons_barrel_organ", { pos = center, gain = 0.6, pitch = TUNE[floor(tick / 2) % #TUNE + 1],
				max_hear_distance = 60 }, true)
		end
		-- une rangée par tour. Le monde dit ce qui est déjà allumé : après un arrêt, on rattrape.
		local rows = math.min(ROWS, floor(turns))
		if pieces.rows ~= rows then
			pieces.rows = rows
			if rows > 0 then
				kit.structures.repaint(site, function(c, here)
					local row = tonumber((c.what:match("^bulb(%d)$")))
					return row and row <= rows and LIGHT[here] or nil
				end)
			end
		end
		if rows < ROWS then return end
		-- le septième tour : des invités, et un souvenir pour qui est en selle
		for i = 1, 6 do
			local a = pi / 2 + (i - 3.5) * 0.42 + (i > 3 and 0.35 or -0.35)
			local from = kit.world(site, 20 * cos(a), 0.5, 20 * sin(a))
			kit.ensure(pieces, "guest" .. i, "netheraddons:fair_guest", from, function(obj)
				obj:get_luaentity().goal = kit.world(site, 13.4 * cos(a), 0.5, 13.4 * sin(a))
			end)
		end
		for name, ride in pairs(riders) do
			local player = ride.site.key == site.key and core.get_player_by_name(name)
			local meta = player and player:get_meta()
			if meta and meta:get_string("netheraddons:fair") ~= site.key then
				meta:set_string("netheraddons:fair", site.key)
				for _, item in ipairs({ "netheraddons:fair_token", "netheraddons:toy_mount" }) do
					local rest = player:get_inventory():add_item("main", item)
					if not rest:is_empty() then core.add_item(kit.world(site, 0, 1, 14), rest) end
				end
				core.chat_send_player(name,
					S("Septième tour. Toute la fête brille. On vous glisse dans la main un jeton, et une petite monture de laiton."))
			end
		end
	end)
	function M.live(players)
		players.register_watcher(function(player, state)
			if riders[state.name] and player:get_player_control().jump then M.dismount(player) end
		end)
	end

	-- Aperçu ----------------------------------------------------------------------------------------------------------
	function M.model_pieces()
		local list = {}
		for i, m in ipairs(MOUNTS) do
			local a = (i - 1) / #MOUNTS * 2 * pi
			local x, z = m[6] * cos(a), m[6] * sin(a)
			local bob = 0.35 + 0.3 * sin(i * 2)
			list[#list + 1] = { "fair_pole", "fair_pole", x, 1.5, z, 1, 0, 1, a }
			list[#list + 1] = { m[1], m[2], x, 1.5 + bob, z, m[3], 0, 10, a, 8 }
		end
		return list
	end
	M.views = { outside = { orbit = { 0, 7, 0 }, from = { 0.35, 1 }, reach = { 30, 34, 38 }, up = { 3, 8 }, zoom = 0.95 },
		lit = { orbit = { 0, 7, 0 }, from = { -0.5, 1 }, reach = { 27, 31, 35 }, up = { 6, 11 }, zoom = 0.95 },
		inside = { eye = { 5.5, 4.4, 13.5 }, target = { -1, 4, 0 }, zoom = 1.2 },
		ride = { eye = { 5.2, 3.6, 5.2 }, target = { -8, 4.4, 12 }, zoom = 1.3 } }
	return M
end
