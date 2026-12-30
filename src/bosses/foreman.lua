-- CONTREMAÎTRE ZÉRO. Un automate de six blocs, une casquette, un sifflet. Il ne vous combat pas : il vous embauche.
--
--   100 à 62 %  la consigne : il siffle un ordre. Obéir à temps évite la sanction
--    62 à 30 %  la cadence : les ordres accélèrent, les presses tombent, deux Riveteurs arrivent
--    30 à  0 %  la grève : plus personne n'exécute ses sanctions. Sa carapace est fermée ; il faut lui DÉSOBÉIR, et le
--               scandale l'ouvre
--
-- Une autre fin, sans un coup : six ordres suivis d'affilée, et il accorde douze secondes au personnel exemplaire. Lui
-- tendre alors l'ordre d'arrêt, resté mille ans sur le bureau du directeur. Pendant la grève, il le lit aussi.

local MERIT, AUDIENCE = 6, 12 -- ordres suivis d'affilée ; secondes d'écoute
local OPEN = 7 -- secondes, carapace ouverte
local PLATE, HOUR_REACH = 1.9, 3.4 -- demi-côté d'une plaque de couleur ; rayon d'une heure
local GRACE = 0.9 -- secondes avant de juger une conduite
local LEASH = 9 -- il ne s'éloigne pas du centre

