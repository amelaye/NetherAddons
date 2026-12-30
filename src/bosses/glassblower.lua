-- LE SOUFFLEUR, maître-verrier. Long, mince, un miroir à la place du visage. Il souffle ses ennemis dans le verre.
--
--   100 à 62 %  il se dédouble, et souffle une copie de chacun. Son vrai corps est le seul sans reflet sous le sol
--    62 à 30 %  ses rayons ricochent. Quatre miroirs à tourner : bien réglés, le rayon fait le tour et lui revient
--    30 à  0 %  tout s'inverse : il marche au plafond. Ici, les lustres tombent vers le haut. Couper la chaîne
--               quand il passe au-dessus

local SPLIT_TIME, DOUBLE_LIFE = 14, 14
local BEAM_HURT, LUSTRE_HURT = 0.09, 0.1 -- part de sa vie
local LUSTRE_BACK = 12
local FALLEN = 7 -- secondes au sol après un lustre

return function(S, engine, structures)
	local site_def, world = structures.kinds.palace, structures.world
	local HALL, MIRRORS, LUSTRES = site_def.HALL, site_def.MIRRORS, site_def.LUSTRES
	local ENTITY = "netheraddons:glassblower"
	local FLOOR = 0.5 - HALL.h -- dessus du sol de la Fournaise
	local CEILING = -0.56
	local function sound(name, pos, gain, pitch)
		core.sound_play("netheraddons_" .. name, { pos = pos, gain = gain or 1, pitch = pitch, max_hear_distance = 60 }, true)
	end
	local function shards(pos, amount, speed)
		core.add_particlespawner({ amount = amount, time = 0.15, glow = 9, minpos = vector.offset(pos, -0.4, 0, -0.4),
			maxpos = vector.offset(pos, 0.4, 2.4, 0.4), minvel = { x = -speed, y = 0, z = -speed },
			maxvel = { x = speed, y = speed, z = speed }, minacc = { x = 0, y = -9, z = 0 }, maxacc = { x = 0, y = -9, z = 0 },
			minexptime = 0.5, maxexptime = 1.2, minsize = 1, maxsize = 3, texture = "netheraddons_shard.png" })
	end
	local function tell_everyone(fight, text)
		for name in pairs(fight.players) do core.chat_send_player(name, text) end
	end
	local function flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end

	local ANIMS = { sleep = { 1, 61, 12 }, idle = { 62, 112, 20 }, walk = { 113, 143, 34 }, blow = { 144, 180, 30 },
		sweep = { 181, 209, 32 }, reel = { 210, 250, 20 } }
	local function pose(boss, name, again)
		if boss.posed == name and not again then return end
		boss.posed = name
		local a = ANIMS[name]
		boss.object:set_animation({ x = a[1], y = a[2] }, a[3], 0.1, name ~= "blow" and name ~= "sweep")
	end
	local function face(obj, pos, roll)
		local p = obj:get_pos()
		if p then obj:set_rotation({ x = 0, y = math.atan2(-(pos.x - p.x), pos.z - p.z), z = roll or 0 }) end
	end
	-- Au plafond, tout son corps pend : sa zone de contact aussi
	local function turn_over(boss, on)
		if (boss.hanging or false) == on then return end
		boss.hanging = on
		local low, high = on and -3.6 or -0.1, on and 0.1 or 3.6
		boss.object:set_properties({ collisionbox = { -0.55, low, -0.55, 0.55, high, 0.55 },
			selectionbox = { -0.7, low, -0.7, 0.7, high, 0.7 } })
		if on then return end
		-- il lâche prise : dégager la tête du plafond, sinon il y resterait coincé
		local pos = boss.object:get_pos()
		boss.object:set_pos(vector.offset(pos, 0, -3.8, 0))
		face(boss.object, vector.offset(pos, 0, 0, 1))
	end
	local function a_player(fight)
		local list = engine.fighters(fight)
		return list[math.random(math.max(1, #list))]
	end
	local function nearest(fight, pos)
		local best, best_d
		for _, player in ipairs(engine.fighters(fight)) do
			local d = flat(pos, player:get_pos())
			if not best or d < best_d then best, best_d = player, d end
		end
		return best, best_d
	end
	local function glide(fight, obj, goal, speed, height)
		local p, site = obj:get_pos(), fight.site
		local dx, dz = goal.x - p.x, goal.z - p.z
		local d = math.sqrt(dx * dx + dz * dz)
		local v = d > 0.3 and math.min(speed, d * 3) or 0
		local y = world(site, 0, height or fight.ceiling and CEILING or FLOOR, 0).y
		obj:set_velocity({ x = d > 0 and dx / d * v or 0, y = math.max(-14, math.min(14, (y - p.y) * 5)), z = d > 0
			and dz / d * v or 0 })
		return d
	end

	-- Reflets ------------------------------------------------------------------------------------------------------
	-- Une image tête en bas sous le sol de verre. Ses leurres en ont une ; lui, jamais.
	core.register_entity("netheraddons:glass_reflection", {
		initial_properties = { visual = "mesh", mesh = "netheraddons_glassblower.b3d",
			textures = { "netheraddons_glassblower.png" },
			physical = false, pointable = false, static_save = false, backface_culling = false, glow = 6 },
		on_step = function(self)
			local host = self.host and self.host:get_pos()
			if not host then return self.object:remove() end
			self.object:set_pos({ x = host.x, y = self.plane - 1.05, z = host.z })
			local yaw = self.host:get_yaw() or 0
			self.object:set_rotation({ x = 0, y = yaw, z = math.pi })
			local range, speed, blend, loop = self.host:get_animation()
			if range and (range.x ~= self.shown) then
				self.shown = range.x
				self.object:set_animation(range, speed, blend, loop)
			end
		end })
	local function reflect(fight, obj)
		local mirror = core.add_entity(obj:get_pos(), "netheraddons:glass_reflection")
		if not mirror then return end
		local entity = mirror:get_luaentity()
		entity.host, entity.plane = obj, world(fight.site, 0, FLOOR, 0).y
	end

	-- Leurres : un coup les brise
	core.register_entity("netheraddons:glass_decoy", {
		initial_properties = { visual = "mesh", mesh = "netheraddons_glassblower.b3d",
			textures = { "netheraddons_glassblower.png" },
			physical = false, collisionbox = { -0.5, 0, -0.5, 0.5, 3.6, 0.5 }, static_save = false, backface_culling = false,
				glow = 3 },
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			local fight = engine.fights[self.key or ""]
			if not fight or self.life > SPLIT_TIME then return self.object:remove() end
			self.beat = (self.beat or 0) + dtime
			if self.beat < 0.25 then return end
			self.beat = 0
			local pos = self.object:get_pos()
			local player, d = nearest(fight, pos)
			if not player then return self.object:set_velocity(vector.zero()) end
			face(self.object, player:get_pos())
			glide(fight, self.object, player:get_pos(), d > 2.4 and 2.6 or 0)
			self.wait = (self.wait or 1.5) - 0.25
			if d < 2.8 and self.wait <= 0 then
				self.wait = 2
				self.object:set_animation({ x = 181, y = 209 }, 32, 0.1, false)
				core.after(0.45, function()
					local me, p = self.object:get_pos(), player:get_pos() -- l'un ou l'autre a pu partir
					if me and p and flat(me, p) < 3.2 then engine.hurt(nil, player, 3) end
				end)
			end
		end,
		on_punch = function(self)
			local pos = self.object:get_pos()
			shards(pos, 50, 5)
			core.sound_play("default_break_glass", { pos = pos, gain = 1, max_hear_distance = 30 }, true)
			self.object:remove()
		end })
	local function clear_decoys(fight)
		for _, obj in ipairs(fight.decoys or {}) do
			local pos = obj:get_pos()
			if pos then shards(pos, 25, 4) obj:remove() end
		end
		fight.decoys = nil
	end

	-- Doubles de verre des joueurs : fragiles, et ils frappent fort
	core.register_entity("netheraddons:glass_double", {
		initial_properties = { visual = "mesh", mesh = "character.b3d", textures = { "blank.png" }, physical = true,
			collide_with_objects = false, collisionbox = { -0.3, 0, -0.3, 0.3, 1.7, 0.3 }, stepheight = 1.1, static_save = false,
			use_texture_alpha = true, glow = 6, hp_max = 6 },
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			local fight = engine.fights[self.key or ""]
			local target = core.get_player_by_name(self.target or "")
			if not fight or not target or self.life > DOUBLE_LIFE then
				shards(self.object:get_pos(), 20, 3)
				return self.object:remove()
			end
			local pos, goal = self.object:get_pos(), target:get_pos()
			local d = vector.distance(pos, goal)
			self.object:set_yaw(math.atan2(-(goal.x - pos.x), goal.z - pos.z))
			local dir = vector.direction(pos, goal)
			local pace = self.life > 0.8 and d > 1.4 and 3.3 or 0 -- un instant pour comprendre
			self.object:set_velocity({ x = dir.x * pace, y = -4, z = dir.z * pace })
			self.wait = (self.wait or 1) - dtime
			if d < 1.8 and self.wait <= 0 and target:get_hp() > 0 then
				self.wait = 2
				engine.hurt(nil, target, 4)
				sound("glass_note", pos, 0.8, 0.6)
			end
		end,
		on_punch = function(self, _, _, caps)
			local hit = caps and caps.damage_groups and caps.damage_groups.fleshy or 1
			self.health = (self.health or 6) - hit
			if self.health > 0 then return end
			shards(self.object:get_pos(), 40, 4)
			core.sound_play("default_break_glass", { pos = self.object:get_pos(), gain = 0.8, pitch = 1.3,
				max_hear_distance = 24 }, true)
			self.object:remove()
		end })
	local function make_double(fight, player)
		local at = vector.add(player:get_pos(), vector.multiply(vector.new(math.cos(math.random() * 6.3), 0,
			math.sin(math.random() * 6.3)), 3.5))
		at.y = world(fight.site, 0, FLOOR, 0).y + 0.1
		if not site_def.in_arena(fight.site, at) then at = world(fight.site, 0, FLOOR + 0.1, 0) end
		local obj = core.add_entity(at, "netheraddons:glass_double")
		if not obj then return end
		local entity, p = obj:get_luaentity(), player:get_properties()
		entity.key, entity.target = fight.site.key, player:get_player_name()
		local skins = {}
		for i, t in ipairs(p.textures) do skins[i] = "(" .. t .. ")^[colorize:#B8A4F4:170^[opacity:170" end
		obj:set_properties({ mesh = p.mesh, textures = skins, visual_size = p.visual_size })
		obj:set_animation({ x = 168, y = 187 }, 30)
		shards(at, 16, 2)
	end

	-- Verre en fusion ----------------------------------------------------------------------------------------------
	core.register_node("netheraddons:molten_glass", { description = S("Verre en fusion"), drawtype = "nodebox",
		tiles = { { name = "netheraddons_ember_rib.png" } }, node_box = { type = "fixed", fixed = { -0.5, -0.5, -0.5, 0.5,
			-0.44, 0.5 } },
		paramtype = "light", light_source = 12, walkable = false, pointable = false, diggable = false, buildable_to = true,
			drop = "",
		damage_per_second = 1, is_ground_content = false, groups = { not_in_creative_inventory = 1 },
		on_construct = function(pos) core.get_node_timer(pos):start(5) end,
			on_timer = function(pos) core.remove_node(pos) end })
	core.register_lbm({ name = "netheraddons:lost_glass", label = "Verre en fusion oublié", run_at_every_load = true,
		nodenames = { "netheraddons:molten_glass" }, action = function(pos)
			if not core.get_node_timer(pos):is_started() then core.get_node_timer(pos):start(1) end
		end })
	core.register_entity("netheraddons:glass_glob", {
		initial_properties = { visual = "sprite", visual_size = { x = 0.9, y = 0.9 }, textures = { "netheraddons_glob.png" },
			glow = 14,
			physical = false, pointable = false, static_save = false },
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			if self.life < (self.flight or 1) then return end
			local fight, at = engine.fights[self.key or ""], self.target
			self.object:remove()
			if not fight then return end
			shards(at, 14, 3)
			sound("hiss", at, 0.7, 1.2)
			local cells = {}
			for x = -1, 1 do for z = -1, 1 do
				local p = vector.round(vector.offset(at, x, 0, z))
				if core.get_node(p).name == "air" and site_def.in_arena(fight.site, p)
					and math.abs(x) + math.abs(z) < 2 then cells[#cells + 1] = p end
			end end
			core.bulk_set_node(cells, { name = "netheraddons:molten_glass" })
			for _, p in ipairs(cells) do core.get_node_timer(p):start(5) end
			for _, player in ipairs(engine.fighters(fight)) do
				if flat(player:get_pos(), at) < 1.7 and player:get_pos().y < at.y + 2 then engine.hurt(nil, player, 3) end
			end
		end })
	local function lob(fight, from, target, flight, drop)
		local obj = core.add_entity(from, "netheraddons:glass_glob")
		if not obj then return end
		local glob = obj:get_luaentity()
		target.y = world(fight.site, 0, FLOOR, 0).y + 0.5
		glob.key, glob.target, glob.flight = fight.site.key, target, flight
		local d = vector.subtract(target, from)
		if drop then
			obj:set_velocity({ x = d.x / flight, y = d.y / flight, z = d.z / flight })
		else
			obj:set_acceleration({ x = 0, y = -14, z = 0 })
			obj:set_velocity({ x = d.x / flight, y = d.y / flight + 7 * flight, z = d.z / flight })
		end
		core.add_particlespawner({ amount = 24, time = flight, glow = 14, minpos = vector.offset(target, -1.2, -0.4, -1.2),
			maxpos = vector.offset(target, 1.2, -0.3, 1.2), minexptime = 0.3, maxexptime = 0.5, minsize = 1, maxsize = 2.2,
			texture = "netheraddons_spark.png" })
	end

	-- Rayon --------------------------------------------------------------------------------------------------------
	-- Miroir a : plan z = x ; miroir b : plan z = -x (axes du monde, les nœuds ne tournent pas avec le lieu)
	local function mirror_cells(site)
		local list = {}
		for i, c in ipairs(MIRRORS) do list[i] = world(site, c[1], 1 - HALL.h, c[2]) end
		return list
	end
	-- Le bon réglage : le rayon longe le carré et revient. Il ne dépend que du quadrant.
	local function right_way(site, pos) return (pos.x - site.x) * (pos.z - site.z) > 0 and "b" or "a" end
	-- Suit un rayon ; renvoie les points de passage, et vrai s'il revient à son point de départ
	function site_def.trace_beam(site, start, dir)
		local points, x, z, dx, dz = { { x = start.x, z = start.z } }, start.x, start.z, dir.x, dir.z
		local y = site.y + 1 - HALL.h
		for _ = 1, 120 do
			x, z = x + dx, z + dz
			if #points > 1 and x == start.x and z == start.z then
				points[#points + 1] = { x = x, z = z }
				return points, true
			end
			local way = core.get_node({ x = x, y = y, z = z }).name:match("turning_mirror_(%a)$")
			if way then
				points[#points + 1] = { x = x, z = z }
				if way == "a" then dx, dz = dz, dx else dx, dz = -dz, -dx end
			elseif (x - site.x) ^ 2 + (z - site.z) ^ 2 > 12.6 ^ 2 then
				break
			end
		end
		points[#points + 1] = { x = x, z = z }
		return points, false
	end
	local function draw_beam(site, points, strong)
		local y = world(site, 0, FLOOR, 0).y + 1.3
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local d = vector.new(b.x - a.x, 0, b.z - a.z)
			core.add_particlespawner({ amount = math.ceil((math.abs(d.x) + math.abs(d.z)) * (strong and 14 or 4)),
				time = strong and 0.15 or 0.25,
				glow = 14, minpos = { x = math.min(a.x, b.x) - 0.05, y = y - 0.05, z = math.min(a.z, b.z) - 0.05 },
				maxpos = { x = math.max(a.x, b.x) + 0.05, y = y + 0.05, z = math.max(a.z, b.z) + 0.05 },
				minexptime = strong and 0.4 or 0.2, maxexptime = strong and 0.6 or 0.3, minsize = strong and 3 or 1,
					maxsize = strong and 5 or 1.6,
				texture = strong and "netheraddons_spark.png" or "netheraddons_spark.png^[colorize:#E4DCFF:150" })
		end
	end
	local function near_beam(points, p)
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local x0, x1, z0, z1 = math.min(a.x, b.x), math.max(a.x, b.x), math.min(a.z, b.z), math.max(a.z, b.z)
			if p.x > x0 - 0.9 and p.x < x1 + 0.9 and p.z > z0 - 0.9 and p.z < z1 + 0.9 then return true end
		end
	end
	local function shuffle_mirrors(site, wrong)
		local cells = mirror_cells(site)
		local first = math.random(4)
		for i, pos in ipairs(cells) do
			local way = right_way(site, pos)
			if (i - first) % 4 < wrong then way = way == "a" and "b" or "a" end
			core.set_node(pos, { name = "netheraddons:turning_mirror_" .. way })
		end
	end
	for state, other in pairs({ a = "b", b = "a" }) do
		core.override_item("netheraddons:turning_mirror_" .. state, { on_rightclick = function(pos)
			core.swap_node(pos, { name = "netheraddons:turning_mirror_" .. other })
			core.sound_play("netheraddons_valve", { pos = pos, gain = 0.7, pitch = 1.4, max_hear_distance = 20 }, true)
		end })
	end

	-- Attaques -----------------------------------------------------------------------------------------------------
	local attacks = {}
	local function reel(fight, boss, seconds)
		engine.interrupt(fight, seconds)
		fight.stunned = seconds
		pose(boss, "reel", true)
		glide(fight, boss.object, boss.object:get_pos(), 0)
	end

	attacks.blow = { windup = 1.1, last = 1.1, rest = 1.5,
		tell = function(fight, boss)
			local player = a_player(fight)
			if player then face(boss.object, player:get_pos()) end
			pose(boss, "blow", true)
			glide(fight, boss.object, boss.object:get_pos(), 0)
			sound("inflate", boss.object:get_pos(), 1, 1.3)
		end,
		act = function(_, _, now) now.shots, now.next = 3, 0 end,
		tick = function(fight, boss, dt, now)
			now.next = now.next - dt
			local player = now.shots > 0 and now.next <= 0 and a_player(fight)
			if not player then return end
			now.shots, now.next = now.shots - 1, 0.3
			local v, p = player:get_velocity(), player:get_pos()
			lob(fight, vector.offset(boss.object:get_pos(), 0, 2.6, 0), vector.new(p.x + v.x * 0.6, p.y, p.z + v.z * 0.6), 1)
		end }

	attacks.sweep = { windup = 0.9, last = 0.4, rest = 1.3,
		tell = function(fight, boss)
			local player = nearest(fight, boss.object:get_pos())
			if player then face(boss.object, player:get_pos()) end
			pose(boss, "sweep", true)
			glide(fight, boss.object, player and player:get_pos() or boss.object:get_pos(), 2.5)
			sound("glass_note", boss.object:get_pos(), 0.8, 0.5)
		end,
		act = function(fight, boss)
			local pos = boss.object:get_pos()
			glide(fight, boss.object, pos, 0)
			for _, player in ipairs(engine.fighters(fight)) do
				local p = player:get_pos()
				if flat(p, pos) < 4.2 and p.y < pos.y + 3 then
					engine.hurt(boss, player, 6)
					local out = vector.direction(pos, p)
					player:add_velocity({ x = out.x * 8, y = 4, z = out.z * 8 })
				end
			end
		end }

	attacks.doubles = { windup = 1.2, last = 0.2, rest = 2.5,
		tell = function(fight, boss)
			pose(boss, "blow", true)
			glide(fight, boss.object, boss.object:get_pos(), 0)
			sound("inflate", boss.object:get_pos(), 1, 0.9)
			tell_everyone(fight, S("Il inspire longuement, et vous regarde."))
		end,
		act = function(fight) for _, player in ipairs(engine.fighters(fight)) do make_double(fight, player) end end }

	attacks.split = { windup = 1, last = 0.2, rest = 1.2,
		tell = function(fight, boss)
			pose(boss, "reel", true)
			glide(fight, boss.object, boss.object:get_pos(), 0)
			sound("glass_open", boss.object:get_pos(), 1, 1.2)
			shards(boss.object:get_pos(), 40, 3)
		end,
		act = function(fight, boss)
			clear_decoys(fight)
			fight.decoys = {}
			local turn, real = math.random() * 6.28, math.random(0, 2)
			for i = 0, 2 do
				local a = turn + i * 2.094
				local pos = world(fight.site, 5.5 * math.cos(a), FLOOR, 5.5 * math.sin(a))
				shards(pos, 20, 3)
				if i == real then
					boss.object:set_pos(pos)
				else
					local obj = core.add_entity(pos, "netheraddons:glass_decoy")
					if obj then
						obj:get_luaentity().key = fight.site.key
						obj:set_animation({ x = 113, y = 143 }, 34, 0.1, true)
						fight.decoys[#fight.decoys + 1] = obj
						reflect(fight, obj)
					end
				end
			end
			if not fight.taught then
				fight.taught = true
				tell_everyone(fight, S("Trois Souffleurs. Un seul n'a rien sous les pieds."))
			end
		end }

	-- Le rayon : il se place sur un côté du carré, le trajet se dessine, les miroirs tournent encore
	attacks.beam = { windup = 2.6, last = 0.5, rest = 1.6,
		tell = function(fight, boss, now)
			local k = math.random(0, 3)
			local side = ({ { 0, 6 }, { 6, 0 }, { 0, -6 }, { -6, 0 } })[k + 1]
			now.start = vector.round(world(fight.site, side[1], 1 - HALL.h, side[2]))
			local dx, dz = now.start.x - fight.site.x, now.start.z - fight.site.z
			local way = math.random(2) == 1 and 1 or -1
			now.dir = { x = dz ~= 0 and way or 0, z = dx ~= 0 and way or 0 }
			boss.object:set_pos({ x = now.start.x, y = world(fight.site, 0, FLOOR, 0).y, z = now.start.z })
			shards(boss.object:get_pos(), 24, 3)
			face(boss.object, vector.add(now.start, { x = now.dir.x * 5, y = 0, z = now.dir.z * 5 }))
			glide(fight, boss.object, now.start, 0)
			pose(boss, "blow", true)
			sound("glass_note", now.start, 1, 1.8)
			now.shown = 0
		end,
		warn = function(fight, _, dt, now)
			now.shown = now.shown - dt
			if now.shown <= 0 then
				now.shown = 0.25
				draw_beam(fight.site, (site_def.trace_beam(fight.site, now.start, now.dir)), false)
			end
		end,
		act = function(fight, boss, now)
			local points, back = site_def.trace_beam(fight.site, now.start, now.dir)
			draw_beam(fight.site, points, true)
			sound("glass_open", now.start, 1, 1.7)
			for _, player in ipairs(engine.fighters(fight)) do
				local p = player:get_pos()
				if near_beam(points, p) and p.y < fight.site.y - HALL.h + 3 then engine.hurt(nil, player, 6) end
			end
			if back then
				-- son propre rayon, dans le dos
				boss.health = math.max(1, boss.health - BEAM_HURT * fight.full)
				shards(boss.object:get_pos(), 80, 6)
				tell_everyone(fight, S("Son rayon lui revient dans le dos !"))
				shuffle_mirrors(fight.site, math.random(1, 2))
				reel(fight, boss, 4)
				fight.returned = (fight.returned or 0) + 1
			end
		end }

	-- Au plafond : il laisse goutter le verre
	attacks.rain = { windup = 1, last = 1.4, rest = 1.6,
		tell = function(_, boss)
			pose(boss, "blow", true)
			sound("inflate", boss.object:get_pos(), 1, 1.5)
		end,
		act = function(_, _, now) now.shots, now.next = 5, 0 end,
		tick = function(fight, boss, dt, now)
			now.next = now.next - dt
			if now.shots <= 0 or now.next > 0 then return end
			local player = a_player(fight)
			if not player then return end
			now.shots, now.next = now.shots - 1, 0.25
			local p = player:get_pos()
			lob(fight, vector.offset(boss.object:get_pos(), 0, -3.2, 0), vector.new(p.x + (math.random() - 0.5) * 4, p.y,
				p.z + (math.random() - 0.5) * 4),
				1, true)
		end }

	-- Lustres ------------------------------------------------------------------------------------------------------
	core.register_entity("netheraddons:flying_lustre", {
		initial_properties = { visual = "wielditem", wield_item = "netheraddons:lustre", visual_size = { x = 1, y = 1 },
			physical = false,
			pointable = false, static_save = false, glow = 14 },
		on_step = function(self, dtime)
			local pos = self.object:get_pos()
			self.life = (self.life or 0) + dtime
			local fight = engine.fights[self.key or ""]
			if pos.y < (self.top or pos.y) and self.life < 4 then return end
			self.object:remove()
			shards(vector.offset(pos, 0, -1, 0), 90, 7)
			core.sound_play("default_break_glass", { pos = pos, gain = 1, pitch = 0.6, max_hear_distance = 60 }, true)
			if not fight or not fight.ceiling then return end
			local boss = fight.parts[1]
			if boss and flat(boss.object:get_pos(), pos) < 3.4 then
				boss.health = math.max(1, boss.health - LUSTRE_HURT * fight.full)
				fight.ceiling, fight.fallen = false, FALLEN
				reel(fight, boss, FALLEN)
				sound("blower", boss.object:get_pos(), 1, 1.3)
				tell_everyone(fight, S("Le lustre l'a cueilli au plafond. Il est à terre !"))
			end
		end })
	-- une goutte de verre en fusion a pu tomber là entre-temps
	local function is_free(name) return name == "air" or name == "netheraddons:molten_glass" end
	local gone = {} -- [lieu .. numéro] : lustre parti, pas encore repoussé
	local function lustre_cells(site, i)
		local cells = {}
		for _, c in ipairs(structures.plan(site).cells) do if c.what == "low_lustre" .. i then cells[#cells + 1] = c end end
		return cells
	end
	function site_def.cut(site, i)
		local key, fight = site.key .. i, engine.fights[site.key]
		if gone[key] or not fight then return false end
		gone[key] = true
		local cells = lustre_cells(site, i)
		for _, c in ipairs(cells) do core.swap_node(c, { name = "air" }) end
		local c = LUSTRES[i]
		local obj = core.add_entity(world(site, c[1], 4 - HALL.h, c[2]), "netheraddons:flying_lustre")
		if obj then
			obj:get_luaentity().key, obj:get_luaentity().top = site.key, world(site, 0, -2, 0).y
			obj:set_velocity({ x = 0, y = 4, z = 0 })
			obj:set_acceleration({ x = 0, y = 26, z = 0 }) -- ici, on tombe vers le haut
			obj:set_properties({ automatic_rotate = 2 })
		end
		sound("glass_open", world(site, c[1], 1 - HALL.h, c[2]), 1, 1.1)
		core.after(LUSTRE_BACK, function()
			gone[key] = nil
			for _, cell in ipairs(cells) do
				if is_free(core.get_node(cell).name) then core.swap_node(cell, { name = cell[6], param2 = cell[5] }) end
			end
		end)
		return true
	end
	core.override_item("netheraddons:lustre_anchor", {
		on_punch = function(pos)
			local site = engine.site_at(pos)
			for i, c in ipairs(site and LUSTRES or {}) do
				if vector.equals(world(site, c[1], 1 - HALL.h, c[2]), pos) then return site_def.cut(site, i) end
			end
		end })
	core.override_item("netheraddons:lustre_chain", { on_punch = function(pos)
		local site = engine.site_at(pos)
		for i, c in ipairs(site and LUSTRES or {}) do
			local base = world(site, c[1], 1 - HALL.h, c[2])
			if base.x == pos.x and base.z == pos.z then return site_def.cut(site, i) end
		end
	end })

	-- Lumière de la Fournaise : braise, puis violet quand tout s'inverse
	local function relight(site, from, to)
		structures.repaint(site, function(c, here) return c.what == "furnace_window" and here == from and to or nil end)
	end

	local function on_tick(fight, dt)
		local boss = fight.parts[1]
		if not boss then return end
		turn_over(boss, fight.ceiling == true)
		if fight.stunned then
			fight.stunned = fight.stunned - dt
			if fight.stunned <= 0 then
				fight.stunned = nil
				if fight.phase == 3 then fight.ceiling = true end
			end
			return glide(fight, boss.object, boss.object:get_pos(), 0)
		end
		if fight.phase == 3 then
			-- il marche au plafond, à l'aplomb de sa proie
			local pos = boss.object:get_pos()
			local player = nearest(fight, pos)
			local goal = player and player:get_pos() or pos
			glide(fight, boss.object, goal, 2.7, CEILING)
			face(boss.object, goal, math.pi)
			if not fight.attack then pose(boss, flat(pos, goal) > 0.6 and "walk" or "idle") end
			return
		end
		if fight.attack then return end
		local pos = boss.object:get_pos()
		local player, d = nearest(fight, pos)
		if not player then return end
		face(boss.object, player:get_pos())
		glide(fight, boss.object, player:get_pos(), d > 3 and 2.6 or 0)
		pose(boss, d > 3 and "walk" or "idle")
	end

	-- La créature --------------------------------------------------------------------------------------------------
	mobs:register_mob(ENTITY, {
		type = "monster", passive = true, hp_min = 400, hp_max = 400, armor = 60, damage = 0, description = S("Le Souffleur"),
		visual = "mesh", mesh = "netheraddons_glassblower.b3d", textures = { { "netheraddons_glassblower.png" } }, rotate = 0,
		backface_culling = false, glow = 3, collisionbox = { -0.55, -0.1, -0.55, 0.55, 3.6, 0.55 },
		selectionbox = { -0.7, -0.1, -0.7, 0.7, 3.7, 0.7 }, walk_velocity = 0, run_velocity = 0, jump_height = 0,
			view_range = 1,
		fear_height = 0, water_damage = 0, lava_damage = 0, fire_damage = 0, node_damage = false, suffocation = 0,
			fall_damage = false,
		knock_back = false, attack_players = false, fly = true, fly_in = "air", fall_speed = 0, blood_amount = 6,
		blood_texture = "netheraddons_shard.png",
		sounds = { distance = 40, damage = "netheraddons_glass_note", death = "netheraddons_blower" },
		do_punch = function(self, hitter)
			local fight = engine.fights[self.fight_key or ""]
			if self.asleep or not self.awake or not fight then return false end
			-- au plafond, et pour tout ce qui n'est pas tenu en main : son visage-miroir renvoie
			if fight.ceiling or not (hitter and hitter:is_player()) then
				sound("glass_note", self.object:get_pos(), 0.7, 2)
				return false
			end
			if fight.decoys then clear_decoys(fight) end
		end,
		do_custom = function(self)
			if not self.asleep and not engine.fights[self.fight_key or ""] then mobs:remove(self, true) end
			return false
		end,
		on_die = function(self, pos) engine.part_died(self, pos) end,
	})

	local def = {
		kind = "palace", title = S("Le Souffleur, maître-verrier"), entity = ENTITY, hp = 400, attacks = attacks,
		in_arena = site_def.in_arena,
		bed = function(site) return world(site, 0, FLOOR, 0) end,
		chest = function(site) return world(site, 0, 1 - HALL.h, -5) end,
		phases = {
			{ from = 1, attacks = { "blow", "split", "sweep", "doubles", "sweep" } },
			{ from = 0.62, haste = 0.85, attacks = { "beam", "blow", "beam", "sweep" }, enter = function(fight)
				clear_decoys(fight)
				shuffle_mirrors(fight.site, math.random(1, 3))
				sound("blower", world(fight.site, 0, -8, 0), 1, 1)
				tell_everyone(fight, S("Ses miroirs s'éveillent. Ils tournent encore, si l'on y met la main."))
			end },
			{ from = 0.3, haste = 0.8, attacks = { "rain", "rain", "doubles" }, enter = function(fight)
				clear_decoys(fight)
				engine.interrupt(fight, 3)
				fight.ceiling, fight.stunned = true, nil
				sound("blower", world(fight.site, 0, -8, 0), 1, 0.7)
				relight(fight.site, "netheraddons:ember_glass", "netheraddons:violet_glass")
				tell_everyone(fight, S("Tout s'inverse ! Il marche au plafond. Ici, ce qu'on lâche tombe vers le haut."))
			end },
		},
		on_sleep = function(boss) pose(boss, "sleep") end,
		on_wake = function(fight, boss)
			sound("blower", boss.object:get_pos(), 1, 0.85)
			pose(boss, "idle")
			boss.object:set_properties({ collide_with_objects = false }) -- il peut tomber sur quelqu'un
			fight.rest = 3
		end,
		on_tick = on_tick,
		on_death = function(fight) clear_decoys(fight) end,
		on_reset = function(site, done)
			structures.repaint(site, function(c, here)
				if c.what == "furnace_window" and here == "netheraddons:violet_glass" then return c[6] end
				if c.what and c.what:find("^low_lustre") and is_free(here) and not gone[site.key
					.. c.what:match("%d$")] then return c[6] end
			end, done)
		end,
		on_victory = function(site)
			structures.with_site(site, function()
				relight(site, "netheraddons:violet_glass", "netheraddons:ember_glass")
				site_def.ignite(site)
			end)
		end,
		on_rebirth = function(site, done) site_def.restore(site, done) end,
		loot = { { "netheraddons:pure_obsidian", 8, 20 }, { "netheraddons:ember_glass", 10, 24 },
			{ "netheraddons:quartz_rib", 10, 24 },
			{ "netheraddons:mirror_obsidian", 10, 24 }, { "netheraddons:glass_rose", 2, 6 }, { "netheraddons:ash_cloak", 1, 1,
				0.5 },
			{ "netheraddons:glass_blade", 1, 1, 0.4 }, { "default:gold_ingot", 6, 14 }, { "default:mese_crystal", 3, 7, 0.7 },
			{ "default:diamond", 2, 4, 0.5 } },
		trophy = "netheraddons:glassmaker_cane",
	}
	engine.register(def)

	-- Sa canne, plantée au milieu : y souffler le réveille
	local asked = {}
	core.override_item("netheraddons:blowpipe_stand", { on_rightclick = function(pos, _, player)
		local site = player and engine.site_at(pos)
		if not site then return end
		local name, state = player:get_player_name(), engine.state(site)
		if state.status == "defeated" then
			local days = math.max(1, math.ceil(((state.reborn or 0) - engine.now()) / 86400))
			core.chat_send_player(name, S("La canne est froide. Le verre reprendra dans @1 jour(s).", days))
		elseif state.status == "fight" or state.dirty then
			core.chat_send_player(name, S("La canne brûle les doigts."))
		elseif not asked[name] or core.get_us_time() - asked[name] > 6000000 then
			asked[name] = core.get_us_time()
			sound("glass_note", pos, 0.8, 0.5)
			core.chat_send_player(name,
				S("Une bulle dort au bout de la canne. Y souffler le réveillera. Recommencez pour souffler."))
		else
			asked[name] = nil
			engine.wake(site)
		end
	end })
	core.register_on_leaveplayer(function(player) asked[player:get_player_name()] = nil end)
	return def
end
