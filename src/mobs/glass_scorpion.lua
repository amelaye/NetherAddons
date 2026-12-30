-- SCORPIVERRE. Un scorpion en verre : on ne voit que son dard et ses yeux. La cendre des tempêtes lui rend un corps.
-- La question : « est-ce que cette petite lueur bouge ? »
return function(kit)
	local S = kit.S
	local CLEAR, ASHEN = "netheraddons_glass_scorpion.png", "netheraddons_glass_scorpion_ashen.png"
	kit.register("glass_scorpion", S("Scorpiverre"), {
		type = "monster", passive = false, hp_min = 28, hp_max = 28, armor = 90, damage = 6, attack_type = "dogfight",
			reach = 2.2,
		attack_animals = false, attack_npcs = false, view_range = 10, walk_velocity = 0.9, run_velocity = 3.2,
			walk_chance = 30,
		stand_chance = 60, jump_height = 5, stepheight = 1.1, fear_height = 5, water_damage = 0, fall_damage = false,
		collisionbox = { -0.45, 0, -0.45, 0.45, 0.7, 0.45 }, selectionbox = { -0.5, 0, -0.6, 0.5, 0.9, 0.9 },
		mesh = "netheraddons_glass_scorpion.b3d", textures = { { CLEAR } }, use_texture_alpha = true, glow = 4,
		sounds = { distance = 14, random = "netheraddons_chitter", damage = "netheraddons_glass_note",
			death = "netheraddons_glass_open" },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 14, walk_start = 42, walk_end = 58, walk_speed = 22,
			run_start = 42, run_end = 58, run_speed = 46, punch_start = 59, punch_end = 77, punch_speed = 34 },
		drops = { { name = "netheraddons:glass_sting", chance = 1, min = 1, max = 1 } },
		do_custom = function(self)
			local raging = netheraddons.storms.is_raging()
			if self.ashen ~= raging then
				self.ashen = raging
				self.object:set_properties({ textures = { raging and ASHEN or CLEAR } })
			end
		end,
	}, { biome = "obsidian", chance = 9000, count = 2, egg = "netheraddons_glass_sting.png" })
end
