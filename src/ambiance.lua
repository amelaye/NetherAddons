-- Brouillard, ciel et bruits d'un biome, par joueur. L'état d'avant est rendu à la sortie.
-- Option de confort : /nether_ambiance doux (moins de brouillard, pas de vertige ni de secousse).
local S = core.get_translator("netheraddons")
local KEY = "netheraddons:ambiance"
local EVERY, FADE = 2, 3 -- secondes : contrôle du biome, durée d'une transition

-- fog : couleur, distance de vue, départ du brouillard (part de la distance)
-- sounds : { nom, gain, hauteur min, hauteur max } tirés au hasard autour du joueur, toutes les `every` secondes
local MOODS = {
	sulfur = {
		color = { 178, 138, 40 }, distance = 60, start = 0.12,
		open = 130, -- près d'un grand site, la brume s'écarte : sa silhouette doit se lire de loin
		every = { 3, 8 },
		sounds = {
			{ "netheraddons_geyser_boil", 0.22, 0.7, 1.1 }, { "netheraddons_hiss", 0.12, 0.7, 1.0 },
			{ "netheraddons_reed", 0.10, 0.8, 1.2 }, { "netheraddons_croak", 0.12, 0.6, 0.8 },
		},
	},
}

return function(players, structures)
	local M = { moods = MOODS }

	function M.is_soft(player) return player:get_meta():get_string(KEY) == "doux" end

	local function apply(player, state, now, distance, start)
		local color = { r = now[1], g = now[2], b = now[3] }
		player:set_sky({ type = "plain", base_color = color, clouds = false,
			fog = { fog_distance = math.floor(distance), fog_start = start, fog_color = color } })
		state.sky_now = { now[1], now[2], now[3], distance, start }
	end

	local function restore(player, state)
		if not state.sky_before then return end
		player:set_sky(state.sky_before)
		state.sky_before, state.sky_now, state.sky_from, state.sky_goal, state.mood = nil, nil, nil, nil, nil
	end

	-- La brume peut être levée pour un temps, autour d'un lieu (Orgue des Geysers)
	function M.lift(player, seconds)
		local state = players.state[player:get_player_name()]
		if state then state.lifted = seconds end
	end

	local function start_mood(player, state, mood)
		if mood and not state.sky_before then
			state.sky_before = player:get_sky(true)
			state.sky_now = { 0, 0, 0, 190, 0.6 }
		end
		state.mood, state.sky_from, state.fade = mood, state.sky_now, 0
	end

	players.register_watcher(function(player, state, dtime)
		state.sky_wait = (state.sky_wait or EVERY) + dtime
		if state.lifted then state.lifted = state.lifted > dtime and state.lifted - dtime or nil end
		if state.sky_wait >= EVERY then
			state.sky_wait = 0
			local mood = MOODS[state.biome or ""]
			if mood ~= state.mood then start_mood(player, state, mood) end
			state.soft = M.is_soft(player)
			state.wide = mood and mood.open and structures.big_near(state.pos, 75)
		end
		if state.sky_from then
			local mood = state.mood
			local far = state.lifted and 190 or mood and (state.wide and mood.open or mood.distance * (state.soft and 2 or 1))
				or 190
			if state.sky_goal ~= far then -- brume levée, option changée : repartir de l'état présent, en douceur
				state.sky_goal, state.sky_from, state.fade = far, state.sky_now, 0
			end
			if state.fade < 1 then
				state.fade = math.min(1, state.fade + dtime / FADE)
				local from, t, color, now = state.sky_from, state.fade, mood and mood.color or { 0, 0, 0 }, {}
				local start = mood and not state.lifted and mood.start or 0.6
				for i = 1, 3 do now[i] = math.floor(from[i] + (color[i] - from[i]) * t) end
				apply(player, state, now, from[4] + (far - from[4]) * t, from[5] + (start - from[5]) * t)
				-- plus d'ambiance à tenir : on rend le ciel d'origine
				if t >= 1 and not mood then restore(player, state) end
			end
		end
		local mood = state.mood
		if mood then
			state.sound_wait = (state.sound_wait or 1) - dtime
			if state.sound_wait <= 0 then
				state.sound_wait = mood.every[1] + math.random() * (mood.every[2] - mood.every[1])
				local s = mood.sounds[math.random(#mood.sounds)]
				local a = math.random() * 6.28
				core.sound_play(s[1], { to_player = state.name, gain = s[2], pitch = s[3] + math.random() * (s[4] - s[3]),
					pos = vector.offset(state.real, 10 * math.cos(a), 1, 10 * math.sin(a)), max_hear_distance = 24 }, true)
			end
		end
	end)
	players.register_on_leave(restore)

	core.register_chatcommand("nether_ambiance", {
		params = "<normal|doux>",
		description = S("Règle l'ambiance des biomes du Nether : « doux » allège le brouillard et supprime les vertiges"),
		func = function(name, param)
			local player = core.get_player_by_name(name)
			if not player then return false, S("Tu dois être en jeu.") end
			param = param:trim()
			if param ~= "doux" and param ~= "normal" then
				return true, S("Ambiance actuelle : @1. Choix possibles : normal, doux.", M.is_soft(player) and "doux" or "normal")
			end
			player:get_meta():set_string(KEY, param == "doux" and param or "")
			local state = players.state[name]
			if state then state.soft = param == "doux" end
			return true, S("Ambiance du Nether : @1.", param)
		end,
	})

	return M
end
