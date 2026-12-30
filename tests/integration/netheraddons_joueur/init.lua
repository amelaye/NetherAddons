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

-- L'Alambic Noyé -----------------------------------------------------------------------------------------------------
local bosses, alembic = na.bosses, na.structures.kinds.alembic
local function find_alembic()
	local home = na.regions:find_nearest("sulfur", 0, 0, 8)
	for reach = 0, 5 do for i = -reach, reach do for j = -reach, reach do
		for _, s in ipairs(na.structures.sites(na.regions:cell(1, home.cx + i, home.cz + j))) do
			if s.kind == "alembic" then return s end
		end
	end end end
end
-- Le lieu, généré, et le joueur sur le quai
local function visit(player, load_only)
	local s, ready = find_alembic(), false
	check(s ~= nil, "un Alambic trouvé")
	na.structures.with_site(s, function() ready = true end)
	while not ready do wait(0.2) end
	local function to(x, y, z, p)
		p = p or player
		p:set_pos(vector.offset(na.structures.world(s, x, y, z), 0, -0.45, 0))
		p:set_hp(20)
	end
	if not load_only then to(0, 4, 24) end
	wait(1.5)
	return s, to
end
local function click(pos, player)
	return core.registered_nodes[core.get_node(pos).name].on_rightclick(pos, core.get_node(pos), player, ItemStack(""))
end
local function count(s, names)
	return #core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.y + 46, z = s.maxp.z }, names)
end
local function wake(player, s, to)
	to(0, 3, 8)
	local cup = na.structures.world(s, 0, 3, 6)
	wait(0.6)
	click(cup, player)
	wait(0.3)
	local early = bosses.fights[s.key] ~= nil
	click(cup, player)
	wait(0.5)
	return bosses.fights[s.key], early
end

