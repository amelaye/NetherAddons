-- L'INACHEVÉ. Le buste d'un titan que quelqu'un a tenté de finir avec les os des autres. Il ne tient debout que parce
-- qu'il se reconstruit. Ses deux bras flottent à côté de lui, chacun avec sa propre vie.
--
--   100 à 65 %  deux bras : il écrase, il balaie. Tant qu'il en a un, sa poitrine est bien protégée
--    65 à 20 %  il se répare : un bras détruit revient, au prix d'un pilier de l'arène. Les briser avant lui l'en
--               prive, mais ce sont aussi les seuls abris
--   à 20 %      il cesse d'attaquer et tend la main. Le frapper finit le combat. Y poser les trois battants aussi.

local ARM_HP, PILLAR_HITS, MEND_WAIT = 80, 5, 7
local MERCY_GRACE = 3 -- secondes où nul coup ne porte, le temps de comprendre qu'il a cessé
local GUARDED, BARE = 45, 95 -- armure du buste, avec et sans bras
local SIZE = 1.6

return function(S, engine, structures)
	local site_def, world = structures.kinds.nave, structures.world
	local ENTITY, ARM = "netheraddons:unfinished", "netheraddons:unfinished_arm"
	local CLAPPER = "netheraddons:bone_clapper"
	local function sound(name, pos, gain, pitch)
		core.sound_play("netheraddons_" .. name, { pos = pos, gain = gain or 1, pitch = pitch, max_hear_distance = 60 }, true)
	end
	local function dust(pos, amount, speed, texture, reach)
		reach = reach or 0.8
		core.add_particlespawner({ amount = amount, time = 0.2, minpos = vector.offset(pos, -reach, 0, -reach),
			maxpos = vector.offset(pos, reach, 0.6, reach), minvel = { x = -speed, y = 0.5, z = -speed },
			maxvel = { x = speed, y = speed, z = speed }, minacc = { x = 0, y = -6, z = 0 }, maxacc = { x = 0, y = -6, z = 0 },
			minexptime = 0.4, maxexptime = 1.1, minsize = 2, maxsize = 6, texture = texture or "netheraddons_smoke.png" })
	end
	local function tell_everyone(fight, text)
		for name in pairs(fight.players) do core.chat_send_player(name, text) end
	end

	local ANIMS = { sleep = { 1, 61, 12 }, idle = { 62, 112, 18 }, heave = { 113, 149, 28 }, twist = { 150, 182, 28 },
		give = { 183, 243, 22 }, arm_rest = { 1, 41, 16 }, arm_slam = { 42, 78, 32 }, arm_sweep = { 79, 111, 32 } }
	local ONCE = { heave = true, twist = true, give = true, arm_slam = true, arm_sweep = true }
	local function pose(boss, name, again)
		if boss.posed == name and not again then return end
		boss.posed = name
		local a = ANIMS[name]
		boss.object:set_animation({ x = a[1], y = a[2] }, a[3], 0.1, not ONCE[name])
	end
	local function face(boss, pos)
		local p = boss.object:get_pos()
		if p then boss.object:set_yaw(math.atan2(-(pos.x - p.x), pos.z - p.z)) end
	end

	-- Buste et bras ------------------------------------------------------------------------------------------------
	local function bust(fight) for _, b in ipairs(fight.parts) do if not b.limb then return b end end end
	local function arms(fight)
		local list = {}
		for _, b in ipairs(fight.parts) do if b.limb and b.object:get_pos() then list[#list + 1] = b end end
		return list
	end
	local function home(site, side) return world(site, side * 6.5, 0.5, -47) end
	local function guard(fight)
		local body = bust(fight)
		if body and body.object:get_pos() then
			body.object:set_armor_groups({ fleshy = #arms(fight) > 0 and GUARDED or BARE, immortal = 1 })
		end
	end
	local function add_arm(fight, side)
		local arm = engine.add_part(fight, home(fight.site, side), ARM, ARM_HP * engine.scale(fight.joined), nil, side)
		if not arm then return end
		face(arm, world(fight.site, 0, 1, -30))
		pose(arm, "arm_rest", true)
		guard(fight)
		return arm
	end
	local function flat_distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
	local function target_near(fight, pos)
		local best, best_d
		for _, player in ipairs(engine.fighters(fight)) do
			local d = vector.distance(pos, player:get_pos())
			if not best or d < best_d then best, best_d = player, d end
		end
		return best
	end
	local function a_player(fight)
		local list = engine.fighters(fight)
		return list[math.random(math.max(1, #list))]
	end

	-- Piliers ------------------------------------------------------------------------------------------------------
	local function pillar_cells(site, i)
		local c, cells = site_def.pillars()[i], {}
		for y = 1, 6 do for dx = -1, 1 do for dz = -1, 1 do
			if math.abs(dx) + math.abs(dz) < 2 then cells[#cells + 1] = world(site, c[1] + dx, y, c[2] + dz) end
		end end end
		cells[#cells + 1] = world(site, c[1], 7, c[2])
		return cells
	end
	local function has_pillar(site, i)
		local c = site_def.pillars()[i]
		return core.get_node(world(site, c[1], 3, c[2])).name == "netheraddons:pillar_bone"
	end
	local function topple(site, i)
		local cells = pillar_cells(site, i)
		core.bulk_set_node(cells, { name = "air" })
		sound("seal", cells[1], 1, 1.1)
		dust(cells[1], 60, 4, nil, 1.5)
	end
	local cracks = {} -- [lieu .. numéro] = coups reçus
	core.override_item("netheraddons:pillar_bone", { on_punch = function(pos, _, player)
		local site = engine.site_at(pos)
		local fight = site and engine.fights[site.key]
		if not fight or not player then return end
		for i, c in ipairs(site_def.pillars()) do
			if flat_distance(world(site, c[1], 0, c[2]), pos) < 1.8 then
				local key = site.key .. i
				cracks[key] = (cracks[key] or 0) + 1
				sound("bone_clack", pos, 0.8, 0.6 + 0.08 * cracks[key])
				dust(pos, 6, 1.5)
				if cracks[key] >= PILLAR_HITS then
					cracks[key] = nil
					topple(site, i)
				end
				return
			end
		end
	end })

	-- Un pilier entre lui et le joueur arrête le coup
	local function sheltered(fight, from, to)
		for i, c in ipairs(site_def.pillars()) do
			if has_pillar(fight.site, i) then
				local p = world(fight.site, c[1], 1, c[2])
				local dx, dz = to.x - from.x, to.z - from.z
				local len2 = dx * dx + dz * dz
				local t = len2 > 0 and math.max(0, math.min(1, ((p.x - from.x) * dx + (p.z - from.z) * dz) / len2)) or 0
				if t > 0.15 and t < 1 and flat_distance(p, { x = from.x + dx * t, z = from.z + dz * t }) < 1.5 then return true end
			end
		end
		return false
	end

	-- Attaques -----------------------------------------------------------------------------------------------------
	local attacks = {}
	local function free_arm(fight)
		local list = arms(fight)
		return list[math.random(math.max(1, #list))] or bust(fight)
	end

	-- Le poing : l'ombre se pose, le bras suit, puis tombe. Sauter évite l'onde de choc.
	attacks.slam = { windup = 1.2, last = 0.7, rest = 1.6, pick = free_arm,
		tell = function(fight, boss, now)
			local player = a_player(fight)
			local spot = player and player:get_pos() or world(fight.site, 0, 1, -38)
			spot.y = fight.site.y + 0.55
			now.spot = spot
			face(bust(fight) or boss, spot)
			if boss.limb then
				-- le bras se place à portée : son poing est trois blocs devant lui
				local from = boss.object:get_pos()
				local dir = vector.normalize(vector.new(spot.x - from.x + 0.01, 0, spot.z - from.z))
				local goal = vector.subtract(spot, vector.multiply(dir, 4.6))
				boss.object:set_velocity(vector.divide(vector.new(goal.x - from.x, 0, goal.z - from.z), 1.05))
				face(boss, spot)
				pose(boss, "arm_slam", true)
			else
				pose(boss, "heave", true)
			end
			sound("titan", spot, 0.7, 1.2)
			core.add_particlespawner({ amount = 70, time = 1.2, glow = 10, minpos = vector.offset(spot, -2, 0.1, -2),
				maxpos = vector.offset(spot, 2, 0.2, 2), minvel = { x = 0, y = 0.2, z = 0 }, maxvel = { x = 0, y = 0.8, z = 0 },
				minexptime = 0.3, maxexptime = 0.6, minsize = 1.5, maxsize = 3,
				texture = "netheraddons_spark.png^[colorize:#7FC4FF:220" })
		end,
		act = function(fight, boss, now)
			boss.object:set_velocity(vector.zero())
			sound("seal", now.spot, 1, 0.9)
			dust(now.spot, 70, 5, nil, 2)
			for _, player in ipairs(engine.fighters(fight)) do
				local p = player:get_pos()
				local d = flat_distance(p, now.spot)
				if d < 2.4 and p.y < now.spot.y + 3 then
					engine.hurt(boss, player, 7)
				elseif d < 5.5 and p.y < now.spot.y + 0.7 and not sheltered(fight, now.spot, p) then
					-- onde de choc, au ras du sol
					engine.hurt(boss, player, 2)
					player:add_velocity({ x = 0, y = 6, z = 0 })
				end
			end
		end,
		done = function(fight, boss)
			if not boss.limb then pose(boss, "idle") end
			boss.going_home = true
			return fight
		end }

	-- Le balayage : un grand arc au ras du sol. Un pilier arrête le bras.
	attacks.sweep = { windup = 1.1, last = 0.9, rest = 1.8, pick = free_arm,
		tell = function(fight, boss, now)
			local body, player = bust(fight), a_player(fight)
			local aim = player and player:get_pos() or world(fight.site, 0, 1, -38)
			now.center = world(fight.site, 0, 1, -46)
			local to = vector.new(aim.x - now.center.x, 0, aim.z - now.center.z)
			now.reach = math.max(6, math.min(15, vector.length(to) + 1.5))
			if body then face(body, aim) pose(body, "twist", true) end
			if boss.limb then
				local dir = vector.normalize(vector.length(to) > 0.1 and to or vector.new(0, 0, 1))
				local from = boss.object:get_pos()
				local goal = vector.add(now.center, vector.multiply(dir, math.max(2, now.reach - 6)))
				boss.object:set_velocity(vector.divide(vector.new(goal.x - from.x, 0, goal.z - from.z), 1))
				face(boss, aim)
				pose(boss, "arm_sweep", true)
			end
			sound("growl", now.center, 1, 0.6)
			dust(now.center, 30, 6, "netheraddons_spark.png", 2)
		end,
		act = function(fight, boss, now)
			boss.object:set_velocity(vector.zero())
			sound("bone_wind", now.center, 1, 2)
			for _, player in ipairs(engine.fighters(fight)) do
				local p = player:get_pos()
				local d = flat_distance(p, now.center)
				-- l'arc a deux bords : tout près de lui, ou très loin, on est à l'abri ; en l'air aussi
				if d > 3 and d < now.reach + 1 and p.y < fight.site.y + 1.5 and not sheltered(fight, now.center, p) then
					engine.hurt(boss, player, 6)
					local out = vector.normalize(vector.new(p.x - now.center.x, 0, p.z - now.center.z))
					player:add_velocity({ x = out.x * 8, y = 5, z = out.z * 8 })
				end
			end
		end,
		done = function(fight, boss)
			local body = bust(fight)
			if body then pose(body, "idle") end
			boss.going_home = true
		end }

	-- La réparation : il arrache un pilier. Plus de pilier, plus de bras.
	attacks.mend = { windup = 2.6, last = 0.5, rest = 1.5, pick = bust,
		tell = function(fight, boss, now)
			pose(boss, "heave", true)
			sound("titan", boss.object:get_pos(), 1, 0.8)
			for i in ipairs(site_def.pillars()) do if has_pillar(fight.site, i) then now.pillar = i end end
			if not now.pillar then return end
			local c = site_def.pillars()[now.pillar]
			local from, to = world(fight.site, c[1], 4, c[2]), vector.offset(boss.object:get_pos(), 0, 5, 0)
			face(boss, from)
			local v = vector.divide(vector.subtract(to, from), 1.2)
			core.add_particlespawner({ amount = 160, time = 2.4, glow = 12, minpos = vector.offset(from, -1, -2, -1),
				maxpos = vector.offset(from, 1, 2, 1), minvel = vector.offset(v, -0.5, -0.5, -0.5),
				maxvel = vector.offset(v, 0.5, 0.5, 0.5), minexptime = 1, maxexptime = 1.2, minsize = 2, maxsize = 4,
				texture = "netheraddons_spark.png^[colorize:#7FC4FF:200" })
		end,
		act = function(fight, boss, now)
			pose(boss, "idle")
			fight.mend_wait = MEND_WAIT
			-- un joueur a pu briser le pilier entre-temps : il tire dans le vide, et accuse le coup
			if not now.pillar or not has_pillar(fight.site, now.pillar) then
				sound("growl", boss.object:get_pos(), 1, 0.7)
				tell_everyone(fight, S("Il tire sur le vide. Sa poitrine est à découvert !"))
				fight.stunned = 4
				return
			end
			topple(fight.site, now.pillar)
			local side = 1
			for _, arm in ipairs(arms(fight)) do if arm.limb == 1 then side = -1 end end
			add_arm(fight, side)
			boss.health = math.min(boss.health + 0.04 * fight.full, 0.65 * fight.full)
		end }

	-- La main tendue -----------------------------------------------------------------------------------------------
	local function kneel(fight)
		local body = bust(fight)
		if not body then return end
		engine.interrupt(fight, 99)
		for _, arm in ipairs(arms(fight)) do
			dust(arm.object:get_pos(), 40, 3)
			mobs:remove(arm, true)
		end
		fight.parts = { body }
		fight.mercy, fight.given = MERCY_GRACE, 0
		body.health = math.max(body.health, 1)
		face(body, world(fight.site, 0, 1, -30))
		pose(body, "give", true)
		sound("titan", body.object:get_pos(), 0.8, 0.55)
		tell_everyone(fight, S("Il ne frappe plus. Il tend la main."))
	end

	local function on_tick(fight, dt)
		local body = bust(fight)
		if not body then return end
		if fight.mercy then
			fight.mercy = math.max(0, fight.mercy - dt)
			return
		end
		fight.mend_wait = math.max(0, (fight.mend_wait or 0) - dt)
		if fight.stunned then
			fight.stunned = fight.stunned - dt
			if fight.stunned <= 0 then fight.stunned = nil end
		end
		if fight.phase == 2 and #arms(fight) < 2 and fight.mend_wait <= 0 and not fight.forced then fight.forced = "mend" end
		for _, arm in ipairs(arms(fight)) do
			if arm.going_home and not (fight.attack and fight.attack.boss == arm) then
				local p, goal = arm.object:get_pos(), home(fight.site, arm.limb)
				local d = flat_distance(p, goal)
				if d < 0.8 then
					arm.going_home = nil
					arm.object:set_velocity(vector.zero())
					face(arm, world(fight.site, 0, 1, -30))
					pose(arm, "arm_rest")
				else
					local pace = math.min(6, d * 1.5)
					arm.object:set_velocity({ x = (goal.x - p.x) / d * pace, y = 0, z = (goal.z - p.z) / d * pace })
				end
			end
		end
		if not fight.attack then
			local player = target_near(fight, body.object:get_pos())
			if player then face(body, player:get_pos()) end
			pose(body, "idle")
		end
	end

	-- Créatures ----------------------------------------------------------------------------------------------------
	local function common(def)
		def.type, def.passive, def.damage, def.visual, def.rotate = "monster", true, 0, "mesh", 0
		def.backface_culling, def.glow, def.visual_size = false, 3, { x = SIZE, y = SIZE }
		def.walk_velocity, def.run_velocity, def.jump_height, def.view_range, def.fear_height = 0, 0, 0, 1, 0
		def.water_damage, def.lava_damage, def.fire_damage, def.node_damage, def.suffocation = 0, 0, 0, false, 0
		def.fall_damage, def.knock_back, def.attack_players, def.fly, def.fly_in, def.fall_speed = false, false, false, true,
			"air", 0
		def.blood_amount, def.blood_texture = 4, "netheraddons_smoke.png"
		def.sounds = { distance = 40, damage = "netheraddons_bone_clack", death = "netheraddons_titan" }
		def.do_custom = function(self)
			if not self.asleep and not engine.fights[self.fight_key or ""] then mobs:remove(self, true) end
			return false
		end
		def.on_die = function(self, pos) engine.part_died(self, pos) end
		return def
	end
	local function give(self, player)
		local fight = engine.fights[self.fight_key or ""]
		local stack = player:get_wielded_item()
		if not fight or not fight.mercy or stack:get_name() ~= CLAPPER then return end
		stack:take_item()
		player:set_wielded_item(stack)
		fight.given = fight.given + 1
		fight.mercy = 6 -- on ne lui coupe pas la parole
		local pos = self.object:get_pos()
		sound("small_bell", pos, 1, 0.6 + 0.15 * fight.given)
		if fight.given < 3 then
			tell_everyone(fight, S("Ses doigts se referment, puis se rouvrent. Il en manque @1.", 3 - fight.given))
			return
		end
		tell_everyone(fight, S("Il porte les battants à sa poitrine. Quelque chose, enfin, sonne juste."))
		sound("great_bell", pos, 1, 0.8)
		dust(vector.offset(pos, 0, 5, 0), 120, 5, "netheraddons_spark.png^[colorize:#7FC4FF:200", 2)
		engine.win(fight, pos, "mercy")
	end
	mobs:register_mob(ENTITY, common({
		description = S("L'Inachevé"), hp_min = 480, hp_max = 480, armor = GUARDED, mesh = "netheraddons_unfinished.b3d",
		textures = { { "netheraddons_unfinished.png" } }, collisionbox = { -2.4, 0, -1.6, 2.4, 8.5, 1.6 },
		selectionbox = { -2.8, 0, -2, 2.8, 9.4, 2 },
		do_punch = function(self)
			if self.asleep or not self.awake then return false end
			local fight = engine.fights[self.fight_key or ""]
			if not fight or not fight.mercy then return end
			if fight.mercy > 0 then return false end
			engine.win(fight, self.object:get_pos()) -- un seul coup suffit, même à main nue
			return false
		end,
		on_rightclick = give,
	}))
	mobs:register_mob(ARM, common({
		description = S("Bras de L'Inachevé"), hp_min = ARM_HP, hp_max = ARM_HP, armor = 100,
		mesh = "netheraddons_unfinished_arm.b3d", textures = { { "netheraddons_unfinished_arm.png" } },
		collisionbox = { -0.9, 0, -0.9, 0.9, 6.4, 0.9 }, selectionbox = { -1.2, 0, -1.2, 1.2, 7, 3.4 },
	}))

	-- Déclaration --------------------------------------------------------------------------------------------------
	local ESSENTIAL = { ["netheraddons:last_chisel"] = true, ["netheraddons:bone_gate"] = true,
		["netheraddons:pillar_bone"] = true }
	local ARENA_TAGS = { arena = true, pillar = true }
	local def = {
		kind = "nave", title = S("L'Inachevé"), entity = ENTITY, hp = 480, attacks = attacks, in_arena = site_def.in_arena,
		bed = function(site) return world(site, 0, 0.5, -50) end,
		chest = function(site) return world(site, 0, 1, -34) end,
		phases = {
			{ from = 1, attacks = { "slam", "slam", "sweep" } },
			{ from = 0.65, haste = 0.75, attacks = { "slam", "sweep", "slam", "sweep" }, enter = function(fight)
				tell_everyone(fight, S("Il lorgne les piliers. Sans eux, il ne pourra plus se refaire."))
			end },
			{ from = 0.2, peace = true, attacks = {}, enter = kneel },
		},
		on_sleep = function(boss)
			boss.object:set_yaw(math.atan2(0, 1))
			local site = engine.site_at(boss.object:get_pos())
			if site then face(boss, world(site, 0, 1, -30)) end
			pose(boss, "sleep")
		end,
		on_wake = function(fight, boss)
			for i = 1, 6 do cracks[fight.site.key .. i] = nil end
			sound("titan", boss.object:get_pos(), 1, 0.7)
			face(boss, world(fight.site, 0, 1, -30))
			pose(boss, "idle")
			add_arm(fight, 1)
			add_arm(fight, -1)
			fight.rest = 3.5
		end,
		on_tick = on_tick,
		on_death = function(fight, boss, pos)
			if not boss.limb then return end
			-- un bras tombe : la poitrine se découvre
			dust(pos, 70, 5, nil, 1.5)
			sound("seal", pos, 0.9, 1.2)
			fight.mend_wait = math.max(fight.mend_wait or 0, MEND_WAIT)
			guard(fight)
			if #arms(fight) == 0 then tell_everyone(fight, S("Plus de bras : frappez la poitrine !")) end
			return true
		end,
		on_reset = function(site, done)
			structures.repaint(site, function(c, here)
				if c.what == "pillar" and here ~= c[6] then return c[6] end
				if c[6] == "netheraddons:marrow_lamp" and c.what == "arena" and here == "air" then return c[6] end
			end, done)
		end,
		on_victory = function(site, _, ending)
			-- les orbites s'illuminent, un chœur de vent répond à la cloche
			core.after(3, sound, "great_bell", world(site, 0, 17, 2), 1, 1)
			for i = 1, 4 do core.after(3 + i * 3, sound, "bone_wind", world(site, 0, 8, 30 - i * 16), 1, 0.7 + 0.2 * i) end
			structures.with_site(site, function()
				structures.repaint(site, function(c, here)
					if c.what == "brow" and here == "netheraddons:petrified_bone" then return "netheraddons:marrow_lamp" end
					-- apaisé, il laisse l'arène en fleurs
					if ending == "mercy" and c.what == "arena" and c[6] == "netheraddons:slate_brick" and here == c[6] then
						return "netheraddons:funeral_moss"
					end
				end)
			end)
		end,
		on_rebirth = function(site, done)
			structures.repaint(site, function(c, here)
				if c.what == "brow" and here == "netheraddons:marrow_lamp" then return c[6] end
				if (c.what == "gate" or c.what == "clapper") and here == "air" then return c[6] end
				if c.what == "socket" and here:find("clapper_socket") then return c[6] end
				if not ARENA_TAGS[c.what] or here == c[6] then return nil end
				-- seulement ce que le combat ou la victoire ont changé ; ce qu'un joueur a posé reste
				local ours = here == "air" or here == "netheraddons:funeral_moss" or here == "netheraddons:boss_chest"
				if ours or ESSENTIAL[c[6]] and next(core.get_meta(c):get_inventory():get_lists()) == nil then return c[6] end
			end, done)
		end,
		loot = { { "netheraddons:petrified_bone", 14, 30 }, { "netheraddons:marrow_lamp", 4, 10 },
			{ "netheraddons:blue_glass", 8, 20 },
			{ "netheraddons:mandible", 2, 5 }, { "netheraddons:ringing_vertebra", 2, 4 }, { "netheraddons:bone_pick", 1, 1,
				0.6 },
			{ "netheraddons:helmet_skull", 1, 1, 0.35 }, { "default:gold_ingot", 4, 12 }, { "default:mese_crystal", 2, 6, 0.7 },
			{ "default:diamond", 1, 3, 0.45 } },
		trophy = { defeated = "netheraddons:unfinished_fist", mercy = "netheraddons:open_hand" },
	}
	engine.register(def)

	-- Le ciseau : finir le travail, ou croire qu'on le peut. Deux gestes, comme pour chaque boss.
	local asked = {}
	core.override_item("netheraddons:last_chisel", { on_rightclick = function(pos, _, player)
		local site = player and engine.site_at(pos)
		if not site then return end
		local name, state = player:get_player_name(), engine.state(site)
		if state.status == "defeated" then
			local days = math.max(1, math.ceil(((state.reborn or 0) - engine.now()) / 86400))
			core.chat_send_player(name, S("Le ciseau est froid. Quelqu'un reprendra l'ouvrage dans @1 jour(s).", days))
		elseif state.status == "fight" or state.dirty then
			core.chat_send_player(name, S("Le ciseau vibre."))
		elseif not asked[name] or core.get_us_time() - asked[name] > 6000000 then
			asked[name] = core.get_us_time()
			sound("bone_note", pos, 0.8, 0.5)
			core.chat_send_player(name, S("Il ne manque qu'un coup de ciseau. Il le sentira. Recommencez pour frapper."))
		else
			asked[name] = nil
			engine.wake(site)
		end
	end })
	core.register_on_leaveplayer(function(player) asked[player:get_player_name()] = nil end)
	return def
end
