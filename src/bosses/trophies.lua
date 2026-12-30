-- Trophées de boss : ils changent la façon de jouer, pas les dégâts.
-- Aucun n'agit sur un autre joueur quand le PvP est coupé, ni sur les blocs.
return function(S)
	-- FIOLE DE VITRIOL (Dame Vitriol) : lance une flaque. Debout, elle propulse ; accroupi, elle englue.
	local COOLDOWN, TIME, RADIUS = 8, 10, 2
	local ready = {}

	local function touches(obj, thrower)
		if not obj:is_player() then
			local entity = obj:get_luaentity()
			return entity and entity._cmi_is_mob and not entity.fight_key and not entity.asleep
		end
		return obj:get_player_name() == thrower or core.settings:get_bool("enable_pvp") ~= false
	end

	core.register_entity("netheraddons:vitriol_field", {
		initial_properties = { visual = "sprite", textures = { "blank.png" }, physical = false, pointable = false,
			static_save = false },
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			self.beat = (self.beat or 0) + dtime
			if self.life > TIME then return self.object:remove() end
			if self.beat < 0.2 then return end
			self.beat = 0
			local pos = self.object:get_pos()
			for _, obj in ipairs(core.get_objects_inside_radius(pos, RADIUS + 0.5)) do
				local p = obj:get_pos()
				if p and math.abs(p.y - pos.y) < 1.5 and touches(obj, self.thrower) then
					local v = obj:get_velocity() or vector.zero()
					if self.sticky then
						if obj:is_player() then obj:add_velocity({ x = -v.x * 0.5, y = 0, z = -v.z * 0.5 })
						else obj:set_velocity({ x = v.x * 0.15, y = v.y, z = v.z * 0.15 }) end
					elseif v.y < 3 then
						if obj:is_player() then netheraddons.geysers.toss(obj, 6)
						else obj:set_velocity({ x = v.x, y = 11, z = v.z }) end
						core.sound_play("netheraddons_plop", { pos = pos, gain = 0.7, pitch = 1.4, max_hear_distance = 16 }, true)
					end
				end
			end
		end })

	core.register_entity("netheraddons:vitriol_flask", {
		initial_properties = { visual = "sprite", visual_size = { x = 0.6, y = 0.6 },
			textures = { "netheraddons_vitriol_vial.png" },
			physical = true, collide_with_objects = false, collisionbox = { -0.15, -0.15, -0.15, 0.15, 0.15, 0.15 },
			pointable = false, static_save = false },
		on_step = function(self, dtime, moveresult)
			self.life = (self.life or 0) + dtime
			if not (moveresult and moveresult.collides or self.life > 5) then return end
			local pos = self.object:get_pos()
			self.object:remove()
			local obj = core.add_entity(pos, "netheraddons:vitriol_field")
			if not obj then return end
			local field = obj:get_luaentity()
			field.thrower, field.sticky = self.thrower, self.sticky
			core.sound_play("default_break_glass", { pos = pos, gain = 0.6, max_hear_distance = 20 }, true)
			core.add_particlespawner({ amount = 260, time = TIME, glow = 8, minpos = vector.offset(pos, -RADIUS, 0, -RADIUS),
				maxpos = vector.offset(pos, RADIUS, 0.1, RADIUS), minvel = { x = 0, y = self.sticky and 0 or 1.5, z = 0 },
				maxvel = { x = 0, y = self.sticky and 0.2 or 3, z = 0 }, minexptime = 0.5, maxexptime = 1, minsize = 2, maxsize = 4,
				texture = self.sticky and "netheraddons_smoke.png" or "netheraddons_bubble.png" })
		end })

	core.register_tool("netheraddons:vitriol_vial", {
		description = S("Fiole de Vitriol") .. "\n" .. S("Lance une flaque qui propulse ; accroupi, une flaque qui englue"),
		inventory_image = "netheraddons_vitriol_vial.png", stack_max = 1, range = 0,
		on_use = function(itemstack, player)
			local name, now = player:get_player_name(), core.get_us_time() / 1000000
			if (ready[name] or 0) > now then
				core.chat_send_player(name, S("La fiole se remplit encore : @1 s.", math.ceil(ready[name] - now)))
				return itemstack
			end
			local pos, dir = player:get_pos(), player:get_look_dir()
			pos.y = pos.y + (player:get_properties().eye_height or 1.5)
			local obj = core.add_entity(vector.add(pos, dir), "netheraddons:vitriol_flask")
			if not obj then return itemstack end
			ready[name] = now + COOLDOWN
			local flask = obj:get_luaentity()
			flask.thrower, flask.sticky = name, player:get_player_control().sneak
			obj:set_velocity(vector.add(vector.multiply(dir, 14), { x = 0, y = 2, z = 0 }))
			obj:set_acceleration({ x = 0, y = -9.81, z = 0 })
			return itemstack
		end })
	core.register_on_leaveplayer(function(player) ready[player:get_player_name()] = nil end)

	-- Recharge commune aux deux trophées de L'Inachevé
	local function waits(player, tool, seconds)
		local key, now = player:get_player_name() .. tool, core.get_us_time() / 1000000
		if (ready[key] or 0) > now then
			core.chat_send_player(player:get_player_name(), S("Encore @1 s.", math.ceil(ready[key] - now)))
			return true
		end
		ready[key] = now + seconds
		return false
	end

	-- POING INACHEVÉ (vaincu) : un coup au sol qui repousse tout à cinq blocs
	core.register_tool("netheraddons:unfinished_fist", {
		description = S("Poing inachevé") .. "\n" .. S("Frappe le sol : repousse tout à cinq blocs"),
		inventory_image = "netheraddons_unfinished_fist.png", range = 0,
		on_use = function(stack, player)
			if waits(player, "fist", 6) then return stack end
			local pos, name = player:get_pos(), player:get_player_name()
			core.sound_play("netheraddons_seal", { pos = pos, gain = 1, pitch = 1.1, max_hear_distance = 32 }, true)
			core.add_particlespawner({ amount = 90, time = 0.15, minpos = vector.offset(pos, -1, 0, -1),
				maxpos = vector.offset(pos, 1, 0.3, 1), minvel = { x = -8, y = 0, z = -8 }, maxvel = { x = 8, y = 3, z = 8 },
				minexptime = 0.3, maxexptime = 0.7, minsize = 2, maxsize = 6, texture = "netheraddons_smoke.png" })
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 5)) do
				if obj ~= player and touches(obj, name) then
					local out = vector.direction(pos, obj:get_pos())
					local push = { x = out.x * 13, y = 6, z = out.z * 13 }
					if obj:is_player() then obj:add_velocity(push) else
						obj:set_velocity(push)
						local entity = obj:get_luaentity()
						if entity then entity.pause_timer = 0.7 end
					end
				end
			end
			return stack
		end })

	-- MAIN TENDUE (apaisé) : huit secondes d'un pont d'os, douze blocs devant soi
	local BRIDGE = "netheraddons:ghost_bone"
	core.register_node(BRIDGE, { description = S("Pont d'os"), tiles = { { name = "netheraddons_bone_polished.png" } },
		paramtype = "light", light_source = 6, diggable = false, drop = "", is_ground_content = false,
		groups = { not_in_creative_inventory = 1 }, on_construct = function(pos) core.get_node_timer(pos):start(8) end,
		on_timer = function(pos) core.remove_node(pos) end })
	core.register_lbm({ name = "netheraddons:lost_bridges", label = "Ponts d'os oubliés", nodenames = { BRIDGE },
		run_at_every_load = true, action = function(pos)
			if not core.get_node_timer(pos):is_started() then core.get_node_timer(pos):start(1) end
		end })
	core.register_tool("netheraddons:open_hand", {
		description = S("Main tendue") .. "\n" .. S("Un pont d'os de douze blocs, pendant huit secondes"),
		inventory_image = "netheraddons_open_hand.png", range = 0,
		on_use = function(stack, player)
			if waits(player, "hand", 12) then return stack end
			local pos, yaw, name = player:get_pos(), player:get_look_horizontal(), player:get_player_name()
			local dx, dz = -math.sin(yaw), math.cos(yaw)
			local y = math.floor(pos.y - 0.4)
			for i = 0, 12 do
				core.after(i * 0.06, function()
					local cells = {}
					for side = -1, 1 do
						local p = vector.round(vector.new(pos.x + dx * i - dz * side * 0.9, y, pos.z + dz * i + dx * side * 0.9))
						if core.get_node(p).name == "air" and not core.is_protected(p, name) then cells[#cells + 1] = p end
					end
					core.bulk_set_node(cells, { name = BRIDGE })
					for _, p in ipairs(cells) do core.get_node_timer(p):start(8) end
				end)
			end
			core.sound_play("netheraddons_bone_note", { pos = pos, gain = 1, pitch = 0.7, max_hear_distance = 24 }, true)
			return stack
		end })

	-- CANNE DU VERRIER (Le Souffleur) : un double de verre qui attire les créatures six secondes
	core.register_entity("netheraddons:lure", {
		initial_properties = { visual = "mesh", mesh = "character.b3d", textures = { "blank.png" }, physical = true,
			collide_with_objects = false, collisionbox = { -0.3, 0, -0.3, 0.3, 1.7, 0.3 }, static_save = false,
				use_texture_alpha = true,
			glow = 6 },
		-- mobs_redo n'attaque que ce qui ressemble à une de ses créatures
		_cmi_is_mob = true, type = "npc", health = 1000,
		on_activate = function(self) self.object:set_acceleration({ x = 0, y = -9.81, z = 0 }) end,
		on_punch = function() return true end,
		on_step = function(self, dtime)
			self.life = (self.life or 0) + dtime
			if self.life < 6 then return end
			core.sound_play("default_break_glass", { pos = self.object:get_pos(), gain = 0.7, max_hear_distance = 20 }, true)
			for _, obj in ipairs(core.get_objects_inside_radius(self.object:get_pos(), 16)) do
				local entity = obj:get_luaentity()
				if entity and entity.attack == self.object and entity.stop_attack then entity:stop_attack() end
			end
			self.object:remove()
		end })
	core.register_tool("netheraddons:glassmaker_cane", {
		description = S("Canne du verrier") .. "\n"
			.. S("Souffle un double de verre : les créatures s'y trompent six secondes"),
		inventory_image = "netheraddons_glassmaker_cane.png", range = 0,
		on_use = function(stack, player)
			if waits(player, "cane", 18) then return stack end
			local pos, dir = player:get_pos(), player:get_look_dir()
			local obj = core.add_entity(vector.offset(pos, dir.x * 1.5, 0.1, dir.z * 1.5), "netheraddons:lure")
			if not obj then return stack end
			local p, skins = player:get_properties(), {}
			for i, t in ipairs(p.textures) do skins[i] = "(" .. t .. ")^[colorize:#B8A4F4:150^[opacity:190" end
			obj:set_properties({ mesh = p.mesh, textures = skins, visual_size = p.visual_size })
			obj:set_yaw(player:get_look_horizontal())
			obj:set_animation({ x = 0, y = 79 }, 30)
			for _, other in ipairs(core.get_objects_inside_radius(pos, 16)) do
				local entity = other:get_luaentity()
				if entity and entity._cmi_is_mob and entity.type == "monster" and entity.do_attack and not entity.passive
					and not entity.fight_key then
					entity:do_attack(obj, true)
				end
			end
			core.sound_play("netheraddons_glass_open", { pos = pos, gain = 0.8, pitch = 1.3, max_hear_distance = 24 }, true)
			return stack
		end })

	-- SIFFLET DE ZÉRO (vaincu) : tout s'arrête trois secondes
	core.register_tool("netheraddons:foreman_whistle", {
		description = S("Sifflet de Zéro") .. "\n" .. S("Fige les créatures à douze blocs, pendant trois secondes"),
		inventory_image = "netheraddons_foreman_whistle.png", range = 0,
		on_use = function(stack, player)
			if waits(player, "whistle", 60) then return stack end
			local pos, name = player:get_pos(), player:get_player_name()
			core.sound_play("netheraddons_whistle", { pos = pos, gain = 1, max_hear_distance = 32 }, true)
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 12)) do
				if not obj:is_player() and touches(obj, name) then
					local entity, p = obj:get_luaentity(), obj:get_pos()
					entity.pause_timer = 3
					obj:set_velocity(vector.zero())
					core.add_particlespawner({ amount = 24, time = 3, glow = 12, minpos = vector.offset(p, -0.6, 0, -0.6),
						maxpos = vector.offset(p, 0.6, 1.8, 0.6), minexptime = 0.4, maxexptime = 0.8, minsize = 1, maxsize = 2,
						texture = "netheraddons_spark.png" })
				end
			end
			return stack
		end })

	-- MONTRE DU DIMANCHE (parti en paix) : un clic retient l'instant, un second y ramène
	local REMEMBER, FAR = 20, 80
	local moments = {}
	core.register_tool("netheraddons:sunday_watch", {
		description = S("Montre du dimanche") .. "\n"
			.. S("Un clic retient l'endroit où vous êtes. Un second, dans les vingt secondes, vous y ramène"),
		inventory_image = "netheraddons_sunday_watch.png", range = 0,
		on_use = function(stack, player)
			local name, pos, now = player:get_player_name(), player:get_pos(), core.get_us_time() / 1000000
			local moment = moments[name]
			if not moment or now - moment.time > REMEMBER then
				if waits(player, "watch", 0) then return stack end
				moments[name] = { pos = pos, time = now }
				core.sound_play("netheraddons_tock", { pos = pos, gain = 1, pitch = 1.2, max_hear_distance = 10 }, true)
				core.add_particlespawner({ amount = 160, time = REMEMBER, glow = 14, playername = name,
					minpos = vector.offset(pos, -0.4, 0, -0.4), maxpos = vector.offset(pos, 0.4, 0.1, 0.4),
					minvel = { x = 0, y = 0.6, z = 0 }, maxvel = { x = 0, y = 1.6, z = 0 }, minexptime = 0.6, maxexptime = 1.2,
					minsize = 0.8, maxsize = 1.8, texture = "netheraddons_spark.png" })
				core.chat_send_player(name, S("La trotteuse s'arrête. Vingt secondes."))
				return stack
			end
			moments[name] = nil
			if player:get_attach() or vector.distance(pos, moment.pos) > FAR then
				core.chat_send_player(name, S("Trop loin : l'instant est perdu."))
				return stack
			end
			waits(player, "watch", 60)
			player:set_pos(moment.pos)
			player:add_velocity(vector.multiply(player:get_velocity(), -1)) -- on revient à l'arrêt
			for _, p in ipairs({ pos, moment.pos }) do
				core.sound_play("netheraddons_winding", { pos = p, gain = 0.8, pitch = 1.8, max_hear_distance = 20 }, true)
			end
			return stack
		end })
	core.register_on_leaveplayer(function(player) moments[player:get_player_name()] = nil end)

	-- Casquette du contremaître : un chapeau, et rien d'autre
	core.register_craftitem("netheraddons:foreman_cap", { description = S("Casquette du contremaître"),
		inventory_image = "netheraddons_foreman_cap.png", stack_max = 1 })
end
