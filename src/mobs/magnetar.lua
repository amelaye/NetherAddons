-- MAGNÉTARE. Un aimant qui erre. Il attire ce qui traîne, et ceux qui portent du fer. Le frapper retourne ses pôles :
-- il repousse alors tout ce qu'il attirait.
-- La question : « de quoi suis-je habillé ? » Et la suivante : « jusqu'où peut-il m'envoyer ? »
local REACH, STEP = 9, 0.25
local PULL, PUSH = 7.5, 9 -- impulsions, quatre fois par seconde : le frottement du sol en mange l'essentiel

return function(kit)
	local S = kit.S
	local RED, BLUE = "netheraddons_magnetar.png", "netheraddons_magnetar_blue.png"
	-- Combien de fer sur ce joueur ? Une armure compte entière, un outil en main pour un peu
	local function iron_on(player)
		local weight = kit.is_metal(player:get_wielded_item():get_name()) and 0.4 or 0
		if core.global_exists("armor") and armor.get_weared_armor_elements then
			for _, item in pairs(armor:get_weared_armor_elements(player) or {}) do
				if kit.is_metal(item) then weight = weight + 0.3 end
			end
		end
		return math.min(1, weight)
	end

	kit.register("magnetar", S("Magnétare"), {
		type = "monster", passive = true, hp_min = 30, hp_max = 30, armor = 90, damage = 3, attack_players = false,
		view_range = REACH, walk_velocity = 0.9, run_velocity = 1.4, walk_chance = 70, stand_chance = 20, jump_height = 0,
		fly = true, fly_in = "air", fall_speed = 0, keep_flying = true, water_damage = 0, lava_damage = 0,
		fall_damage = false, knock_back = false, collisionbox = { -0.5, 0.2, -0.5, 0.5, 1.6, 0.5 },
		mesh = "netheraddons_magnetar.b3d", textures = { { RED } }, glow = 4,
		sounds = { distance = 18, damage = "netheraddons_clank", death = "netheraddons_scrap" },
		animation = { stand_start = 1, stand_end = 61, stand_speed = 18, walk_start = 1, walk_end = 61, walk_speed = 22 },
		drops = { { name = "netheraddons:magnet_core", chance = 2, min = 1, max = 1 },
			{ name = "netheraddons:iron_filings", chance = 1, min = 2, max = 4 } },
		after_activate = function(self)
			if self.away then self.object:set_properties({ textures = { BLUE } }) end
		end,
		do_punch = function(self)
			self.away = not self.away or nil
			self.object:set_properties({ textures = { self.away and BLUE or RED } })
			self.object:set_animation({ x = 62, y = 86 }, 34, 0, false)
			self.settle = 0.8
			core.sound_play("netheraddons_magnet", { pos = self.object:get_pos(), gain = 1, pitch = self.away and 0.8 or 1.2,
				max_hear_distance = 24 }, true)
		end,
		do_custom = function(self, dtime)
			if self.settle then
				self.settle = self.settle - dtime
				if self.settle <= 0 then
					self.settle = nil
					self.object:set_animation({ x = 1, y = 61 }, 18, 0.2, true)
				end
			end
			self.beat = (self.beat or 0) + dtime
			if self.beat < STEP then return end
			self.beat = 0
			local center = vector.offset(self.object:get_pos(), 0, 1, 0)
			for _, obj in ipairs(core.get_objects_inside_radius(center, REACH)) do
				local entity, p = obj:get_luaentity(), obj:get_pos()
				local d = vector.distance(p, center)
				local dir = d > 0.1 and vector.direction(p, center) or vector.new(0, 1, 0)
				local way = self.away and -1 or 1
				if entity and entity.name == "__builtin:item" then
					if d > 1.2 or self.away then
						obj:set_velocity(vector.new(dir.x * 4 * way, dir.y * 4 * way + 0.6, dir.z * 4 * way))
					end
				elseif obj:is_player() and obj:get_hp() > 0 then
					local weight = math.sqrt(iron_on(obj))
					if weight > 0 then
						local force = (self.away and PUSH or PULL) * weight * way * math.min(1, 1.35 - d / REACH)
						obj:add_velocity(vector.new(dir.x * force, (self.away and 1.6 or dir.y * force * 0.3), dir.z * force))
					end
					self.bite = (self.bite or 0) - STEP
					if d < 1.7 and not self.away and self.bite <= 0 then
						self.bite = 1.5
						kit.hurt(self, obj, 3)
					end
				end
			end
		end,
	}, { biome = "mechanical", chance = 13000, count = 1, egg = "netheraddons_magnet_core.png" })
end