function parts.alambic(player)
	local s, to = visit(player)
	local missing, total, odd = 0, 0, ""
	for _, cell in ipairs(na.structures.plan(s).cells) do
		total = total + 1
		local got, want = core.get_node(cell).name, core.registered_nodes[cell[6]]
		local living = got:find("flowing") or got:find("geyser") or got:find("nest") or want.walkable == false
			and got == "air"
		if got ~= cell[6] and not living then
			missing, odd = missing + 1, cell[6] .. " -> " .. got
		end
	end
	check(missing < total * 0.02, ("bâti complet : %d écarts sur %d blocs %s"):format(missing, total, odd))
	local full = 0
	for _, c in ipairs(na.structures.plan(s).chests) do
		if not core.get_meta(c.pos):get_inventory():is_empty("main") then full = full + 1 end
	end
	check(full == 2, "deux coffres garnis : " .. full)
	check(count(s, { "default:lava_flowing" }) == 0, "aucune coulée de lave")

	-- Brume écartée, Dame endormie, arène protégée
	check(soon(function() return (player:get_sky(true).fog or {}).fog_distance == 130 end),
		"la brume s'écarte près du site")
	local function lady()
		for _, obj in ipairs(core.get_objects_inside_radius(na.structures.world(s, 0, 4, 0), 12)) do
			local e = obj:get_luaentity()
			if e and e.name == n("lady_vitriol") then return e, obj end
		end
	end
	check(soon(lady), "la Dame dort au fond de la fiole")
	local e, obj = lady()
	local health = e.health
	obj:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 50 } }, vector.new(0, 0, 1))
	check(e.health == health, "endormie, elle ne craint rien")
	check(core.is_protected(na.structures.world(s, 5, 3, 0), "essai"), "arène protégée")
	check(not core.is_protected(na.structures.world(s, 0, 29, 0), "essai"), "le reste du site ne l'est pas")

	-- Écoutille fermée tant que le verre est sombre, puis les trois vannes
	local hatch = na.structures.world(s, 0, 3, 13)
	hatch = core.find_node_near(hatch, 3, { n("brass_hatch") }, true)
	check(hatch ~= nil, "l'écoutille existe")
	click(hatch, player)
	check(core.get_node(hatch).name == n("brass_hatch"), "écoutille : fermée de l'extérieur au début")
	for i, tube in ipairs(alembic.TUBES) do
		click(na.structures.world(s, unpack(tube.valve)), player)
		local ok = soon(function()
			for _, c in ipairs(alembic.bore(i)) do
				if core.get_node(na.structures.world(s, c[1], c[2], c[3])).name:find("syrup") then return false end
			end
			return true
		end)
		check(ok, "vanne " .. i .. " : le serpentin est vide")
	end
	check(soon(function() return core.get_node(na.structures.world(s, 11, 18, 0)).name ~= n("smoked_glass") end)
		and soon(function() return count(s, { n("smoked_glass") }) == 0 end), "la Grande Fiole s'éclaircit")
	click(hatch, player)
	check(core.get_node(hatch).name == n("brass_hatch_open"), "écoutille : s'ouvre ensuite")
	check(soon(function() return core.get_node(hatch).name == n("brass_hatch") end), "écoutille : se referme seule")

	-- Le toboggan : entrer dans le serpentin rouge mène à la Nef, sans blessure
	for i in ipairs(alembic.TUBES) do
		local axis = alembic.axis(i)
		to(axis[2][1], axis[2][2], axis[2][3])
		wait(0.5)
		local k, tries = 2, 0
		while k < #axis - 2 and tries < 90 do
			local goal, p = na.structures.world(s, unpack(axis[k])), player:get_pos()
			local dx, dz = goal.x - p.x, goal.z - p.z
			local far = math.sqrt(dx * dx + dz * dz)
			if far < 1.6 then k = k + 1 else
				local v = player:get_velocity()
				player:add_velocity({ x = dx / far * 4 - v.x, y = 0, z = dz / far * 4 - v.z })
				wait(0.1)
				tries = tries + 1
			end
		end
		check(k >= #axis - 2 and player:get_hp() >= 18, ("serpentin %d : on y glisse jusqu'au bout (%d/%d, %d PV)"):format(i,
			k, #axis, player:get_hp()))
	end
end

function parts.combat(player)
	local s, to = visit(player)
	soon(function() return not bosses.state(s).dirty end)
	local fight, early = wake(player, s, to)
	check(not early, "un seul geste ne la réveille pas")
	check(fight ~= nil and bosses.state(s).status == "fight", "deux gestes la réveillent")
	check(math.abs(fight.full - 320) < 1, "320 PV pour un joueur : " .. fight.full)
	check(soon(function() return bosses.bars[player:get_player_name()] ~= nil end), "barre de vie affichée")

	-- Chaque attaque : annonce, puis dommages supportables
	local function try(name, prepare)
		soon(function() return fight.attack == nil end)
		-- les flaques d'avant fausseraient la mesure
		for _, p in ipairs(core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.y + 20, z = s.maxp.z },
			{ n("vitriol_puddle") })) do core.remove_node(p) end
		fight.forced, fight.rest = name, 0
		if prepare then prepare() end
		player:set_hp(20)
		soon(function() return fight.attack and fight.attack.name == name end)
		fight.last_warning = nil
		local safe = 20
		while fight.attack and not fight.last_warning do
			safe = player:get_hp()
			wait(0.05)
		end
		local told = fight.last_warning or 0
		local lowest = 20
		for _ = 1, 45 do
			wait(0.1)
			if not fight.attack then fight.rest = 1 end -- une seule attaque à la fois : pas la suivante
			lowest = math.min(lowest, player:get_hp())
		end
		check(told >= 0.8 and safe == 20, ("%s : annoncée %.1f s à l'avance"):format(name, told))
		check(lowest < 20 and lowest > 4, ("%s : touche sans tuer (reste %d PV)"):format(name, lowest))
	end
	try("spit", function() to(6, 3, 0) end)
	-- entre elle et le centre, pour ne pas finir derrière le verre
	local function before_her(blocks)
		local p, center = fight.parts[1].object:get_pos(), na.structures.world(s, 0, 3, 0)
		local to_center = vector.new(center.x - p.x, 0, center.z - p.z)
		if vector.length(to_center) < 0.5 then to_center = vector.new(1, 0, 0) end
		player:set_pos(vector.add(vector.new(p.x, center.y, p.z), vector.multiply(vector.normalize(to_center), blocks)))
	end
	try("breath", function() before_her(4) end)
	try("charge", function() before_her(5) end)

	-- Offrandes
	local function offer(item)
		soon(function() return fight.attack == nil and (fight.full_belly or 0) <= 0 and not fight.taste end)
		fight.full_belly = 0
		player:set_wielded_item(item)
		player:set_hp(20)
		fight.parts[1]:on_rightclick(player)
	end
	offer("nether:glowstone")
	check(fight.stunned and player:get_wielded_item():is_empty(), "la lumière l'aveugle")
	fight.stunned, fight.rest = nil, 0.5
	fight.full_belly = 0
	offer("default:obsidian")
	check(soon(function() return fight.stunned end) and fight.rest >= fight.stunned - 0.3,
		"l'obsidienne : sa charge l'assomme, et elle n'attaque pas pendant ce temps")
	fight.stunned, fight.rest = nil, 0.5
	offer("default:coal_lump")
	local before = fight.parts[1].health
	check(soon(function() return fight.parts[1].health < before - 10 end), "le charbon explose dans son souffle")
	fight.full_belly = 0
	offer("default:ice")
	check(soon(function() return count(s, { n("frozen_puddle") }) > 0 end), "la glace gèle ses flaques")

	-- Deuxième phase : l'acide monte, les vannes le font redescendre
	to(13, 8, 0)
	fight.parts[1].health = fight.full * 0.55
	check(soon(function() player:set_hp(20) return fight.flood == 4 end), "l'acide monte de quatre blocs")
	check(core.get_node(na.structures.world(s, 9, 6, 0)).name == n("acid_source")
		or core.get_node(na.structures.world(s, 0, 6, 9)).name == n("acid_source"), "l'arène est noyée")
	check(core.get_node(na.structures.world(s, 13, 8, 0)).name ~= n("acid_source"), "la coursive reste au sec")
	check(soon(function() return fight.parts[1].object:get_pos().y > s.y + 4.5 end), "la Dame flotte")
	click(na.structures.world(s, 9, 8, 9), player)
	check(soon(function() player:set_hp(20) return fight.flood == 0 end), "une vanne vide l'arène")

	-- Arène vide trente secondes : elle se rendort, et rien ne traîne
	player:set_pos(na.structures.world(s, 0, 4, 26))
	fight.empty = 24
	check(soon(function() return bosses.state(s).status == "sleep" end), "arène vide : elle se rendort")
	check(soon(function() return not bosses.state(s).dirty end), "l'arène est remise en ordre")
	check(#core.find_nodes_in_area(na.structures.world(s, 0, 3, 0), na.structures.world(s, 8, 6, 0),
		{ n("acid_source") }) == 0, "plus d'acide dans l'arène")
	check(bosses.bars[player:get_player_name()] == nil, "la barre de vie a disparu")

	-- Créature supprimée par le jeu : jamais une victoire
	fight = wake(player, s, to)
	check(fight ~= nil, "elle se réveille de nouveau")
	fight.parts[1].object:remove()
	check(soon(function() return bosses.state(s).status == "sleep" end) and bosses.state(s).count == 0,
		"créature disparue : pas de victoire")
