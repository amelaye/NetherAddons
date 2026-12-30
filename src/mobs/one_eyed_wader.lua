-- ÉCHASSIER BORGNE. Quatre blocs de haut, un seul œil, et cet œil ne voit que ce qui court.
-- La question : « que se passe-t-il si je ralentis ? »
local SIGHT, FAST, CALM = 13, 2.7, 1.8 -- portée, vitesse remarquée, vitesse oubliée (blocs par seconde)
local NOTICE, FORGET = 0.8, 2.5 -- secondes avant l'attaque, puis avant l'oubli
local WINDUP, REACH = 0.65, 4.2

return function(kit)
	local S = kit.S

	local function is_moving(player)
		return kit.speed(player) > FAST and not player:get_player_control().sneak
	end

	local function look(self)
		if self.state == "attack" and self.attack then
			local calm = self.attack:is_player() and (kit.speed(self.attack) < CALM or self.attack:get_player_control().sneak)
			self.calm = calm and (self.calm or 0) + 0.25 or 0
			if self.calm > FORGET then
				self:stop_attack()
				self.calm, self.alert = 0, 0
			end
			return
		end
		-- l'œil est devant : dans son dos, il ne remarque rien
		local prey = kit.nearest_player(self, SIGHT, function(player)
			return is_moving(player) and kit.facing(self, player:get_pos()) > -0.2
		end)
		if not prey then
			self.alert = math.max(0, (self.alert or 0) - 0.25)
			return
		end
		if (self.alert or 0) == 0 then
			core.sound_play("netheraddons_wader", { pos = self.object:get_pos(), gain = 0.8, max_hear_distance = 24 }, true)
		end
		self.alert = (self.alert or 0) + 0.25
		self:yaw_to_pos(prey:get_pos(), 4)
		if self.alert >= NOTICE and core.settings:get_bool("enable_damage") ~= false then
			self:do_attack(prey, true)
		end
	end

	kit.register("one_eyed_wader", S("Échassier borgne"), {
		type = "monster", passive = false, hp_min = 36, hp_max = 36, armor = 90, damage = 7,
		attack_type = "dogfight", reach = REACH, view_range = SIGHT, view_range_attacking = 20,
		attack_players = false, attack_animals = false, attack_npcs = false, attack_monsters = false,
		collisionbox = { -0.4, 0, -0.4, 0.4, 3.6, 0.4 }, selectionbox = { -0.5, 0, -0.6, 0.5, 4, 0.8 },
		mesh = "netheraddons_one_eyed_wader.b3d", textures = { { "netheraddons_one_eyed_wader.png" } },
		walk_velocity = 1.1, run_velocity = 4.6, walk_chance = 35, stand_chance = 50, jump_height = 6, stepheight = 2.1,
		fear_height = 6, floats = 0, water_damage = 0, fall_damage = false,
		immune_to = { { "netheraddons:acid_source", 0 }, { "netheraddons:acid_flowing", 0 } },
		sounds = { distance = 24, random = "netheraddons_reed", damage = "netheraddons_wader", death = "netheraddons_wader" },
		animation = { stand_start = 1, stand_end = 51, stand_speed = 14, walk_start = 52, walk_end = 82, walk_speed = 24,
			run_start = 83, run_end = 101, run_speed = 30, punch_start = 102, punch_end = 130, punch_speed = 30,
			punch_loop = false, punch_locked = 0.9, shoot_start = 131, shoot_end = 161, shoot_speed = 14 },
		drops = { { name = "netheraddons:hollow_reed", chance = 1, min = 2, max = 5 } },
		custom_attack = function(self)
			-- le cou se dresse d'abord : on a le temps de reculer, ou de se figer
			if not self.strike and self.attack then
				self.strike, self.strike_at = WINDUP, self.attack
				self:set_animation("punch", true)
				core.sound_play("netheraddons_wader", { pos = self.object:get_pos(), gain = 0.6, pitch = 1.3,
					max_hear_distance = 20 }, true)
			end
		end,
		on_rightclick = function(self, player) mobs:capture_mob(self, player, 0, 0, 40, false, nil) end,
		do_custom = function(self, dtime)
			if self.strike then
				self.strike = self.strike - dtime
				self:set_velocity(0)
				if self.strike > 0 then return false end
				local target = self.strike_at
				self.strike, self.strike_at = nil, nil
				local p = target and target:get_pos()
				if p and vector.distance(p, self.object:get_pos()) < REACH + 0.6 and kit.facing(self, p) > 0.2 then
					kit.hurt(self, target, self.damage)
				end
			end
			self.look_wait = (self.look_wait or 0) + dtime
			if self.look_wait >= 0.25 then
				self.look_wait = 0
				look(self)
				if self.state ~= "attack" and (self.alert or 0) > 0 then
					self:set_velocity(0)
					self:set_animation("shoot")
					return false
				end
			end
		end,
	}, { chance = 9000, count = 1, egg = "netheraddons_travertine.png" })
end
