-- PORTE-CRÂNE. Un bernard-l'ermite logé dans un crâne. Neutre ; de face, rien ne l'atteint.
-- La question : « par où le prendre ? »
local FRONT = 0.1 -- au-delà, le coup tombe sur le crâne

return function(kit)
	local S = kit.S
	kit.register("skull_bearer", S("Porte-crâne"), {
		type = "animal", passive = false, hp_min = 40, hp_max = 40, armor = 90, damage = 5, attack_type = "dogfight",
			reach = 2.2,
		view_range = 10, attack_players = false, attack_patience = 12, walk_velocity = 0.8, run_velocity = 2.4,
			walk_chance = 25,
		stand_chance = 60, jump_height = 4, stepheight = 1.1, fear_height = 4, water_damage = 0, fall_damage = false,
		collisionbox = { -0.55, 0, -0.55, 0.55, 1.3, 0.55 }, selectionbox = { -0.65, 0, -0.7, 0.65, 1.4, 0.8 },
		mesh = "netheraddons_skull_bearer.b3d", textures = { { "netheraddons_skull_bearer.png" } },
		sounds = { distance = 14, random = "netheraddons_bone_clack", damage = "netheraddons_chitter",
			death = "netheraddons_chitter" },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 16, walk_start = 42, walk_end = 66, walk_speed = 24,
			run_start = 42, run_end = 66, run_speed = 44, punch_start = 67, punch_end = 85, punch_speed = 30, punch_loop = false,
			injured_start = 86, injured_end = 96, injured_speed = 30, injured_loop = false, injured_locked = 0.5 },
		drops = { { name = "netheraddons:skull_shell", chance = 1, min = 1, max = 1 } },
		do_punch = function(self, hitter)
			local pos = hitter and hitter:get_pos()
			if not pos or kit.facing(self, pos) < FRONT then return end
			-- il rentre dans son crâne, puis se fâche quand même
			self:set_animation("injured", true)
			local at = vector.offset(self.object:get_pos(), 0, 0.8, 0)
			core.sound_play("netheraddons_bone_clack", { pos = at, gain = 1, pitch = 0.7, max_hear_distance = 20 }, true)
			core.add_particlespawner({ amount = 8, time = 0.1, minpos = at, maxpos = at, minvel = { x = -2, y = 0, z = -2 },
				maxvel = { x = 2, y = 3, z = 2 }, minexptime = 0.2, maxexptime = 0.4, minsize = 1, maxsize = 2,
				texture = "netheraddons_spark.png" })
			if hitter:is_player() then self:do_attack(hitter, true) end
			return false
		end,
		on_rightclick = function(self, player) mobs:capture_mob(self, player, 0, 20, 60, false, nil) end,
		-- il se tourne lentement : c'est ce qui permet de le contourner
		do_custom = function(self, dtime)
			if self.state ~= "attack" or not self.attack or not self.attack:get_pos() then return end
			local to, pos = self.attack:get_pos(), self.object:get_pos()
			local want = math.atan2(-(to.x - pos.x), to.z - pos.z)
			local turn = (want - (self.heading or self.object:get_yaw()) + math.pi) % (2 * math.pi) - math.pi
			self.heading = (self.heading or self.object:get_yaw()) + math.max(-1.7 * dtime, math.min(1.7 * dtime, turn))
			self.object:set_yaw(self.heading)
			local distance = vector.distance(to, pos)
			self.bite = math.max(0, (self.bite or 1) - dtime)
			if distance > 14 then self:stop_attack() self.heading = nil return false end
			if distance > 2 then
				self:set_velocity(2.4)
				self:set_animation("run")
			else
				self:set_velocity(0)
				if self.bite <= 0 and math.abs(turn) < 0.6 then
					self.bite = 1.4
					self:set_animation("punch", true)
					core.after(0.35, function()
						local p = self.object:get_pos()
						local target = self.attack
						if p and target and target:get_pos() and vector.distance(p, target:get_pos()) < 2.8
							and kit.facing(self, target:get_pos()) > 0.4 then
							kit.hurt(self, target, self.damage)
						end
					end)
				end
			end
			return false
		end,
	}, { biome = "titans", chance = 7000, count = 2, egg = "netheraddons_petrified_bone.png" })
end
