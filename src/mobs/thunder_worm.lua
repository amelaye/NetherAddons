-- VER-FOUDRE. Neuf blocs de long, aveugle. Il suit les pas rapides sous le sable, et surgit sous eux dans un éclair qui
-- change le sable en verre. Marcher accroupi, ou monter sur du verre : il n'entend plus rien.
-- La question : « sur quoi suis-je en train de courir ? »
local HEAR, LOST = 26, 6 -- portée de l'oreille ; secondes de silence avant d'oublier
local TELL, OUT = 1.3, 4.2 -- le sable tremble ; il reste dehors
local SPEED, DAMAGE, BLAST = 5.2, 9, 2.2
local GLASS_MAX = 7

return function(kit)
	local S = kit.S
	local SAND = { ["netheraddons:black_sand"] = true, ["netheraddons:grey_ash"] = true }
	-- hauteur du sable sous un point, ou nil s'il y a là autre chose
	local function sand_at(pos)
		for d = 3, -5, -1 do
			local p = vector.round(vector.offset(pos, 0, d, 0))
			local name = core.get_node(p).name
			if SAND[name] then
				local above = core.registered_nodes[core.get_node(vector.offset(p, 0, 1, 0)).name]
				if above and not above.walkable then return p.y + 0.5 end
			elseif name ~= "air" and d < 3 and core.registered_nodes[name] and core.registered_nodes[name].walkable then
				return nil
			end
		end
	end
	local function loud(player)
		if player:get_hp() <= 0 or kit.speed(player) < 2.2 then return false end
		local pos = player:get_pos()
		return SAND[core.get_node(vector.round(vector.offset(pos, 0, -0.45, 0))).name]
			or SAND[core.get_node(vector.round(vector.offset(pos, 0, -1.4, 0))).name]
	end
	local function nearest_steps(pos)
		local best, best_d = nil, HEAR
		for _, player in ipairs(core.get_connected_players()) do
			local d = vector.distance(pos, player:get_pos())
			if d < best_d and loud(player) then best, best_d = player, d end
		end
		return best
	end
	local function hide(self, hidden)
		self.buried = hidden
		self.object:set_properties({ is_visible = not hidden, pointable = not hidden, physical = false,
			makes_footstep_sound = false })
	end
	local function dust(pos, amount, spread, speed)
		core.add_particlespawner({ amount = amount, time = 0.3, minpos = vector.offset(pos, -spread, 0, -spread),
			maxpos = vector.offset(pos, spread, 0.2, spread), minvel = { x = -0.6, y = speed * 0.4, z = -0.6 },
			maxvel = { x = 0.6, y = speed, z = 0.6 }, minacc = { x = 0, y = -9, z = 0 }, maxacc = { x = 0, y = -9, z = 0 },
			minexptime = 0.4, maxexptime = 0.9, minsize = 2, maxsize = 4, texture = "netheraddons_ash.png" })
	end
	local function vitrify(pos)
		local made = 0
		for x = -2, 2 do for z = -2, 2 do for y = -2, 0 do
			local p = vector.round(vector.offset(pos, x, y, z))
			if made < GLASS_MAX and x * x + z * z < 6 and math.random() < 0.5 and SAND[core.get_node(p).name]
				and not core.is_protected(p, "") then
				core.set_node(p, { name = "netheraddons:fulgurite" })
				made = made + 1
			end
		end end end
	end

	kit.register("thunder_worm", S("Ver-foudre"), {
		type = "monster", passive = true, hp_min = 90, hp_max = 90, armor = 80, damage = DAMAGE, attack_players = false,
		view_range = 1, walk_velocity = 0, run_velocity = 0, jump_height = 0, fear_height = 0, water_damage = 0,
			lava_damage = 0,
		node_damage = false, suffocation = 0, fall_damage = false, knock_back = false, fly = true,
		fly_in = { "air", "netheraddons:black_sand", "netheraddons:grey_ash", "netheraddons:black_sandstone" },
			fall_speed = 0,
		collisionbox = { -0.7, 0, -0.7, 0.7, 4.6, 0.7 }, mesh = "netheraddons_thunder_worm.b3d",
		textures = { { "netheraddons_thunder_worm.png" } }, glow = 5,
		sounds = { distance = 24, damage = "netheraddons_glass_note", death = "netheraddons_growl" },
		drops = { { name = "netheraddons:fulgurite", chance = 1, min = 4, max = 9 },
			{ name = "netheraddons:pure_obsidian", chance = 3, min = 1, max = 2 } },
		after_activate = function(self)
			self.mood, self.clock, self.silence = "hunt", 0, 0
			hide(self, true)
		end,
		do_punch = function(self) if self.buried then return false end end,
		do_custom = function(self, dtime)
			local obj = self.object
			local pos = obj:get_pos()
			self.clock = self.clock + dtime
			if self.mood == "tell" then
				obj:set_velocity(vector.zero())
				self.shake = (self.shake or 0) - dtime
				if self.shake <= 0 then
					self.shake = 0.25
					dust(pos, 26, 1.6, 4)
				end
				if self.clock >= TELL then
					self.mood, self.clock = "out", 0
					hide(self, false)
					obj:set_animation({ x = 1, y = 31 }, 60, 0, false)
					dust(pos, 70, 1.8, 9)
					core.sound_play("tnt_explode", { pos = pos, gain = 0.5, pitch = 1.5, max_hear_distance = 48 }, true)
					core.sound_play("netheraddons_glass_open", { pos = pos, gain = 0.9, pitch = 0.7, max_hear_distance = 40 }, true)
					vitrify(pos)
					for _, player in ipairs(core.get_connected_players()) do
						local p = player:get_pos()
						if player:get_hp() > 0 and (p.x - pos.x) ^ 2 + (p.z - pos.z) ^ 2 < BLAST * BLAST and p.y - pos.y < 4
							and p.y - pos.y > -2 then
							kit.hurt(self, player, DAMAGE)
							player:add_velocity({ x = (p.x - pos.x) * 3, y = 9, z = (p.z - pos.z) * 3 })
						end
					end
				end
				return false
			elseif self.mood == "out" then
				obj:set_velocity(vector.zero())
				if self.clock > 0.55 and not self.bent then
					self.bent = true
					obj:set_animation({ x = 32, y = 82 }, 30, 0.2, true)
				end
				-- il se rabat une fois sur qui reste à portée
				if self.clock > 2 and not self.bitten then
					self.bitten = true
					obj:set_animation({ x = 83, y = 107 }, 30, 0.1, false)
					for _, player in ipairs(core.get_connected_players()) do
						local p = player:get_pos()
						local d = math.sqrt((p.x - pos.x) ^ 2 + (p.z - pos.z) ^ 2)
						if d < 5 and math.abs(p.y - pos.y) < 4 then
							self:yaw_to_pos(p)
							core.after(0.4, function()
								local now, me = player:get_pos(), obj:get_pos()
								if now and me and vector.distance(now, me) < 3.4 and player:get_hp() > 0 then kit.hurt(self, player, 5) end
							end)
						end
					end
				end
				if self.clock > OUT then
					self.mood, self.clock = "dive", 0
					obj:set_animation({ x = 108, y = 132 }, 34, 0.1, false)
				end
				return false
			elseif self.mood == "dive" then
				obj:set_velocity(vector.zero())
				if self.clock > 0.7 then
					self.mood, self.clock, self.bent, self.bitten, self.rest = "hunt", 0, nil, nil, 3
					hide(self, true)
				end
				return false
			end
			-- sous le sable : un sillon qui avance vers les pas
			self.rest = math.max(0, (self.rest or 0) - dtime)
			self.think = (self.think or 0) + dtime
			if self.think < 0.2 then return false end
			self.think = 0
			local prey = self.rest <= 0 and nearest_steps(pos)
			self.silence = prey and 0 or self.silence + 0.2
			if prey then self.goal = prey:get_pos() elseif self.silence > LOST then self.goal = nil end
			if not self.goal then
				obj:set_velocity(vector.zero())
				return false
			end
			local dx, dz = self.goal.x - pos.x, self.goal.z - pos.z
			local d = math.sqrt(dx * dx + dz * dz)
			if d < 1.2 then
				if not prey then self.goal = nil return false end
				self.mood, self.clock, self.shake = "tell", 0, 0
				core.sound_play("netheraddons_quake", { pos = pos, gain = 1, max_hear_distance = 32 }, true)
				return false
			end
			local y = sand_at(vector.new(pos.x + dx / d * 0.8, pos.y, pos.z + dz / d * 0.8))
			if not y then -- du verre, de la roche : il ne passe pas
				obj:set_velocity(vector.zero())
				return false
			end
			obj:set_velocity({ x = dx / d * SPEED, y = math.max(-6, math.min(6, (y - pos.y) * 4)), z = dz / d * SPEED })
			dust(vector.new(pos.x, y, pos.z), 12, 0.5, 2.4)
			self.roar = (self.roar or 0) + 1
			if self.roar % 6 == 0 then
				core.sound_play("netheraddons_quake", { pos = pos, gain = 0.5, pitch = 1.3, max_hear_distance = 24 }, true)
			end
			return false
		end,
	}, { biome = "obsidian", chance = 26000, count = 1, egg = "netheraddons_fulgurite.png" })
end
