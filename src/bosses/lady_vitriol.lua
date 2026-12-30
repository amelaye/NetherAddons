-- DAME VITRIOL, celle qui goûte. Une limace nacrée qui porte un alambic de verre. La couleur du liquide annonce tout :
-- vert, elle crache ; jaune, elle souffle ; rouge, elle charge.
--
--   100 à 60 %  les trois attaques
--    60 à 25 %  l'acide monte de quatre blocs ; on se bat sur la coursive, dont deux vannes le font redescendre
--    25 à  0 %  l'alambic se brise, elle se divise en trois. Les trois doivent tomber en quinze secondes.
--
-- À apprendre : lui tendre un bloc, comme à une Bavombre. Elle ne sait pas refuser.

local FUSE, FUSE_BONUS = 15, 0.10
local FLOOD, FLOOD_EVERY, LULL = 4, 1.2, 12
local PUDDLE_TIME = 7
local SPLIT_AT = 0.25

return function(S, engine, structures, gas)
	local site_def = structures.kinds.alembic
	local world = structures.world
	local ARENA = site_def.ARENA
	local ENTITY = "netheraddons:lady_vitriol"
	local FLOOR = ARENA.floor + 1
	local function sound(name, pos, gain, pitch)
		core.sound_play("netheraddons_" .. name, { pos = pos, gain = gain or 1, pitch = pitch, max_hear_distance = 50 }, true)
	end
	local function burst(pos, texture, amount, speed, size)
		core.add_particlespawner({ amount = amount, time = 0.2, glow = 8, minpos = vector.offset(pos, -0.6, 0, -0.6),
			maxpos = vector.offset(pos, 0.6, 0.8, 0.6), minvel = { x = -speed, y = 0, z = -speed },
			maxvel = { x = speed, y = speed, z = speed }, minacc = { x = 0, y = -5, z = 0 }, maxacc = { x = 0, y = -5, z = 0 },
			minexptime = 0.5, maxexptime = 1.2, minsize = size or 3, maxsize = 2 * (size or 3), texture = texture })
	end

	-- Allure -------------------------------------------------------------------------------------------------------
	local function brew(boss, color)
		if not boss.object:get_pos() or boss.small then return end
		boss.object:set_properties({ textures = { "netheraddons_lady_vitriol_" .. color .. ".png" } })
	end
	local ANIMS = { sleep = { 1, 61, 12 }, idle = { 62, 102, 20 }, crawl = { 103, 127, 26 }, rear = { 128, 152, 24 },
		strike = { 153, 165, 24 }, stun = { 166, 206, 20 } }
	local function pose(boss, name)
		if boss.posed == name then return end
		boss.posed = name
		local a = ANIMS[name]
		boss.object:set_animation({ x = a[1], y = a[2] }, a[3], 0.1, name ~= "rear" and name ~= "strike")
	end

	-- Flaques : des blocs plats qui brûlent, et s'effacent
	core.register_node("netheraddons:vitriol_puddle", { description = S("Flaque de vitriol"), drawtype = "nodebox",
		tiles = { { name = "netheraddons_syrup_green.png" } }, use_texture_alpha = "blend",
		node_box = { type = "fixed", fixed = { -0.5, -0.5, -0.5, 0.5, -0.44, 0.5 } }, paramtype = "light", light_source = 7,
		damage_per_second = 1, walkable = false, pointable = false, diggable = false, buildable_to = true, drop = "",
			is_ground_content = false,
		groups = { not_in_creative_inventory = 1 },
			on_construct = function(pos) core.get_node_timer(pos):start(PUDDLE_TIME) end,
		on_timer = function(pos) core.remove_node(pos) end })
	core.register_node("netheraddons:frozen_puddle", { description = S("Flaque gelée"), drawtype = "nodebox",
		tiles = { { name = "default_ice.png" } }, node_box = { type = "fixed", fixed = { -0.5, -0.5, -0.5, 0.5, -0.44,
			0.5 } },
		paramtype = "light", pointable = false, diggable = false, buildable_to = true, drop = "", is_ground_content = false,
		groups = { not_in_creative_inventory = 1, slippery = 3 },
		on_construct = function(pos) core.get_node_timer(pos):start(PUDDLE_TIME) end,
		on_timer = function(pos) core.remove_node(pos) end })

	local function splash(fight, pos, frozen)
		local site, cells = fight.site, {}
		for dx = -2, 2 do for dz = -2, 2 do if dx * dx + dz * dz <= 4 then
			for dy = 1, -2, -1 do
				local p = vector.round(vector.offset(pos, dx, dy, dz))
				local under = core.registered_nodes[core.get_node(vector.offset(p, 0, -1, 0)).name]
				if core.get_node(p).name == "air" and under and under.walkable and site_def.in_arena(site, p) then
					cells[#cells + 1] = p
					break
				end
			end
		end end end
		core.bulk_set_node(cells, { name = frozen and "netheraddons:frozen_puddle" or "netheraddons:vitriol_puddle" })
		for _, p in ipairs(cells) do core.get_node_timer(p):start(PUDDLE_TIME) end
		sound("plop", pos, 1, 0.7)
		burst(pos, "netheraddons_bubble.png", 24, 3)
		for _, player in ipairs(engine.fighters(fight)) do
			if not frozen and vector.distance(player:get_pos(), pos) < 2.2 then engine.hurt(nil, player, 2) end
		end
	end

	-- Le crachat : une goutte lente, dont l'ombre dit où elle tombera
	core.register_entity("netheraddons:vitriol_drop", {
		initial_properties = { visual = "sprite", visual_size = { x = 1.1, y = 1.1 },
			textures = { "netheraddons_vitriol_drop.png" },
			glow = 10, physical = false, pointable = false, static_save = false },
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			if self.life < (self.flight or 1) then return end
			self.object:remove()
			local fight = engine.fights[self.key or ""]
			if fight then splash(fight, self.target, self.frozen) end
		end })
	local function spit(fight, boss, target, flight, frozen)
		local from = vector.offset(boss.object:get_pos(), 0, boss.small and 1.2 or 3.4, 0)
		local obj = core.add_entity(from, "netheraddons:vitriol_drop")
		if not obj then return end
		local drop = obj:get_luaentity()
		drop.key, drop.target, drop.flight, drop.frozen = fight.site.key, target, flight, frozen
		if frozen then obj:set_properties({ textures = { "netheraddons_vitriol_drop.png^[colorize:#C2E6F6:180" } }) end
		local d = vector.subtract(target, from)
		obj:set_acceleration({ x = 0, y = -14, z = 0 })
		obj:set_velocity({ x = d.x / flight, y = d.y / flight + 7 * flight, z = d.z / flight })
		core.add_particlespawner({ amount = 26, time = flight, glow = 10, minpos = vector.offset(target, -1.6, 0.05, -1.6),
			maxpos = vector.offset(target, 1.6, 0.1, 1.6), minexptime = 0.3, maxexptime = 0.5, minsize = 1.5, maxsize = 2.5,
			texture = "netheraddons_bubble.png" })
	end

	-- Déplacement --------------------------------------------------------------------------------------------------
	local function face(boss, pos)
		local p = boss.object:get_pos()
		boss.object:set_yaw(math.atan2(-(pos.x - p.x), pos.z - p.z))
	end
	local function surface(fight) return fight.site.y + ARENA.floor + 0.5 + (fight.flood or 0) end
	-- Reste dans la fiole, et flotte si l'acide est monté
	local function glide(fight, boss, vx, vz)
		local p, site = boss.object:get_pos(), fight.site
		local limit = boss.small and 11 or 9
		local dx, dz = p.x + vx * 0.25 - site.x, p.z + vz * 0.25 - site.z
		local hit = dx * dx + dz * dz > limit * limit
		if hit then vx, vz = 0, 0 end
		boss.object:set_velocity({ x = vx, y = math.max(-6, math.min(4, (surface(fight) - p.y) * 3)), z = vz })
		return hit
	end
	local function target_of(boss, list)
		local best, best_d
		for _, player in ipairs(list) do
			local d = vector.distance(boss.object:get_pos(), player:get_pos())
			if not best or d < best_d then best, best_d = player, d end
		end
		return best, best_d
	end

	-- Offrandes ----------------------------------------------------------------------------------------------------
	local DIETS = {}
	for diet, items in pairs({ light = { "nether:glowstone", "nether:glowstone_deep", "default:meselamp",
		"netheraddons:bile_lantern",
			"netheraddons:lampion_cap" }, ice = { "default:ice", "default:snowblock" }, obsidian = { "default:obsidian" },
			coal = { "default:coalblock", "default:coal_lump" } }) do
		for _, item in ipairs(items) do DIETS[item] = diet end
	end
	local TASTES = { light = S("Elle avale la lumière et ne voit plus rien !"),
		ice = S("Elle frissonne : son vitriol gèle."),
		obsidian = S("L'obsidienne pèse. Sa prochaine charge finira mal."),
			coal = S("Le charbon rougeoie dans l'alambic...") }

	local function stun(fight, boss, seconds)
		fight.attack, fight.rest, fight.stunned = nil, seconds, seconds
		pose(boss, "stun")
		glide(fight, boss, 0, 0)
	end

	local function offer(boss, player)
		local fight = engine.fights[boss.fight_key or ""]
		local stack = player:get_wielded_item()
		local diet = DIETS[stack:get_name()]
		if not fight or not diet or boss.small then return end
		if fight.taste or (fight.full_belly or 0) > 0 then
			core.chat_send_player(player:get_player_name(), S("Elle savoure encore."))
			return
		end
		if not core.is_creative_enabled(player:get_player_name()) then
			stack:take_item()
			player:set_wielded_item(stack)
		end
		fight.full_belly = 12
		sound("plop", boss.object:get_pos(), 1, 0.6)
		for name in pairs(fight.players) do core.chat_send_player(name, TASTES[diet]) end
		if diet == "light" then
			burst(vector.offset(boss.object:get_pos(), 0, 3, 0), "netheraddons_spark.png", 60, 5, 2)
			return stun(fight, boss, 4)
		end
		fight.taste = diet
		fight.forced = ({ ice = "spit", obsidian = "charge", coal = "breath" })[diet]
	end

	-- Attaques -----------------------------------------------------------------------------------------------------
	local attacks = {}

	attacks.spit = { windup = 1, last = 1.6, rest = 1.8,
		tell = function(fight, boss)
			brew(boss, "green")
			pose(boss, "rear")
			glide(fight, boss, 0, 0)
			sound("lady", boss.object:get_pos(), 0.8, 1.1)
		end,
		act = function(fight, boss, now)
			now.frozen = fight.taste == "ice"
			if now.frozen then fight.taste = nil end
			now.shots, now.next = boss.small and 1 or fight.phase > 1 and 4 or 3, 0
			pose(boss, "strike")
		end,
		tick = function(fight, boss, dt, now)
			now.next = now.next - dt
			if now.shots <= 0 or now.next > 0 then return end
			local list = engine.fighters(fight)
			if #list == 0 then return end
			now.shots, now.next = now.shots - 1, 0.4
			local player = list[math.random(#list)]
			face(boss, player:get_pos())
			-- vise là où le joueur sera s'il continue tout droit : changer de direction suffit
			local v = player:get_velocity()
			spit(fight, boss, vector.round(vector.add(player:get_pos(), { x = v.x * 0.7, y = 0, z = v.z * 0.7 })), 1.1,
				now.frozen)
		end }

	attacks.breath = { windup = 1.1, last = 2, rest = 2,
		tell = function(fight, boss)
			brew(boss, "yellow")
			pose(boss, "rear")
			local player = target_of(boss, engine.fighters(fight))
			if player then face(boss, player:get_pos()) end
			glide(fight, boss, 0, 0)
			sound("inflate", boss.object:get_pos(), 1, 0.7)
		end,
		act = function(fight, boss, now)
			local pos = boss.object:get_pos()
			if fight.taste == "coal" then
				-- la braise avalée allume son propre souffle
				fight.taste = nil
				gas.burst_effect(vector.offset(pos, 0, 2, 0), 3)
				boss.health = math.max(1, boss.health - 0.06 * fight.full)
				now.over = true
				return stun(fight, boss, 3)
			end
			pose(boss, "strike")
			sound("hiss", pos, 1, 0.8)
			local yaw = boss.object:get_yaw()
			now.dir, now.hit = vector.new(-math.sin(yaw), 0, math.cos(yaw)), {}
			local jet = vector.multiply(now.dir, 9)
			core.add_particlespawner({ amount = 220, time = 2, minpos = vector.offset(pos, -0.5, 1, -0.5),
				maxpos = vector.offset(pos, 0.5, 2.4, 0.5), minvel = vector.offset(jet, -3, -1, -3), maxvel = vector.offset(jet, 3,
					1, 3),
				minexptime = 0.7, maxexptime = 1.3, minsize = 6, maxsize = 12, texture = "netheraddons_smoke.png" })
		end,
		tick = function(fight, boss, _, now)
			local pos = boss.object:get_pos()
			for _, player in ipairs(engine.fighters(fight)) do
				local to = vector.subtract(player:get_pos(), pos)
				local dist = math.sqrt(to.x * to.x + to.z * to.z)
				local ahead = dist > 0.1 and (to.x * now.dir.x + to.z * now.dir.z) / dist or 1
				local name = player:get_player_name()
				if dist < 9 and ahead > 0.75 and math.abs(to.y) < 4 and (now.hit[name] or 0) < 2 then
					if (now.last_hit or 0) + 0.8 <= now.time then
						now.last_hit, now.hit[name] = now.time, (now.hit[name] or 0) + 1
						engine.hurt(boss, player, 3)
					end
				end
			end
		end }

	attacks.charge = { windup = 1.2, last = 1.8, rest = 2.4,
		tell = function(fight, boss, now)
			brew(boss, "red")
			pose(boss, "rear")
			local player = target_of(boss, engine.fighters(fight))
			local pos = boss.object:get_pos()
			local aim = player and player:get_pos() or vector.new(fight.site.x, pos.y, fight.site.z)
			face(boss, aim)
			local flat = vector.new(aim.x - pos.x, 0, aim.z - pos.z)
			now.dir = vector.length(flat) > 0.1 and vector.normalize(flat) or vector.new(1, 0, 0)
			glide(fight, boss, 0, 0)
			sound("lady", pos, 1, 0.75)
			-- la trajectoire se dessine au sol
			for i = 1, 7 do
				burst(vector.add(pos, vector.multiply(now.dir, i * 2)), "netheraddons_spark.png", 4, 0.6, 1.5)
			end
		end,
		act = function(fight, boss, now)
			now.heavy, now.hit = fight.taste == "obsidian", {}
			if now.heavy then fight.taste = nil end
			pose(boss, "crawl")
		end,
		tick = function(fight, boss, _, now)
			local hit = glide(fight, boss, now.dir.x * 11, now.dir.z * 11)
			local pos = boss.object:get_pos()
			for _, player in ipairs(engine.fighters(fight)) do
				local name, p = player:get_player_name(), player:get_pos()
				if not now.hit[name] and math.abs(p.y - pos.y) < 2.5
					and vector.distance(vector.new(p.x, 0, p.z), vector.new(pos.x, 0, pos.z)) < (boss.small and 1.4 or 2.7) then
					now.hit[name] = true
					engine.hurt(boss, player, boss.small and 4 or 6)
					player:add_velocity({ x = now.dir.x * 9, y = 6, z = now.dir.z * 9 })
				end
			end
			if hit then
				now.over = true
				sound("seal", pos, 0.7, 1.3)
				if now.heavy then
					-- le verre tremble, elle voit trente-six chandelles
					boss.health = math.max(1, boss.health - 0.04 * fight.full)
					burst(vector.offset(pos, 0, 2, 0), "netheraddons_spark.png", 40, 4, 2)
					now.stun = 5
				end
			end
		end,
		done = function(fight, boss, now)
			glide(fight, boss, 0, 0)
			if now.stun then stun(fight, boss, now.stun) end
		end }

	-- L'acide monte ------------------------------------------------------------------------------------------------
	local function layer(site, level)
		local cells = {}
		for _, c in ipairs(structures.plan(site).cells) do
			if c.what == "arena" and c[6] == "air" and c.y == site.y + ARENA.floor + level and site_def.in_arena(site, c) then
				cells[#cells + 1] = { x = c.x, y = c.y, z = c.z }
			end
		end
		return cells
	end
	local function set_flood(fight, level)
		fight.layers = fight.layers or {}
		local up = level > fight.flood
		local which = up and level or fight.flood
		fight.layers[which] = fight.layers[which] or layer(fight.site, which)
		core.bulk_set_node(fight.layers[which], { name = up and "netheraddons:acid_source" or "air" })
		fight.flood = level
	end

	-- Une vanne de la coursive : l'arène se vide, douze secondes de répit
	function site_def.on_arena_valve(site, pos)
		local fight = engine.fights[site.key]
		if not fight or fight.phase ~= 2 or (fight.lull or 0) > 0 then
			core.sound_play("netheraddons_valve", { pos = pos, gain = 0.5, max_hear_distance = 12 }, true)
			return
		end
		fight.lull, fight.draining = LULL, true
		sound("drain", pos)
	end

	local function split(fight)
		local boss = fight.parts[1]
		if not boss then return end
		local pos, left = boss.object:get_pos(), boss.health
		fight.attack, fight.rest, fight.taste, fight.forced = nil, 2.5, nil, nil
		fight.parts = {}
		mobs:remove(boss, true)
		sound("lady", pos, 1, 0.6)
		core.sound_play("default_break_glass", { pos = pos, gain = 1, pitch = 0.6, max_hear_distance = 50 }, true)
		burst(vector.offset(pos, 0, 3, 0), "netheraddons_bubble.png", 90, 7, 3)
		for i = 0, 2 do
			local a = i * 2.094
			engine.add_part(fight, vector.offset(pos, 2 * math.cos(a), 0.2, 2 * math.sin(a)), ENTITY, left / 3, 0.5)
		end
		fight.fuse = nil
	end

	local function fuse(fight)
		local left, pos = engine.health(fight), fight.parts[1].object:get_pos()
		for _, boss in ipairs(fight.parts) do mobs:remove(boss, true) end
		fight.parts, fight.attack, fight.rest, fight.fuse = {}, nil, 2, nil
		sound("lady", pos, 1, 0.9)
		burst(pos, "netheraddons_bubble.png", 60, 4, 3)
		-- elle se reforme, un peu plus forte, et se divisera de nouveau
		engine.add_part(fight, pos, ENTITY, math.max(left, 0) + FUSE_BONUS * fight.full)
		fight.regrouped = 8
	end

	local function on_tick(fight, dt, here)
		fight.flood = fight.flood or 0
		fight.lull = math.max(0, (fight.lull or 0) - dt)
		fight.full_belly = math.max(0, (fight.full_belly or 0) - dt)
		-- niveau de l'acide
		fight.flood_wait = (fight.flood_wait or 0) + dt
		if fight.flood_wait >= (fight.draining and 0.4 or FLOOD_EVERY) then
			fight.flood_wait = 0
			local goal = fight.phase == 2 and fight.lull <= 0 and FLOOD or 0
			if fight.flood < goal then set_flood(fight, fight.flood + 1)
			elseif fight.flood > goal then set_flood(fight, fight.flood - 1)
			else fight.draining = nil end
		end
		-- division et fusion
		if fight.fuse then
			fight.fuse = fight.fuse - dt
			if fight.fuse <= 0 and #fight.parts > 0 then return fuse(fight) end
		end
		if fight.regrouped then
			fight.regrouped = fight.regrouped - dt
			if fight.regrouped <= 0 then fight.regrouped = nil split(fight) end
		end
		-- entre deux attaques : ramper vers le plus proche
		if fight.stunned then
			fight.stunned = fight.stunned - dt
			if fight.stunned <= 0 then fight.stunned = nil end
		end
		for _, boss in ipairs(fight.parts) do
			local busy = fight.attack and fight.attack.boss == boss or fight.stunned
			if not busy then
				local player, distance = target_of(boss, here)
				if player and distance > (boss.small and 2 or 4) then
					face(boss, player:get_pos())
					local yaw, pace = boss.object:get_yaw(), boss.small and 3 or 1.6
					glide(fight, boss, -math.sin(yaw) * pace, math.cos(yaw) * pace)
					pose(boss, "crawl")
				else
					glide(fight, boss, 0, 0)
					pose(boss, "idle")
				end
			elseif fight.stunned then
				glide(fight, boss, 0, 0)
			end
		end
	end

	-- La créature --------------------------------------------------------------------------------------------------
	mobs:register_mob(ENTITY, {
		type = "monster", passive = true, hp_min = 320, hp_max = 320, armor = 80, damage = 0, description = S("Dame Vitriol"),
		visual = "mesh", mesh = "netheraddons_lady_vitriol.b3d", textures = { { "netheraddons_lady_vitriol_green.png" } },
		backface_culling = false, use_texture_alpha = true, glow = 4, rotate = 0,
		collisionbox = { -1.4, 0, -1.4, 1.4, 3.2, 1.4 }, selectionbox = { -1.5, 0, -1.8, 1.5, 4.2, 1.8 },
		walk_velocity = 0, run_velocity = 0, jump_height = 0, stepheight = 1.1, view_range = 1, fear_height = 0,
			blood_amount = 0,
		water_damage = 0, lava_damage = 0, fire_damage = 0, node_damage = false, suffocation = 0, fall_damage = false,
		knock_back = false, attack_players = false, fly = true, fly_in = { "air", "netheraddons:acid_source" },
			fall_speed = 0,
		sounds = { distance = 30, damage = "netheraddons_squish", death = "netheraddons_lady" },
		do_punch = function(self) if not self.awake or self.asleep then return false end end,
		on_rightclick = function(self, player) offer(self, player) end,
		-- le moteur de boss décide de tout ; sans combat, elle dort ou s'efface
		do_custom = function(self)
			if not self.asleep and not engine.fights[self.fight_key or ""] then mobs:remove(self, true) end
			return false
		end,
		on_die = function(self, pos) engine.part_died(self, pos) end,
	})

	local ESSENTIAL = { ["netheraddons:tasting_cup"] = true, ["netheraddons:brass_hatch"] = true,
		["netheraddons:brew_valve_green"] = true }
	local def = {
		kind = "alembic", title = S("Dame Vitriol, celle qui goûte"), entity = ENTITY, hp = 320, attacks = attacks,
		in_arena = site_def.in_arena,
		bed = function(site) return world(site, 0, FLOOR - 0.5, 0) end,
		chest = function(site) return world(site, 5, FLOOR, -5) end,
		phases = {
			{ from = 1, attacks = { "spit", "breath", "charge" } },
			{ from = 0.6, haste = 0.85, attacks = { "spit", "spit", "breath", "charge" }, enter = function(fight)
				sound("lady", world(fight.site, 0, 6, 0), 1, 0.85)
				for name in pairs(fight.players) do core.chat_send_player(name, S("L'acide monte ! La coursive a deux vannes.")) end
			end },
			{ from = SPLIT_AT, haste = 0.6, attacks = { "spit", "charge" }, enter = split },
		},
		resize = function(boss, size)
			boss.small = true
			boss.object:set_properties({ visual_size = { x = size, y = size },
				textures = { "netheraddons_lady_vitriol_bare.png" },
				collisionbox = { -0.7, 0, -0.7, 0.7, 1.4, 0.7 }, selectionbox = { -0.8, 0, -0.9, 0.8, 1.6, 0.9 } })
			boss.prop = boss.object:get_properties()
		end,
		on_sleep = function(boss) pose(boss, "sleep") end,
		on_wake = function(fight, boss)
			fight.flood = 0
			sound("lady", boss.object:get_pos(), 1, 0.7)
			pose(boss, "idle")
		end,
		on_tick = on_tick,
		on_death = function(fight, _, pos)
			if fight.phase < 3 then return end
			-- la première tombée lance le compte à rebours
			if #fight.parts > 0 then
				if not fight.fuse then
					fight.fuse = FUSE
					for name in pairs(fight.players) do
						core.chat_send_player(name, S("Vite ! Les autres se rejoignent dans @1 secondes.", FUSE))
					end
				end
				burst(pos, "netheraddons_bubble.png", 40, 5, 3)
				return true
			end
		end,
		-- Remettre l'arène en ordre : acide parti, verre et mobilier d'origine
		on_reset = function(site, done)
			structures.repaint(site, function(c, here)
				if c.what ~= "arena" then return nil end
				local ours = here == "netheraddons:acid_source" or here == "netheraddons:acid_flowing"
					or here:find("_puddle$") or here:find("^netheraddons:brew_valve_green")
				return ours and c[6] or nil
			end, done)
		end,
		on_victory = function(site)
			for i = 1, 6 do core.after(i * 0.35, function() sound("flute", world(site, 0, 12, 0), 1,
				2 ^ ((i * 3 - 12) / 12)) end) end
			-- le lac devient turquoise et sans danger, les fioles s'allument en blanc
			structures.with_site(site, function()
				structures.repaint(site, function(c, here)
					if not here:find("^netheraddons:acid") then return nil end
					-- l'acide monté dans l'arène s'en va : le coffre est dessous
					if c.what == "arena" then return "air" end
					return c.what == "acid" and "netheraddons:mineral_water_source" or nil
				end)
				site_def.paint_glass(site, "white_glass")
			end)
		end,
		-- Sept jours plus tard : lac, verres, sirops et vannes reviennent. Le reste du lieu est laissé tel quel.
		on_rebirth = function(site, done)
			structures.repaint(site, function(c, here)
				if c.what == "acid" and here:find("^netheraddons:mineral_water") then return c[6] end
				if c.what == "glass" and here:find("glass$") then return c[6] end
				if (c.what == "syrup" and here == "air") or (c.what == "valve" and here:find("brew_valve")) then return c[6] end
				if c.what ~= "arena" or here == c[6] then return nil end
				-- l'arène était libre depuis la victoire : ce qu'un joueur y a bâti reste, sauf sur la coupe, l'écoutille et les
				-- vannes, et jamais au prix d'un inventaire
				local ours = here == "air" or here:find("^netheraddons:acid") or here:find("_puddle$")
					or here == "netheraddons:boss_chest" or here:find("brew_valve")
				if ours or ESSENTIAL[c[6]] and next(core.get_meta(c):get_inventory():get_lists()) == nil then return c[6] end
			end, done)
		end,
		loot = { { "netheraddons:sulfur_crystal", 10, 24 }, { "netheraddons:copper_plate", 8, 20 },
			{ "netheraddons:amber_glass", 8, 20 },
			{ "netheraddons:antiacid_mucus", 3, 6 }, { "netheraddons:steam_bladder", 2, 5 }, { "netheraddons:boots_waxed", 1, 1,
				0.35 },
			{ "default:gold_ingot", 4, 10 }, { "default:mese_crystal", 2, 5, 0.7 }, { "default:diamond", 1, 2, 0.4 } },
		trophy = "netheraddons:vitriol_vial",
	}
	engine.register(def)

	-- La coupe : deux gestes, pour que personne ne la réveille par mégarde
	local asked = {}
	core.override_item("netheraddons:tasting_cup", { on_rightclick = function(pos, _, player)
		local site = player and engine.site_at(pos)
		if not site then return end
		local name, state = player:get_player_name(), engine.state(site)
		if state.status == "defeated" then
			local days = math.max(1, math.ceil(((state.reborn or 0) - engine.now()) / 86400))
			core.chat_send_player(name, S("La coupe est vide. Elle se remplira dans @1 jour(s).", days))
		elseif state.status == "fight" or state.dirty then
			core.chat_send_player(name, S("La coupe tremble."))
		elseif not asked[name] or core.get_us_time() - asked[name] > 6000000 then
			asked[name] = core.get_us_time()
			sound("flute", pos, 0.6, 0.5)
			core.chat_send_player(name,
				S("La coupe est pleine. Y tremper les lèvres la réveillera. Recommencez pour trinquer."))
		else
			asked[name] = nil
			engine.wake(site)
		end
	end })
	core.register_on_leaveplayer(function(player) asked[player:get_player_name()] = nil end)

	return def
end
