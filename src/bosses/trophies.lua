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
end
