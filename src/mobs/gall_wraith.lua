-- FIELLEUX. Une nuée de gaz qui vous suit de loin et prend votre silhouette, vos habits, votre démarche.
-- La question : « pourquoi m'arrêter ? » Tant qu'on marche, il garde ses distances. Qui s'arrête est enveloppé.
local SIGHT, KEEP = 18, 6
local STILL = 4 -- secondes d'immobilité avant qu'il n'approche
local TOUCH, DAMAGE = 1.4, 2
local BLAST, BLAST_REACH = 4, 3

return function(kit)
	local S = kit.S
	local NAME, OWN_MESH = "netheraddons:gall_wraith", "netheraddons_gall_wraith.b3d"
	local TINT = "^[colorize:#C8BC40:185^[opacity:140"

	-- Prendre l'apparence d'un joueur : son modèle et toutes ses couches (peau, armure), teintes en jaune
	local function mimic(self, player)
		local p = player and player:get_properties()
		if p and p.visual == "mesh" then
			local textures = {}
			for i, t in ipairs(p.textures) do textures[i] = "(" .. t .. ")" .. TINT end
			self.object:set_properties({ mesh = p.mesh, textures = textures, visual_size = p.visual_size })
			self.masked = player:get_player_name()
		else
			self.object:set_properties({ mesh = OWN_MESH, textures = { "netheraddons_gall_wraith.png" },
				visual_size = { x = 1, y = 1 } })
			self.masked = nil
			self.object:set_animation({ x = 1, y = 51 }, 20, 0, true)
		end
	end

	local function vanish(self, pos)
		core.add_particlespawner({ amount = 60, time = 0.2, minpos = vector.offset(pos, -0.4, 0, -0.4),
			maxpos = vector.offset(pos, 0.4, 1.8, 0.4), minvel = { x = -2, y = 0, z = -2 }, maxvel = { x = 2, y = 3, z = 2 },
			minexptime = 0.6, maxexptime = 1.4, minsize = 4, maxsize = 9, texture = "netheraddons_smoke.png" })
		mobs:remove(self, true)
	end

	local function burst(self, pos)
		mobs:remove(self, true)
		kit.gas.burst_effect(pos, 2)
		kit.gas.hurt_around(pos, BLAST_REACH, BLAST, "gas")
	end

	local function flame_near(player, pos, distance)
		local item = player:get_wielded_item():get_name()
		if distance < 3 and (core.get_item_group(item, "torch") > 0 or item == "fire:flint_and_steel") then return true end
		return core.find_node_near(pos, 2, { "group:torch", "fire:basic_flame", "fire:permanent_flame" }) ~= nil
	end

	local function haunt(self, dtime)
		local pos = self.object:get_pos()
		self.think = (self.think or 0) + dtime
		if self.think >= 0.25 then
			local elapsed = self.think
			self.think = 0
			local prey, distance = kit.nearest_player(self, SIGHT)
			self.prey = prey and prey:get_player_name()
			if not prey then
				if self.masked then mimic(self) end
				self.watched = 0
				self.object:set_velocity({ x = math.random() - 0.5, y = 0, z = math.random() - 0.5 })
				return
			end
			if flame_near(prey, pos, distance) then return burst(self, pos) end
			self.watched = (self.watched or 0) + elapsed
			if self.watched > 2 and self.masked ~= self.prey then
				mimic(self, prey)
				core.sound_play("netheraddons_whisper", { pos = pos, gain = 0.8, max_hear_distance = 20 }, true)
			end
			local moving = kit.speed(prey) > 0.6
			self.still = moving and 0 or (self.still or 0) + elapsed
			-- même démarche, même regard
			if self.masked then
				local range, speed, blend, loop = prey:get_animation()
				self.object:set_animation(range, speed, blend, loop)
				self.object:set_yaw(prey:get_look_horizontal())
			else
				self:yaw_to_pos(prey:get_pos())
			end
			local target, near = prey:get_pos(), self.still > STILL and 0.3 or KEEP
			local gap = distance - near
			local dir = vector.direction(pos, target)
			local pace = math.abs(gap) < 0.4 and 0 or gap > 0 and math.min(3.4, gap * 1.5) or math.max(-2.6, gap)
			local rise = math.max(-2, math.min(2, (target.y - pos.y) * 1.5))
			self.object:set_velocity({ x = dir.x * pace, y = rise, z = dir.z * pace })
			self.touch = distance < TOUCH and (self.touch or 0) + elapsed or 0
			if self.touch >= 1 then
				self.touch = 0
				core.sound_play("netheraddons_hiss", { pos = pos, gain = 0.5, max_hear_distance = 10 }, true)
				kit.hurt(self, prey, DAMAGE)
			end
		end
	end

	kit.register("gall_wraith", S("Fielleux"), {
		type = "monster", passive = false, hp_min = 12, hp_max = 12, armor = 100, damage = DAMAGE, fly = true,
		fly_in = { "air", "netheraddons:sulfur_gas", "netheraddons:amber_grass", "netheraddons:hollow_reed",
			"netheraddons:acid_source" },
		attack_players = false, attack_animals = false, attack_npcs = false, view_range = SIGHT,
		collisionbox = { -0.3, 0, -0.3, 0.3, 1.8, 0.3 }, use_texture_alpha = true,
		mesh = OWN_MESH, textures = { { "netheraddons_gall_wraith.png" } }, glow = 3,
		walk_velocity = 1, run_velocity = 3, fall_speed = 0, water_damage = 0, node_damage = false, suffocation = 0,
		sounds = { distance = 16, damage = "netheraddons_whisper", death = "netheraddons_hiss" },
		animation = { stand_start = 1, stand_end = 51, stand_speed = 20, walk_start = 1, walk_end = 51, walk_speed = 20,
			fly_start = 1, fly_end = 51, fly_speed = 20, punch_start = 52, punch_end = 82, punch_speed = 24 },
		drops = { { name = "netheraddons:gas_vial", chance = 1, min = 1, max = 1 } },
		after_activate = function(self)
			self.object:set_properties({ collide_with_objects = false })
			self.masked, self.watched, self.still = nil, 0, 0
		end,
		do_custom = function(self, dtime)
			haunt(self, dtime)
			return false
		end,
	}, { chance = 11000, count = 1, egg = "netheraddons_sulfur_crust.png" })

	-- Un geyser le disperse, et il laisse derrière lui de quoi remplir une fiole
	kit.geysers.register_on_launch(function(obj)
		local entity = obj:get_luaentity()
		if not entity or entity.name ~= NAME then return end
		local pos = obj:get_pos()
		core.add_item(pos, "netheraddons:gas_vial")
		vanish(entity, pos)
	end)
end
