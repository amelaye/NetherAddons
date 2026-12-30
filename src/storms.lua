-- Tempêtes de cendres du Désert d'obsidienne : une seule pour tout le désert, la même pour tous.
-- Pas de brume : on voit toujours. Elle se sent autrement : la cendre file à l'horizontale, le vent hurle, on avance
-- moins vite, et on s'use si l'on ne s'abrite pas. Elle révèle aussi ce que le calme cache.
local CALM_MIN, CALM_MAX, WARN, RAGE = 480, 900, 20, 90
local SLOW, HURT_EVERY = 0.7, 4
local ROOF, WALL = 4, 4 -- un toit à moins de quatre blocs et deux murs ; ou un pilier du côté du vent

return function(S, players)
	local M = { phase = "calm", left = CALM_MIN + math.random() * (CALM_MAX - CALM_MIN), count = 0 }
	local on_start, on_stop = {}, {}
	function M.register_on_start(fn) on_start[#on_start + 1] = fn end
	function M.register_on_stop(fn) on_stop[#on_stop + 1] = fn end
	function M.is_raging() return M.phase == "rage" end
	-- Direction du vent, une par tempête
	function M.wind()
		local a = M.count * 2.4
		return vector.new(math.cos(a), 0, math.sin(a))
	end

	local function in_desert(fn)
		for name, state in pairs(players.state) do
			local player = state.biome == "obsidian" and core.get_player_by_name(name)
			if player then fn(player, state) end
		end
	end
	-- Passe à la phase suivante ; `seconds` pour forcer sa durée (commande, tests)
	function M.advance(seconds)
		if M.phase == "calm" then
			M.phase, M.left, M.count = "warn", seconds or WARN, M.count + 1
			in_desert(function(player)
				core.sound_play("netheraddons_storm_far", { to_player = player:get_player_name(), gain = 0.8 }, true)
				core.chat_send_player(player:get_player_name(),
					S("Un grondement au loin. La cendre se lève : il faut un toit, ou un pilier."))
			end)
		elseif M.phase == "warn" then
			M.phase, M.left = "rage", seconds or RAGE
			for _, fn in ipairs(on_start) do fn(M.count) end
		else
			M.phase, M.left = "calm", seconds or CALM_MIN + math.random() * (CALM_MAX - CALM_MIN)
			for _, fn in ipairs(on_stop) do fn(M.count) end
		end
	end
	core.register_globalstep(function(dtime)
		M.left = M.left - dtime
		if M.left <= 0 then M.advance() end
	end)

	local function blocks(pos)
		local def = core.registered_nodes[core.get_node(pos).name]
		return def and def.walkable ~= false
	end
	-- Lieux clos trop vastes pour que la règle du toit s'y applique : fn(pos) -> vrai si l'on est dedans
	local shelters = {}
	function M.register_shelter(fn) shelters[#shelters + 1] = fn end
	-- À l'abri : un toit proche et deux murs, ou un obstacle de trois blocs de haut du côté d'où vient le vent
	function M.is_sheltered(pos)
		local eye = vector.round(vector.offset(pos, 0, 1, 0))
		local wind = M.wind()
		-- le vent tourbillonne : un obstacle un peu de côté protège encore
		for i = 0, 3 * WALL - 1 do
			local d, turn = math.floor(i / 3) + 1, (i % 3 - 1) * 0.55
			local x, z = wind.x * math.cos(turn) - wind.z * math.sin(turn), wind.x * math.sin(turn) + wind.z * math.cos(turn)
			local p = vector.round(vector.offset(eye, -x * d, 0, -z * d))
			if blocks(p) and blocks(vector.offset(p, 0, 1, 0)) and (blocks(vector.offset(p, 0, 2, 0)) or blocks(vector.offset(p,
				0, -1, 0))) then
				return true
			end
		end
		local roof = false
		for d = 1, ROOF do roof = roof or blocks(vector.offset(eye, 0, d, 0)) end
		for _, inside in ipairs(shelters) do if inside(pos) then return true end end
		if not roof then return false end
		local walls = 0
		for _, dir in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			for d = 1, WALL do
				if blocks(vector.offset(eye, dir[1] * d, 0, dir[2] * d)) then walls = walls + 1 break end
			end
		end
		return walls >= 2
	end

	-- La cape de cendre : portée avec 3d_armor, ou simplement sur soi
	local CLOAK = "netheraddons:ash_cloak"
	function M.has_cloak(player)
		if core.global_exists("armor") and armor.get_weared_armor_elements then
			for _, name in pairs(armor:get_weared_armor_elements(player) or {}) do if name == CLOAK then return true end end
			return false
		end
		return player:get_inventory():contains_item("main", CLOAK)
	end

	-- Sous la cape, une créature qui vous poursuit de loin vous perd de vue
	local function blur(player, state)
		for _, obj in ipairs(core.get_objects_inside_radius(state.real, 18)) do
			local entity = obj:get_luaentity()
			if entity and entity.attack == player and entity.stop_attack and not entity.fight_key
				and vector.distance(obj:get_pos(), state.real) > (entity.view_range or 10) * 0.5 then
				entity:stop_attack()
			end
		end
	end

	local function gust(player, state, strength)
		local wind = M.wind()
		local from = vector.subtract(state.real, vector.multiply(wind, 9))
		core.add_particlespawner({ amount = math.floor(55 * strength), time = 1, playername = state.name,
			minpos = vector.offset(from, -7, -1, -7), maxpos = vector.offset(from, 7, 6, 7),
			minvel = vector.offset(vector.multiply(wind, 16), -1, -0.6, -1), maxvel = vector.offset(vector.multiply(wind, 24),
				1, 1, 1),
			minexptime = 0.6, maxexptime = 1.1, minsize = 0.6, maxsize = 1.6, texture = "netheraddons_ash.png", glow = 3 })
		return player
	end
	local function set_slow(player, state, on)
		if (state.windy or false) == on then return end
		state.windy = on
		player:set_physics_override({ speed_walk = on and SLOW or 1 })
	end
	players.register_watcher(function(player, state, dtime)
		if state.count % 4 == 0 and M.has_cloak(player) then blur(player, state) end
		local here = state.biome == "obsidian" and M.phase ~= "calm"
		if not here then return set_slow(player, state, false) end
		state.gust = (state.gust or 0) + dtime
		if state.gust >= 1 then
			state.gust = 0
			gust(player, state, M.phase == "warn" and 0.3 or 1)
			if M.phase == "rage" and (state.howl or 0) <= 0 then
				state.howl = 5
				core.sound_play("netheraddons_storm", { to_player = state.name, gain = 0.6 }, true)
			end
			state.howl = (state.howl or 0) - 1
			state.sheltered = M.phase ~= "rage" or M.has_cloak(player) or M.is_sheltered(state.pos)
			set_slow(player, state, not state.sheltered)
		end
		if M.phase == "rage" and state.sheltered == false then
			state.worn = (state.worn or 0) + dtime
			if state.worn >= HURT_EVERY then
				state.worn = 0
				player:set_hp(player:get_hp() - 1, { type = "set_hp", from = "mod", netheraddons = "storm" })
			end
		end
	end)
	players.register_on_leave(function(player, state) set_slow(player, state, false) end)

	core.register_chatcommand("na_tempete", {
		description = S("Fait passer la tempête du désert à sa phase suivante"),
		privs = { server = true },
		func = function()
			M.advance()
			return true, S("Tempête : @1, encore @2 s.", ({ calm = S("calme"), warn = S("elle se lève"),
				rage = S("elle fait rage") })[M.phase],
				math.floor(M.left))
		end,
	})
	return M
end
