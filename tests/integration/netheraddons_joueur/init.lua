-- Exécuté dans un VRAI serveur, avec un VRAI client connecté sans fenêtre (tests/integration/run.sh). Le client calcule
-- lui-même ses déplacements : on mesure donc de vrais envols. Dernière ligne : « FIN : <n> échec(s) ».
local na = netheraddons
local failures = 0
local function log(text) core.log("action", "[itest] " .. text) end
local function check(ok, label)
	if not ok then failures = failures + 1 end
	core.log(ok and "action" or "error", "[itest] " .. (ok and "OK " or "ÉCHEC ") .. label)
end

local HALL = 12
local function n(name) return "netheraddons:" .. name end
local function set(pos, name) core.set_node(pos, { name = name }) end

-- Déroulé séquentiel : chaque étape s'écrit comme si elle pouvait attendre
local function run(fn)
	local co = coroutine.create(fn)
	local function resume(...)
		local ok, wait = coroutine.resume(co, ...)
		if not ok then
			check(false, "erreur : " .. tostring(wait) .. "\n" .. debug.traceback(co))
			log("FIN : " .. failures .. " échec(s)")
			return core.request_shutdown()
		end
		if wait then core.after(wait, resume) end
	end
	resume()
end
local wait = coroutine.yield

-- Attend qu'une chose arrive, dix secondes au plus : plus rapide qu'une pause fixe, et sûr sur une machine chargée
local function soon(fn)
	for _ = 1, 100 do
		if fn() then return true end
		wait(0.1)
	end
	return false
end

local function scene(player)
	local cell = na.regions:find_nearest("sulfur", 0, 0, 8)
	local low, high = na.regions:stage_bounds(cell.stage)
	local c = vector.new(cell.x, math.floor((low + high) / 2), cell.z)
	local minp, maxp = vector.offset(c, -HALL - 2, -4, -HALL - 2), vector.offset(c, HALL + 2, 26, HALL + 2)
	local ready = false
	-- large : un voisin généré plus tard réécrirait la bordure de la scène
	core.emerge_area(vector.offset(minp, -40, -40, -40), vector.offset(maxp, 40, 40, 40), function(_, _, left)
		if left == 0 then ready = true end
	end)
	while not ready do wait(0.2) end
	local function clean()
		local vm = core.get_voxel_manip(minp, maxp)
		local emin, emax = vm:get_emerged_area()
		local area, data = VoxelArea:new({ MinEdge = emin, MaxEdge = emax }), vm:get_data()
		local air, crust = core.get_content_id("air"), core.get_content_id(n("sulfur_crust"))
		for i in area:iterp(minp, maxp) do
			local p = area:position(i)
			local inside = math.max(math.abs(p.x - c.x), math.abs(p.z - c.z)) <= HALL and p.y > c.y and p.y < c.y + 25
			data[i] = inside and air or crust
		end
		vm:set_data(data)
		vm:write_to_map()
		for _, obj in ipairs(core.get_objects_inside_radius(c, 60)) do if not obj:is_player() then obj:remove() end end
	end
	local function put(x, y, z)
		player:set_pos(vector.offset(c, x, y, z))
		player:set_hp(20)
	end
	return c, clean, put
end

local parts = {}