return function(S, engine, structures)
	local site_def, world = structures.kinds.clockzero, structures.world
	local ENTITY = "netheraddons:foreman"
	local FLOOR = 0.5
	local HOURS = {}
	for i, w in ipairs(site_def.WINGS) do HOURS[i] = { x = w[1] * 12.8, z = w[2] * 12.8, name = w[4] } end

	local function sound(name, pos, gain, pitch)
		core.sound_play("netheraddons_" .. name, { pos = pos, gain = gain or 1, pitch = pitch, max_hear_distance = 60 }, true)
	end
	local function sparks(pos, amount, speed, size)
		core.add_particlespawner({ amount = amount, time = 0.15, glow = 14, minpos = vector.offset(pos, -0.4, 0, -0.4),
			maxpos = vector.offset(pos, 0.4, 0.6, 0.4), minvel = { x = -speed, y = speed * 0.3, z = -speed },
			maxvel = { x = speed, y = speed, z = speed }, minacc = { x = 0, y = -9, z = 0 }, maxacc = { x = 0, y = -9, z = 0 },
			minexptime = 0.3, maxexptime = 0.9, minsize = 1, maxsize = size or 2.5, texture = "netheraddons_spark.png" })
	end
	local function steam(pos, amount, speed)
		core.add_particlespawner({ amount = amount, time = 0.4, minpos = vector.offset(pos, -0.6, 0, -0.6),
			maxpos = vector.offset(pos, 0.6, 0.4, 0.6), minvel = { x = -speed, y = 0.5, z = -speed },
			maxvel = { x = speed, y = speed, z = speed }, minexptime = 0.6, maxexptime = 1.4, minsize = 3, maxsize = 8,
			texture = "netheraddons_steam.png" })
	end
	local function tell_everyone(fight, text)
		for name in pairs(fight.players) do core.chat_send_player(name, text) end
	end
	local function flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end

	local ANIMS = { sleep = { 1, 61, 10 }, idle = { 62, 122, 20 }, walk = { 123, 153, 24 }, whistle = { 154, 194, 34 },
		point = { 195, 231, 30 }, stamp = { 232, 258, 28 }, scandal = { 259, 309, 10 }, retire = { 310, 400, 24 } }
	local LOOPS = { sleep = true, idle = true, walk = true }
	local function pose(boss, name, again)
		if boss.posed == name and not again then return end
		boss.posed = name
		local a = ANIMS[name]
		boss.object:set_animation({ x = a[1], y = a[2] }, a[3], 0.1, LOOPS[name] or false)
	end
	local function face(obj, pos)
		local p = obj:get_pos()
		if p then obj:set_yaw(math.atan2(-(pos.x - p.x), pos.z - p.z)) end
	end
	local function nearest(fight, pos)
		local best, best_d
		for _, player in ipairs(engine.fighters(fight)) do
			local d = flat(pos, player:get_pos())
			if not best or d < best_d then best, best_d = player, d end
		end
		return best, best_d
	end
	local function glide(fight, boss, goal, speed)
		local p = boss.object:get_pos()
		local center = world(fight.site, 0, FLOOR, 0)
		local dx, dz = goal.x - p.x, goal.z - p.z
		local d = math.sqrt(dx * dx + dz * dz)
		local v = d > 0.4 and speed or 0
		-- en laisse : il ne quitte pas le centre de sa salle
		if v > 0 and flat(vector.new(p.x + dx / d, 0, p.z + dz / d), center) > LEASH then v = 0 end
		boss.object:set_velocity({ x = v > 0 and dx / d * v or 0, y = math.max(-6, math.min(6, (center.y - p.y) * 5)),
			z = v > 0 and dz / d * v or 0 })
		return v > 0
	end
	local function halt(fight, boss) glide(fight, boss, boss.object:get_pos(), 0) end

	-- Affiche d'un ordre, en grand, au milieu de l'écran ---------------------------------------------------------------
	local posters = {}
	local function clear_poster(name)
		local poster, player = posters[name], core.get_player_by_name(name)
		if poster and player then for _, id in ipairs(poster.ids) do player:hud_remove(id) end end
		posters[name] = nil
	end
	local function show_poster(player, text, color, seconds)
		local name = player:get_player_name()
		clear_poster(name)
		posters[name] = { left = seconds, ids = {
			player:hud_add({ type = "text", position = { x = 0.5, y = 0.22 }, text = text, number = 0x1A1614,
				size = { x = 3, y = 3 }, style = 1, alignment = { x = 0, y = 0 }, offset = { x = 3, y = 3 }, z_index = 20 }),
			player:hud_add({ type = "text", position = { x = 0.5, y = 0.22 }, text = text, number = color,
				size = { x = 3, y = 3 }, style = 1, alignment = { x = 0, y = 0 }, z_index = 21 }) } }
	end
	site_def.posters = posters
	core.register_globalstep(function(dtime)
		for name, poster in pairs(posters) do
			poster.left = poster.left - dtime
			if poster.left <= 0 then clear_poster(name) end
		end
	end)
	core.register_on_leaveplayer(function(player) posters[player:get_player_name()] = nil end)

	-- Ordres -----------------------------------------------------------------------------------------------------------
	-- Lieu : jugé à l'instant où le délai finit. Conduite : surveillée tout du long, après un instant de grâce.
	local function local_pos(fight, player) return structures.kinds.clockzero.unworld(fight.site, player:get_pos()) end
	local function on_plate(parity)
		return function(fight, player)
			local x, y, z = local_pos(fight, player)
			for k = parity, 7, 2 do
				local a = k * math.pi / 4
				local cx, cz = math.floor(8 * math.cos(a) + 0.5), math.floor(8 * math.sin(a) + 0.5)
				if math.abs(x - cx) < PLATE and math.abs(z - cz) < PLATE and y < 3 then return true end
			end
			return false
		end
	end
	local function speed_of(player)
		local v = player:get_velocity()
		return math.sqrt(v.x * v.x + v.z * v.z), v.y
	end
	-- fail(joueur, dt, note) : note est propre au joueur et à cet ordre ; vrai si l'ordre est rompu
	local ORDERS = {
		blue = { text = S("Sur les plaques bleues !"), color = 0x6CACF0, time = 3.8, place = on_plate(1), plates = 1 },
		red = { text = S("Sur les plaques rouges !"), color = 0xEE7A62, time = 3.8, place = on_plate(0), plates = 0 },
		hour = { color = 0xFFD67C, time = 6.2, place = function(fight, player, now)
			local x, _, z = local_pos(fight, player)
			return (x - now.hour.x) ^ 2 + (z - now.hour.z) ^ 2 < HOUR_REACH ^ 2
		end },
		still = { text = S("Plus un geste !"), color = 0xF6EBCB, time = 3.6, fail = function(player)
			local flat_speed, up = speed_of(player)
			return flat_speed > 0.8 or math.abs(up) > 2
		end },
		grounded = { text = S("Ne sautez plus !"), color = 0xF6EBCB, time = 4.2, fail = function(player)
			local _, up = speed_of(player)
			return up > 1.5
		end },
		run = { text = S("Au pas de course !"), color = 0xF6EBCB, time = 4.6, fail = function(player, dt, note)
			if speed_of(player) < 2.4 then note.slow = (note.slow or 0) + dt end
			return (note.slow or 0) > 1.1
		end },
		crouch = { text = S("Baissez la tête !"), color = 0xF6EBCB, time = 3.8, fail = function(player, dt, note)
			if not player:get_player_control().sneak then note.tall = (note.tall or 0) + dt end
			return (note.tall or 0) > 0.9
		end },
	}
	site_def.ORDERS = ORDERS

	local attacks = {}
	-- Le bon endroit brille : toujours dans la première phase, plus jamais ensuite
	local function show_place(fight, order, now)
		local spots = {}
		if now.hour then spots[1] = now.hour
		elseif order.plates then for k = order.plates, 7, 2 do
			local a = k * math.pi / 4
			spots[#spots + 1] = { x = 8 * math.cos(a), z = 8 * math.sin(a) }
		end end
		for _, s in ipairs(spots) do
			local p = world(fight.site, s.x, 0.6, s.z)
			core.add_particlespawner({ amount = 10, time = 0.25, glow = 14, minpos = vector.offset(p, -1.4, 0, -1.4),
				maxpos = vector.offset(p, 1.4, 0.1, 1.4), minvel = { x = 0, y = 1.5, z = 0 }, maxvel = { x = 0, y = 4, z = 0 },
				minexptime = 0.4, maxexptime = 0.8, minsize = 1, maxsize = 2.4, texture = "netheraddons_spark.png" })
		end
	end
	-- Désobéi pendant la grève : le scandale. La poitrine s'ouvre.
	local function scandal(fight, boss)
		local friends = 0
		for _, obj in ipairs(core.get_objects_inside_radius(world(fight.site, 0, 1, 0), 18)) do
			local entity = obj:get_luaentity()
			if entity and entity.name == "netheraddons:number_seven" and entity.helper then friends = friends + 1 end
		end
		-- les compagnons du joueur tiennent les portes ouvertes un peu plus longtemps
		fight.open = OPEN + math.min(3, friends) * 1.5
		fight.opened = (fight.opened or 0) + 1
		engine.interrupt(fight, fight.open + 0.8)
		halt(fight, boss)
		pose(boss, "scandal", true)
		sound("foreman", boss.object:get_pos(), 1, 1.5)
		steam(vector.offset(boss.object:get_pos(), 0, 5.6, 0), 60, 3)
		tell_everyone(fight, S("« QUOI ? » La vapeur lui sort des oreilles. Sa carapace est ouverte !"))
	end
	local function sanction(fight, player, order)
		sparks(player:get_pos(), 40, 4)
		sound("sparks", player:get_pos(), 1, 0.8)
		engine.hurt(nil, player, order.place and 6 or 5)
		player:add_velocity({ x = 0, y = 4, z = 0 })
	end

	local function audience(fight, boss)
		fight.merit, fight.listening = 0, AUDIENCE
		engine.interrupt(fight, AUDIENCE + 1)
		halt(fight, boss)
		pose(boss, "idle", true)
		sound("foreman", boss.object:get_pos(), 0.9, 0.9)
		tell_everyone(fight,
			S("« Personnel exemplaire. Vous avez douze secondes pour présenter une réclamation. Par écrit. »"))
	end

	for name, order in pairs(ORDERS) do
		attacks["order_" .. name] = { windup = order.time, last = 0.7, rest = 1.9,
			tell = function(fight, boss, now)
				-- la cadence : à partir de la deuxième phase, un quart de temps en moins
				local time = order.time * (fight.phase == 2 and 0.78 or 1)
				now.def = setmetatable({ windup = time }, { __index = attacks["order_" .. name] })
				now.notes, now.text = {}, order.text
				if name == "hour" then
					-- jamais la plus éloignée de toutes : il faut pouvoir y arriver
					local best, best_d
					for _ = 1, 2 do
						local hour, far = HOURS[math.random(4)], 0
						for _, player in ipairs(engine.fighters(fight)) do
							far = math.max(far, flat(player:get_pos(), world(fight.site, hour.x, 0, hour.z)))
						end
						if not best or far < best_d then best, best_d = hour, far end
					end
					now.hour, now.text = best, S("Rendez-vous à @1 heures !", best.name)
				end
				halt(fight, boss)
				local player = nearest(fight, boss.object:get_pos())
				if player then face(boss.object, player:get_pos()) end
				pose(boss, "whistle", true)
				sound("whistle", boss.object:get_pos(), 1, fight.phase == 2 and 1.12 or 1)
				for _, p in ipairs(engine.fighters(fight)) do show_poster(p, now.text, order.color, time + 0.4) end
				now.shown, now.time_left = 0, time
			end,
			warn = function(fight, boss, dt, now)
				if now.time > 1.3 and boss.posed == "whistle" then pose(boss, "idle") end
				now.shown = now.shown - dt
				if now.shown <= 0 and order.place and fight.phase ~= 2 then
					now.shown = 0.25
					show_place(fight, order, now)
				end
				if not order.fail or now.time < GRACE then return end
				for _, player in ipairs(engine.fighters(fight)) do
					local key = player:get_player_name()
					local note = now.notes[key] or {}
					now.notes[key] = note
					note.broke = note.broke or order.fail(player, dt, note) or nil
				end
			end,
			act = function(fight, boss, now)
				local rebels, all = {}, engine.fighters(fight)
				for _, player in ipairs(all) do
					local note = now.notes[player:get_player_name()]
					local obeyed
					if order.place then obeyed = order.place(fight, player, now) else obeyed = not (note and note.broke) end
					if not obeyed then rebels[#rebels + 1] = player end
				end
				fight.obeyed = #all > 0 and #rebels == 0
				if fight.phase == 3 then
					if #rebels > 0 then return scandal(fight, boss) end
					sound("foreman", boss.object:get_pos(), 0.8, 1)
					if not fight.hinted then
						fight.hinted = true
						tell_everyone(fight, S("« Bien. » Il referme son registre. Et si, cette fois, on ne l'écoutait pas ?"))
					end
					return
				end
				if order.place then
					-- le sol s'électrise partout ailleurs
					local p = world(fight.site, 0, 0.6, 0)
					core.add_particlespawner({ amount = 160, time = 0.3, glow = 14, minpos = vector.offset(p, -15, 0, -15),
						maxpos = vector.offset(p, 15, 0.1, 15), minvel = { x = 0, y = 1, z = 0 }, maxvel = { x = 0, y = 3, z = 0 },
						minexptime = 0.2, maxexptime = 0.5, minsize = 1, maxsize = 3, texture = "netheraddons_spark.png" })
				end
				for _, player in ipairs(rebels) do sanction(fight, player, order) end
				if #rebels > 0 then
					fight.merit = 0
				elseif fight.obeyed then
					fight.merit = (fight.merit or 0) + 1
					sound("punch", boss.object:get_pos(), 1, 1)
					if fight.merit >= MERIT then audience(fight, boss) end
				end
			end }
	end

	-- Il tape du pied : l'onde court au ras du sol. Un saut suffit.
	attacks.stamp = { windup = 0.95, last = 0.5, rest = 1.4,
		tell = function(fight, boss)
			halt(fight, boss)
			pose(boss, "stamp", true)
			sound("winding", boss.object:get_pos(), 0.8, 1.4)
			local p = world(fight.site, 0, 0.6, 0)
			p.x, p.z = boss.object:get_pos().x, boss.object:get_pos().z
			core.add_particlespawner({ amount = 50, time = 0.9, glow = 10, minpos = vector.offset(p, -5, 0, -5),
				maxpos = vector.offset(p, 5, 0.1, 5), minexptime = 0.3, maxexptime = 0.6, minsize = 1, maxsize = 2,
				texture = "netheraddons_spark.png" })
		end,
		act = function(fight, boss)
			local pos = boss.object:get_pos()
			sound("press", pos, 1, 0.9)
			steam(pos, 50, 5)
			for _, player in ipairs(engine.fighters(fight)) do
				local p = player:get_pos()
				if flat(p, pos) < 6 and p.y < fight.site.y + FLOOR + 0.55 then
					engine.hurt(boss, player, 6)
					local out = vector.direction(pos, p)
					player:add_velocity({ x = out.x * 7, y = 6, z = out.z * 7 })
				end
			end
		end }

	-- Les presses : elles visent où l'on est, frappent où l'on était
	core.register_entity("netheraddons:press_head", { initial_properties = { visual = "cube",
			visual_size = { x = 3, y = 9, z = 3 }, textures = { "netheraddons_iron_frame.png", "netheraddons_spring_steel.png",
				"netheraddons_rusted_plate.png", "netheraddons_rusted_plate.png", "netheraddons_rusted_plate.png",
				"netheraddons_rusted_plate.png" }, physical = false, pointable = false, static_save = false, glow = 3 },
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			local pos = self.object:get_pos()
			if self.life > 3 or not self.bottom then return self.object:remove() end
			if self.life < 1 and pos.y <= self.bottom + 4.5 then
				self.object:set_velocity(vector.zero())
				self.object:set_pos({ x = pos.x, y = self.bottom + 4.5, z = pos.z })
			elseif self.life >= 1 then
				self.object:set_velocity({ x = 0, y = 9, z = 0 })
			end
		end })
	attacks.press = { windup = 1.5, last = 1.2, rest = 1.6,
		tell = function(fight, boss, now)
			halt(fight, boss)
			pose(boss, "point", true)
			sound("winding", boss.object:get_pos(), 1, 0.8)
			now.spots, now.shown = {}, 0
			for _, player in ipairs(engine.fighters(fight)) do
				local p, v = player:get_pos(), player:get_velocity()
				now.spots[#now.spots + 1] = { x = p.x + v.x * 0.5, z = p.z + v.z * 0.5 }
			end
			for _ = 1, 3 do
				local a, r = math.random() * 6.28, 4 + math.random() * 10
				local p = world(fight.site, r * math.cos(a), 0, r * math.sin(a))
				now.spots[#now.spots + 1] = { x = p.x, z = p.z }
			end
		end,
		warn = function(fight, _, dt, now)
			now.shown = now.shown - dt
			if now.shown > 0 then return end
			now.shown = 0.25
			for _, s in ipairs(now.spots) do for k = 0, 9 do
				local a = k * math.pi / 5
				core.add_particle({ pos = { x = s.x + 1.9 * math.cos(a), y = fight.site.y + 0.62, z = s.z + 1.9 * math.sin(a) },
					velocity = { x = 0, y = 0.4, z = 0 }, expirationtime = 0.35, size = 3, glow = 14,
					texture = "netheraddons_spark.png^[colorize:#E03020:120" })
			end end
		end,
		act = function(fight, _, now)
			for _, s in ipairs(now.spots) do
				local bottom = fight.site.y + FLOOR
				local obj = core.add_entity({ x = s.x, y = bottom + 12, z = s.z }, "netheraddons:press_head")
				if obj then
					obj:get_luaentity().bottom = bottom
					obj:set_velocity({ x = 0, y = -42, z = 0 })
				end
			end
			core.after(0.2, function()
				if engine.fights[fight.site.key] ~= fight then return end
				for _, s in ipairs(now.spots) do
					local at = vector.new(s.x, fight.site.y + FLOOR, s.z)
					sound("press", at, 0.8, 1)
					sparks(at, 26, 5)
					for _, player in ipairs(engine.fighters(fight)) do
						local p = player:get_pos()
						if math.abs(p.x - s.x) < 1.8 and math.abs(p.z - s.z) < 1.8 and p.y < at.y + 3 then
							engine.hurt(nil, player, 8)
							local dx, dz = p.x - s.x, p.z - s.z
							local d = math.max(0.3, math.sqrt(dx * dx + dz * dz))
							player:add_velocity({ x = dx / d * 9, y = 4, z = dz / d * 9 }) -- jamais écrasé : repoussé
						end
					end
				end
			end)
		end }

	-- Renforts et grévistes ---------------------------------------------------------------------------------------------
	local function dismiss(fight, noisy)
		for _, obj in ipairs(fight.staff or {}) do
			local pos = obj:get_pos()
			if pos then
				if noisy then steam(pos, 20, 2) sound("scrap", pos, 0.7, 1) end
				obj:remove()
			end
		end
		fight.staff = nil
	end
	local function hire(fight, name, x, z, setup)
		local pos = world(fight.site, x, FLOOR + 0.02, z)
		local obj = core.add_entity(pos, "netheraddons:" .. name)
		local entity = obj and obj:get_luaentity()
		if not entity then return end
		obj:set_properties({ static_save = false })
		face(obj, world(fight.site, 0, 0, 0))
		setup(entity)
		fight.staff = fight.staff or {}
		table.insert(fight.staff, obj)
	end

	-- La fin sans combat : il lit, il ôte sa casquette
	local function retire(fight, boss)
		if fight.retiring then return end
		fight.retiring, fight.listening, fight.open = true, nil, nil
		engine.interrupt(fight, 60)
		dismiss(fight, false)
		halt(fight, boss)
		pose(boss, "idle", true)
		for name in pairs(fight.players) do clear_poster(name) end
		tell_everyone(fight, S("Il lit. Il relit. L'aiguille de son cadran fait un tour complet."))
		sound("tock", boss.object:get_pos(), 1, 0.6)
		core.after(3, function()
			if engine.fights[fight.site.key] ~= fight or not boss.object:get_pos() then return end
			pose(boss, "retire", true)
			sound("foreman", boss.object:get_pos(), 1, 0.7)
			tell_everyone(fight, S("« Alors... la journée est finie ? »"))
		end)
		core.after(7.2, function()
			if engine.fights[fight.site.key] ~= fight or not boss.object:get_pos() then return end
			sound("whistle", boss.object:get_pos(), 1, 0.7)
			engine.win(fight, boss.object:get_pos(), "retired")
		end)
	end
	local function offer(boss, player)
		local fight = engine.fights[boss.fight_key or ""]
		if not fight or fight.retiring then return end
		local stack, name = player:get_wielded_item(), player:get_player_name()
		if stack:get_name() ~= "netheraddons:stop_order" then return end
		if not fight.listening and fight.phase ~= 3 then
			core.chat_send_player(name, S("Il ne regarde même pas la feuille. « Les réclamations, après le travail. »"))
			return
		end
		stack:take_item()
		player:set_wielded_item(stack)
		retire(fight, boss)
	end
	site_def.offer = offer

	-- Tour de jeu -------------------------------------------------------------------------------------------------------
	local function on_tick(fight, dt)
		local boss = fight.parts[1]
		if not boss or fight.retiring then return end
		if fight.listening then
			fight.listening = fight.listening - dt
			if fight.listening <= 0 then
				fight.listening = nil
				tell_everyone(fight, S("« Aucune réclamation. Parfait. Reprise du travail. »"))
				engine.interrupt(fight, 1)
			end
			return halt(fight, boss)
		end
		if fight.open then
			fight.open = fight.open - dt
			if fight.open <= 0 then
				fight.open = nil
				sound("gate_shut", boss.object:get_pos(), 1, 1.2)
				pose(boss, "idle", true)
			end
			return halt(fight, boss)
		end
		if fight.attack then return end
		local pos = boss.object:get_pos()
		local player, d = nearest(fight, pos)
		if not player then return halt(fight, boss) end
		face(boss.object, player:get_pos())
		local moving = d > 3.4 and glide(fight, boss, player:get_pos(), 2)
		if not moving then halt(fight, boss) end
		pose(boss, moving and "walk" or "idle")
	end

	mobs:register_mob(ENTITY, {
		type = "monster", passive = true, hp_min = 560, hp_max = 560, armor = 60, damage = 0,
		description = S("Contremaître Zéro"), visual = "mesh", mesh = "netheraddons_foreman.b3d",
		textures = { { "netheraddons_foreman.png" } }, rotate = 0, backface_culling = false, glow = 3,
		collisionbox = { -0.9, 0, -0.9, 0.9, 5.9, 0.9 }, selectionbox = { -1.1, 0, -1, 1.1, 5.9, 1 }, walk_velocity = 0,
		run_velocity = 0, jump_height = 0, view_range = 1, fear_height = 0, water_damage = 0, lava_damage = 0,
		fire_damage = 0, node_damage = false, suffocation = 0, fall_damage = false, knock_back = false,
		attack_players = false, fly = true, fly_in = "air", fall_speed = 0, blood_amount = 5,
		blood_texture = "netheraddons_spark.png",
		sounds = { distance = 40, damage = "netheraddons_clank", death = "netheraddons_scrap" },
		on_rightclick = function(self, player) offer(self, player) end,
		do_punch = function(self, hitter)
			local fight = engine.fights[self.fight_key or ""]
			if self.asleep or not self.awake or not fight or fight.retiring then return false end
			local entity = hitter and hitter:get_luaentity()
			local friend = entity and entity.name == "netheraddons:number_seven"
			if not (hitter and (hitter:is_player() or friend)) then return false end
			if fight.phase == 3 and not fight.open then
				sound("clank", self.object:get_pos(), 0.9, 0.7)
				if hitter:is_player() and not fight.warned then
					fight.warned = true
					core.chat_send_player(hitter:get_player_name(),
						S("La carapace est fermée. Rien ne l'ouvrira, sinon une contrariété."))
				end
				return false
			end
			-- frapper pendant l'audience, c'est y renoncer
			fight.merit = 0
			if fight.listening then fight.listening = 0.01 end
		end,
		do_custom = function(self)
			if not self.asleep and not engine.fights[self.fight_key or ""] then mobs:remove(self, true) end
			return false
		end,
		on_die = function(self, pos) engine.part_died(self, pos) end,
	})

	-- Midi : il monte de la fosse, assis, encore endormi
	local PIT_FLOOR = 0.5 - site_def.PIT
	function site_def.on_noon(site)
		for _, obj in ipairs(core.get_objects_inside_radius(world(site, 0, PIT_FLOOR + 2, 0), 6)) do
			local entity = obj:get_luaentity()
			if entity and entity.name == ENTITY and entity.asleep then
				obj:set_velocity({ x = 0, y = 2.4, z = 0 })
				sound("machine", obj:get_pos(), 1, 1.3)
				steam(world(site, 0, 0, 0), 80, 3)
				core.after(site_def.PIT / 2.4, function()
					if obj:get_pos() then
						obj:set_velocity(vector.zero())
						obj:set_pos(world(site, 0, FLOOR, 0))
					end
				end)
				return
			end
		end
	end
	function site_def.is_done(site) return engine.state(site).status == "defeated" end

	local def = {
		kind = "clockzero", title = S("Contremaître Zéro"), entity = ENTITY, hp = 560, attacks = attacks,
		in_arena = site_def.in_arena,
		bed = function(site)
			return world(site, 0, site_def.is_noon(site) and not site_def.rising[site.key] and FLOOR or PIT_FLOOR, 0)
		end,
		chest = function(site) return world(site, 0, 1, -6) end,
		phases = {
			{ from = 1, attacks = { "order_blue", "order_red", "order_hour", "order_still", "order_grounded", "stamp" } },
			{ from = 0.62, haste = 0.7, attacks = { "order_blue", "order_red", "order_run", "press", "order_still", "press",
				"order_crouch", "stamp" }, enter = function(fight)
				sound("foreman", world(fight.site, 0, 3, 0), 1, 1.1)
				tell_everyone(fight, S("« La cadence ! LA CADENCE ! » Les presses se mettent en marche."))
				for _, side in ipairs({ -1, 1 }) do
					hire(fight, "riveter", side * 13, -4, function(entity) entity.reach_far = 24 end)
				end
			end },
			{ from = 0.3, haste = 0.8, attacks = { "order_blue", "order_red", "order_still", "press", "order_hour",
				"order_run" }, enter = function(fight)
				engine.interrupt(fight, 3)
				dismiss(fight, true)
				-- ils posent leurs outils, et regardent
				for k = 0, 7 do
					local a = (k + 0.5) * math.pi / 4
					hire(fight, "number_seven", 15.4 * math.cos(a), 15.4 * math.sin(a), function(entity)
						entity.striking = true
					end)
				end
				sound("scrap", world(fight.site, 0, 2, 0), 1, 0.8)
				tell_everyone(fight,
					S("Les Numéros 7 ont posé leurs outils. Plus personne n'exécute ses ordres. Et vous ?"))
			end },
		},
		on_sleep = function(boss) pose(boss, "sleep") end,
		on_wake = function(fight, boss)
			sound("foreman", boss.object:get_pos(), 1, 0.85)
			pose(boss, "idle")
			boss.object:set_properties({ collide_with_objects = false })
			fight.rest = 3.5
			tell_everyone(fight, S("« En retard. Mille ans de retard. Au travail ! »"))
		end,
		on_tick = on_tick,
		on_death = function(fight) dismiss(fight, false) end,
		on_reset = function(site, done)
			for _, obj in ipairs(core.get_objects_inside_radius(world(site, 0, 2, 0), 20)) do
				local entity = obj:get_luaentity()
				if entity and (entity.striking or entity.reach_far or entity.name == "netheraddons:press_head") then
					obj:remove()
				end
			end
			done()
		end,
		on_victory = function(site, _, ending)
			structures.with_site(site, function() site_def.mend(site) end)
			for _, player in ipairs(core.get_connected_players()) do
				if vector.distance(player:get_pos(), world(site, 0, 8, 0)) < 62 then
					core.chat_send_player(player:get_player_name(), ending
						and S("Il range son sifflet, et s'en va par le quai. L'horloge donne enfin l'heure.")
						or S("Les machines s'arrêtent. L'horloge donne enfin l'heure."))
				end
			end
		end,
		on_rebirth = function(site, done) site_def.restore(site, done) end,
		loot = { { "netheraddons:ancient_alloy", 8, 20 }, { "netheraddons:ancient_component", 2, 5 },
			{ "netheraddons:opal_glass", 10, 24 }, { "netheraddons:star_lit", 6, 16 }, { "netheraddons:brass_trim", 10, 24 },
			{ "netheraddons:spring_shears", 1, 1, 0.5 }, { "netheraddons:foreman_cap", 1, 1, 0.35 },
			{ "default:gold_ingot", 6, 14 }, { "default:mese_crystal", 3, 7, 0.7 }, { "default:diamond", 2, 4, 0.5 } },
		trophy = { defeated = "netheraddons:foreman_whistle", retired = "netheraddons:sunday_watch" },
	}
	engine.register(def)

	-- Sa pointeuse : y prendre son service le réveille
	local asked = {}
	core.override_item("netheraddons:wake_clock", { on_rightclick = function(pos, _, player)
		local site = player and engine.site_at(pos)
		if not site or site.kind ~= "clockzero" then return end
		local name, state = player:get_player_name(), engine.state(site)
		if state.status == "defeated" then
			local days = math.max(1, math.ceil(((state.reborn or 0) - engine.now()) / 86400))
			core.chat_send_player(name, S("« Fermé. » La semaine reprend dans @1 jour(s).", days))
		elseif not site_def.is_noon(site) or site_def.rising[site.key] then
			core.chat_send_player(name, S("« Prise de service : midi. » Et l'horloge ne s'arrête jamais sur midi."))
		elseif state.status == "fight" or state.dirty then
			core.chat_send_player(name, S("Le service est commencé."))
		elseif not asked[name] or core.get_us_time() - asked[name] > 6000000 then
			asked[name] = core.get_us_time()
			sound("punch", pos, 0.8, 0.8)
			core.chat_send_player(name, S("Pointer ici, c'est se faire embaucher, et le réveiller. Recommencez pour pointer."))
		else
			asked[name] = nil
			sound("punch", pos, 1, 1)
			engine.wake(site)
		end
	end })
	core.register_on_leaveplayer(function(player) asked[player:get_player_name()] = nil end)
	return def
end