end

function parts.victoire(player)
	local s, to = visit(player)
	local name = player:get_player_name()
	soon(function() return not bosses.state(s).dirty end)
	local fight = wake(player, s, to)
	-- passer par la deuxième phase : l'acide doit avoir disparu à la victoire
	fight.parts[1].health = fight.full * 0.5
	soon(function() player:set_hp(20) return fight.flood == 4 end)
	fight.parts[1].health = fight.full * 0.2
	check(soon(function() player:set_hp(20) return #fight.parts == 3 end), "elle se divise en trois")
	local function kill(boss)
		boss.health = 1
		boss.object:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 60 } }, vector.new(0, 0, 1))
	end
	kill(fight.parts[1])
	wait(0.4)
	check(#fight.parts == 2 and fight.fuse, "une tombe : quinze secondes pour les autres")
	fight.fuse = 1
	local left = bosses.health(fight)
	check(soon(function() player:set_hp(20) return #fight.parts == 1 end), "trop tard : elles fusionnent")
	check(math.abs(bosses.health(fight) - left - 0.1 * fight.full) < 25, "et regagnent 10 % de vie")
	fight.regrouped = 1
	check(soon(function() player:set_hp(20) return #fight.parts == 3 end), "puis elle se divise encore")
	for _ = 1, 3 do kill(fight.parts[1]) wait(0.3) end
	local state = bosses.state(s)
	check(state.status == "defeated" and state.count == 1, "les trois tombées à temps : victoire")
	check(bosses.fights[s.key] == nil and bosses.bars[name] == nil, "combat clos, barre retirée")
	check(soon(function() return count(s, { n("acid_source") }) == 0 end) or count(s, { n("acid_source") }) < 40,
		"le lac n'est plus acide (" .. count(s, { n("acid_source") }) .. " restes)")
	check(soon(function() return count(s, { n("amber_glass"), n("smoked_glass") }) == 0 end),
		"les fioles s'allument en blanc")
	check(not core.is_protected(na.structures.world(s, 5, 3, 0), "essai"), "l'arène n'est plus protégée")
	check(#core.find_nodes_in_area(na.structures.world(s, -8, 3, 0), na.structures.world(s, 8, 6, 8),
		{ n("acid_source") }) == 0, "plus d'acide autour du coffre")
	-- un joueur s'installe dans l'arène vide
	local home = na.structures.world(s, -6, 3, 2)
	core.set_node(home, { name = "default:chest" })
	core.get_meta(home):get_inventory():add_item("main", "default:diamond")

	-- Coffre : le sien, une seule fois ; trophée certain
	local chest = alembic and na.structures.world(s, 5, 3, -5)
	check(core.get_node(chest).name == n("boss_chest"), "le coffre du vainqueur apparaît")
	local inv = bosses.open_chest(s, player)
	check(inv and inv:contains_item("main", n("vitriol_vial")), "la Fiole de Vitriol y est")
	inv:remove_item("main", n("vitriol_vial"))
	core.detached_inventories["netheraddons:boss_" .. name].on_take(inv)
	inv = bosses.open_chest(s, player)
	check(not inv:contains_item("main", n("vitriol_vial")) and not inv:is_empty("main"), "rouvert : pas de doublon")
	state.winners = {}
	check(bosses.open_chest(s, player) == nil, "le coffre refuse qui n'a pas combattu")

	-- La fiole : propulse son lanceur
	to(0, 3, 0)
	wait(0.5)
	local field = core.add_entity(player:get_pos(), n("vitriol_field")):get_luaentity()
	field.thrower = name
	local top, base = 0, player:get_pos().y
	for _ = 1, 15 do wait(0.1) top = math.max(top, player:get_pos().y - base) end
	check(top > 3, ("fiole : la flaque propulse à %.1f blocs"):format(top))

	-- Renaissance : jamais avec un joueur à côté, puis tout revient
	local later = os.time() + 8 * 86400
	bosses.now = function() return later end
	wait(3)
	check(bosses.state(s).status == "defeated", "pas de renaissance sous les yeux d'un joueur")
	player:set_pos({ x = 0, y = 60, z = 0 })
	check(soon(function() return bosses.state(s).status == "sleep" end), "sept jours plus tard, elle est de retour")
	wait(3)
	to(0, 4, 26)
	wait(2)
	check(soon(function() return count(s, { n("mineral_water_source") }) < 60 and count(s, { n("white_glass") }) == 0 end),
		"lac et verres d'origine")
	check(count(s, { n("syrup_red"), n("syrup_yellow"), n("syrup_green") }) > 100, "les serpentins sont pleins")
	check(core.get_node(home).name == "default:chest" and core.get_meta(home):get_inventory():contains_item("main",
		"default:diamond"), "le coffre d'un joueur dans l'arène est épargné")
	check(soon(function() return core.get_node(chest).name == "air" end), "le coffre est parti "
		.. core.get_node(chest).name)
end

-- Quatre vrais joueurs, puis arrêt du serveur en plein combat
function parts.quatre(player)
	check(soon(function() return #core.get_connected_players() == 4 end) or soon(function()
		return #core.get_connected_players() == 4 end), "quatre joueurs connectés : " .. #core.get_connected_players())
	local s, to = visit(player)
	soon(function() return not bosses.state(s).dirty end)
	local fight = wake(player, s, to)
	check(math.abs(fight.full - 320) < 1, "réveillée par un seul : 320 PV")
	fight.parts[1].health = 160
	local others = core.get_connected_players()
	for i, p in ipairs(others) do to(5 * math.cos(i * 1.6), 3, 5 * math.sin(i * 1.6), p) end
	check(soon(function()
		for _, p in ipairs(others) do p:set_hp(20) end
		return math.abs(fight.full - 800) < 1
	end), "quatre combattants : 800 PV (" .. fight.full .. ")")
	check(math.abs(bosses.health(fight) / fight.full - 0.5) < 0.03, "les renforts ne la soignent pas")
	local bars = 0
	wait(0.5)
	for _ in pairs(bosses.bars) do bars = bars + 1 end
	check(bars == 4, "quatre barres de vie : " .. bars)
	-- dix secondes de combat réel, en se soignant : aucune erreur, coût mesuré
	local worst = 0
	for _ = 1, 50 do
		for _, p in ipairs(others) do p:set_hp(20) end
		wait(0.2)
		worst = math.max(worst, core.get_server_max_lag() or 0)
	end
	log(("LAG au pire %.2f s"):format(worst))
	check(bosses.state(s).status == "fight", "le combat dure")
end
function parts.reprise(player)
	local s = visit(player)
	check(bosses.fights[s.key] == nil, "après un redémarrage, aucun combat en cours")
	check(bosses.state(s).status == "sleep" and bosses.state(s).count == 0, "ni victoire ni combat : elle dort")
	check(soon(function() return not bosses.state(s).dirty end), "l'arène est remise en ordre")
end

local started = false
core.register_on_joinplayer(function(player)
	if started then return end
	started = true
	run(function()
		wait(1)
		local part = core.settings:get("na_joueur")
		if part == "marais" or part == "creatures" then parts[part](player, scene(player)) else parts[part](player) end
		log("FIN : " .. failures .. " échec(s)")
		core.request_shutdown()
	end)
end)
