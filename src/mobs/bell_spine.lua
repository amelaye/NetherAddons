-- CARILLONNEUR. Une colonne de vertèbres qui flotte. Il ne blesse personne : il sonne, et tout ce qui dort accourt.
-- La question : « lequel d'abord ? » Accroupi, on passe sans être vu.
local SIGHT, WARN, REST, CALL = 10, 1.6, 14, 24

return function(kit)
	local S = kit.S
	kit.register("bell_spine", S("Carillonneur"), {
		type = "monster", passive = true, hp_min = 16, hp_max = 16, armor = 100, damage = 0, fly = true, fall_speed = 0,
		fly_in = { "air", "netheraddons:grave_grass", "netheraddons:bone_lichen" }, view_range = 12, attack_players = false,
		walk_velocity = 0.7, run_velocity = 1.4, walk_chance = 40, stand_chance = 50, water_damage = 0, suffocation = 0,
		collisionbox = { -0.3, -0.3, -0.3, 0.3, 1.9, 0.3 }, selectionbox = { -0.4, -0.4, -0.4, 0.4, 2, 0.4 }, glow = 3,
		mesh = "netheraddons_bell_spine.b3d", textures = { { "netheraddons_bell_spine.png" } },
		sounds = { distance = 14, damage = "netheraddons_bone_clack", death = "netheraddons_bone_clack" },
		animation = { stand_start = 1, stand_end = 49, stand_speed = 16, walk_start = 1, walk_end = 49, walk_speed = 24,
			fly_start = 1, fly_end = 49, fly_speed = 22, shoot_start = 50, shoot_end = 86, shoot_speed = 34 },
		drops = { { name = "netheraddons:ringing_vertebra", chance = 1, min = 1, max = 1 } },
		do_custom = function(self, dtime)
			self.quiet = math.max(0, (self.quiet or 2) - dtime)
			if self.warning then
				self.warning = self.warning - dtime
				self:set_velocity(0)
				if self.warning > 0 then return false end
				self.warning, self.quiet = nil, REST
				self:set_animation("stand", true)
				local pos, player = self.object:get_pos(), core.get_player_by_name(self.seen or "")
				if not player then return false end
				core.sound_play("netheraddons_small_bell", { pos = pos, gain = 1, max_hear_distance = 40 }, true)
				for _, obj in ipairs(core.get_objects_inside_radius(pos, CALL)) do
					local entity = obj:get_luaentity()
					if entity and entity._cmi_is_mob and entity.type == "monster" and not entity.passive and not entity.asleep
						and entity.do_attack and entity.state ~= "attack" then
						entity:do_attack(player, true)
					end
				end
				return false
			end
			self.peek = (self.peek or 0) + dtime
			if self.peek < 0.4 or self.quiet > 0 then return end
			self.peek = 0
			local player = kit.nearest_player(self, SIGHT, function(p) return not p:get_player_control().sneak end)
			if not player then return end
			-- il se dresse et tremble : une seconde et demie pour le faire taire
			self.seen, self.warning = player:get_player_name(), WARN
			self:yaw_to_pos(player:get_pos())
			self:set_animation("shoot", true)
			core.sound_play("netheraddons_bone_clack", { pos = self.object:get_pos(), gain = 0.8, pitch = 1.4,
				max_hear_distance = 20 }, true)
			return false
		end,
	}, { biome = "titans", chance = 11000, count = 1, egg = "netheraddons_marrow_glow.png" })
end