function parts.marais(player, c, clean, put)
	local function at(x, y, z) return vector.offset(c, x, y, z) end
	local name, sky_before = player:get_player_name(), player:get_sky(true)
	clean()
	put(0, 0.6, 0)
	soon(function() return (player:get_sky(true).fog or {}).fog_distance == 60 end)

	-- Ambiance
	local sky = player:get_sky(true)
	check(sky.type == "plain" and sky.fog and sky.fog.fog_distance == 60, "brouillard du marais : vue à "
		.. tostring(sky.fog and sky.fog.fog_distance))
	core.registered_chatcommands.nether_ambiance.func(name, "doux")
	soon(function() return player:get_sky(true).fog.fog_distance == 120 end)
	check(player:get_sky(true).fog.fog_distance == 120, "ambiance douce : vue à " .. player:get_sky(true).fog.fog_distance)
	core.registered_chatcommands.nether_ambiance.func(name, "normal")

	-- Geyser : signal, envol, dégâts
	set(at(0, 0, 0), n("geyser_vent"))
	put(0, 0.6, 0)
	wait(0.5)
	na.geysers.boil(at(0, 0, 0))
	wait(2.5)
	check(player:get_pos().y < c.y + 1, "geyser : trois secondes de signal avant le jet")
	local top = 0
	for _ = 1, 40 do
		wait(0.1)
		top = math.max(top, player:get_pos().y - c.y - 0.5)
	end
	check(top > 9.5 and top < 14.5, ("geyser : envol à %.1f blocs"):format(top))
	wait(2)
	check(player:get_hp() >= 17, "geyser : bien visé, presque sans dommage (" .. player:get_hp() .. " PV)")

	-- Boue
	for x = -2, 2 do for z = 3, 7 do set(at(x, 0, z), n("sulfur_mud")) end end
	put(0, 0.6, 5)
	check(soon(function() return player:get_physics_override().speed_walk < 0.9 end), "la boue ralentit")
	put(6, 0.6, 5)
	check(soon(function() return player:get_physics_override().speed_walk == 1 end), "au sec, la vitesse revient")

	-- Gaz : cinq secondes de grâce, puis un point de vie par seconde ; une flamme fait tout sauter sans rien casser
	local cells = {}
	for x = -2, 2 do for y = 1, 2 do for z = -2, 2 do cells[#cells + 1] = at(x - 7, y, z) end end end
	core.bulk_set_node(cells, { name = n("sulfur_gas") })
	set(at(-7, 1, 3), "default:glass")
	put(-7, 0.6, 0)
	wait(3.5)
	check(player:get_hp() == 20, "gaz : pas de dommage avant cinq secondes")
	wait(5.2)
	check(player:get_hp() <= 18 and player:get_hp() >= 14, "gaz : dommages lents ensuite (" .. player:get_hp() .. " PV)")
	player:set_hp(20)
	player:set_wielded_item("default:torch")
	wait(0.8)
	check(core.get_node(at(-7, 1, 0)).name == n("sulfur_gas"), "gaz : la flamme crépite d'abord")
	check(soon(function() return core.get_node(at(-7, 1, 0)).name == "air" end), "gaz : la nappe a explosé")
	check(player:get_hp() <= 16 and player:get_hp() >= 14, "gaz : l'explosion coûte 4 PV (" .. player:get_hp() .. ")")
	check(core.get_node(at(-7, 1, 3)).name == "default:glass", "gaz : aucun bloc détruit")
	core.bulk_set_node(cells, { name = n("sulfur_gas") })
	player:set_wielded_item(n("blue_torch"))
	put(-7, 0.6, 0)
	wait(2.6)
	check(core.get_node(at(-7, 1, 0)).name == n("sulfur_gas"), "gaz : la torche bleue ne l'enflamme pas")
	core.bulk_set_node(cells, { name = "air" })
	player:set_wielded_item("")

	-- Acide, nénuphar, bottes, vasque
	for x = 5, 9 do for z = -9, -5 do set(at(x, 0, z), n("acid_source")) set(at(x, -1, z), n("travertine")) end end
	set(at(7, 1, -7), n("sulfur_lily"))
	put(7, 0.7, -7)
	wait(1.5)
	check(core.get_node(at(7, 1, -7)).name == n("sulfur_lily") and player:get_hp() == 20, "nénuphar : porte d'abord")
	check(soon(function() return core.get_node(at(7, 1, -7)).name == n("sulfur_lily_sunk") end),
		"nénuphar : coule après trois secondes")
	soon(function() return player:get_hp() < 20 end)
	check(player:get_hp() < 20, "acide : brûle sans protection (" .. player:get_hp() .. " PV)")
	player:get_inventory():add_item("main", n("boots_waxed"))
	wait(1.2)
	player:set_hp(20)
	wait(3)
	check(player:get_hp() == 20, "acide : les bottes cirées protègent")
	player:get_inventory():set_list("main", {})
	wait(1.3)
	set(at(0, 0, -8), n("mineral_water_source"))
	set(at(0, -1, -8), n("travertine"))
	put(0, -0.4, -8)
	player:set_hp(10)
	check(soon(function() return player:get_hp() > 10 end), "vasque : l'eau minérale soigne doucement")

	-- Sortie du Nether : tout est rendu
	player:set_pos({ x = 0, y = 60, z = 0 })
	soon(function() return next(na.players.state) == nil end)
	local after = player:get_sky(true)
	check(after.type == sky_before.type and core.serialize(after.fog) == core.serialize(sky_before.fog),
		"le ciel d'origine revient")
	check(next(na.players.state) == nil, "plus rien n'est suivi hors du Nether")
end

function parts.creatures(player, c, clean, put)
	local function at(x, y, z) return vector.offset(c, x, y, z) end
	clean()
	put(0, 0.6, 0)
	wait(0.5)
	local function spawn(kind, x, z, yaw)
		local obj = core.add_entity(at(x, 0.6, z), n(kind))
		local entity = obj:get_luaentity()
		if yaw then -- mobs_redo tourne chaque nouvelle créature au hasard, en douceur : on l'arrête
			entity.target_yaw, entity.delay = yaw, 0
			obj:set_yaw(yaw)
		end
		return obj, entity
	end
	local obj, slug = spawn("shade_slug", 2, 0)
	player:set_wielded_item("nether:glowstone 3")
	slug:on_rightclick(player)
	check(slug.diet == "light" and player:get_wielded_item():get_count() == 2, "Bavombre : avale la pierre lumineuse")
	put(-8, 0.6, 0)
	wait(3.5)
	check(vector.distance(obj:get_pos(), player:get_pos()) < 6, ("Bavombre : suit son hôte (à %.1f blocs)"):format(
		vector.distance(obj:get_pos(), player:get_pos())))
	check(core.find_node_near(obj:get_pos(), 3, { n("slug_light") }) ~= nil, "Bavombre : éclaire en chemin")
	for x = -3, 3 do for z = -3, 3 do set(at(x, 0, z), n("acid_source")) set(at(x, -1, z), n("travertine")) end end
	obj:set_pos(at(0, 0.6, 0))
	player:set_wielded_item("default:ice")
	slug:on_rightclick(player)
	wait(1)
	check(#core.find_nodes_in_area(at(-4, 0, -4), at(4, 0, 4), { n("cured_acid") }) > 3, "Bavombre : fige l'acide")
	obj:remove()
	wait(11)
	check(#core.find_nodes_in_area(at(-4, 0, -4), at(4, 0, 4), { n("cured_acid") }) == 0, "l'acide redevient liquide")
	local glow = core.find_node_near(at(-4, 1, 0), 9, { n("slug_light") })
	check(glow == nil, "la lueur s'éteint seule " .. (glow and core.pos_to_string(vector.subtract(glow, c)) .. " minuteur "
		.. dump(core.get_node_timer(glow):is_started()) or ""))
	clean()
	player:set_wielded_item("")

	-- Crapeyser : devant, brûlure ; derrière, envol
	put(0, 0.6, 0)
	wait(0.6)
	local toad
	obj, toad = spawn("steam_toad", 0, 2, math.pi) -- il regarde vers -z, donc vers le joueur
	toad.custom_attack(toad)
	wait(1.7)
	check(player:get_hp() <= 17 and player:get_hp() >= 14, "Crapeyser : brûle devant lui (" .. player:get_hp() .. " PV)")
	obj:remove()
	put(0, 0.6, 0)
	wait(1.5)
	obj, toad = spawn("steam_toad", 0, -1.6, math.pi)
	put(0, 0.6, 0)
	wait(0.3)
	toad.custom_attack(toad)
	local top = 0
	for _ = 1, 30 do
		wait(0.1)
		top = math.max(top, player:get_pos().y - c.y - 0.5)
	end
	check(top > 9, ("Crapeyser : envol dans son dos à %.1f blocs"):format(top))
	obj:remove()
	wait(1.5)

	-- Échassier : ignore l'immobile, remarque le coureur
	put(-6, 0.6, 0)
	wait(1)
	local wader
	obj, wader = spawn("one_eyed_wader", 1, 0, math.pi / 2) -- vers -x
	wait(2.5)
	check(wader.state ~= "attack" and (wader.alert or 0) == 0, "Échassier : ne voit pas un joueur immobile")
	obj:set_yaw(math.pi / 2)
	local noticed = false
	for i = 1, 24 do
		player:add_velocity({ x = 0, y = 0, z = (math.floor(i / 6) % 2 == 0 and 5 or -5) - player:get_velocity().z })
		wait(0.1)
		noticed = noticed or (wader.alert or 0) > 0 or wader.state == "attack"
	end
	check(noticed, "Échassier : remarque un joueur qui court")
	wait(5)
	check(wader.state ~= "attack", "Échassier : oublie qui s'arrête")
	obj:remove()

	-- Fielleux : prend la silhouette, enveloppe l'immobile, craint la flamme
	put(0, 0.6, 0)
	wait(0.5)
	obj = spawn("gall_wraith", 7, 0)
	wait(3)
	check(obj:get_properties().mesh == player:get_properties().mesh, "Fielleux : prend la silhouette du joueur")
	soon(function() return player:get_hp() < 20 end)
	check(player:get_hp() < 20, "Fielleux : enveloppe celui qui s'arrête (" .. player:get_hp() .. " PV)")
	player:set_wielded_item("default:torch")
	check(soon(function() return not obj:get_pos() end), "Fielleux : une flamme le fait exploser")
	player:set_wielded_item("")

end

-- Leurs mécanismes, sur de vrais bâtiments générés
function parts.lieux(player)
	local home, sites = na.regions:find_nearest("sulfur", 0, 0, 8), {}
	for i = -2, 2 do for j = -2, 2 do
		for _, s in ipairs(na.structures.sites(na.regions:cell(1, home.cx + i, home.cz + j))) do
			sites[s.kind] = sites[s.kind] or s
		end
	end end
	local kinds = na.structures.kinds
	for _, kind in ipairs({ "baths", "maw", "caravan" }) do
		local s = sites[kind]
		check(s ~= nil, kind .. " : un lieu trouvé")
		if s then
			local done = false
			core.emerge_area(s.minp, s.maxp, function(_, _, left) if left == 0 then done = true end end)
			while not done do wait(0.2) end
			player:set_pos(vector.offset(vector.new(s.x, s.y, s.z), 0, 2.5, 0))
			wait(1)
			local chests, full = core.find_nodes_in_area(s.minp, s.maxp, { "default:chest" }), 0
			for _, p in ipairs(chests) do if not core.get_meta(p):get_inventory():is_empty("main") then full = full + 1 end end
			check(#chests == 1 and full == 1, kind .. " : un coffre garni")
			local missing, replaceable, odd = 0, 0, ""
			for _, cell in ipairs(na.structures.plan(s).cells) do
				replaceable = replaceable + 1
				local got = core.get_node({ x = cell[1], y = cell[2], z = cell[3] }).name
				-- le socle s'appuie sur la roche profonde, qu'on ne remplace jamais ; une plante peut avoir été emportée
				local want = core.registered_nodes[core.get_name_from_content_id(cell[4])]
				local footing = got == "nether:rack_deep" and want.walkable ~= false
				if core.get_content_id(got) ~= cell[4] and not got:find("flowing") and not footing then
					missing, odd = missing + 1, want.name .. " -> " .. got
				end
			end
			check(missing < replaceable * 0.03, ("%s : complet, %d écarts sur %d blocs %s"):format(kind, missing,
				replaceable, odd))
		end
	end
	if sites.baths then
		local s, baths = sites.baths, kinds.baths
		player:set_pos(vector.new(s.x, s.y + 3, s.z + 10))
		wait(1)
		local function valve(i)
			local found = core.find_nodes_in_area(s.minp, s.maxp, { n("bath_valve"), n("bath_valve_open") })
			for _, p in ipairs(found) do
				if baths.valve_index(s, p) == i then
					return core.registered_nodes[core.get_node(p).name].on_rightclick(p, nil, player)
				end
			end
		end
		local first, second = baths.secret(s)
		local wrong = 1
		while wrong == first or wrong == second do wrong = wrong + 1 end
		valve(first) valve(wrong)
		wait(3.5)
		check(not baths.is_revealed(s), "bains : un mauvais mélange ne donne rien")
		valve(wrong) valve(second)
		wait(4)
		check(baths.is_revealed(s), "bains : le bon mélange découvre la mosaïque")
		check(#core.find_nodes_in_area(s.minp, s.maxp, { n("travertine_seal") }) == 0, "bains : la niche s'ouvre")
		wait(1.5)
		check(#core.find_nodes_in_area(vector.offset(vector.new(s.x, s.y, s.z), -5, -2, -5),
			vector.offset(vector.new(s.x, s.y, s.z), 5, 0, 5), { "group:liquid" }) == 0, "bains : la piscine reste vide")
	end
	if sites.maw then
		local s, maw = sites.maw, kinds.maw
		player:set_pos(vector.new(s.x, s.y + 1, s.z))
		wait(1)
		local tune = maw.tune(s)
		for _, i in ipairs({ 1, 2, 3 }) do core.registered_nodes[n("singing_stalactite")].on_punch(maw.pipe_at(s, i)) end
		wait(1.5)
		check(not maw.is_open(s), "gueule : de fausses notes n'ouvrent rien")
		for _, i in ipairs(tune) do
			core.registered_nodes[n("singing_stalactite")].on_punch(maw.pipe_at(s, i))
			wait(0.2)
		end
		wait(1.5)
		check(maw.is_open(s), "gueule : l'air rejoué fait céder la dalle")
	end
	if sites.caravan then
		local s = sites.caravan
		local book = core.find_nodes_in_area(s.minp, s.maxp, { n("herbalist_notebook") })[1]
		check(book ~= nil, "roulotte : le carnet est sur l'établi")
		if book then core.registered_nodes[n("herbalist_notebook")].on_rightclick(book, nil, player) end
	end
end

core.register_on_joinplayer(function(player)
	run(function()
		wait(1)
		local part = core.settings:get("na_joueur")
		if part == "lieux" then parts.lieux(player) else parts[part](player, scene(player)) end
		log("FIN : " .. failures .. " échec(s)")
		core.request_shutdown()
	end)
end)
