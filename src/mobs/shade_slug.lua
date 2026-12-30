-- BAVOMBRE. Paisible. Elle avale le bloc qu'on lui tend et devient ce qu'elle mange, cinq minutes durant.
-- La question : « et si je lui donnais autre chose ? »
local DIET_TIME = 300
local MUCUS_EVERY = 180

return function(kit)
	local S = kit.S
	local NAME = "netheraddons:shade_slug"
	local shells = {} -- [joueur] = Bavombre cuirassée qui le protège

	local DIETS = {
		light = { "nether:glowstone", "nether:glowstone_deep", "default:meselamp", "netheraddons:bile_lantern",
			"netheraddons:lampion_cap", text = S("La Bavombre s'illumine. Elle vous suivra.") },
		ice = { "default:ice", "default:snowblock",
			text = S("La Bavombre givre. L'acide durcit sous elle : marchez dans ses pas.") },
		obsidian = { "default:obsidian", text = S("La Bavombre se cuirasse. Près d'elle, les coups portent moitié moins.") },
		coal = { "default:coalblock", "default:coal_lump",
			text = S("La Bavombre renifle... Mieux vaut ne pas être un monstre.") },
	}
	local diet_of = {}
	for diet, items in pairs(DIETS) do for _, item in ipairs(items) do diet_of[item] = diet end end

	local function dress(self)
		local skin = "netheraddons_shade_slug" .. (self.diet and "_" .. self.diet or "") .. ".png"
		self.object:set_properties({ textures = { skin }, glow = self.diet == "light" and 10 or 0 })
	end

	local function set_diet(self, diet, player)
		self.diet, self.diet_left = diet, diet and DIET_TIME or nil
		self.feeder = diet and player:get_player_name() or nil
		self.tamed = diet ~= nil -- une Bavombre nourrie n'est pas oubliée quand la zone se décharge
		dress(self)
	end

	mobs:register_arrow("netheraddons:slug_ember", {
		visual = "sprite", visual_size = { x = 0.5, y = 0.5 }, textures = { "netheraddons_spark.png" }, velocity = 12,
		glow = 14,
		hit_player = function() end, -- jamais sur un joueur
		hit_mob = function(self, target)
			target:punch(self.object, 1, { full_punch_interval = 1, damage_groups = { fleshy = 5 } }, nil)
		end,
		hit_node = function() end,
	})

	local function walk_to(self, target, near, speed)
		local pos = self.object:get_pos()
		local flat = vector.new(target.x - pos.x, 0, target.z - pos.z)
		if vector.length(flat) < near then
			self:set_velocity(0)
			self:set_animation("stand")
			return
		end
		self:yaw_to_pos(target)
		self:set_velocity(speed)
		self:set_animation("walk")
	end

	local function act(self, dtime)
		local pos, player = self.object:get_pos(), core.get_player_by_name(self.feeder or "")
		local away = player and vector.distance(pos, player:get_pos()) or 99
		self.beat = (self.beat or 0) + dtime
		local beat = self.beat > 0.4
		if beat then self.beat = 0 end
		if self.diet == "light" and beat then
			-- une lueur sans corps, reposée à chaque pas ; elle s'éteint seule derrière
			local p = vector.round(vector.offset(pos, 0, 1, 0))
			local name = core.get_node(p).name
			if name == "air" then core.set_node(p, { name = "netheraddons:slug_light" })
			elseif name == "netheraddons:slug_light" then core.get_node_timer(p):start(2) end
		elseif self.diet == "ice" then
			local c = vector.round(pos)
			for dx = -1, 1 do for dz = -1, 1 do for dy = -1, 0 do
				local p = vector.offset(c, dx, dy, dz)
				if core.get_node(p).name == "netheraddons:acid_source"
					and core.get_node(vector.offset(p, 0, 1, 0)).name ~= "netheraddons:acid_source" then
					core.set_node(p, { name = "netheraddons:cured_acid" })
				end
			end end end
		elseif self.diet == "obsidian" then
			shells[self.feeder] = away < 3.5 and self.object or nil
		elseif self.diet == "coal" then
			self.sneeze = (self.sneeze or 0) + dtime
			if self.sneeze > 2.5 then
				self.sneeze = 0
				for _, obj in ipairs(core.get_objects_inside_radius(pos, 9)) do
					local entity = obj:get_luaentity()
					if entity and entity._cmi_is_mob and entity.type == "monster" and entity.health > 0 then
						local from, to = vector.offset(pos, 0, 0.6, 0), vector.offset(obj:get_pos(), 0, 0.6, 0)
						-- partir d'un bloc plus loin : la braise ne doit pas heurter sa propre limace
						local start = vector.add(from, vector.direction(from, to))
						local ember = self:line_of_sight(from, to) and core.add_entity(start, "netheraddons:slug_ember")
						if ember then
							local arrow = ember:get_luaentity()
							arrow.switch, arrow.owner_id = 1, tostring(self.object)
							ember:set_velocity(vector.multiply(vector.direction(from, to), 12))
							core.sound_play("netheraddons_sparks", { pos = pos, gain = 0.7, max_hear_distance = 14 }, true)
							self:yaw_to_pos(to)
							break
						end
					end
				end
				-- une braise dans le gaz : la limace ne réfléchit pas
				local leak = core.find_node_near(pos, 2, { "netheraddons:sulfur_gas" })
				if leak then kit.gas.explode(leak) end
			end
		end
		if not player or away > 24 then return end
		if self.diet == "ice" then
			-- elle ouvre la voie, trois pas devant, là où l'on regarde
			local dir = player:get_look_dir()
			local ahead = vector.multiply(vector.normalize(vector.new(dir.x, 0, dir.z)), 3.5)
			walk_to(self, vector.add(player:get_pos(), ahead), 0.8, 3.4)
		else
			walk_to(self, player:get_pos(), 2.6, away > 7 and 4 or 2.6)
		end
		return false
	end

	kit.register("shade_slug", S("Bavombre"), {
		type = "animal", passive = true, hp_min = 20, hp_max = 20, armor = 100, damage = 0,
		collisionbox = { -0.45, 0, -0.45, 0.45, 0.8, 0.45 }, selectionbox = { -0.5, 0, -0.6, 0.5, 0.95, 0.6 },
		mesh = "netheraddons_shade_slug.b3d", textures = { { "netheraddons_shade_slug.png" } },
		walk_velocity = 0.7, run_velocity = 1.6, walk_chance = 40, stand_chance = 40, jump_height = 5, stepheight = 1.1,
		floats = 1, view_range = 8, fear_height = 4, runaway = true, water_damage = 0,
		immune_to = { { "netheraddons:acid_source", 0 }, { "netheraddons:acid_flowing", 0 } },
		sounds = { distance = 10, random = "netheraddons_squish", damage = "netheraddons_squish" },
		animation = { stand_start = 1, stand_end = 41, stand_speed = 18, walk_start = 42, walk_end = 66, walk_speed = 26,
			run_start = 42, run_end = 66, run_speed = 40, eat_start = 67, eat_end = 91, eat_speed = 26, eat_loop = false,
			eat_locked = 1 },
		drops = { { name = "netheraddons:antiacid_mucus", chance = 1, min = 1, max = 2 } },
		after_activate = function(self) if self.diet then dress(self) end end,
		do_custom = function(self, dtime)
			self.mucus_wait = math.max(0, (self.mucus_wait or 0) - dtime)
			if not self.diet then return end
			self.diet_left = (self.diet_left or 0) - dtime
			if self.diet_left <= 0 then
				if self.feeder then shells[self.feeder] = nil end
				return set_diet(self, nil)
			end
			return act(self, dtime)
		end,
		on_rightclick = function(self, player)
			local stack, name = player:get_wielded_item(), player:get_player_name()
			local diet, pos = diet_of[stack:get_name()], self.object:get_pos()
			if diet then
				if not core.is_creative_enabled(name) then
					stack:take_item()
					player:set_wielded_item(stack)
				end
				set_diet(self, diet, player)
				self:set_animation("eat", true)
				core.sound_play("netheraddons_plop", { pos = pos, gain = 0.8, max_hear_distance = 12 }, true)
				core.chat_send_player(name, DIETS[diet].text)
			elseif stack:is_empty() then
				if self.mucus_wait and self.mucus_wait > 0 then
					core.chat_send_player(name, S("La Bavombre se laisse caresser. Elle n'a plus de mucus à donner pour l'instant."))
				else
					self.mucus_wait = MUCUS_EVERY
					core.sound_play("netheraddons_squish", { pos = pos, gain = 0.8, max_hear_distance = 10 }, true)
					local rest = player:get_inventory():add_item("main", "netheraddons:antiacid_mucus")
					if not rest:is_empty() then core.add_item(pos, rest) end
				end
			elseif mobs:capture_mob(self, player, 0, 40, 80, false, nil) then
				return
			end
		end,
	}, { chance = 5000, count = 2, egg = "netheraddons_sulfur_mud.png" })

	-- Le bouclier mobile : la moitié des coups, arrondie en faveur du joueur
	core.register_on_player_hpchange(function(player, change, reason)
		local shell = change < 0 and reason.type == "punch" and shells[player:get_player_name()]
		if not shell then return change end
		local pos = shell:get_pos()
		if not pos or vector.distance(pos, player:get_pos()) > 4 then
			shells[player:get_player_name()] = nil
			return change
		end
		core.sound_play("default_metal_footstep", { pos = pos, gain = 0.8, pitch = 0.7, max_hear_distance = 12 }, true)
		return math.ceil(change / 2)
	end, true)
	core.register_on_leaveplayer(function(player) shells[player:get_player_name()] = nil end)
	return NAME
end
