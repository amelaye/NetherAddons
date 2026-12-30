-- DERVICHE DE CENDRE. Il danse, et tant qu'il danse, les coups passent à travers. Puis la tête lui tourne.
-- La question : « ai-je la patience d'attendre qu'il s'arrête ? »
local SPIN, DIZZY = 4.5, 3
local TOUCH, EVERY = 1.9, 0.8

return function(kit)
	local S = kit.S
	kit.register("ash_dervish", S("Derviche de cendre"), {
		type = "monster", passive = false, hp_min = 24, hp_max = 24, armor = 100, damage = 5, attack_type = "dogfight",
			reach = 1.8,
		attack_players = false, attack_animals = false, attack_npcs = false, view_range = 14, walk_velocity = 1.2,
			run_velocity = 3.7,
		walk_chance = 40, stand_chance = 40, jump_height = 5, stepheight = 1.1, fear_height = 5, water_damage = 2,
			fall_damage = false,
		collisionbox = { -0.45, 0, -0.45, 0.45, 2.3, 0.45 }, mesh = "netheraddons_ash_dervish.b3d",
		textures = { { "netheraddons_ash_dervish.png" } }, glow = 2, sounds = { distance = 14 },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 16, walk_start = 42, walk_end = 66, walk_speed = 20,
			run_start = 42, run_end = 66, run_speed = 50 },
		drops = { { name = "netheraddons:live_ash", chance = 1, min = 1, max = 2 } },
		do_punch = function(self, hitter)
			if not self.spinning then return end
			local pos = self.object:get_pos()
			core.add_particlespawner({ amount = 16, time = 0.1, minpos = vector.offset(pos, -0.6, 0.4, -0.6),
				maxpos = vector.offset(pos, 0.6, 2, 0.6), minvel = { x = -2, y = 0, z = -2 }, maxvel = { x = 2, y = 1, z = 2 },
				minexptime = 0.4, maxexptime = 0.8, minsize = 1, maxsize = 3, texture = "netheraddons_ash.png" })
			if hitter and hitter:is_player() and not self.warned then
				self.warned = true
				core.chat_send_player(hitter:get_player_name(),
					S("Le coup passe à travers la cendre. Il finira bien par s'arrêter."))
			end
			return false
		end,
		do_custom = function(self, dtime)
			local prey, distance = kit.nearest_player(self, 14)
			self.turn = (self.turn or 0) - dtime
			if not prey then
				self.spinning = nil
				return
			end
			local pos = self.object:get_pos()
			if self.turn <= 0 then
				self.spinning = not self.spinning or nil
				self.turn = self.spinning and SPIN or DIZZY
				if self.spinning then
					core.sound_play("netheraddons_whirl", { pos = pos, gain = 0.8, max_hear_distance = 20 }, true)
				end
			end
			if not self.spinning then
				self:set_velocity(0)
				self:set_animation("stand")
				return false
			end
			-- il avance en décrivant des boucles, jamais tout droit
			self.loop = (self.loop or 0) + dtime * 3
			local goal = vector.offset(prey:get_pos(), 2.2 * math.cos(self.loop), 0, 2.2 * math.sin(self.loop))
			self:yaw_to_pos(goal)
			self:set_velocity(3.7)
			self:set_animation("run")
			self.dust = (self.dust or 0) + dtime
			if self.dust > 0.5 then
				self.dust = 0
				core.sound_play("netheraddons_whirl", { pos = pos, gain = 0.35, pitch = 1.2, max_hear_distance = 14 }, true)
				core.add_particlespawner({ amount = 10, time = 0.5, attached = self.object, minpos = { x = -0.7, y = 0.1,
					z = -0.7 },
					maxpos = { x = 0.7, y = 0.6, z = 0.7 }, minvel = { x = -1, y = 0.4, z = -1 }, maxvel = { x = 1, y = 1.6, z = 1 },
					minexptime = 0.5, maxexptime = 1, minsize = 1, maxsize = 2.5, texture = "netheraddons_ash.png" })
			end
			self.beat = (self.beat or 0) + dtime
			if distance < TOUCH and self.beat > EVERY then
				self.beat = 0
				kit.hurt(self, prey, 5)
			end
			return false
		end,
	}, { biome = "obsidian", chance = 10000, count = 2, egg = "netheraddons_live_ash.png" })
end
