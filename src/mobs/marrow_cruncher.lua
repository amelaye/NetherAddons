-- CROQUE-MOELLE. Chien-scarabée, toujours en meute de trois à cinq. Il déteste la lumière vive.
-- La question : « qu'ai-je dans la main ? »
local BRIGHT, FEAR = 13, 6 -- lumière qui le chasse, distance à laquelle une lampe tenue l'effraie

return function(kit)
	local S = kit.S
	local NAME = "netheraddons:marrow_cruncher"
	local function glows(player)
		local def = core.registered_nodes[player:get_wielded_item():get_name()]
		return def and (def.light_source or 0) >= 12
	end
	kit.register("marrow_cruncher", S("Croque-moelle"), {
		type = "monster", passive = false, hp_min = 18, hp_max = 18, armor = 100, damage = 4, attack_type = "dogfight",
			reach = 1.9,
		group_attack = true, attack_animals = false, attack_npcs = false, view_range = 12, attack_chance = 30,
			walk_velocity = 1.4,
		run_velocity = 4.1, walk_chance = 50, stand_chance = 30, jump_height = 6, stepheight = 1.1, fear_height = 5,
		water_damage = 0, fall_damage = false, pushable = true,
		collisionbox = { -0.35, 0, -0.35, 0.35, 0.75, 0.35 }, selectionbox = { -0.4, 0, -0.5, 0.4, 0.8, 0.8 },
		mesh = "netheraddons_marrow_cruncher.b3d", textures = { { "netheraddons_marrow_cruncher.png" } },
		sounds = { distance = 16, random = "netheraddons_chitter", war_cry = "netheraddons_growl",
			damage = "netheraddons_chitter" },
		animation = { stand_start = 1, stand_end = 31, stand_speed = 24, walk_start = 32, walk_end = 46, walk_speed = 20,
			run_start = 32, run_end = 46, run_speed = 42, punch_start = 47, punch_end = 61, punch_speed = 34 },
		drops = { { name = "netheraddons:mandible", chance = 2, min = 1, max = 1 } },
		-- le premier d'une meute amène les autres, une seule fois
		on_spawn = function(self)
			if self.follower then return true end
			local pos = self.object:get_pos()
			core.after(0.2, function()
				for _ = 1, math.random(2, 4) do
					local spot = core.find_node_near(vector.offset(pos, math.random(-3, 3), 0, math.random(-3, 3)), 2, { "air" })
					local obj = spot and core.add_entity(spot, NAME, core.serialize({ follower = true }))
					if not obj then return end
				end
			end)
			return true
		end,
		do_custom = function(self, dtime)
			self.sniff = (self.sniff or 0) + dtime
			if self.sniff < 0.4 then
				if self.scared then return false end
				return
			end
			self.sniff = 0
			local pos = self.object:get_pos()
			local lit = (core.get_node_light(vector.offset(pos, 0, 0.6, 0)) or 0) >= BRIGHT
			local from
			for _, player in ipairs(core.get_connected_players()) do
				if vector.distance(pos, player:get_pos()) < FEAR and glows(player) then from = player:get_pos() end
			end
			self.scared = (from or lit) and true or nil
			if not self.scared then return end
			if self.state == "attack" then self:stop_attack() end
			local yaw = from and math.atan2(-(pos.x - from.x), pos.z - from.z) or self.object:get_yaw() + (math.random() - 0.5)
			self.object:set_yaw(yaw)
			self:set_velocity(4.4)
			self:set_animation("run")
			return false
		end,
	}, { biome = "titans", chance = 9000, count = 3, egg = "netheraddons_grave_slate.png" })
end
