-- Bruits d'un biome, par joueur. Le ciel et la vue ne sont jamais touchés : pas de brume, on doit voir loin.
-- Option de confort : /nether_ambiance doux (pas de vertige dans le gaz).
local S = core.get_translator("netheraddons")
local KEY = "netheraddons:ambiance"

-- sounds : { nom, gain, hauteur min, hauteur max } tirés au hasard autour du joueur, toutes les `every` secondes
local MOODS = {
	titans = {
		every = { 7, 16 }, -- surtout du silence
		sounds = { { "netheraddons_bone_wind", 0.3, 0.7, 1.1 }, { "netheraddons_bone_clack", 0.08, 0.6, 0.9 } },
	},
	obsidian = {
		every = { 6, 14 },
		sounds = { { "netheraddons_glass_note", 0.07, 0.4, 0.7 }, { "netheraddons_storm_far", 0.15, 0.9, 1.2 },
			{ "netheraddons_whirl", 0.08, 0.5, 0.7 } },
	},
	mechanical = {
		every = { 4, 9 },
		sounds = { { "netheraddons_machine", 0.3, 0.8, 1.05 }, { "netheraddons_clank", 0.1, 0.6, 1.1 },
			{ "netheraddons_hiss", 0.08, 0.7, 1.0 }, { "netheraddons_tock", 0.12, 0.6, 0.9 } },
	},
	sulfur = {
		every = { 3, 8 },
		sounds = {
			{ "netheraddons_geyser_boil", 0.22, 0.7, 1.1 }, { "netheraddons_hiss", 0.12, 0.7, 1.0 },
			{ "netheraddons_reed", 0.10, 0.8, 1.2 }, { "netheraddons_croak", 0.12, 0.6, 0.8 },
		},
	},
}

return function(players)
	local M = {}
	function M.is_soft(player) return player:get_meta():get_string(KEY) == "doux" end

	players.register_watcher(function(player, state, dtime)
		state.soft_wait = (state.soft_wait or 0) - dtime
		if state.soft_wait <= 0 then state.soft_wait, state.soft = 2, M.is_soft(player) end
		local mood = MOODS[state.biome or ""]
		if not mood then return end
		state.sound_wait = (state.sound_wait or 1) - dtime
		if state.sound_wait > 0 then return end
		state.sound_wait = mood.every[1] + math.random() * (mood.every[2] - mood.every[1])
		local s, a = mood.sounds[math.random(#mood.sounds)], math.random() * 6.28
		core.sound_play(s[1], { to_player = state.name, gain = s[2], pitch = s[3] + math.random() * (s[4] - s[3]),
			pos = vector.offset(state.real, 10 * math.cos(a), 1, 10 * math.sin(a)), max_hear_distance = 24 }, true)
	end)

	core.register_chatcommand("nether_ambiance", {
		params = "<normal|doux>",
		description = S("Règle le confort dans le Nether : « doux » supprime les vertiges"),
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
