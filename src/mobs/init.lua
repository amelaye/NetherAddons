-- Créatures du mod : une par fichier. Ici, seulement ce qu'elles partagent.
local S = core.get_translator("netheraddons")

return function(dir, sulfur)
	local kit = { S = S, gas = sulfur.gas, geysers = sulfur.geysers, hazards = sulfur.hazards }

	function kit.speed(player)
		local v = player:get_velocity()
		return v and math.sqrt(v.x * v.x + v.z * v.z) or 0
	end

	-- Joueur vivant le plus proche, en vue
	function kit.nearest_player(self, reach, accept)
		local pos, best, best_d = self.object:get_pos(), nil, reach
		if not pos then return nil end
		for _, player in ipairs(core.get_connected_players()) do
			local d = vector.distance(pos, player:get_pos())
			if d < best_d and player:get_hp() > 0 and (not accept or accept(player, d)) and self:line_of_sight(
					vector.offset(pos, 0, 1, 0), vector.offset(player:get_pos(), 0, 1.4, 0)) then
				best, best_d = player, d
			end
		end
		return best, best_d
	end

	-- 1 si `pos` est droit devant la créature, -1 si c'est derrière
	function kit.facing(self, pos)
		local from, yaw = self.object:get_pos(), self.object:get_yaw()
		local dx, dz = pos.x - from.x, pos.z - from.z
		local len = math.sqrt(dx * dx + dz * dz)
		return len < 0.01 and 1 or (-math.sin(yaw) * dx + math.cos(yaw) * dz) / len
	end

	function kit.hurt(self, player, damage)
		player:punch(self.object, 1, { full_punch_interval = 1, damage_groups = { fleshy = damage } }, nil)
	end

	-- Chacune vit sur les sols de son biome (spawn.biome), et nulle part ailleurs
	local GROUND = {
		sulfur = { "netheraddons:sulfur_mud", "netheraddons:sulfur_crust" },
		titans = { "netheraddons:bone_dust", "netheraddons:funeral_moss" },
		obsidian = { "netheraddons:black_sand", "netheraddons:grey_ash" },
		mechanical = { "netheraddons:cog_gravel", "netheraddons:oil_gravel" },
	}
	function kit.register(name, title, def, spawn)
		name = "netheraddons:" .. name
		def.visual, def.rotate, def.backface_culling = "mesh", 0, false
		def.blood_amount = def.blood_amount or 0
		mobs:register_mob(name, def)
		mobs:spawn({
			name = name, nodes = GROUND[spawn.biome or "sulfur"], neighbors = { "air" },
			min_light = 0, max_light = 15, interval = 30, chance = spawn.chance, active_object_count = spawn.count,
			min_height = nether.DEPTH_FLOOR, max_height = nether.DEPTH_CEILING,
		})
		mobs:register_egg(name, title, spawn.egg, 1)
	end

	for _, name in ipairs({ "shade_slug", "steam_toad", "one_eyed_wader", "gall_wraith", "skull_bearer", "marrow_cruncher",
		"bell_spine", "gravedigger", "glass_scorpion", "ash_dervish", "thunder_worm", "faceless_merchant",
		"filings_rat", "riveter", "number_seven", "magnetar" }) do
		dofile(dir .. name .. ".lua")(kit)
	end
	return kit
end
