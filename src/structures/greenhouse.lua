-- LA SERRE AUTOMATIQUE. Un automate y arrose des fleurs de fer depuis mille ans. Elles sont toutes fausses. Sauf une.
return function(kit)
	local S = kit.S
	local abs, sqrt = math.abs, math.sqrt
	local M = { biome = "mechanical" }
	local W, L, H = 7, 10, 9 -- demi-largeur, demi-longueur, hauteur
	-- Sa ronde : le tour des plates-bandes, puis un long arrêt devant la vraie
	local ROUND = { { -3, -8 }, { -3, 8 }, { 0, 8 }, { 0, 3 }, { 3, 3 }, { 3, 8 }, { 3, -8 }, { 0, -8 }, { 0, -3 },
		{ -3, -3 } }
	M.ROUND = ROUND

	local function plant(name, title, light, def)
		def.description, def.drawtype, def.tiles = title, "plantlike", { { name = "netheraddons_" .. name .. ".png" } }
		def.inventory_image, def.wield_image = "netheraddons_" .. name .. ".png", "netheraddons_" .. name .. ".png"
		def.paramtype, def.sunlight_propagates, def.walkable, def.light_source = "light", true, false, light
		def.is_ground_content = false
		def.selection_box = { type = "fixed", fixed = { -0.3, -0.5, -0.3, 0.3, 0.35, 0.3 } }
		core.register_node("netheraddons:" .. name, def)
	end
	plant("iron_flower", S("Fleur de fer"), 4, { groups = { snappy = 3, attached_node = 1 }, sounds = kit.base.snd.metal })
	plant("last_flower", S("La dernière fleur"), 7, { groups = { snappy = 3, attached_node = 1, flower = 1, flora = 1 },
		sounds = kit.base.snd.leaves,
		-- la sienne ne se cueille pas ; une bouture plantée ailleurs, si
		can_dig = function(pos) return not kit.site_at(pos, "greenhouse") end,
		on_rightclick = function(pos, _, player)
			if player and kit.site_at(pos, "greenhouse") then
				core.chat_send_player(player:get_player_name(), S("Elle est vivante. Elle sent la pluie."))
			end
		end })
	core.register_craft({ output = "netheraddons:iron_flower 2", recipe = { { "netheraddons:iron_filings" },
		{ "netheraddons:rivets" } } })

	core.register_entity("netheraddons:gardener", { initial_properties = { visual = "mesh",
			mesh = "netheraddons_gardener.b3d", textures = { "netheraddons_gardener.png" }, physical = false,
			collisionbox = { -0.35, 0, -0.35, 0.35, 2.2, 0.35 }, static_save = false, backface_culling = false, glow = 3 },
		on_punch = function() return true end, -- on ne frappe pas un jardinier
		on_rightclick = function(self, player)
			local site = self.site
			if not site then return end
			local name, stack = player:get_player_name(), player:get_wielded_item()
			local item = stack:get_name()
			local alive = core.get_item_group(item, "flower") > 0 or core.get_item_group(item, "sapling") > 0
			if item == "netheraddons:last_flower" then
				core.chat_send_player(name, S("Il la regarde longtemps, puis referme vos doigts dessus."))
			elseif not alive then
				core.chat_send_player(name,
					S("Il arrose. Il ne s'arrêtera que pour quelque chose de vivant : une fleur, une pousse."))
			else
				local meta = player:get_meta()
				if meta:get_string("netheraddons:cutting") == site.key then
					core.chat_send_player(name, S("Il hoche la tête. Il se souvient de vous."))
					return
				end
				stack:take_item()
				player:set_wielded_item(stack)
				meta:set_string("netheraddons:cutting", site.key)
				local rest = player:get_inventory():add_item("main", "netheraddons:last_flower")
				if not rest:is_empty() then core.add_item(player:get_pos(), rest) end
				player:get_inventory():add_item("main", "netheraddons:iron_flower 5")
				self.object:set_animation({ x = 87, y = 137 }, 30, 0.2, false)
				self.rest = 5
				core.sound_play("netheraddons_small_bell", { pos = self.object:get_pos(), gain = 0.7,
					max_hear_distance = 20 }, true)
				core.chat_send_player(name,
					S("Il pose son arrosoir. En échange, il vous tend une bouture de la seule vraie fleur."))
				if netheraddons.on_discovery then netheraddons.on_discovery("last_flower", self.object:get_pos()) end
			end
		end,
		on_step = function(self, dtime)
			if not self.site then
				self.idle = (self.idle or 0) + dtime
				if self.idle > 1 then self.object:remove() end
				return
			end
			if (self.rest or 0) > 0 then
				self.rest = self.rest - dtime
				self.object:set_velocity(vector.zero())
				if self.rest <= 0 then self.step, self.walking = self.step % #ROUND + 1, nil end
				return
			end
			local goal = kit.world(self.site, ROUND[self.step][1], 0.5, ROUND[self.step][2])
			local pos = self.object:get_pos()
			local dx, dz = goal.x - pos.x, goal.z - pos.z
			local d = sqrt(dx * dx + dz * dz)
			if d < 0.25 then
				-- il arrose ; plus longtemps devant la vraie
				local alive = ROUND[self.step][1] == 0 and abs(ROUND[self.step][2]) == 3
				local look = alive and kit.world(self.site, 0, 0.5, 0) or kit.world(self.site, ROUND[self.step][1] < 0 and -5 or 5,
					0.5, ROUND[self.step][2])
				self.object:set_yaw(math.atan2(-(look.x - pos.x), look.z - pos.z))
				self.rest = alive and 7 or 3
				self.object:set_velocity(vector.zero())
				self.object:set_animation({ x = 1, y = 61 }, 24, 0.2, true)
				local yaw = self.object:get_yaw()
				local at = vector.offset(pos, -math.sin(yaw) * 0.9, 0.9, math.cos(yaw) * 0.9)
				core.add_particlespawner({ amount = 26, time = self.rest - 0.5, minpos = vector.offset(at, -0.2, 0, -0.2),
					maxpos = vector.offset(at, 0.2, 0.1, 0.2), minvel = { x = -0.3, y = -1, z = -0.3 },
					maxvel = { x = 0.3, y = 0, z = 0.3 }, minacc = { x = 0, y = -7, z = 0 }, maxacc = { x = 0, y = -7, z = 0 },
					minexptime = 0.3, maxexptime = 0.5, minsize = 0.6, maxsize = 1.3,
					texture = "netheraddons_steam.png^[colorize:#7FC4FF:160" })
				return
			end
			if not self.walking then
				self.walking = true
				self.object:set_animation({ x = 62, y = 86 }, 22, 0.2, true)
			end
			self.object:set_velocity({ x = dx / d * 1.3, y = 0, z = dz / d * 1.3 })
			self.object:set_yaw(math.atan2(-dx, dz))
		end })
	kit.upkeep("greenhouse", 48, function(site, pieces)
		kit.ensure(pieces, "gardener", "netheraddons:gardener", kit.world(site, ROUND[1][1], 0.5, ROUND[1][2]), function(obj)
			local entity = obj:get_luaentity()
			entity.site, entity.step = site, 1
		end)
	end)

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 11, tall = 14, drop = 6, rise = 5, below = 7 })
	end
	function M.build(p)
		p:draw(-W - 3, -7, -L - 3, W + 3, 0, L + 4, function(x, y, z)
			local d = math.max(abs(x) - W, abs(z) - L)
			if d <= 2 + (y < -2 and 1 or 0) then
				return y < 0 and "slag_rock" or d <= 1 and "clock_floor" or "cog_gravel"
			end
		end)
		-- une nef de verre sur des arceaux de laiton
		local function roof(x) return H * sqrt(math.max(0, 1 - (x / (W + 1.2)) ^ 2)) end
		p:draw(-W - 1, 1, -L - 1, W + 1, H + 1, L + 1, function(x, y, z)
			local top = roof(x)
			if y > top + 0.6 or abs(x) > W + 1 then return end
			local skin = y > top - 0.9 or abs(x) >= W + 1 or y > roof(abs(x) + 1)
			local tip = abs(z) == L + 1
			if not skin and not tip then return "air" end
			if tip and abs(x) < 2 and y < 4 and z > 0 then return "air" end
			if z % 5 == 0 or y == 1 or tip and (skin or x == 0 or y == 4) then return "brass_trim" end
			return "tube_glass"
		end)
		for z = -L, L, 5 do p:set(0, H + 1, z, "brass_trim") end
		-- plates-bandes : des rangs de fer
		for _, x0 in ipairs({ -5, 5 }) do for z = -L + 1, L - 1 do if z % 5 ~= 0 then
			for x = x0 - 1, x0 + 1 do
				if abs(x) <= 6 then
					p:set(x, 0, z, "garden_soil")
					if p:dice(x, 4, z) < 0.86 then p:set(x, 1, z, "iron_flower") end
				end
			end
		end end end
		-- au centre, sur un socle, la seule qui boive l'eau
		for x = -1, 1 do for z = -1, 1 do p:set(x, 0, z, "brass_trim") end end
		p:set(0, 1, 0, "garden_soil")
		p:set(0, 2, 0, "last_flower")
		for _, c in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do p:set(c[1], 1, c[2], "brass_rail") end
		for _, z in ipairs({ -7, 0, 7 }) do
			p:set(0, H - 1, z, "chain_link")
			p:set(0, H - 2, z, "bulb_on")
		end
		for _, c in ipairs({ { -W, -L }, { W, -L } }) do
			for y = 1, 4 do p:set(c[1], y, c[2], "verdigris_plate") end
			p:set(c[1], 3, c[2], "furnace_eye")
		end
		p:set(-2, 1, -L, "work_bench")
		p:set(-2, 2, -L, "flower_pot")
		p:set(-1, 1, -L, "flower_pot")
		p:chest(2, 1, -L, 2, { { "netheraddons:iron_flower", 3, 8 }, { "netheraddons:garden_soil", 4, 10 },
			{ "netheraddons:tube_glass", 6, 14 }, { "netheraddons:ancient_alloy", 1, 5 }, { "default:apple", 2, 8 },
			{ "netheraddons:ancient_component", 1, 1, 0.5 }, { "farming:seed_wheat", 3, 9, 0.8 } })
	end
	M.views = { outside = { orbit = { 0, 5, 0 }, from = { 0.8, 1 }, reach = { 18, 21, 25 }, up = { 3, 6 } },
		inside = { eye = { 2.6, 3.4, 9 }, target = { -0.6, 1.4, -2 }, zoom = 1.2 } }
	function M.model_pieces() return { { "gardener", "gardener", -1.6, 0.5, 2.4, 1, 0, 20, math.pi * 0.8, 6 } } end
	return M
end
