-- Nappes de gaz : invisibles pour les pressés, évidentes pour les autres.
-- Une flamme les fait exploser, sans rien casser.
-- L'évent du fond recharge la nappe dix minutes après.

local M = {}
local GAS, VENT = "netheraddons:sulfur_gas", "netheraddons:gas_vent"
local REFILL = 600
local BLAST_REACH, BLAST_DAMAGE, BLAST_CELLS = 3, 4, 500
local SIDES = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

return function(S, base, basin, low, high)
	-- Tous les blocs de gaz d'un seul tenant autour d'un point
	function M.pocket(pos)
		local start = core.find_node_near(pos, 1, { GAS }, true)
		if not start then return {} end
		local queue, seen, head = { start }, { [core.hash_node_position(start)] = true }, 1
		while queue[head] and #queue < BLAST_CELLS do
			for _, d in ipairs(SIDES) do
				local p = vector.offset(queue[head], d[1], d[2], d[3])
				local key = core.hash_node_position(p)
				if not seen[key] and core.get_node(p).name == GAS then
					seen[key] = true
					queue[#queue + 1] = p
				end
			end
			head = head + 1
		end
		return queue
	end

	-- Dégâts de zone maison : jamais de blocs détruits, jamais plus que prévu
	function M.hurt_around(pos, reach, damage, reason)
		for _, obj in ipairs(core.get_objects_inside_radius(pos, reach)) do
			local entity = obj:get_luaentity()
			if obj:is_player() then
				obj:set_hp(math.max(0, obj:get_hp() - damage), { type = "set_hp", from = "mod", netheraddons = reason })
			elseif entity and entity._cmi_is_mob and entity.health and entity.check_for_death then
				entity.health = entity.health - damage
				entity:check_for_death({ type = "explosion", pos = pos })
			end
		end
	end

	function M.burst_effect(pos, size)
		core.sound_play("tnt_explode", { pos = pos, gain = 0.7, pitch = 1.4, max_hear_distance = 48 }, true)
		core.add_particlespawner({
			amount = 40 * size, time = 0.25, glow = 14,
			minpos = vector.offset(pos, -size, 0, -size), maxpos = vector.offset(pos, size, size * 0.6, size),
			minvel = { x = -3, y = 1, z = -3 }, maxvel = { x = 3, y = 5, z = 3 },
			minexptime = 0.3, maxexptime = 0.8, minsize = 4, maxsize = 9, texture = "netheraddons_fire_puff.png",
		})
	end

	function M.explode(pos)
		local cells = M.pocket(pos)
		if #cells == 0 then return false end
		local min, max = vector.copy(cells[1]), vector.copy(cells[1])
		for _, p in ipairs(cells) do
			for _, axis in ipairs({ "x", "y", "z" }) do
				min[axis], max[axis] = math.min(min[axis], p[axis]), math.max(max[axis], p[axis])
			end
		end
		core.bulk_set_node(cells, { name = "air" })
		local center = vector.divide(vector.add(min, max), 2)
		M.burst_effect(center, math.max(2, (max.x - min.x + max.z - min.z) / 4))
		M.hurt_around(center, vector.distance(min, max) / 2 + BLAST_REACH, BLAST_DAMAGE, "gas")
		return true
	end

	-- Un portail s'est ouvert dans la nappe : elle se dissipe pour de bon
	function M.clear(pos)
		local cells = M.pocket(pos)
		core.bulk_set_node(cells, { name = "air" })
		for _, p in ipairs(cells) do
			local below = vector.offset(p, 0, -1, 0)
			if core.get_node(below).name == VENT then core.set_node(below, { name = "netheraddons:sulfur_crust" }) end
		end
	end

	core.register_node(GAS, {
		description = S("Gaz sulfureux"), drawtype = "glasslike", tiles = { { name = "netheraddons_sulfur_gas.png" } },
		use_texture_alpha = "blend", paramtype = "light", sunlight_propagates = true,
		walkable = false, pointable = false, diggable = false, buildable_to = true, floodable = true,
		-- false : un portail refuse de s'ouvrir dans une nappe déjà connue
		is_ground_content = false, drop = "", post_effect_color = { a = 90, r = 190, g = 180, b = 40 },
		groups = { not_in_creative_inventory = 1 },
	})

	core.register_node(VENT, {
		description = S("Évent de gaz"), tiles = { { name = "netheraddons_gas_vent.png" },
			{ name = "netheraddons_sulfur_crust.png" } },
		is_ground_content = true, groups = { crumbly = 3 }, sounds = base.snd.gravel, drop = "netheraddons:sulfur_crust",
		on_construct = function(pos) core.get_node_timer(pos):start(REFILL) end,
		on_timer = function(pos)
			local cells = basin(pos.x, pos.y, pos.z, function(x, y, z)
				local p = { x = x, y = y, z = z }
				local name = core.get_node(p).name
				return name == "air" or name == GAS, p
			end)
			if cells then core.bulk_set_node(cells, { name = GAS }) end
			return true
		end,
		on_rightclick = function(pos, _, player, itemstack)
			if itemstack:get_name() ~= "vessels:glass_bottle" then return itemstack end
			itemstack:take_item()
			core.sound_play("netheraddons_hiss", { pos = pos, gain = 0.6, max_hear_distance = 10 }, true)
			local rest = player:get_inventory():add_item("main", "netheraddons:gas_vial")
			if not rest:is_empty() then core.add_item(player:get_pos(), rest) end
			return itemstack
		end,
	})

	core.register_lbm({
		name = "netheraddons:gas_timers", label = "Évents de gaz", nodenames = { VENT }, run_at_every_load = true,
		action = function(pos)
			if not core.get_node_timer(pos):is_started() then core.get_node_timer(pos):start(REFILL) end
		end,
	})

	-- Une flamme posée contre la nappe. Les torches de l'explorateur sont vues par hazards.lua.
	core.register_abm({
		label = "Gaz sulfureux et flammes", nodenames = { GAS },
		neighbors = { "group:torch", "group:fire", "fire:basic_flame", "fire:permanent_flame", "group:lava" },
		interval = 2, chance = 1, min_y = low, max_y = high, catch_up = false,
		action = function(pos) M.explode(pos) end,
	})

	return M
end
