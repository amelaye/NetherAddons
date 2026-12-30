-- Geysers : un danger et un ascenseur. Repos de 20 à 40 s, trois secondes de bouillonnement (le signal), puis le jet.
--
-- Un minuteur de nœud par évent, donc rien ne tourne loin des joueurs. Le jet donne UNE impulsion à chaque être, à
-- l'entrée dans la colonne : environ douze blocs de haut. Celui qui reste dans la vapeur se brûle.

local M = {}
M.REST_MIN, M.REST_MAX, M.BOIL, M.JET = 20, 40, 3, 2.4
-- Le client fait tomber les joueurs à 2 x 9,81 blocs/s² (mesuré), les créatures de mobs_redo tombent à 10
M.ENTITY_SPEED = 15.4
M.SOFT_LANDING = 6 -- secondes pendant lesquelles la chute qui suit un envol ne blesse pas
M.SCALD_AFTER, M.SCALD_DAMAGE = 1.3, 4
local RADIUS, REACH = 1.3, 3
local VENT, BOILING = "netheraddons:geyser_vent", "netheraddons:geyser_vent_boiling"
local JETTING = "netheraddons:geyser_vent_jet"

return function(S, base)
	local jets = {} -- jets en cours : { pos, left, inside = { [objet] = secondes } }
	local on_launch = {} -- fonctions (objet, pos) appelées à chaque envol

	function M.register_on_launch(fn) on_launch[#on_launch + 1] = fn end

	local function steam(pos, amount, time, speed, height)
		core.add_particlespawner({
			amount = amount, time = time, glow = 5,
			minpos = vector.offset(pos, -0.35, 0.5, -0.35), maxpos = vector.offset(pos, 0.35, 0.7, 0.35),
			minvel = { x = -0.5, y = speed * 0.6, z = -0.5 }, maxvel = { x = 0.5, y = speed, z = 0.5 },
			minacc = { x = 0, y = -speed * speed / height / 2.6, z = 0 },
			maxacc = { x = 0, y = -speed * speed / height / 2, z = 0 },
			minexptime = 0.7, maxexptime = 1.5, minsize = 4, maxsize = 9, collisiondetection = true,
			texture = "netheraddons_steam.png",
		})
	end

	-- Envoi en l'air d'un joueur, par un geyser, un Crapeyser ou une vessie. La vapeur amortit la chute suivante.
	local flying = {}
	function M.toss(player, blocks)
		local vel = player:get_velocity()
		player:add_velocity({ x = 0, y = math.sqrt(2 * 19.62 * blocks) - vel.y, z = 0 })
		flying[player:get_player_name()] = core.get_us_time() + M.SOFT_LANDING * 1000000
	end
	core.register_on_player_hpchange(function(player, change, reason)
		local name = player:get_player_name()
		if change < 0 and reason.type == "fall" and flying[name] then
			local soft = core.get_us_time() < flying[name]
			flying[name] = nil
			if soft then return 0 end
		end
		return change
	end, true)
	core.register_on_leaveplayer(function(player) flying[player:get_player_name()] = nil end)

	local function launch(obj, pos)
		local vel = obj:get_velocity()
		if not vel then return end
		if obj:is_player() then
			M.toss(obj, 12)
		else
			obj:set_velocity({ x = vel.x, y = M.ENTITY_SPEED, z = vel.z })
		end
		for _, fn in ipairs(on_launch) do fn(obj, pos) end
	end

	local function step_jet(jet, dtime)
		local center = vector.offset(jet.pos, 0, 1.5, 0)
		local seen = {}
		for _, obj in ipairs(core.get_objects_inside_radius(center, REACH)) do
			local p = obj:get_pos()
			if p and math.abs(p.x - jet.pos.x) < RADIUS and math.abs(p.z - jet.pos.z) < RADIUS and p.y > jet.pos.y - 0.6 then
				local key = obj:is_player() and obj:get_player_name() or obj
				local time = jet.inside[key]
				if not time then launch(obj, jet.pos) end
				time = (time or 0) + dtime
				-- un plafond bas ou une marche en arrière : on est resté dans la vapeur brûlante
				if time >= M.SCALD_AFTER and not jet.scalded[key] then
					jet.scalded[key] = true
					if obj:is_player() then
						obj:set_hp(obj:get_hp() - M.SCALD_DAMAGE, { type = "set_hp", from = "mod", netheraddons = "steam" })
					end
				end
				jet.inside[key], seen[key] = time, true
			end
		end
		return seen
	end

	core.register_globalstep(function(dtime)
		for i = #jets, 1, -1 do
			local jet = jets[i]
			jet.left = jet.left - dtime
			step_jet(jet, dtime)
			if jet.left <= 0 then table.remove(jets, i) end
		end
	end)

	local function rest(pos)
		core.swap_node(pos, { name = VENT })
		core.get_node_timer(pos):start(M.REST_MIN + math.random() * (M.REST_MAX - M.REST_MIN))
	end

	-- Fait bouillir un geyser tout de suite (dalles de l'Orgue des Geysers, tests)
	function M.boil(pos)
		core.swap_node(pos, { name = BOILING })
		core.sound_play("netheraddons_geyser_boil", { pos = pos, gain = 0.8, max_hear_distance = 20 }, true)
		core.add_particlespawner({
			amount = 45, time = M.BOIL, glow = 3,
			minpos = vector.offset(pos, -0.4, 0.5, -0.4), maxpos = vector.offset(pos, 0.4, 0.6, 0.4),
			minvel = { x = -0.6, y = 0.8, z = -0.6 }, maxvel = { x = 0.6, y = 2.2, z = 0.6 },
			minacc = { x = 0, y = -5, z = 0 }, maxacc = { x = 0, y = -5, z = 0 },
			minexptime = 0.4, maxexptime = 0.9, minsize = 1.5, maxsize = 3, texture = "netheraddons_bubble.png",
		})
		core.get_node_timer(pos):start(M.BOIL)
	end

	local function erupt(pos)
		-- Un portail s'est ouvert ici : l'évent se tait pour toujours
		if core.find_node_near(pos, 5, { "nether:portal", "nether:portal_alt" }) then
			core.set_node(pos, { name = "netheraddons:travertine" })
			return
		end
		core.swap_node(pos, { name = JETTING })
		core.sound_play("netheraddons_geyser_jet", { pos = pos, gain = 1, max_hear_distance = 40 }, true)
		steam(pos, 260, M.JET, 17, 12)
		steam(pos, 60, M.JET + 0.6, 5, 3)
		jets[#jets + 1] = { pos = pos, left = M.JET, inside = {}, scalded = {} }
		core.get_node_timer(pos):start(M.JET)
	end

	local function vent(name, description, hidden, light, on_timer)
		core.register_node(name, {
			description = description, tiles = {
				{ name = light and "netheraddons_geyser_vent_boiling.png" or "netheraddons_geyser_vent.png" },
				{ name = "netheraddons_travertine.png" } },
			is_ground_content = true, paramtype = light and "light" or nil, light_source = light,
			groups = { cracky = 2, not_in_creative_inventory = hidden }, drop = VENT, sounds = base.snd.stone,
			on_construct = rest, on_timer = on_timer,
		})
	end
	vent(VENT, S("Évent de geyser"), nil, nil, function(pos, elapsed)
		-- La zone vient d'être rechargée : ne pas faire jaillir tous les geysers d'un coup
		if elapsed > M.REST_MAX + 5 then return rest(pos) end
		M.boil(pos)
	end)
	vent(BOILING, S("Évent de geyser qui bout"), 1, 6, erupt)
	vent(JETTING, S("Évent de geyser en éruption"), 1, 8, rest)

	-- Les évents posés par la génération n'ont pas encore de minuteur
	core.register_lbm({
		name = "netheraddons:geyser_timers", label = "Geysers", nodenames = { VENT, BOILING, JETTING },
		run_at_every_load = true,
		action = function(pos)
			if not core.get_node_timer(pos):is_started() then rest(pos) end
		end,
	})

	return M
end
