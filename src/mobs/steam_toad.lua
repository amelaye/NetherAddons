-- CRAPEYSER. Il gonfle, puis souffle. Devant lui, on cuit ; derrière ou dessus, on s'envole comme sur un geyser.
-- La question : « de quel côté me placer ? »
local SWELL = 1.25 -- secondes entre le premier gonflement et le souffle
local REST = 4
local REACH, FRONT = 3.4, 0.35

return function(kit)
	local S = kit.S

	local function swell(self)
		if self.swelling or (self.rest or 0) > 0 then return false end
		self.swelling = SWELL
		self:set_velocity(0)
		self:set_animation("shoot", true)
		core.sound_play("netheraddons_inflate", { pos = self.object:get_pos(), gain = 1, max_hear_distance = 20 }, true)
		return true
	end

	local function blow(self)
		local pos, yaw = self.object:get_pos(), self.object:get_yaw()
		local ahead = vector.new(-math.sin(yaw), 0, math.cos(yaw))
		self.swelling, self.rest = nil, REST
		core.sound_play("netheraddons_geyser_jet", { pos = pos, gain = 0.8, pitch = 1.3, max_hear_distance = 28 }, true)
		for _, jet in ipairs({ vector.new(0, 9, 0), vector.add(vector.multiply(ahead, 7), vector.new(0, 1.5, 0)) }) do
			core.add_particlespawner({ amount = 70, time = 0.5, glow = 4, minpos = vector.offset(pos, -0.3, 0.8, -0.3),
				maxpos = vector.offset(pos, 0.3, 1.1, 0.3), minvel = vector.offset(jet, -1, -1, -1),
				maxvel = vector.offset(jet, 1, 1, 1), minexptime = 0.4, maxexptime = 0.9, minsize = 3, maxsize = 8,
				texture = "netheraddons_steam.png" })
		end
		for _, obj in ipairs(core.get_objects_inside_radius(pos, REACH)) do
			if obj ~= self.object and obj:is_player() and obj:get_hp() > 0 then
				local p = obj:get_pos()
				-- on est « devant » seulement au sol : juché sur son dos, on ne craint rien
				if kit.facing(self, p) > FRONT and p.y < pos.y + 0.7 then
					kit.hurt(self, obj, self.damage)
					obj:add_velocity(vector.add(vector.multiply(ahead, 7), vector.new(0, 4, 0)))
				else
					kit.geysers.toss(obj, 12)
				end
			end
		end
	end

	kit.register("steam_toad", S("Crapeyser"), {
		type = "monster", passive = false, hp_min = 24, hp_max = 24, armor = 100, damage = 4,
		attack_type = "dogfight", reach = 2.6, attack_animals = false, attack_npcs = false, view_range = 9,
		attack_chance = 60, -- distrait : il ne s'en prend pas à tout ce qui passe
		collisionbox = { -0.55, 0, -0.55, 0.55, 0.95, 0.55 }, selectionbox = { -0.65, 0, -0.65, 0.65, 1.1, 0.65 },
		mesh = "netheraddons_steam_toad.b3d", textures = { { "netheraddons_steam_toad.png" } },
		walk_velocity = 1.2, run_velocity = 2.6, walk_chance = 30, stand_chance = 60, jump_height = 6, stepheight = 1.1,
		fear_height = 5, floats = 1, water_damage = 0, fall_damage = false,
		immune_to = { { "netheraddons:acid_source", 0 }, { "netheraddons:acid_flowing", 0 } },
		sounds = { distance = 16, random = "netheraddons_croak", war_cry = "netheraddons_croak",
			damage = "netheraddons_croak" },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 16, walk_start = 42, walk_end = 58, walk_speed = 22,
			run_start = 42, run_end = 58, run_speed = 34, shoot_start = 59, shoot_end = 101, shoot_speed = 32,
			shoot_loop = false },
		drops = { { name = "netheraddons:steam_bladder", chance = 1, min = 1, max = 1 } },
		custom_attack = function(self) swell(self) end,
		do_punch = function(self) swell(self) end,
		-- une tape sur le dos suffit à le déclencher : de quoi s'en servir sans le blesser
		on_rightclick = function(self, player)
			if not mobs:capture_mob(self, player, 0, 30, 60, false, nil) then swell(self) end
		end,
		do_custom = function(self, dtime)
			self.rest = math.max(0, (self.rest or 0) - dtime)
			if not self.swelling then return end
			self.swelling = self.swelling - dtime
			self:set_velocity(0)
			if self.swelling <= 0 then
				blow(self)
				self:set_animation("stand", true)
			end
			return false
		end,
	}, { chance = 6500, count = 2, egg = "netheraddons_vermilion_rock.png" })
end
