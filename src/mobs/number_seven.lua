-- NUMÉRO 7. Un ouvrier qui répète le même geste depuis mille ans, sur une pièce qui n'existe plus. Il ne vous voit pas.
-- La question : « et si, au lieu de le casser, je le réparais ? » Deux composants anciens, et il marche à vos côtés.
local HELP, COST = 600, 2 -- secondes ; composants
local SPARK = 2 -- un coup de marteau toutes les deux secondes : la durée de l'animation

return function(kit)
	local S = kit.S
	local PART = "netheraddons:ancient_component"
	local LOOP, SALUTE = { x = 1, y = 61 }, { x = 87, y = 137 }
	local function pose(self, range, speed)
		if self.posed == range.x then return end
		self.posed = range.x
		self.object:set_animation(range, speed or 30, 0.15, true)
	end
	-- L'horloge délivrée : plus personne n'a besoin de frapper
	local function is_free(self)
		local site = netheraddons.structures.site_at(vector.round(self.object:get_pos()), "clockzero")
		return site and netheraddons.structures.kinds.clockzero.is_done(site)
	end

	kit.register("number_seven", S("Numéro 7"), {
		type = "npc", passive = false, hp_min = 50, hp_max = 50, armor = 70, damage = 6, attack_type = "dogfight",
		reach = 2.4,
		attack_players = false, attack_monsters = false, attack_animals = false, view_range = 14, walk_velocity = 1.6,
		run_velocity = 3.6, walk_chance = 0, stand_chance = 100, jump_height = 5, stepheight = 1.1, fear_height = 5,
		water_damage = 0, lava_damage = 1, fall_damage = false, knock_back = false, pushable = true, runaway = false,
		collisionbox = { -0.35, 0, -0.35, 0.35, 2.1, 0.35 }, mesh = "netheraddons_number_seven.b3d",
		textures = { { "netheraddons_number_seven.png" } }, glow = 2,
		sounds = { distance = 14, damage = "netheraddons_clank", death = "netheraddons_scrap" },
		animation = { stand_start = 1, stand_end = 61, stand_speed = 30, walk_start = 62, walk_end = 86, walk_speed = 24,
			run_start = 62, run_end = 86, run_speed = 44, punch_start = 138, punch_end = 158, punch_speed = 30 },
		drops = { { name = PART, chance = 1, min = 1, max = 1 }, { name = "netheraddons:rivets", chance = 2, min = 1,
			max = 3 } },
		-- frappé, il ne rend pas les coups : il recommence, simplement
		do_punch = function(self) if self.state == "attack" and not self.helper then self:stop_attack() end end,
		on_rightclick = function(self, player)
			local name, stack = player:get_player_name(), player:get_wielded_item()
			if self.helper then
				local left = math.max(1, math.ceil((self.until_time - core.get_gametime()) / 60))
				core.chat_send_player(name, S("Numéro 7 a encore @1 minute(s) devant lui.", left))
			elseif stack:get_name() == PART and stack:get_count() >= COST then
				stack:take_item(COST)
				player:set_wielded_item(stack)
				self.helper, self.until_time, self.post = name, core.get_gametime() + HELP, nil
				self.tamed, self.owner = true, name
				self.health = self.hp_max or 50
				local pos = self.object:get_pos()
				core.sound_play("netheraddons_winding", { pos = pos, gain = 1, max_hear_distance = 20 }, true)
				core.add_particlespawner({ amount = 40, time = 0.6, glow = 12, minpos = vector.offset(pos, -0.4, 0.4, -0.4),
					maxpos = vector.offset(pos, 0.4, 2, 0.4), minvel = { x = -1, y = 0.5, z = -1 }, maxvel = { x = 1, y = 2, z = 1 },
					minexptime = 0.5, maxexptime = 1.1, minsize = 1, maxsize = 2.5, texture = "netheraddons_spark.png" })
				core.chat_send_player(name,
					S("Le marteau s'arrête au milieu du geste. Numéro 7 vous regarde, pour la première fois."))
				if netheraddons.on_discovery then netheraddons.on_discovery("number_seven", pos) end
			else
				core.chat_send_player(name, S("Il ne vous voit pas. Il lui manque deux composants, dans la nuque."))
			end
		end,
		do_custom = function(self, dtime)
			local obj = self.object
			local pos = obj:get_pos()
			self.think = (self.think or 0) + dtime
			if self.striking then -- en grève, dans l'arène de Zéro
				self:set_velocity(0)
				pose(self, SALUTE)
				return false
			end
			if not self.helper then
				if self.state == "attack" then self:stop_attack() end
				if self.think > 3 then
					self.think, self.free = 0, is_free(self)
				end
				self:set_velocity(0)
				pose(self, self.free and SALUTE or LOOP)
				if self.free then return false end
				self.beat = (self.beat or 1) + dtime
				if self.beat >= SPARK then
					self.beat = self.beat - SPARK
					local yaw = obj:get_yaw()
					core.sound_play("netheraddons_clank", { pos = pos, gain = 0.35, pitch = 1.2, max_hear_distance = 18 }, true)
					local at = vector.offset(pos, -math.sin(yaw) * 0.8, 0.9, math.cos(yaw) * 0.8)
					core.add_particlespawner({ amount = 5, time = 0.05, glow = 14, minpos = at, maxpos = at,
						minvel = { x = -1.5, y = 1, z = -1.5 }, maxvel = { x = 1.5, y = 3, z = 1.5 }, minacc = { x = 0, y = -9, z = 0 },
						maxacc = { x = 0, y = -9, z = 0 }, minexptime = 0.3, maxexptime = 0.6, minsize = 0.6, maxsize = 1.4,
						texture = "netheraddons_spark.png" })
				end
				return false
			end
			-- compagnon : il suit, il défend, et quand son temps est fini il reprend son geste, là où il se trouve
			self.posed = nil
			local owner = core.get_player_by_name(self.helper)
			if core.get_gametime() > self.until_time then
				if owner then
					core.chat_send_player(self.helper, S("Numéro 7 vous salue. Puis il reprend son geste, là où il l'avait laissé."))
				end
				if self.state == "attack" then self:stop_attack() end
				self.helper, self.until_time, self.tamed, self.owner = nil, nil, false, nil
				return false
			end
			if self.state == "attack" then return end
			if not owner or vector.distance(owner:get_pos(), pos) > 40 then
				self:set_velocity(0)
				self:set_animation("stand")
				return false
			end
			if self.think > 0.6 then
				self.think = 0
				for _, other in ipairs(core.get_objects_inside_radius(pos, 10)) do
					local entity = other:get_luaentity()
					if entity and entity._cmi_is_mob and entity.type == "monster" and entity.health and entity.health > 0
						and not entity.fight_key and not entity.asleep and not entity.passive_to_seven then
						self:do_attack(other, true)
						return
					end
				end
			end
			local d = vector.distance(owner:get_pos(), pos)
			if d > 3.2 then
				self:yaw_to_pos(owner:get_pos())
				self:set_velocity(d > 9 and 5 or 3)
				self:set_animation("run")
				return -- mobs_redo l'aide à franchir les marches
			end
			self:set_velocity(0)
			self:set_animation("stand")
			return false
		end,
	}, { biome = "mechanical", chance = 15000, count = 1, egg = "netheraddons_ancient_component.png" })
end
