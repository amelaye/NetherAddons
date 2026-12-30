-- L'HÔPITAL D'AUTOMATES. Un pavillon bas, et plantée dans son toit, une clé de remontoir haute comme une maison, comme
-- si le bâtiment lui-même en avait besoin. Trois Numéros 7 y attendent encore leur tour.
return function(kit)
	local S = kit.S
	local abs, sqrt, floor = math.abs, math.sqrt, math.floor
	local M = { biome = "mechanical" }
	local PART = "netheraddons:ancient_component"
	local BEDS = { { -5, -5 }, { 0, -5 }, { 5, -5 } }
	M.BEDS = BEDS
	local BACK = 1800 -- secondes avant qu'un lit guéri ne reçoive un autre patient

	local healed = {} -- [lieu .. lit] = heure de retour
	core.register_entity("netheraddons:broken_seven", { initial_properties = { visual = "mesh",
			mesh = "netheraddons_number_seven.b3d", textures = { "netheraddons_number_seven.png^[colorize:#1A1614:90" },
			physical = false, collisionbox = { -0.4, 0, -0.4, 0.4, 1.4, 0.4 }, static_save = false, backface_culling = false },
		on_activate = function(self) self.object:set_animation({ x = 159, y = 229 }, 12, 0, true) end,
		on_punch = function() return true end,
		on_step = function(self, dtime)
			if self.site then return end
			self.idle = (self.idle or 0) + dtime
			if self.idle > 1 then self.object:remove() end
		end,
		on_rightclick = function(self, player)
			local name, stack = player:get_player_name(), player:get_wielded_item()
			if stack:get_name() ~= PART or stack:get_count() < 2 then
				core.chat_send_player(name, S("Un numéro gravé, à demi effacé. Il lui manque deux composants, dans la nuque."))
				return
			end
			local pos = self.object:get_pos()
			local obj = core.add_entity(vector.offset(pos, 0, 0.1, 0), "netheraddons:number_seven")
			local entity = obj and obj:get_luaentity()
			if not entity then return end
			healed[self.site.key .. self.bed] = core.get_gametime() + BACK
			self.object:remove()
			entity:on_rightclick(player) -- il se répare comme les autres, et suit qui l'a relevé
		end })
	-- L'établi soigne un compagnon et lui rend cinq minutes, contre un composant
	core.register_node("netheraddons:repair_bench", { description = S("Établi de réparation") .. "\n"
			.. S("Un composant : votre Numéro 7 est réparé, et reste cinq minutes de plus"), paramtype2 = "facedir",
		tiles = { { name = "netheraddons_brass_plate.png" }, { name = "netheraddons_iron_frame.png" },
			{ name = "netheraddons_gauge.png" } }, paramtype = "light", light_source = 7, is_ground_content = false,
		groups = { cracky = 2 }, sounds = kit.base.snd.metal,
		on_rightclick = function(pos, _, player)
			if not player then return end
			local name, stack = player:get_player_name(), player:get_wielded_item()
			local friend
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 8)) do
				local entity = obj:get_luaentity()
				if entity and entity.name == "netheraddons:number_seven" and entity.helper == name then friend = entity end
			end
			if not friend then
				core.chat_send_player(name, S("Un établi pour automates. Il faudrait venir avec le vôtre."))
			elseif stack:get_name() ~= PART then
				core.chat_send_player(name, S("Votre Numéro 7 se penche sur l'établi. Un composant, et il repart."))
			else
				stack:take_item()
				player:set_wielded_item(stack)
				friend.health = friend.hp_max or 50
				friend.until_time = friend.until_time + 300
				core.sound_play("netheraddons_winding", { pos = pos, gain = 1, max_hear_distance = 20 }, true)
				core.chat_send_player(name, S("Remonté, huilé, resserré. Cinq minutes de plus."))
			end
		end })
	core.register_craft({ output = "netheraddons:repair_bench", recipe = { { "netheraddons:brass_plate", PART,
		"netheraddons:brass_plate" }, { "netheraddons:rivets", "netheraddons:work_bench", "netheraddons:rivets" } } })
	core.register_craft({ output = "netheraddons:work_bench", recipe = { { "netheraddons:iron_frame",
		"netheraddons:iron_frame", "netheraddons:iron_frame" }, { "default:steel_ingot", "", "default:steel_ingot" } } })

	kit.upkeep("hospital", 40, function(site, pieces)
		for i, b in ipairs(BEDS) do
			if core.get_gametime() > (healed[site.key .. i] or 0) then
				kit.ensure(pieces, "patient" .. i, "netheraddons:broken_seven", kit.world(site, b[1], 1.55, b[2]), function(obj)
					local entity = obj:get_luaentity()
					entity.site, entity.bed = site, i
					obj:set_yaw(kit.yaw_toward(site, 0, 1))
				end)
			end
		end
	end)

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 11, tall = 23, drop = 6, rise = 5, below = 7 })
	end
	function M.build(p)
		local W, D, H = 9, 7, 6
		p:draw(-W - 3, -7, -D - 3, W + 3, 0, D + 4, function(x, y, z)
			local d = math.max(abs(x) - W, abs(z) - D)
			if d <= 2 + (y < -2 and 1 or 0) then
				if y < 0 then return "slag_rock" end
				local check = (floor(x / 2) + floor(z / 2)) % 2 == 0 and "fair_canvas_cream" or "copper_scales"
				return d <= 0 and check or "cog_gravel"
			end
		end)
		p:draw(-W - 1, 1, -D - 1, W + 1, H + 4, D + 1, function(x, y, z)
			local ax, az = abs(x), abs(z)
			-- toit en berceau
			local top = H + 3.4 * sqrt(math.max(0, 1 - (z / (D + 1.4)) ^ 2)) - 0.4
			if y > top + 0.6 then return end
			if y > H - 1 and y > top - 0.9 then return x % 6 == 0 and "brass_trim" or "copper_scales" end
			if ax <= W and az <= D then return "air" end
			if ax == W + 1 and az == D + 1 then return "brass_plate" end
			if az == D + 1 then
				if z > 0 and ax < 2 and y < 4 then return "air" end
				if x % 6 == 0 or z > 0 and ax == 2 and y < 5 then return "brass_trim" end
				return y > 1 and y < 5 and ax % 6 ~= 1 and ax % 6 ~= 5 and "opal_glass" or y == 1 and "iron_frame"
					or "verdigris_plate"
			end
			return z % 5 == 0 and "brass_trim" or y > 1 and y < 5 and "opal_glass" or y == 1 and "iron_frame"
				or "verdigris_plate"
		end)
		-- la clé : un canon qui sort du toit, deux ailes ajourées
		for y = H + 1, H + 7 do for x = -1, 1 do for z = -1, 1 do
			if abs(x) + abs(z) < 2 then p:set(x, y, z, y % 3 == 0 and "brass_plate" or "brass_trim") end
		end end end
		for x = -8, 8 do for y = 0, 9 do
			for _, side in ipairs({ -1, 1 }) do
				local d = sqrt((x - side * 3.7) ^ 2 + (y - 4.5) ^ 2)
				if d < 4.4 and d > 2.2 then
					for z = 0, 1 do p:set(x, H + 7 + y, z, d > 3.5 and "brass_trim" or "brass_plate") end
				end
			end
		end end
		-- la salle : trois lits, un rideau, l'établi du docteur
		for _, b in ipairs(BEDS) do
			for z = b[2] - 1, b[2] + 1 do
				p:set(b[1], 1, z, "work_bench", 0)
				p:set(b[1] + 1, 1, z, "work_bench", 0)
			end
			p:set(b[1] - 1, 1, b[2] - 1, "brass_plate")
			p:set(b[1] - 1, 2, b[2] - 1, "brass_gauge", 2)
			p:set(b[1] + 2, 1, b[2] - 1, "brass_plate")
			p:set(b[1] + 2, 2, b[2] - 1, "desk_lamp")
		end
		p:set(-7, 1, 3, "repair_bench", 1)
		p:set(-7, 1, 4, "work_bench", 1)
		p:set(-7, 2, 4, "cog_wheel", 3)
		p:set(-6, 1, 3, "work_stool")
		for z = 2, 5 do p:set(8, 1, z, "locker", 1) p:set(8, 2, z, "locker", 1) end
		p:set(4, H + 1, 2, "chain_link") p:set(4, H, 2, "bulb_on")
		p:set(-4, H + 1, 2, "chain_link") p:set(-4, H, 2, "bulb_on")
		p:chest(7, 1, 6, 0, { { PART, 1, 3 }, { "netheraddons:rivets", 4, 12 }, { "netheraddons:ancient_alloy", 2, 6 },
			{ "netheraddons:cog_wheel", 2, 6 }, { "netheraddons:iron_filings", 4, 10 },
			{ "netheraddons:magnet_core", 1, 1, 0.3 }, { "default:mese_crystal", 1, 3, 0.4 } })
	end
	M.views = { outside = { orbit = { 0, 9, 0 }, from = { 0.5, 1 }, reach = { 22, 25, 29 }, up = { 0, 4 } },
		inside = { eye = { 6, 4, 5.5 }, target = { -2, 1.6, -4.5 }, zoom = 1.25 } }
	function M.model_pieces()
		local list = {}
		for i, b in ipairs(BEDS) do
			list[i] = { "number_seven", "number_seven", b[1], 1.55, b[2], 1, 0, 170 + i * 10, 0, 4 }
		end
		return list
	end
	return M
end
