-- RIVETEUR. Une tourelle à trois pattes qui n'a jamais cessé d'assembler. Six tirs, puis la pression retombe : le dos
-- s'ouvre trois secondes, et tout ce qui le protège est devant.
-- La question : « ai-je bien compté jusqu'à six ? »
local SHOTS, EVERY, VENT, AIM = 6, 0.42, 3, 1
local SPEED, DAMAGE, REACH = 17, 3, 15 -- les six rivets d'une salve laissent en vie qui était en pleine santé

return function(kit)
	local S = kit.S
	core.register_entity("netheraddons:flying_rivet", {
		initial_properties = { visual = "sprite", visual_size = { x = 0.35, y = 0.35 },
			textures = { "netheraddons_spark.png" }, glow = 14, physical = true, collide_with_objects = false,
			collisionbox = { -0.1, -0.1, -0.1, 0.1, 0.1, 0.1 }, pointable = false, static_save = false },
		on_step = function(self, dtime, moved)
			self.life = (self.life or 0) + dtime
			local pos = self.object:get_pos()
			if self.life > 2 or moved and moved.collides then return self.object:remove() end
			for _, player in ipairs(core.get_connected_players()) do
				local p = player:get_pos()
				if player:get_hp() > 0 and math.abs(p.x - pos.x) < 0.6 and math.abs(p.z - pos.z) < 0.6 and pos.y > p.y - 0.2
					and pos.y < p.y + 1.9 then
					player:punch(self.shooter and self.shooter:get_pos() and self.shooter or self.object, 1,
						{ full_punch_interval = 1, damage_groups = { fleshy = DAMAGE } }, nil)
					return self.object:remove()
				end
			end
		end })

	kit.register("riveter", S("Riveteur"), {
		type = "monster", passive = true, hp_min = 45, hp_max = 45, armor = 45, damage = DAMAGE, attack_players = false,
		view_range = REACH, walk_velocity = 0.8, run_velocity = 1.2, walk_chance = 25, stand_chance = 60, jump_height = 0,
		stepheight = 1.1, fear_height = 4, water_damage = 0, lava_damage = 0, fall_damage = false, knock_back = false,
		collisionbox = { -0.6, 0, -0.6, 0.6, 1.75, 0.6 }, mesh = "netheraddons_riveter.b3d",
		textures = { { "netheraddons_riveter.png" } }, glow = 2,
		sounds = { distance = 20, damage = "netheraddons_clank", death = "netheraddons_scrap" },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 14, walk_start = 42, walk_end = 66, walk_speed = 24 },
		drops = { { name = "netheraddons:rivets", chance = 1, min = 2, max = 5 },
			{ name = "netheraddons:ancient_alloy", chance = 2, min = 1, max = 2 },
			{ name = "netheraddons:ancient_component", chance = 6, min = 1, max = 1 } },
		do_punch = function(self, hitter, _, _, _, damage)
			-- dos ouvert : le coup porte trois fois
			if self.mood == "vent" and hitter and hitter:get_pos() and kit.facing(self, hitter:get_pos()) < -0.1 then
				self.health = self.health - (damage or 0) * 2
				core.add_particlespawner({ amount = 24, time = 0.1, glow = 12, minpos = vector.offset(self.object:get_pos(), 0, 1,
					0), maxpos = vector.offset(self.object:get_pos(), 0, 1.4, 0), minvel = { x = -3, y = 1, z = -3 },
					maxvel = { x = 3, y = 4, z = 3 }, minexptime = 0.3, maxexptime = 0.7, minsize = 1, maxsize = 2.5,
					texture = "netheraddons_spark.png" })
			end
		end,
		do_custom = function(self, dtime)
			local obj = self.object
			self.clock = (self.clock or 0) + dtime
			if self.mood == "vent" then
				self:set_velocity(0)
				self.puff = (self.puff or 0) - dtime
				if self.puff <= 0 then
					self.puff = 0.5
					local yaw = obj:get_yaw()
					local pos = vector.offset(obj:get_pos(), math.sin(yaw) * 0.7, 1.1, -math.cos(yaw) * 0.7)
					core.add_particlespawner({ amount = 22, time = 0.5, minpos = pos, maxpos = pos,
						minvel = { x = math.sin(yaw) * 2 - 0.6, y = 0.4, z = -math.cos(yaw) * 2 - 0.6 },
						maxvel = { x = math.sin(yaw) * 4 + 0.6, y = 1.6, z = -math.cos(yaw) * 4 + 0.6 }, minexptime = 0.5,
						maxexptime = 1.1, minsize = 2, maxsize = 6, texture = "netheraddons_steam.png" })
				end
				if self.clock > VENT then self.mood, self.clock = nil, 0 end
				return false
			end
			local prey, distance = kit.nearest_player(self, self.reach_far or REACH)
			if not prey then self.mood, self.shots = nil, nil return end
			self:yaw_to_pos(prey:get_pos())
			self:set_velocity(0)
			if self.mood ~= "fire" then
				if self.mood ~= "aim" then
					self.mood, self.clock = "aim", 0
					core.sound_play("netheraddons_winding", { pos = obj:get_pos(), gain = 0.7, pitch = 1.6, max_hear_distance = 24 },
						true)
					obj:set_animation({ x = 1, y = 41 }, 14, 0.1, true)
				elseif self.clock > AIM and distance > 1 then
					self.mood, self.clock, self.shots = "fire", EVERY, 0
				end
				return false
			end
			if self.clock >= EVERY then
				self.clock, self.shots = 0, self.shots + 1
				if self.shots > SHOTS then
					self.mood, self.shots, self.puff = "vent", nil, 0
					obj:set_animation({ x = 78, y = 138 }, 20, 0.1, false)
					core.sound_play("netheraddons_hiss", { pos = obj:get_pos(), gain = 1, max_hear_distance = 24 }, true)
					return false
				end
				obj:set_animation({ x = 67, y = 77 }, 30, 0, false)
				local from = vector.offset(obj:get_pos(), 0, 1.1, 0)
				local dir = vector.direction(from, vector.offset(prey:get_pos(), 0, 1, 0))
				local shot = core.add_entity(vector.add(from, vector.multiply(dir, 0.9)), "netheraddons:flying_rivet")
				if shot then
					shot:set_velocity(vector.multiply(dir, SPEED))
					shot:get_luaentity().shooter = obj
				end
				core.sound_play("netheraddons_punch", { pos = from, gain = 0.8, pitch = 1.5, max_hear_distance = 28 }, true)
			end
			return false
		end,
	}, { biome = "mechanical", chance = 11000, count = 2, egg = "netheraddons_rivets.png" })
end
