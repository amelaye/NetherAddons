-- ROUILLARD. Un rat de limaille. Il n'aime que le métal : les mains nues, il vous ignore. Il ronge ce que vous tenez.
-- La question : « qu'est-ce que je suis prêt à lui laisser ? » Un lingot au sol, et il oublie jusqu'à votre odeur.
local SMELL, FULL = 13, 60 -- portée du flair ; secondes de sieste après un repas
local WEAR = 655 -- un pour cent de l'usure totale

return function(kit)
	local S = kit.S
	local METAL = { "steel", "iron", "bronze", "copper", "gold", "tin", "brass", "alloy", "mithril", "lead", "zinc" }
	local function is_metal(name)
		if name == "" then return false end
		if core.get_item_group(name, "metal_ingot") > 0 then return true end
		for _, m in ipairs(METAL) do if name:find(m, 1, true) then return true end end
		return name == "netheraddons:rivets" or name == "netheraddons:ancient_component"
	end
	kit.is_metal = is_metal
	local function has_metal(player) return is_metal(player:get_wielded_item():get_name()) end

	kit.register("filings_rat", S("Rouillard"), {
		type = "monster", passive = true, hp_min = 10, hp_max = 10, armor = 100, damage = 1, attack_players = false,
		view_range = SMELL, walk_velocity = 1.4, run_velocity = 4, walk_chance = 60, stand_chance = 25, jump_height = 5,
		stepheight = 1.1, fear_height = 5, water_damage = 1, fall_damage = false,
		collisionbox = { -0.25, 0, -0.25, 0.25, 0.45, 0.25 }, selectionbox = { -0.3, 0, -0.4, 0.3, 0.5, 0.6 },
		mesh = "netheraddons_filings_rat.b3d", textures = { { "netheraddons_filings_rat.png" } }, glow = 1,
		sounds = { distance = 12, random = "netheraddons_chitter", damage = "netheraddons_chitter" },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 24, walk_start = 42, walk_end = 54, walk_speed = 22,
			run_start = 42, run_end = 54, run_speed = 50 },
		drops = { { name = "netheraddons:iron_filings", chance = 1, min = 1, max = 2 } },
		do_custom = function(self, dtime)
			self.full = math.max(0, (self.full or 0) - dtime)
			if self.full > 0 then return end
			self.sniff = (self.sniff or 0) + dtime
			if self.sniff > 0.5 then
				self.sniff, self.meal, self.victim = 0, nil, nil
				-- un repas facile vaut mieux qu'une main
				for _, obj in ipairs(core.get_objects_inside_radius(self.object:get_pos(), SMELL * 0.7)) do
					local entity = obj:get_luaentity()
					if entity and entity.name == "__builtin:item"
						and is_metal(ItemStack(entity.itemstring):get_name()) then self.meal = obj break end
				end
				if not self.meal then self.victim = kit.nearest_player(self, SMELL, has_metal) end
			end
			local goal = self.meal and self.meal:get_pos() or self.victim and self.victim:get_pos()
			if not goal then return end
			local pos = self.object:get_pos()
			local d = vector.distance(pos, goal)
			self.wait = (self.wait or 0) - dtime
			self:yaw_to_pos(goal)
			if d > 1.3 then
				self:set_velocity(4)
				self:set_animation("run")
				return false
			end
			self:set_velocity(0)
			self:set_animation("stand")
			if self.wait > 0 then return false end
			self.wait = 1
			core.sound_play("netheraddons_chitter", { pos = pos, gain = 0.9, pitch = 1.4, max_hear_distance = 12 }, true)
			if self.meal then
				-- il prend un seul objet du tas, et s'en va digérer
				local entity = self.meal:get_luaentity()
				local stack = ItemStack(entity.itemstring)
				stack:take_item()
				if stack:is_empty() then self.meal:remove() else entity:set_item(stack) end
				self.full, self.meal = FULL, nil
				return false
			end
			local player = self.victim
			kit.hurt(self, player, 1)
			local stack = player:get_wielded_item()
			if is_metal(stack:get_name()) and core.registered_tools[stack:get_name()] then
				stack:add_wear(WEAR)
				player:set_wielded_item(stack)
			end
			return false
		end,
	}, { biome = "mechanical", chance = 6000, count = 4, egg = "netheraddons_iron_filings.png" })
end
