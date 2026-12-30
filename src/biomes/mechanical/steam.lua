-- Bouches de vapeur et souffle des tuyaux. Aucun minuteur, rien d'écrit sur la carte : le rythme se lit dans l'heure du
-- serveur, et seules les bouches proches d'un joueur sont regardées.
local CYCLE, BLOW, TELL = 6, 1.6, 1 -- secondes : une période, le jet, l'annonce
local SEARCH, LIFT, TALL = 18, 5, 5 -- rayon regardé ; blocs gagnés ; hauteur du jet
local VENT = "netheraddons:steam_grille"

return function(S, players)
	-- Chaque bouche a son décalage : elles ne soufflent jamais toutes ensemble
	local function phase(pos) return (core.get_us_time() / 1000000 + (pos.x * 7 + pos.z * 3) % CYCLE) % CYCLE end

	players.register_watcher(function(player, state, dtime)
		if state.biome ~= "mechanical" then state.vents = nil return end
		if not state.vents or state.count % 8 == 0 then
			local reach = vector.new(SEARCH, 7, SEARCH)
			state.vents = {}
			for i, pos in ipairs(core.find_nodes_in_area_under_air(vector.subtract(state.pos, reach),
				vector.add(state.pos, reach), { VENT })) do
				if i <= 8 then state.vents[i] = pos end
			end
			state.breath = nil
			if state.below == "netheraddons:iron_grate" and netheraddons.structures.is_ready(state.pos) then
				for _, r in ipairs(netheraddons.relics.list(state.pos, state.pos)) do
					if r.goal then state.breath = r end
				end
			end
		end
		for _, pos in ipairs(state.vents) do
			local now = phase(pos)
			local before = now - dtime
			if before < 0 then
				core.add_particlespawner({ amount = 60, time = BLOW, glow = 4, playername = state.name,
					minpos = vector.offset(pos, -0.3, 0.5, -0.3), maxpos = vector.offset(pos, 0.3, 0.6, 0.3),
					minvel = { x = -0.3, y = 6, z = -0.3 }, maxvel = { x = 0.3, y = 9, z = 0.3 },
					minacc = { x = 0, y = -5, z = 0 }, maxacc = { x = 0, y = -5, z = 0 }, minexptime = 0.5, maxexptime = 1,
					minsize = 2, maxsize = 6, texture = "netheraddons_steam.png" })
				core.sound_play("netheraddons_hiss", { to_player = state.name, pos = pos, gain = 0.6, max_hear_distance = 20 },
					true)
			elseif now > CYCLE - TELL and before <= CYCLE - TELL then
				core.add_particlespawner({ amount = 14, time = TELL, glow = 12, playername = state.name,
					minpos = vector.offset(pos, -0.4, 0.55, -0.4), maxpos = vector.offset(pos, 0.4, 0.6, 0.4),
					minvel = { x = 0, y = 0.4, z = 0 }, maxvel = { x = 0, y = 1.2, z = 0 }, minexptime = 0.4, maxexptime = 0.7,
					minsize = 1, maxsize = 2, texture = "netheraddons_spark.png" })
			end
			local p = state.real
			if now < BLOW and math.abs(p.x - pos.x) < 0.8 and math.abs(p.z - pos.z) < 0.8 and p.y > pos.y
				and p.y < pos.y + TALL and player:get_velocity().y < 3 then
				netheraddons.geysers.toss(player, LIFT)
			end
		end
		-- dans un tuyau, le souffle va vers le lieu qu'il dessert
		local r = state.breath
		if r and state.count % 4 == 0 then
			local dir = ({ [0] = { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } })[r.turn]
			core.add_particlespawner({ amount = 9, time = 1, playername = state.name, glow = 3,
				minpos = vector.offset(state.real, -2 - dir[1] * 5, 0.4, -2 - dir[2] * 5),
				maxpos = vector.offset(state.real, 2 - dir[1] * 5, 3, 2 - dir[2] * 5),
				minvel = { x = dir[1] * 5, y = 0, z = dir[2] * 5 }, maxvel = { x = dir[1] * 8, y = 0.2, z = dir[2] * 8 },
				minexptime = 1, maxexptime = 1.8, minsize = 0.6, maxsize = 1.6, texture = "netheraddons_steam.png" })
			if state.count % 24 == 0 then
				core.sound_play("netheraddons_reed", { to_player = state.name, gain = 0.12, pitch = 0.5 }, true)
			end
		end
	end)
end
