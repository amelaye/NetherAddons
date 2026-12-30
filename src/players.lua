-- Un seul passage par joueur, quatre fois par seconde : où est-il, dans quel biome, que doit-il ressentir ?
-- Les autres fichiers s'inscrivent ici au lieu d'avoir chacun leur boucle. Rien ne tourne pour qui n'est pas au Nether.
local STEP = 0.25
local BIOME_EVERY = 4 -- le biome n'est recalculé qu'une fois par seconde

return function(regions)
	local M = { state = {} }
	local watchers, leavers = {}, {}

	-- fn(player, state, dtime) : appelée pour chaque joueur au Nether. state est effacé quand il en sort.
	--   state.pos (pieds, arrondi), state.biome, state.edge, state.feet / below / head (noms de blocs)
	function M.register_watcher(fn) watchers[#watchers + 1] = fn end
	-- fn(player, state) : le joueur quitte le Nether ou le jeu ; tout remettre en état
	function M.register_on_leave(fn) leavers[#leavers + 1] = fn end

	local function leave(player, name)
		local state = M.state[name]
		if not state then return end
		for _, fn in ipairs(leavers) do fn(player, state) end
		M.state[name] = nil
	end

	local function step(player, dtime)
		local name, real = player:get_player_name(), player:get_pos()
		if real.y > nether.DEPTH_CEILING or real.y < nether.DEPTH_FLOOR then return leave(player, name) end
		local state = M.state[name]
		if not state then
			state = { name = name, count = 0 }
			M.state[name] = state
		end
		local pos = vector.round(vector.offset(real, 0, 0.1, 0))
		state.real, state.pos = real, pos
		if state.count % BIOME_EVERY == 0 then
			local here = regions:locate(pos.x, pos.y, pos.z)
			state.biome, state.edge = here and here.biome, here and here.edge or 0
		end
		state.count = state.count + 1
		state.feet = core.get_node(pos).name
		-- un bloc très plat (nénuphar) est dans la case des pieds, pas en dessous
		state.below = core.get_node(vector.round(vector.offset(real, 0, -0.45, 0))).name
		state.eye = vector.round(vector.offset(real, 0, player:get_properties().eye_height or 1.5, 0))
		state.head = core.get_node(state.eye).name
		for _, fn in ipairs(watchers) do fn(player, state, dtime) end
	end

	local time = 0
	core.register_globalstep(function(dtime)
		time = time + dtime
		if time < STEP then return end
		for _, player in ipairs(core.get_connected_players()) do step(player, time) end
		time = 0
	end)
	core.register_on_leaveplayer(function(player) leave(player, player:get_player_name()) end)

	return M
end
