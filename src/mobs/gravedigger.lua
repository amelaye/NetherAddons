-- FOSSOYEUR DOUX. Il enterre ce qui traîne, parce que rien ne devrait traîner. Il ne se bat que si l'on pille devant
-- lui.
-- La question : « à qui est cet os ? » Creuser un de ses tas, en revanche, ne le fâche pas : il a tout gardé.
local OLD_ENOUGH, SEARCH, SIGHT = 12, 10, 14 -- secondes au sol avant d'être enterré ; rayons
local PATIENCE = 20 -- secondes pendant lesquelles il se souvient d'un premier os volé

return function(kit)
	local S = kit.S
	local NAME = "netheraddons:gravedigger"
	local PLUNDER = { ["netheraddons:petrified_bone"] = true, ["netheraddons:marrow_glow"] = true,
		["default:chest"] = true }

	local function bury(self, pos)
		local spot = core.find_node_near(vector.round(pos), 1, { "air" }, true)
		if not spot then return end
		while core.get_node(vector.offset(spot, 0, -1, 0)).name == "air" do
			spot = vector.offset(spot, 0, -1, 0)
			if pos.y - spot.y > 4 then return end
		end
		if core.is_protected(spot, "") then return end
		-- seulement ce qui traîne vraiment, à sa hauteur, et jamais chez quelqu'un
		local lost = {}
		for _, obj in ipairs(core.get_objects_inside_radius(pos, 2.5)) do
			local entity = obj:get_luaentity()
			if entity and entity.name == "__builtin:item" and (entity.age or 0) > OLD_ENOUGH
				and math.abs(obj:get_pos().y - pos.y) < 1.2 and not core.is_protected(obj:get_pos(), "") then
				lost[#lost + 1] = obj
			end
		end
		if #lost == 0 then return end
		local mound = core.find_node_near(spot, 2, { "netheraddons:burial_mound" })
		if not mound or core.is_protected(mound, "") then
			core.set_node(spot, { name = "netheraddons:burial_mound" })
			mound = spot
		end
		local inv = core.get_meta(mound):get_inventory()
		for _, obj in ipairs(lost) do
			local rest, at = inv:add_item("main", ItemStack(obj:get_luaentity().itemstring)), obj:get_pos()
			obj:remove()
			-- le tas est plein : ce qui dépasse reste au sol, ni plus ni moins
			if not rest:is_empty() then core.add_item(at, rest) end
		end
		core.sound_play("netheraddons_shovel", { pos = pos, gain = 0.8, max_hear_distance = 16 }, true)
		self.done = 6
	end

	kit.register("gravedigger", S("Fossoyeur doux"), {
		type = "npc", passive = false, hp_min = 60, hp_max = 60, armor = 80, damage = 8, attack_type = "dogfight",
			reach = 3.2,
		attack_players = false, attack_monsters = false, attack_animals = false, view_range = SIGHT, attack_patience = 15,
		walk_velocity = 0.9, run_velocity = 2.7, walk_chance = 35, stand_chance = 50, jump_height = 5, stepheight = 1.1,
		fear_height = 5, water_damage = 0, fall_damage = false,
		collisionbox = { -0.45, 0, -0.45, 0.45, 2.9, 0.45 }, selectionbox = { -0.6, 0, -0.5, 0.6, 3.1, 0.6 },
		mesh = "netheraddons_gravedigger.b3d", textures = { { "netheraddons_gravedigger.png" } },
		sounds = { distance = 16, war_cry = "netheraddons_growl", damage = "netheraddons_growl" },
		animation = { stand_start = 1, stand_end = 51, stand_speed = 14, walk_start = 52, walk_end = 84, walk_speed = 24,
			run_start = 52, run_end = 84, run_speed = 42, punch_start = 126, punch_end = 156, punch_speed = 34,
				punch_loop = false,
			shoot_start = 85, shoot_end = 125, shoot_speed = 30 },
		drops = { { name = "netheraddons:bone_shovel", chance = 6, min = 1, max = 1 },
			{ name = "netheraddons:petrified_bone", chance = 1, min = 1, max = 3 } },
		on_rightclick = function(self, player) mobs:capture_mob(self, player, 0, 0, 40, false, nil) end,
		do_custom = function(self, dtime)
			if self.state == "attack" then self.goal = nil return end
			self.done = math.max(0, (self.done or 0) - dtime)
			if self.digging then
				self.digging = self.digging - dtime
				self:set_velocity(0)
				if self.digging <= 0 then
					self.digging = nil
					bury(self, self.goal or self.object:get_pos())
					self.goal = nil
					self:set_animation("stand", true)
				end
				return false
			end
			if self.goal then
				local pos = self.object:get_pos()
				self.walk_time = (self.walk_time or 0) + dtime
				if self.walk_time > 12 then self.goal, self.walk_time = nil, nil return end
				local flat = vector.new(self.goal.x - pos.x, 0, self.goal.z - pos.z)
				if vector.length(flat) > 1.8 then
					self:yaw_to_pos(self.goal)
					self:set_velocity(1.4)
					self:set_animation("walk")
				else
					self.walk_time, self.digging = nil, 1.4
					self:set_animation("shoot", true)
				end
				return false
			end
			self.search = (self.search or 0) + dtime
			if self.search < 1.5 or self.done > 0 then return end
			self.search = 0
			for _, obj in ipairs(core.get_objects_inside_radius(self.object:get_pos(), SEARCH)) do
				local entity = obj:get_luaentity()
				if entity and entity.name == "__builtin:item" and (entity.age or 0) > OLD_ENOUGH
					and math.abs(obj:get_pos().y - self.object:get_pos().y) < 2 and not core.is_protected(obj:get_pos(), "") then
					self.goal = obj:get_pos()
					return
				end
			end
		end,
	}, { biome = "titans", chance = 14000, count = 1, egg = "netheraddons_funeral_moss.png" })

	-- Piller devant lui : la première fois il gronde, la seconde il lève sa pelle
	local warned = {}
	local function plunder(pos, player)
		if not player or not player:is_player() then return end
		for _, obj in ipairs(core.get_objects_inside_radius(pos, SIGHT)) do
			local entity = obj:get_luaentity()
			if entity and entity.name == NAME and entity.state ~= "attack"
				and entity:line_of_sight(vector.offset(obj:get_pos(), 0, 2.6, 0), vector.offset(player:get_pos(), 0, 1.4, 0)) then
				local name, now = player:get_player_name(), core.get_us_time() / 1000000
				entity:yaw_to_pos(player:get_pos())
				if now - (warned[name] or -99) < PATIENCE then
					entity:do_attack(player, true)
				else
					warned[name] = now
					core.sound_play("netheraddons_growl", { pos = obj:get_pos(), gain = 1, max_hear_distance = 24 }, true)
					core.chat_send_player(name, S("Le Fossoyeur s'est redressé. Il vous regarde. Il vaudrait mieux reposer cela."))
				end
				return
			end
		end
	end
	core.register_on_dignode(function(pos, node, player) if PLUNDER[node.name] then plunder(pos, player) end end)
	core.register_on_leaveplayer(function(player) warned[player:get_player_name()] = nil end)
	kit.plunder = plunder
end
