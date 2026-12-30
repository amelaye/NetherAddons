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

local function scene(player, biome)
	local cell = na.regions:find_nearest(biome or "sulfur", 0, 0, 8)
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
	local sky_before = player:get_sky(true)
	clean()
	put(0, 0.6, 0)
	wait(3)
	check(core.serialize(player:get_sky(true)) == core.serialize(sky_before), "marais : pas de brume, le ciel est intact")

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
local function find_big(kind)
	local home = na.regions:find_nearest(na.structures.kinds[kind].biome, 0, 0, 8)
	for reach = 0, 5 do for i = -reach, reach do for j = -reach, reach do
		for _, s in ipairs(na.structures.sites(na.regions:cell(home.stage, home.cx + i, home.cz + j))) do
			if s.kind == kind then return s end
		end
	end end end
end
-- Le lieu, généré, et le joueur sur le quai
local function visit(player, kind)
	kind = kind or "alembic"
	local s, ready = find_big(kind), false
	check(s ~= nil, "un lieu trouvé : " .. kind)
	-- deux fois : sur une machine chargée, les premiers blocs sont déjà déchargés quand le dernier est généré
	na.structures.with_site(s, function() na.structures.with_site(s, function() ready = true end) end)
	while not ready do wait(0.2) end
	local function to(x, y, z, p)
		p = p or player
		p:set_pos(vector.offset(na.structures.world(s, x, y, z), 0, -0.45, 0))
		p:set_hp(20)
	end
	if kind == "nave" then to(0, 2, 10) elseif kind == "palace" then to(0, 1, 6)
	elseif kind == "clockzero" then to(6, 1, 6) else to(0, 4, 24) end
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

	-- Dame endormie, arène protégée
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

-- Cimetière des Titans
function parts.titans(player)
	local c, clean, put = scene(player, "titans")
	local function at(x, y, z) return vector.offset(c, x, y, z) end
	clean()
	put(0, 0.6, 0)
	wait(3)
	check(player:get_sky(true).type ~= "plain", "cimetière : pas de brouillard, le ciel d'origine est intact")
	local function spawn(kind, x, z, yaw)
		local obj = core.add_entity(at(x, 0.6, z), n(kind))
		local entity = obj:get_luaentity()
		if yaw then
			entity.target_yaw, entity.delay = yaw, 0
			obj:set_yaw(yaw)
		end
		return obj, entity
	end
	local function hit(obj, from)
		player:set_pos(from)
		wait(0.6)
		obj:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 10 } }, vector.new(0, 0, 1))
	end

	-- Porte-crâne : invulnérable de face, pas de dos
	local obj, e = spawn("skull_bearer", 0, 0, 0) -- regarde vers +z
	mobs:set_ai(e, false)
	hit(obj, at(0, 0.6, 2.5))
	check(e.health == 40, "Porte-crâne : de face, rien (" .. e.health .. " PV)")
	e.attack, e.state, e.heading = nil, "stand", nil
	obj:set_yaw(0)
	hit(obj, at(0, 0.6, -2.5))
	check(e.health < 40, "Porte-crâne : dans le dos, touché (" .. e.health .. " PV)")
	obj:remove()

	-- Croque-moelle : en meute, craint la lumière tenue à la main
	put(0, 0.6, -6)
	obj, e = spawn("marrow_cruncher", 0, 0)
	local function pack()
		local size = 0
		for _, o in ipairs(core.get_objects_inside_radius(c, 16)) do
			local ent = o:get_luaentity()
			if ent and ent.name == n("marrow_cruncher") then size = size + 1 end
		end
		return size
	end
	check(soon(function() return pack() >= 3 end) and pack() <= 5, "Croque-moelle : une meute de " .. pack())
	player:set_wielded_item("default:meselamp")
	check(soon(function() return not obj:get_pos() or e.scared end), "Croque-moelle : fuit une lampe tenue à la main")
	wait(1.5)
	check(player:get_hp() == 20, "Croque-moelle : tenu à distance (" .. player:get_hp() .. " PV)")
	player:set_wielded_item("")
	check(soon(function() return player:get_hp() < 20 end), "Croque-moelle : sans lampe, il mord")
	clean()

	-- Carillonneur : ne voit pas qui est loin, sonne et réveille
	put(0, 0.6, -5)
	local wader, w = spawn("steam_toad", 9, 9)
	obj, e = spawn("bell_spine", 0, 2)
	e.quiet = 0
	check(soon(function() return e.warning end), "Carillonneur : se dresse avant de sonner")
	check(soon(function() return w.state == "attack" end), "Carillonneur : sa cloche appelle les créatures")
	wader:remove()
	obj:remove()

	-- Fossoyeur : enterre, garde, gronde, puis se fâche
	put(-6, 0.6, 0)
	obj, e = spawn("gravedigger", 0, 0)
	local item = core.add_item(at(3, 1, 0), "default:diamond 3")
	wait(0.3)
	item:get_luaentity().age = 60
	local mound
	check(soon(function()
		mound = core.find_node_near(at(3, 1, 0), 3, { n("burial_mound") }, true)
		return mound
	end) or soon(function()
		mound = core.find_node_near(at(3, 1, 0), 3, { n("burial_mound") }, true)
		return mound
	end), "Fossoyeur : enterre ce qui traîne")
	if mound then
		check(core.get_meta(mound):get_inventory():contains_item("main", "default:diamond 3"),
			"Fossoyeur : le tas garde tout")
		core.node_dig(mound, core.get_node(mound), player)
		wait(0.5)
		local back = 0
		for _, o in ipairs(core.get_objects_inside_radius(mound, 4)) do
			local ent = o:get_luaentity()
			if ent and ent.name == "__builtin:item"
				and ent.itemstring:find("diamond") then back = ItemStack(ent.itemstring):get_count() end
		end
		back = back + (player:get_inventory():contains_item("main", "default:diamond 3") and 3 or 0)
		check(back == 3 and e.state ~= "attack", "Fossoyeur : creuser son tas rend tout, sans le fâcher")
	end
	-- tas presque plein : rien ne se perd, rien ne se crée
	clean() -- les diamants de l'étape d'avant fausseraient le compte
	player:get_inventory():set_list("main", {})
	obj, e = spawn("gravedigger", 0, 0)
	mound = at(3, 1, 3)
	set(mound, n("burial_mound"))
	local store = core.get_meta(mound):get_inventory()
	for i = 1, 31 do store:set_stack("main", i, "default:stone 99") end
	store:set_stack("main", 32, "default:diamond 98")
	item = core.add_item(at(3, 1, 4), "default:diamond 50")
	wait(0.3)
	item:get_luaentity().age = 60
	e.done, e.goal, e.digging = 0, nil, nil
	soon(function() return store:contains_item("main", "default:diamond 99") end)
	wait(0.5)
	local total = 0
	for _, stack in ipairs(store:get_list("main")) do
		if stack:get_name() == "default:diamond" then total = total + stack:get_count() end
	end
	for _, o in ipairs(core.get_objects_inside_radius(mound, 6)) do
		local ent = o:get_luaentity()
		if ent and ent.name == "__builtin:item"
			and ent.itemstring:find("diamond") then total = total + ItemStack(ent.itemstring):get_count() end
	end
	check(total == 148 and store:contains_item("main", "default:diamond 99"),
		"Fossoyeur : tas plein, ni perte ni doublon (" .. total .. ")")
	store:set_list("main", {})
	set(mound, "air")
	player:set_pos(at(0, 0.6, -5))
	obj:set_pos(at(0, 0.6, 0))
	wait(0.8)
	for i = 1, 2 do
		set(at(i, 1, -4), n("petrified_bone"))
		core.node_dig(at(i, 1, -4), core.get_node(at(i, 1, -4)), player)
		if i == 1 then check(e.state ~= "attack", "Fossoyeur : au premier os, il gronde seulement") end
	end
	check(soon(function() return e.state == "attack" end), "Fossoyeur : au second, il lève sa pelle")
	obj:remove()
	clean()

	-- Poudre d'os
	set(at(2, 0, 2), n("funeral_moss"))
	for x = 0, 4 do for z = 0, 4 do set(at(x, 0, z), n("funeral_moss")) end end
	local meal = ItemStack(n("bone_meal") .. " 5")
	for _ = 1, 4 do
		meal = core.registered_items[n("bone_meal")].on_place(meal, player, { type = "node", under = at(2, 0, 2),
			above = at(2, 1, 2) })
	end
	check(#core.find_nodes_in_area(at(0, 1, 0), at(4, 1, 4), { n("grave_grass"), n("ossicle_flower") }) > 0,
		"la poudre d'os fait pousser la mousse")
end

function parts.tombes(player)
	-- Les trois petits lieux
	local home, sites = na.regions:find_nearest("titans", 0, 0, 8), {}
	for i = -3, 3 do for j = -3, 3 do for _, stage in ipairs({ 1, 2 }) do
		for _, s in ipairs(na.structures.sites(na.regions:cell(stage, home.cx + i, home.cz + j))) do
			sites[s.kind] = sites[s.kind] or s
		end
	end end end
	local kinds = na.structures.kinds
	for _, kind in ipairs({ "orchestra", "chalet", "knucklebones" }) do
		local s, ready = sites[kind], false
		check(s ~= nil, kind .. " : un lieu trouvé")
		core.emerge_area(s.minp, s.maxp, function(_, _, left) if left == 0 then ready = true end end)
		while not ready do wait(0.2) end
		player:set_pos(vector.new(s.x, s.y + 1, s.z))
		wait(0.8)
		local plan, wrong = na.structures.plan(s), 0
		for _, cell in ipairs(plan.cells) do
			local got = core.get_node(cell).name
			if got ~= cell[6] and got ~= "nether:rack_deep" then wrong = wrong + 1 end
		end
		check(wrong < #plan.cells * 0.02, ("%s : complet, %d écarts sur %d"):format(kind, wrong, #plan.cells))
		check(not core.get_meta(plan.chests[1].pos):get_inventory():is_empty("main"), kind .. " : coffre garni")
	end
	-- Orchestre : frapper les côtes dans l'ordre de la stèle
	local s, orchestra = sites.orchestra, kinds.orchestra
	local ribs = {}
	for _, cell in ipairs(na.structures.plan(s).cells) do
		local i = cell.what and tonumber(cell.what:match("^rib(%d)$"))
		if i then ribs[i] = ribs[i] or vector.new(cell.x, cell.y, cell.z) end
	end
	player:set_pos(vector.new(s.x, s.y + 1, s.z))
	wait(1)
	for i = 1, 5 do core.registered_nodes[n("singing_bone")].on_punch(ribs[i]) end
	local order = orchestra.order(s)
	if table.concat(order) ~= "12345" then
		wait(2)
		check(not orchestra.is_open(s), "orchestre : un ordre quelconque ne donne rien")
	end
	for _, i in ipairs(order) do core.registered_nodes[n("singing_bone")].on_punch(ribs[i]) wait(0.2) end
	check(soon(function() return orchestra.is_open(s) end), "orchestre : l'ordre de la stèle ouvre la cache")
	-- Osselets : une solution existe toujours, on la trouve à la main
	local k = kinds.knucklebones
	s = sites.knucklebones
	player:set_pos(vector.new(s.x, s.y + 1, s.z + 9))
	wait(1)
	local faces, solution = {}, nil
	for i = 1, 5 do faces[i] = k.face(s, i) end
	for code = 0, 3 ^ 5 - 1 do
		local t, all = {}, true
		for i = 1, 5 do t[i] = math.floor(code / 3 ^ (i - 1)) % 3 end
		for i = 1, 5 do if (faces[i] + t[i] + t[(i - 2) % 5 + 1]) % 3 ~= 0 then all = false end end
		if all then solution = t break end
	end
	check(solution ~= nil, "osselets : la partie est gagnable")
	for i = 1, 5 do for _ = 1, solution[i] do k.toss(s, i) end end
	check(soon(function() return k.is_open(s) end), "osselets : la main s'ouvre")
end

function parts.nef(player)
	local s, to = visit(player, "nave")
	local nave = na.structures.kinds.nave
	local plan, wrong, odd = na.structures.plan(s), 0, ""
	for _, cell in ipairs(plan.cells) do
		local got = core.get_node(cell).name
		if got ~= cell[6] and not got:find("nest") and core.registered_nodes[cell[6]].walkable ~= false then
			wrong, odd = wrong + 1, cell[6] .. " -> " .. got
		end
	end
	check(wrong < #plan.cells * 0.01, ("bâtie : %d écarts sur %d blocs %s"):format(wrong, #plan.cells, odd))
	check(#core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.y + 40, z = s.maxp.z }, { "default:lava_flowing" }) == 0,
		"aucune coulée de lave")
	local clappers = {}
	for _, cell in ipairs(plan.cells) do if cell.what == "clapper" then clappers[#clappers + 1] = cell end end
	check(#clappers == 3, "trois battants dans les cryptes")

	-- Chaque cellule des cryptes est accessible depuis l'escalier : on parcourt l'air à pied, sans creuser
	local start = vector.round(na.structures.world(s, -10, -5, 18))
	local queue, seen, head = { start }, { [core.hash_node_position(start)] = true }, 1
	while queue[head] and #queue < 9000 do
		for _, d in ipairs({ { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }) do
			local p = vector.offset(queue[head], d[1], d[2], d[3])
			local key, def = core.hash_node_position(p), core.registered_nodes[core.get_node(p).name]
			if not seen[key] and p.y < s.y and (def.walkable == false or def.name:find("clapper")
				or def.name:find("^stairs:")) then
				seen[key] = true
				queue[#queue + 1] = p
			end
		end
		head = head + 1
	end
	local reached = 0
	for _, cell in ipairs(clappers) do if seen[core.hash_node_position(cell)] then reached = reached + 1 end end
	check(reached == 3, "les trois battants sont accessibles à pied : " .. reached)

	-- La cloche
	check(not nave.is_gate_open(s), "la grille est fermée")
	local bones = #core.find_nodes_in_area(na.structures.world(s, 20, 5, -5), na.structures.world(s, 23, 20, 20),
		{ "air" })
	for _, k in ipairs(nave.SOCKETS) do
		local pos = na.structures.world(s, k[1], 1, k[2])
		core.registered_nodes[n("clapper_socket")].on_rightclick(pos, core.get_node(pos), player,
			ItemStack(n("bone_clapper")))
	end
	wait(4.6)
	check(player:get_hp() == 20, "le titan respire sans blesser personne")
	check(soon(function() return nave.is_gate_open(s) end), "la grille s'ouvre")
	wait(1)
	wrong = 0
	for _, cell in ipairs(plan.cells) do
		if cell.what and cell.what:find("^rib") and core.get_node(cell).name ~= cell[6] and cell[6] ~= n("marrow_glow") then
			wrong = wrong + 1
		end
	end
	check(wrong < 12, "les côtes sont revenues à leur place (" .. wrong .. " écarts, " .. bones .. ")")
	local back = 0
	for _, o in ipairs(core.get_objects_inside_radius(na.structures.world(s, 0, 2, 2), 8)) do
		local ent = o:get_luaentity()
		if ent and ent.name == "__builtin:item" and ent.itemstring:find("bone_clapper") then
			back = back + ItemStack(ent.itemstring):get_count()
		end
	end
	local inv = player:get_inventory()
	for _, stack in ipairs(inv:get_list("main")) do
		if stack:get_name() == n("bone_clapper") then back = back + stack:get_count() end
	end
	check(back == 3, "les trois battants retombent : " .. back)
	to(0, 1, -30)
	wait(1)
	check(player:get_hp() == 20, "on entre dans le bassin")
end

local function carve(player, s, to)
	to(0, 1, -34)
	wait(0.6)
	local pos = na.structures.world(s, 0, 1, -37)
	click(pos, player)
	wait(0.2)
	local early = bosses.fights[s.key] ~= nil
	click(pos, player)
	wait(0.5)
	return bosses.fights[s.key], early
end
local function strike(boss, player, amount)
	boss.object:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = amount } }, vector.new(0, 0, 1))
end
local function limbs(fight)
	local list, body = {}, nil
	for _, b in ipairs(fight.parts) do if b.limb then list[#list + 1] = b else body = b end end
	return list, body
end

function parts.colosse(player)
	local s, to = visit(player, "nave")
	soon(function() return not bosses.state(s).dirty end)
	local fight, early = carve(player, s, to)
	check(not early and fight ~= nil, "deux coups de ciseau l'éveillent, pas un seul")
	local arms, body = limbs(fight)
	check(#arms == 2 and math.abs(bosses.health(fight) - 480) < 1, "deux bras hors barre de vie, 480 PV au buste")

	local function try(name, prepare)
		soon(function() return fight.attack == nil end)
		fight.last_warning = nil
		fight.forced, fight.rest = name, 0
		if prepare then prepare() end
		player:set_hp(20)
		soon(function() return fight.attack and fight.attack.name == name end)
		local safe = 20
		while fight.attack and not fight.last_warning do
			safe = math.min(safe, player:get_hp())
			wait(0.05)
		end
		local lowest = 20
		for _ = 1, 25 do
			wait(0.1)
			lowest = math.min(lowest, player:get_hp())
			if not fight.attack then fight.rest = 1 end
		end
		return fight.last_warning or 0, safe, lowest
	end
	for _, name in ipairs({ "slam", "sweep" }) do
		local told, safe, lowest = try(name, function() to(0, 1, -36) end)
		check(told >= 0.8 and safe == 20, ("%s : annoncé %.1f s à l'avance"):format(name, told))
		check(lowest < 20 and lowest > 6, ("%s : touche sans tuer (reste %d PV)"):format(name, lowest))
	end
	-- derrière un pilier, le balayage ne passe pas
	local _, _, lowest = try("sweep", function() to(6.2, 1, -29.2) end)
	check(lowest == 20, "un pilier arrête le bras (" .. lowest .. " PV)")

	-- Bras coupés : la poitrine se découvre
	local before = body.health
	strike(body, player, 40)
	local guarded = before - body.health
	arms = limbs(fight)
	for _, arm in ipairs(arms) do arm.health = 1 strike(arm, player, 40) end
	wait(0.4)
	check(#limbs(fight) == 0 and bosses.state(s).status == "fight", "les deux bras tombent, le combat continue")
	before = body.health
	strike(body, player, 40)
	check(before - body.health > guarded * 1.7, ("sans bras, il encaisse %d au lieu de %d"):format(before - body.health,
		guarded))

	-- Réparation
	local function pillars() return #core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.y + 20, z = s.maxp.z },
		{ n("pillar_bone") }) end
	local full = pillars()
	body.health = fight.full * 0.6
	fight.mend_wait = 0
	check(soon(function() player:set_hp(20) return #limbs(fight) == 1 end), "il arrache un pilier pour se refaire un bras")
	check(pillars() < full, "le pilier a disparu")
	-- briser les piliers avant lui
	for _, c in ipairs(na.structures.kinds.nave.pillars()) do
		for _ = 1, 5 do
			local pos = na.structures.world(s, c[1], 3, c[2])
			local def = core.registered_nodes[core.get_node(pos).name]
			if def.name == n("pillar_bone") then def.on_punch(pos, nil, player) end
		end
	end
	check(pillars() == 0, "cinq coups brisent un pilier")
	for _, arm in ipairs((limbs(fight))) do arm.health = 1 strike(arm, player, 40) end
	fight.attack, fight.rest, fight.mend_wait = nil, 0, 0
	check(soon(function() player:set_hp(20) return fight.stunned end) and #limbs(fight) == 0,
		"sans pilier, il tire dans le vide")

	-- La main tendue, puis le coup
	body.health = fight.full * 0.15
	check(soon(function() return fight.mercy end), "à 20 %, il tend la main")
	strike(body, player, 100)
	check(bosses.fights[s.key] ~= nil, "un coup donné dans l'élan ne compte pas")
	player:set_hp(20)
	wait(3.5)
	check(player:get_hp() == 20, "il n'attaque plus")
	strike(body, player, 1)
	wait(0.4)
	local state = bosses.state(s)
	check(state.status == "defeated" and state.ending == nil, "le frapper finit le combat")
	local inv = bosses.open_chest(s, player)
	check(inv and inv:contains_item("main", n("unfinished_fist")), "vaincu : le Poing inachevé")
	check(soon(function() return core.get_node(na.structures.world(s, 0, 1, -34)).name == n("boss_chest") end),
		"coffre posé")

	-- Renaissance : piliers, grille, lutrins, battants reviennent
	bosses.now = function() return os.time() + 8 * 86400 end
	player:set_pos({ x = 0, y = 60, z = 0 })
	check(soon(function() return bosses.state(s).status == "sleep" end), "il revient sept jours plus tard")
	wait(3)
	to(0, 2, 10)
	wait(2)
	check(soon(function() return pillars() == full end), "les piliers sont relevés")
	check(soon(function() return core.get_node(na.structures.world(s, 0, 1, -34)).name ~= n("boss_chest") end),
		"le coffre est parti")
end

function parts.apaise(player)
	local s, to = visit(player, "nave")
	soon(function() return not bosses.state(s).dirty end)
	local fight = carve(player, s, to)
	local _, body = limbs(fight)
	body.health = fight.full * 0.15
	soon(function() return fight.mercy end)
	check(#limbs(fight) == 0, "ses bras se défont")
	player:set_wielded_item(n("bone_clapper") .. " 3")
	for i = 1, 3 do
		check(bosses.fights[s.key] ~= nil, "battant " .. i .. " : le combat attend encore")
		body:on_rightclick(player)
		wait(0.3)
	end
	local state = bosses.state(s)
	check(state.status == "defeated" and state.ending == "mercy", "trois battants dans sa paume : apaisé")
	check(player:get_wielded_item():is_empty(), "les battants sont donnés")
	local inv = bosses.open_chest(s, player)
	check(inv and inv:contains_item("main", n("open_hand")) and not inv:contains_item("main", n("unfinished_fist")),
		"apaisé : la Main tendue, pas le Poing")
	check(soon(function() return #core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.y + 20, z = s.maxp.z },
		{ n("marrow_lamp") }) > 60 end), "les orbites s'illuminent")

	-- Trophées : pont d'os et poing
	local c = na.structures.world(s, 0, 30, 60)
	c = vector.new(c.x, s.y + 60, c.z)
	local ready = false
	core.emerge_area(vector.offset(c, -16, -4, -16), vector.offset(c, 16, 8, 16), function(_, _, left)
		if left == 0 then ready = true end
	end)
	while not ready do wait(0.2) end
	for x = -14, 14 do for z = -14, 14 do for y = -1, 4 do set(vector.offset(c, x, y, z), "air") end end end
	for x = -1, 1 do for z = -1, 1 do set(vector.offset(c, x, -1, z), "default:stone") end end
	player:set_pos(vector.offset(c, 0, -0.4, 0))
	player:set_look_horizontal(0)
	wait(0.8)
	core.registered_items[n("open_hand")].on_use(ItemStack(n("open_hand")), player)
	wait(1.2)
	local span = #core.find_nodes_in_area(vector.offset(c, -14, -2, -14), vector.offset(c, 14, 0, 14), { n("ghost_bone") })
	check(span >= 24, "Main tendue : un pont de " .. span .. " blocs")
	wait(8)
	check(#core.find_nodes_in_area(vector.offset(c, -14, -2, -14), vector.offset(c, 14, 0, 14), { n("ghost_bone") }) == 0,
		"Main tendue : le pont s'efface")
	local toad = core.add_entity(vector.offset(c, 1.2, 0, 0), n("steam_toad"))
	core.registered_items[n("unfinished_fist")].on_use(ItemStack(n("unfinished_fist")), player)
	wait(0.4)
	check(not toad:get_pos() or vector.distance(toad:get_pos(), player:get_pos()) > 3, "Poing inachevé : repousse")
end

-- Désert d'obsidienne -----------------------------------------------------------------------------------------------
function parts.desert(player)
	local storms = na.storms
	local c, clean, put = scene(player, "obsidian")
	local function at(x, y, z) return vector.offset(c, x, y, z) end
	local function sand()
		clean()
		local cells = {}
		for x = -11, 11 do for z = -11, 11 do cells[#cells + 1] = at(x, 0, z) end end
		core.bulk_set_node(cells, { name = n("black_sand") })
	end
	local function spawn(kind, x, z)
		local obj = core.add_entity(at(x, 0.6, z), n(kind))
		return obj, obj:get_luaentity()
	end
	sand()
	put(0, 0.6, 0)
	wait(2)
	check(player:get_sky(true).type ~= "plain", "désert : pas de brume, le ciel est intact")

	-- Tempête
	storms.left = 1000
	check(not storms.is_raging(), "calme au début")
	storms.advance(1000)
	wait(1.2)
	check(storms.phase == "warn" and player:get_hp() == 20, "un grondement d'abord, sans dommage")
	storms.advance(1000)
	check(soon(function() return player:get_physics_override().speed_walk < 0.8 end), "à découvert, le vent freine")
	check(soon(function() return player:get_hp() < 20 end), "et la cendre use")
	check(player:get_sky(true).type ~= "plain", "tempête : toujours pas de brume")
	for y = 1, 3 do for _, p in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do set(at(p[1], y, p[2]),
		n("volcanic_glass")) end end
	put(0, 0.6, 0)
	check(soon(function() return player:get_physics_override().speed_walk == 1 end), "entre des piliers, on souffle")
	wait(4.5)
	check(player:get_hp() == 20, "à l'abri, aucun dommage (" .. player:get_hp() .. " PV)")
	sand()
	put(0, 0.6, 0)
	player:get_inventory():add_item("main", n("ash_cloak"))
	check(soon(function() return storms.has_cloak(player) end), "la cape se porte")
	wait(5)
	check(player:get_physics_override().speed_walk == 1 and player:get_hp() == 20, "sous la cape, la tempête passe")
	player:get_inventory():set_list("main", {})

	-- Scorpiverre : la cendre lui rend un corps
	put(0, 0.6, -9)
	local obj, e = spawn("glass_scorpion", 0, 9)
	mobs:set_ai(e, true)
	check(soon(function() return obj:get_properties().textures[1]:find("ashen") end),
		"Scorpiverre : visible dans la tempête")

	-- Marchand
	local merchant = na.merchant.appear(player)
	check(merchant ~= nil, "Marchand : apparaît dans la tempête")
	local offers = na.merchant.offers(storms.count)
	check(#offers == 3 and offers[1] ~= na.merchant.offers(storms.count + 1)[1],
		"Marchand : trois échanges, d'autres la prochaine fois")
	local inv = player:get_inventory()
	check(not na.merchant.deal(player, offers, 1), "Marchand : rien contre rien")
	inv:add_item("main", offers[1][1] .. " " .. offers[1][2])
	check(na.merchant.deal(player, offers, 1) and inv:contains_item("main", offers[1][3] .. " " .. offers[1][4])
		and not inv:contains_item("main", offers[1][1]), "Marchand : l'échange se fait, au compte juste")
	inv:set_list("main", {})
	merchant:get_luaentity():on_rightclick(player)

	storms.advance(1000)
	check(soon(function() return merchant:get_pos() == nil end), "Marchand : part avec la tempête")
	check(soon(function() return not obj:get_properties().textures[1]:find("ashen") end),
		"Scorpiverre : redevient transparent")
	obj:remove()
	put(0, 0.6, 0)
	check(soon(function() return player:get_physics_override().speed_walk == 1 end), "calme revenu, vitesse normale")

	-- Derviche : intouchable quand il tourne
	put(0, 0.6, -5)
	obj, e = spawn("ash_dervish", 0, 3)
	check(soon(function() return e.spinning end), "Derviche : il tourne")
	obj:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 10 } }, vector.new(0, 0, 1))
	check(e.health == 24, "Derviche : les coups passent à travers")
	check(soon(function() return player:get_hp() < 20 end), "Derviche : il touche en tournant")
	check(soon(function() player:set_hp(20) return not e.spinning end), "Derviche : la tête lui tourne")
	obj:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 10 } }, vector.new(0, 0, 1))
	check(e.health < 24, "Derviche : arrêté, il encaisse")
	obj:remove()

	-- Ver-foudre : sourd à qui ne court pas, il surgit sous les pas rapides et change le sable en verre
	sand()
	put(0, 0.6, 0)
	obj, e = spawn("thunder_worm", 9, 9)
	wait(3)
	check(e.mood == "hunt" and e.buried and player:get_hp() == 20, "Ver-foudre : immobile, on ne risque rien")
	local told, burst
	for i = 1, 160 do
		local v, way = player:get_velocity(), math.floor(i / 8) % 2 == 0 and 1 or -1
		player:add_velocity({ x = 4 * way - v.x, y = 0, z = -v.z })
		wait(0.1)
		if e.mood == "tell" and not told then told = core.get_us_time() end
		if e.mood == "out" then burst = core.get_us_time() break end
	end
	check(told and burst and burst - told > 1000000, "Ver-foudre : le sable tremble une seconde avant")
	check(burst and not e.buried and obj:get_properties().is_visible, "Ver-foudre : il surgit")
	wait(0.5)
	local glass = #core.find_nodes_in_area(at(-11, -2, -11), at(11, 1, 11), { n("fulgurite") })
	check(glass >= 1 and glass <= 7, "Ver-foudre : " .. glass .. " blocs de sable changés en verre")
	check(player:get_hp() >= 5, "Ver-foudre : il ne tue pas d'un coup (" .. player:get_hp() .. " PV)")
	obj:remove()
	wait(0.3)

	-- Canne du verrier : le double détourne les créatures
	sand()
	put(0, 0.6, 0)
	player:set_hp(20)
	obj, e = spawn("marrow_cruncher", 5, 0)
	e.follower = true
	core.registered_items[n("glassmaker_cane")].on_use(ItemStack(n("glassmaker_cane")), player)
	check(soon(function() return e.attack and not e.attack:is_player() end), "Canne : la créature se jette sur le double")
	check(soon(function()
		for _, o in ipairs(core.get_objects_inside_radius(c, 20)) do
			local ent = o:get_luaentity()
			if ent and ent.name == n("lure") then return false end
		end
		return true
	end), "Canne : le double s'efface")
end

local palace = na.structures.kinds.palace
function parts.palais(player)
	local s, to = visit(player, "palace")
	soon(function() return not bosses.state(s).dirty end)
	local missing, total, odd, low, high = 0, 0, "", vector.copy(s.maxp), vector.copy(s.minp)
	for _, cell in ipairs(na.structures.plan(s).cells) do
		total = total + 1
		for _, k in ipairs({ "x", "y", "z" }) do low[k], high[k] = math.min(low[k], cell[k]), math.max(high[k], cell[k]) end
		local got = core.get_node(cell).name
		if got ~= cell[6] then missing, odd = missing + 1, cell[6] .. " -> " .. got end
	end
	check(missing < 40, ("bâti complet : %d écarts sur %d blocs %s"):format(missing, total, odd))
	check(vector.equals(vector.sort(low, s.minp), s.minp) and vector.equals(select(2, vector.sort(high, s.maxp)), s.maxp),
		("l'emprise annoncée contient tout : %s %s"):format(core.pos_to_string(vector.subtract(low, s.minp)),
			core.pos_to_string(vector.subtract(s.maxp, high))))
	check(#core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.minp.y + 60, z = s.maxp.z },
		{ "default:lava_flowing" }) == 0,
		"aucune coulée de lave")

	local chains = count(s, { n("glass_chain") })
	-- le mobilier d'origine est scellé, pas celui qu'un joueur apporte
	local seat = palace.furniture(1)[1]
	seat = na.structures.world(s, seat[1], seat[2], seat[3])
	local mine = na.structures.world(s, 0, 1, 5)
	set(mine, n("glass_globe"))
	check(not core.registered_nodes[core.get_node(seat).name].can_dig(seat, player)
		and core.registered_nodes[n("glass_globe")].can_dig(mine, player),
			"les meubles du palais restent, ceux des joueurs se reprennent")
	set(mine, "air")

	-- la commande de visite, telle que l'administratrice s'en servira
	local visit_command = core.registered_chatcommands["na_visite"]
	check(not visit_command.func(player:get_player_name(), "plage"), "na_visite : lieu inconnu refusé")
	check(visit_command.func(player:get_player_name(), " palais"), "na_visite palais : trouve")
	wait(0.5)
	local there = na.structures.site_at(vector.round(player:get_pos()), "palace")
	check(there ~= nil, "na_visite palais : on y est")

	-- Quatre salles, quatre différences
	local oddities = palace.oddities(s)
	for i, o in ipairs(oddities) do
		local other
		for _, f in ipairs(palace.furniture(i)) do
			if core.registered_nodes[n(f[4])].on_rightclick and (f[1] ~= o.x or f[2] ~= o.y or f[3] ~= o.z) then other = f end
		end
		if other then click(na.structures.world(s, other[1], other[2], other[3]), player) end
		check(not palace.is_passage_open(s, i), "salle " .. i .. " : un autre meuble n'ouvre rien")
		local up, down = na.structures.world(s, o.x, o.y, o.z), na.structures.world(s, o.x, -o.y, o.z)
		check(core.get_node(up).name ~= core.get_node(down).name, "salle " .. i .. " : " .. o.name
			.. " diffère de son reflet")
		click(up, player)
		check(palace.is_passage_open(s, i), "salle " .. i .. " : la rosace s'ouvre")
	end
	-- on descend vraiment : par la chaîne, jusqu'au sol du dessous
	local room = palace.ROOMS[1]
	to(room[1] * 25, 1, room[2] * 25)
	wait(0.4)
	to(room[1] * 25, -4, room[2] * 25)
	wait(2)
	check(player:get_hp() == 20 and player:get_pos().y < s.y - 3, "en bas, sans blessure (" .. player:get_hp() .. " PV)")

	-- Les braseros, puis la Fournaise
	local function lit() return count(s, { n("dark_window") }) end
	local dark = lit()
	check(dark > 100, dark .. " fenêtres éteintes")
	for i, r in ipairs(palace.ROOMS) do
		check(count(s, { n("furnace_door") }) > 0, "la Fournaise est fermée")
		local pos = na.structures.world(s, r[1] * 29, -11, r[2] * 29)
		check(core.get_node(pos).name == n("cold_brazier"), "brasero " .. i .. " à sa place")
		click(pos, player)
		check(soon(function() return lit() < dark end), "brasero " .. i .. " : des fenêtres se rallument")
		dark = lit()
	end
	check(soon(function() return count(s, { n("furnace_door") }) == 0 end), "les portes de la Fournaise s'ouvrent")
	-- un arrêt du serveur au milieu des travaux : un clic sur un brasero allumé les termine
	local r1 = palace.ROOMS[1]
	local gate = na.structures.world(s, r1[1] * 14, -1, r1[2] * 14)
	set(gate, n("furnace_door"))
	click(na.structures.world(s, r1[1] * 29, -11, r1[2] * 29), player)
	check(soon(function() return core.get_node(gate).name == "air" end), "travaux interrompus : on peut les finir")
	check(soon(function() return lit() == 0 end), "tout le reflet est allumé")

	-- Le secret : au centre du miroir, pendant la tempête
	to(0, 1, 0)
	wait(1.5)
	check(not palace.is_chamber_open(s), "par temps calme, rien")
	na.storms.advance(1000)
	na.storms.advance(1000)
	check(soon(function() return palace.is_chamber_open(s) end), "dans la tempête, la chaîne descend")
	wait(2)
	to(4, 1 - palace.HALL.h, 0)
	wait(6)
	check(player:get_hp() == 20 and player:get_physics_override().speed_walk == 1,
		"le palais et la Fournaise sont des abris")
	na.storms.advance(1000)
	local rope = na.structures.world(s, 0, 5, 0)
	check(not core.registered_nodes[n("glass_chain")].can_dig(rope, player), "la chaîne du palais ne se récolte pas")
	local closed
	palace.restore(s, function() closed = true end)
	check(soon(function() return closed end) and not palace.is_chamber_open(s) and count(s,
		{ n("glass_chain") }) == chains,
		"remise en état : chambre et passages refermés, chaînes comprises")
	check(count(s, { n("furnace_door") }) == 68 and count(s, { n("cold_brazier") }) == 4, "portes et braseros revenus")
	check(core.is_protected(na.structures.world(s, 5, 1 - palace.HALL.h, 0), "essai"), "la Fournaise est protégée")
	check(not core.is_protected(na.structures.world(s, 25, 1, 0), "essai"), "les salles ne le sont pas")
end

function parts.verrier(player)
	local s, to = visit(player, "palace")
	soon(function() return not bosses.state(s).dirty end)
	local H, W = palace.HALL.h, na.structures.world
	to(0, 1 - H, -4)
	wait(1)
	local stand = W(s, 0, 1 - H, 3)
	click(stand, player)
	wait(0.3)
	local early = bosses.fights[s.key]
	click(stand, player)
	wait(0.4)
	local fight = bosses.fights[s.key]
	check(not early and fight ~= nil, "y souffler deux fois le réveille, pas une seule")
	if not fight then return end
	local boss = fight.parts[1]
	check(math.abs(fight.full - 400) < 1, "400 PV pour un joueur")
	-- Joue une attaque : durée d'annonce, PV pendant l'annonce, PV au plus bas ensuite
	local function try(name, x, z, seconds, before)
		soon(function() return fight.attack == nil end)
		fight.last_warning, fight.forced, fight.rest = nil, name, 0
		to(x, 1 - H, z)
		soon(function() return fight.attack and fight.attack.name == name end)
		if before then before(fight.attack) end
		local safe, lowest = 20, 20
		while fight.attack and not fight.last_warning do
			safe = math.min(safe, player:get_hp())
			wait(0.05)
		end
		for _ = 1, seconds * 10 do
			wait(0.1)
			lowest = math.min(lowest, player:get_hp())
			if not fight.attack then fight.rest = 1 end
		end
		return fight.last_warning or 0, safe, lowest
	end
	local function clear()
		for _, obj in ipairs(core.get_objects_inside_radius(W(s, 0, -10, 0), 25)) do
			local e = obj:get_luaentity()
			if e and (e.name == n("glass_double") or e.name == n("glass_decoy")) then obj:remove() end
		end
		player:set_hp(20)
	end
	local function all(name)
		local list = {}
		for _, obj in ipairs(core.get_objects_inside_radius(W(s, 0, -10, 0), 25)) do
			local e = obj:get_luaentity()
			if e and e.name == n(name) then list[#list + 1] = obj end
		end
		return list
	end

	-- Première phase
	local told, safe, lowest = try("blow", 0, -5, 2.5)
	check(told >= 0.8 and safe == 20 and lowest < 20 and lowest > 5,
		("verre soufflé : annoncé %.1f s, reste %d PV"):format(told, lowest))
	clear()
	told, safe, lowest = try("sweep", 0, -3, 1, function() boss.object:set_pos(vector.offset(W(s, 0, 0.5 - H, -1), 0, 0,
		0)) end)
	check(told >= 0.8 and safe == 20 and lowest < 20 and lowest > 8,
		("balayage : annoncé %.1f s, reste %d PV"):format(told, lowest))
	clear()
	told, safe, lowest = try("doubles", 3, -5, 4)
	check(told >= 0.8 and safe == 20 and lowest < 20 and lowest > 0,
		("double de verre : annoncé %.1f s, reste %d PV"):format(told, lowest))
	local double = all("glass_double")[1]
	check(double ~= nil, "le double me ressemble et me suit")
	if double then
		double:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 8 } }, vector.new(0, 0, 1))
		check(double:get_pos() == nil, "un coup le brise")
	end
	clear()
	soon(function() return fight.attack == nil end)
	fight.forced, fight.rest = "split", 0
	check(soon(function() return #all("glass_decoy") == 2 end), "il se dédouble : deux leurres")
	wait(0.3)
	check(#all("glass_reflection") == 2, "chaque leurre a son reflet sous le sol, lui n'en a pas")
	strike(boss, player, 10)
	wait(0.4)
	check(#all("glass_decoy") == 0, "toucher le vrai brise les leurres")
	clear()

	-- Deuxième phase : les miroirs
	boss.health = fight.full * 0.6
	check(soon(function() return fight.phase == 2 end), "à 62 %, les miroirs s'éveillent")
	local function mirrors(ok)
		for _, m in ipairs(palace.MIRRORS) do
			local pos = W(s, m[1], 1 - H, m[2])
			local way = (pos.x - s.x) * (pos.z - s.z) > 0 and "b" or "a"
			if (core.get_node(pos).name:sub(-1) == way) ~= ok then click(pos, player) end
		end
	end
	local health
	told, safe = try("beam", 0, 0, 1, function() mirrors(false) health = boss.health end)
	check(told >= 2 and safe == 20 and boss.health == health,
		("rayon mal renvoyé : annoncé %.1f s, il ne le blesse pas"):format(told))
	fight.stunned = nil
	try("beam", 0, 0, 0.4, function() mirrors(true) health = boss.health end)
	check(boss.health <= health - 30 and fight.stunned,
		("miroirs réglés : son rayon lui coûte %d PV et l'assomme"):format(health - boss.health))
	fight.stunned = nil

	-- Troisième phase : l'inversion
	boss.health = fight.full * 0.28
	check(soon(function() return fight.ceiling and boss.object:get_pos().y > s.y - 1.2 end),
		"à 30 %, il marche au plafond")
	health = boss.health
	strike(boss, player, 40)
	check(boss.health == health, "là-haut, les coups ne portent pas")
	told, safe, lowest = try("rain", 2, 2, 2.5)
	check(told >= 0.8 and safe == 20 and lowest < 20 and lowest > 4,
		("pluie de verre : annoncée %.1f s, reste %d PV"):format(told, lowest))
	clear()
	local L = palace.LUSTRES[1]
	soon(function() return fight.attack == nil end)
	fight.rest = 60
	to(L[1] * 0.85, 1 - H, L[2] + 1)
	local under = W(s, L[1], 0, L[2])
	check(soon(function()
		player:set_hp(20)
		local p = boss.object:get_pos()
		return (p.x - under.x) ^ 2 + (p.z - under.z) ^ 2 < 7 -- le lustre fauche plus large que cela
	end), "il se place au-dessus de sa proie")
	local anchor = W(s, L[1], 1 - H, L[2])
	health = boss.health
	core.registered_nodes[core.get_node(anchor).name].on_punch(anchor, core.get_node(anchor), player)
	check(soon(function() return fight.stunned end), "chaîne coupée : le lustre tombe vers le haut")
	check(boss.health <= health - 35, ("il y perd %d PV"):format(health - boss.health))
	check(soon(function() return boss.object:get_pos().y < s.y - H + 1.5 end), "il s'écrase au sol")
	health = boss.health
	strike(boss, player, 10)
	check(boss.health < health, "au sol, les coups portent")
	check(core.get_node(anchor).name == "air", "le lustre est parti")
	wait(5)
	check(soon(function() player:set_hp(20) return core.get_node(anchor).name == n("lustre_anchor") end),
		"le lustre repousse")

	-- Victoire
	local ribs, cracks = count(s, { n("ember_rib") }), count(s, { n("ember_crack") }) -- les troncs de la vague en ont
	fight.ceiling, fight.stunned = false, 5
	wait(0.3)
	boss.health = 1
	strike(boss, player, 60)
	wait(0.5)
	check(bosses.state(s).status == "defeated", "vaincu")
	local inv = bosses.open_chest(s, player)
	check(inv and inv:contains_item("main", n("glassmaker_cane")), "la Canne du verrier est dans le coffre")
	check(soon(function() return count(s, { n("ember_crack") }) > cracks + 40 end), "la dalle se fend en étoile")
	check(soon(function() return count(s, { n("ember_rib") }) > ribs + 100 end), "la braise gagne les flèches")
	-- jusqu'à la neuvième
	soon(function()
		wait(1)
		return core.get_node(W(s, palace.TOP[1], palace.TOP[2], palace.TOP[3])).name == n("ember_rib")
	end)
	check(core.get_node(W(s, palace.TOP[1], palace.TOP[2], palace.TOP[3])).name == n("ember_rib"),
		"la dernière flèche prend feu")
	wait(4)

	-- Renaissance
	bosses.now = function() return os.time() + 8 * 86400 end
	player:set_pos({ x = 0, y = 60, z = 0 })
	check(soon(function() return bosses.state(s).status == "sleep" end), "il revient sept jours plus tard")
	local began = core.get_us_time()
	for _ = 1, 4 do if soon(function() return not bosses.state(s).dirty end) then break end end
	log(("remise en état : %.1f s"):format((core.get_us_time() - began) / 1000000))
	to(0, 1, 6)
	wait(2)
	check(count(s, { n("ember_crack") }) == cracks, "la dalle est refermée")
	local wrong, example = 0, ""
	for _, cell in ipairs(na.structures.plan(s).cells) do
		local got = core.get_node(cell).name
		if got ~= cell[6] and cell.what ~= "mirror" then wrong, example = wrong + 1, (cell.what or "?") .. " " .. cell[6]
			.. " -> " .. got end
	end
	check(wrong < 30, ("le palais est comme au premier jour : %d écarts %s"):format(wrong, example))
end

-- Les Terres mécaniques ---------------------------------------------------------------------------------------------
local clock = na.structures.kinds.clockzero
local function named(s, name, reach)
	local list = {}
	for _, obj in ipairs(core.get_objects_inside_radius(na.structures.world(s, 0, 12, 6), reach or 60)) do
		local e = obj:get_luaentity()
		if e and e.name:find(n(name), 1, true) then list[#list + 1] = obj end
	end
	return list
end
local function hold(player, item) player:set_wielded_item(ItemStack(item)) end
local function has(player, item) return player:get_inventory():contains_item("main", n(item)) end
-- Place l'horloge à une heure et à une fraction de cette heure
local function set_clock(hour, share) clock.shift = hour * clock.HOUR + clock.HOUR * share - core.get_gametime() end

function parts.horloge(player)
	set_clock(0, 0.1)
	local s, to = visit(player, "clockzero")
	soon(function() return not bosses.state(s).dirty end)
	local W, missing, total, odd = na.structures.world, 0, 0, ""
	for _, c in ipairs(na.structures.plan(s).cells) do
		total = total + 1
		local got = core.get_node(c).name
		if got ~= c[6] and not (c.what and c.what:find("^gate")) then missing, odd = missing + 1, c[6] .. " -> " .. got end
	end
	check(missing < 40, ("bâti complet : %d écarts sur %d blocs %s"):format(missing, total, odd))
	check(#core.find_nodes_in_area(s.minp, { x = s.maxp.x, y = s.minp.y + 66, z = s.maxp.z },
		{ "default:lava_flowing" }) == 0, "aucune coulée de lave")
	local full = 0
	for _, c in ipairs(na.structures.plan(s).chests) do
		if not core.get_meta(c.pos):get_inventory():is_empty("main") then full = full + 1 end
	end
	check(full == 3, "trois coffres garnis : " .. full)

	-- Pièces mobiles
	check(soon(function()
		return #named(s, "planet_") == 6 and #named(s, "clock_gear") == 5 and #named(s, "hand_") == 2
	end),
		("six planètes, cinq rouages, deux aiguilles : %d, %d, %d"):format(#named(s, "planet_"), #named(s, "clock_gear"),
			#named(s, "hand_")))
	set_clock(0, 0.25)
	clock.tend(s)
	local hand = named(s, "hand_minute")[1]
	local tip = vector.rotate(vector.new(0, 1, 0), hand:get_rotation())
	local three = vector.subtract(W(s, -1, 0, 0), W(s, 0, 0, 0))
	check(vector.distance(tip, three) < 0.1, "un quart d'heure : la grande aiguille est du côté du III "
		.. core.pos_to_string(vector.round(tip)))
	check(soon(function() return #named(s, "number_seven") >= 3 end), "les ouvriers sont à leur poste : "
		.. #named(s, "number_seven"))

	-- Portes : l'heure, puis cent changements avec quelqu'un dans l'embrasure
	for hour = 0, 1 do
		set_clock(hour, 0.3)
		clock.tend(s)
		local right = 0
		for i = 1, 8 do if clock.is_open(s, i) == clock.OPEN[hour][i] then right = right + 1 end end
		check(right == 8, ("heure %d : %d portes sur 8 comme prévu"):format(hour, right))
	end
	local caught, hurt = 0, 0
	for i = 1, 100 do
		local gate = i % 8 + 1
		-- la porte d'abord ouverte, puis quelqu'un dedans, puis l'heure change
		clock.set_gate(s, gate, true)
		local cells, best = clock.tagged(s, "gate" .. gate), nil
		local mx, mz = 0, 0
		for _, c in ipairs(cells) do mx, mz = mx + c.x / #cells, mz + c.z / #cells end
		for _, c in ipairs(cells) do
			if c.y == s.y + 1 and (not best or math.abs(c.x - mx) + math.abs(c.z - mz) < math.abs(best.x - mx)
				+ math.abs(best.z - mz)) then best = c end
		end
		player:set_pos(vector.new(best.x, best.y - 0.45, best.z))
		set_clock(i, 0.02)
		clock.tend(s)
		if i % 10 == 0 then wait(0.1) end
		for h = 0, 1 do
			if core.get_node(vector.offset(best, 0, h, 0)).name == n("service_door") then caught = caught + 1 end
		end
		if player:get_hp() < 20 then hurt = hurt + 1 player:set_hp(20) end
	end
	check(caught == 0 and hurt == 0, ("cent changements : %d fois pris, %d fois blessé"):format(caught, hurt))
	to(6, 1, 6)
	wait(0.5)
	clock.tend(s)
	local settled = 0
	for i = 1, 8 do if clock.is_open(s, i) == clock.OPEN[clock.clock() % 2][i] then settled = settled + 1 end end
	check(settled == 8, "le seuil libéré, tout se remet en place : " .. settled)

	-- Archives, pointeuse, bureau
	local zero, other
	for _, c in ipairs(clock.tagged(s, "drawer")) do
		local number = clock.drawer_number(clock.unworld(s, c))
		if number == 0 then zero = c elseif number then other = c end
	end
	click(vector.new(other), player)
	check(not has(player, "card_zero"), "un autre tiroir ne donne rien")
	click(vector.new(zero), player)
	check(has(player, "card_zero"), "le tiroir 0000 donne sa carte")
	click(vector.new(zero), player)
	local cards = 0
	for _, stack in ipairs(player:get_inventory():get_list("main")) do
		if stack:get_name() == n("card_zero") then cards = cards + stack:get_count() end
	end
	check(cards == 1, "une seule carte par personne")
	local punch = vector.new(clock.tagged(s, "punch")[1])
	core.registered_nodes[n("punch_clock")].on_rightclick(punch, core.get_node(punch), player, ItemStack(""))
	check(not clock.is_office_open(s), "sans carte, rien")
	core.registered_nodes[n("punch_clock")].on_rightclick(punch, core.get_node(punch), player, ItemStack(n("card_zero")))
	check(clock.is_office_open(s), "la carte 0000 ouvre l'armoire")
	local ladder = true
	for y = 1, 12 do ladder = ladder and core.get_node(W(s, -4, y, -35)).name == n("brass_ladder") end
	check(ladder, "l'échelle monte jusqu'au bureau")
	click(vector.new(clock.tagged(s, "order")[1]), player)
	check(has(player, "stop_order"), "l'ordre d'arrêt est sur le bureau")

	-- Ressorts, puis midi
	local springs = {}
	for i = 2, 4 do springs[i] = W(s, clock.spring_pos(i)) end
	local card_reader = W(s, unpack(clock.wake_pos))
	click(card_reader, player) click(card_reader, player)
	check(not bosses.fights[s.key], "avant midi, il ne se réveille pas")
	click(springs[2], player)
	click(springs[3], player)
	check(clock.wound_count(s) == 2 and not clock.is_noon(s), "deux ressorts ne suffisent pas")
	core.get_node_timer(springs[2]):start(0.2)
	check(soon(function() return clock.wound_count(s) == 1 end), "un ressort finit par se détendre")
	click(springs[2], player)
	click(springs[4], player)
	check(clock.is_noon(s), "les trois ensemble : midi")
	check(soon(function() return core.get_node(W(s, 0, 0, 0)).name == "air" end), "le sol s'ouvre")
	local rose = soon(function()
		local boss = named(s, "foreman")[1]
		return boss and boss:get_pos().y > s.y - 6 and boss:get_pos().y < s.y
	end)
	check(rose, "il monte de la fosse")
	wait(8)
	check(soon(function() return core.get_node(W(s, 0, 0, 0)).name == n("iris_leaf") end), "l'iris se referme")
	local boss = named(s, "foreman")[1]
	check(boss and math.abs(boss:get_pos().y - s.y - 0.5) < 0.3, "il dort au milieu du ciel")
	local bright, open = 0, 0
	for _, obj in ipairs(named(s, "planet_")) do
		if not obj:get_properties().textures[1]:find("_dim") then bright = bright + 1 end
	end
	for i = 1, 8 do if clock.is_open(s, i) then open = open + 1 end end
	check(bright == 6 and open == 8, ("%d planètes allumées, %d portes ouvertes"):format(bright, open))
	check(core.is_protected(W(s, 5, 1, 5), "essai") and not core.is_protected(W(s, 0, 1, -28), "essai"),
		"la salle du ciel est protégée, pas les pavillons")
	local closed
	clock.restore(s, function() closed = true end)
	check(soon(function() return closed end) and not clock.is_noon(s) and not clock.is_office_open(s)
		and clock.wound_count(s) == 0, "remise en état : l'heure repart, armoire et ressorts compris")
end

-- Réveille Zéro ; midi est posé d'un coup, sans les douze coups
local function clock_in(player, s, to)
	for _, c in ipairs(clock.tagged(s, "sun")) do core.swap_node(c, { name = n("sun_noon") }) end
	wait(1.2)
	to(9, 1, -9)
	local card_reader = na.structures.world(s, unpack(clock.wake_pos))
	click(card_reader, player)
	wait(0.3)
	local early = bosses.fights[s.key]
	click(card_reader, player)
	wait(0.4)
	return bosses.fights[s.key], early
end

function parts.zero(player)
	local s, to = visit(player, "clockzero")
	soon(function() return not bosses.state(s).dirty end)
	local fight, early = clock_in(player, s, to)
	check(not early and fight ~= nil, "pointer deux fois le réveille, pas une seule")
	if not fight then return end
	local boss = fight.parts[1]
	check(math.abs(fight.full - 560) < 1, "560 PV pour un joueur")
	-- Joue une attaque ; during(attaque) est appelée sans cesse pendant l'annonce
	local function try(name, x, z, during, after)
		soon(function() return fight.attack == nil end)
		fight.last_warning, fight.forced, fight.rest = nil, name, 0
		to(x, 1, z)
		soon(function() return fight.attack and fight.attack.name == name end)
		local safe, lowest, now = 20, 20, fight.attack
		while fight.attack and not fight.last_warning do
			safe = math.min(safe, player:get_hp())
			if during then during(now) end
			wait(0.05)
		end
		for _ = 1, (after or 0.6) * 10 do
			wait(0.1)
			lowest = math.min(lowest, player:get_hp())
			if not fight.attack then fight.rest = 1 end
		end
		return fight.last_warning or 0, safe, lowest
	end

	local _ -- ce qui n'intéresse pas une mesure
	local told, safe, lowest = try("order_blue", 6, 6)
	check(told >= 3 and safe == 20 and lowest == 20, ("sur une plaque bleue : %.1f s, reste %d PV"):format(told, lowest))
	safe, lowest = select(2, try("order_blue", 8, 0))
	check(safe == 20 and lowest == 14, ("sur une rouge, quand il dit bleue : reste %d PV"):format(lowest))
	told, _, lowest = try("order_hour", 3, 6, function(now)
		if now.time > 1 and now.time < 1.2 then to(now.hour.x, 1, now.hour.z) end
	end)
	check(told >= 5 and lowest == 20, ("à l'heure dite : %.1f s, reste %d PV"):format(told, lowest))
	lowest = select(3, try("order_still", 3, 6))
	check(lowest == 20, "immobile, c'est obéir")
	told, _, lowest = try("order_grounded", 3, 6, function(now)
		if now.time > 1.5 and not now.jumped then now.jumped = true player:add_velocity(vector.new(0, 7, 0)) end
	end)
	check(told >= 3 and lowest == 15, ("sauter quand il l'interdit : reste %d PV"):format(lowest))
	lowest = select(3, try("order_run", 3, 6))
	check(lowest == 15, ("traîner quand il faut courir : reste %d PV"):format(lowest))
	told, safe, lowest = try("stamp", 2, 3, nil, 0.8)
	check(told >= 0.8 and safe == 20 and lowest < 20 and lowest > 8,
		("coup de pied : annoncé %.1f s, reste %d PV"):format(told, lowest))

	-- La cadence
	boss.health = fight.full * 0.6
	check(soon(function() return fight.phase == 2 and #named(s, "riveter") == 2 end), "à 62 %, deux Riveteurs arrivent")
	for _, obj in ipairs(named(s, "riveter")) do obj:get_luaentity().reach_far = 0 end
	told, safe, lowest = try("press", 3, 7, nil, 0.8)
	check(told >= 0.8 and safe == 20 and lowest < 20 and lowest > 5, ("presse : annoncée %.1f s, reste %d PV"):format(told,
		lowest))
	told = try("order_red", 8, 0)
	check(told >= 2 and told < 3.5, ("la cadence accélère : %.1f s"):format(told))

	-- La grève
	boss.health = fight.full * 0.28
	check(soon(function() return fight.phase == 3 and #named(s, "riveter") == 0 end), "à 30 %, les Riveteurs s'arrêtent")
	local strikers = 0
	for _, obj in ipairs(named(s, "number_seven")) do if obj:get_luaentity().striking then strikers = strikers + 1 end end
	check(strikers == 8, "huit grévistes : " .. strikers)
	local health = boss.health
	strike(boss, player, 40)
	check(boss.health == health, "carapace fermée : les coups ne portent pas")
	lowest = select(3, try("order_blue", 6, 6))
	check(not fight.open and lowest == 20, "obéir ne l'ouvre pas")
	lowest = select(3, try("order_blue", 3, 3))
	check(fight.open and lowest == 20, "désobéir l'ouvre, et ne coûte plus rien")
	health = boss.health
	strike(boss, player, 10)
	check(boss.health < health, "ouvert, les coups portent")

	-- Victoire
	boss.health, fight.open = 1, 5
	strike(boss, player, 60)
	wait(0.5)
	check(bosses.state(s).status == "defeated", "vaincu")
	local inv = bosses.open_chest(s, player)
	check(inv and inv:contains_item("main", n("foreman_whistle")), "le Sifflet de Zéro est dans le coffre")
	core.set_timeofday(0.25)
	clock.tend(s)
	local down = vector.rotate(vector.new(0, 1, 0), named(s, "hand_hour")[1]:get_rotation())
	check(down.y < -0.95, "six heures du matin au serveur, six heures au cadran")
	check(soon(function() return count(s, { n("opal_dead") }) == 0 end), "les vitres mortes se rallument")
	check(#named(s, "riveter") + #named(s, "press_head") == 0, "plus rien d'hostile")

	-- Renaissance
	bosses.now = function() return os.time() + 8 * 86400 end
	player:set_pos({ x = 0, y = 60, z = 0 })
	check(soon(function() return bosses.state(s).status == "sleep" end), "il revient sept jours plus tard")
	for _ = 1, 4 do if soon(function() return not bosses.state(s).dirty end) then break end end
	to(6, 1, 6)
	wait(2)
	local wrong, example = 0, ""
	for _, c in ipairs(na.structures.plan(s).cells) do
		local got = core.get_node(c).name
		if got ~= c[6] and not (c.what and c.what:find("^gate")) then
			wrong, example = wrong + 1, (c.what or "?") .. " " .. c[6] .. " -> " .. got
		end
	end
	check(wrong < 30, ("l'horloge est comme au premier jour : %d écarts %s"):format(wrong, example))
	check(not clock.is_noon(s), "et elle repart")
end

-- La fin sans combat, puis les deux trophées
function parts.dimanche(player)
	local s, to = visit(player, "clockzero")
	soon(function() return not bosses.state(s).dirty end)
	local fight = clock_in(player, s, to)
	if not fight then return check(false, "réveil") end
	local boss = fight.parts[1]
	hold(player, n("stop_order"))
	clock.offer(boss, player)
	check(not fight.retiring and player:get_wielded_item():get_name() == n("stop_order"),
		"trop tôt : il ne lit pas, et rend la feuille")
	for i = 1, 6 do
		soon(function() return fight.attack == nil end)
		fight.forced, fight.rest = "order_still", 0
		to(3, 1, 6)
		player:set_hp(20)
		soon(function() return fight.attack end)
		for _ = 1, 60 do if not fight.attack then break end wait(0.1) end
		if i == 5 then
			check(fight.merit == 5 and not fight.listening, "cinq ordres suivis : " .. (fight.merit or 0))
		end
	end
	check(fight.listening ~= nil, "six ordres suivis : il écoute")
	clock.offer(boss, player)
	check(fight.retiring and player:get_wielded_item():is_empty(), "il prend la feuille, et lit")
	check(soon(function() return bosses.state(s).status == "defeated" end), "la journée est finie, sans un coup")
	check(bosses.state(s).ending == "retired", "c'est l'autre fin")
	local inv = bosses.open_chest(s, player)
	check(inv and inv:contains_item("main", n("sunday_watch")) and not inv:contains_item("main", n("foreman_whistle")),
		"la Montre du dimanche est dans le coffre")

	local watch = core.registered_tools[n("sunday_watch")]
	to(5, 1, 5)
	wait(0.4)
	local start = player:get_pos()
	watch.on_use(ItemStack(n("sunday_watch")), player)
	to(-9, 1, 4)
	wait(0.4)
	watch.on_use(ItemStack(n("sunday_watch")), player)
	wait(0.4)
	check(vector.distance(player:get_pos(), start) < 1.2, "la montre ramène où l'on était")
	to(-9, 1, 4)
	wait(0.3)
	watch.on_use(ItemStack(n("sunday_watch")), player)
	watch.on_use(ItemStack(n("sunday_watch")), player)
	wait(0.3)
	check(vector.distance(player:get_pos(), start) > 5, "puis elle se repose")
end

-- Créatures, vapeur, outils
function parts.mecanique(player)
	local c, clean = scene(player, "mechanical")
	clean()
	local function put(name, x, z)
		local obj = core.add_entity(vector.offset(c, x, 1, z), n(name))
		return obj, obj and obj:get_luaentity()
	end
	local function stand(x, z) player:set_pos(vector.offset(c, x, 0.55, z)) player:set_hp(20) end

	-- Riveteur
	stand(0, -7)
	local obj, riveter = put("riveter", 0, 3)
	check(soon(function() return riveter.mood == "aim" end), "le Riveteur vise d'abord")
	check(player:get_hp() == 20, "sans tirer")
	check(soon(function() return riveter.mood == "vent" end), "six tirs, puis il s'ouvre")
	wait(0.6)
	check(player:get_hp() < 20 and player:get_hp() > 0, "une salve entière laisse en vie : " .. player:get_hp() .. " PV")
	local yaw = obj:get_yaw()
	local ahead = vector.new(-math.sin(yaw), 0, math.cos(yaw))
	local function hit_from(side)
		player:set_pos(vector.add(obj:get_pos(), vector.multiply(ahead, 2 * side)))
		wait(0.3)
		local before = riveter.health
		obj:punch(player, 5, { full_punch_interval = 1, damage_groups = { fleshy = 8 } }, vector.new(0, 0, 1))
		return before - riveter.health
	end
	local front = hit_from(1)
	local back = hit_from(-1)
	check(back >= front * 2.5 and front > 0, ("de face %d, dans le dos %d"):format(front, back))
	obj:remove()

	-- Rouillard
	stand(0, -6)
	hold(player, "")
	local rat
	obj, rat = put("filings_rat", 0, 0)
	wait(2.5)
	check(player:get_hp() == 20 and not rat.victim, "mains nues, le Rouillard vous ignore")
	hold(player, "default:sword_steel")
	check(soon(function() return player:get_wielded_item():get_wear() > 600 end), "il ronge l'acier tenu en main : "
		.. player:get_wielded_item():get_wear())
	core.add_item(vector.offset(obj:get_pos(), 1, 0.3, 0), "default:steel_ingot")
	check(soon(function() return rat.full and rat.full > 50 end), "un lingot au sol, et il s'en va digérer")
	obj:remove()

	-- Numéro 7
	stand(0, -5)
	local seven
	obj, seven = put("number_seven", 0, 0)
	hold(player, n("ancient_component") .. " 1")
	seven:on_rightclick(player)
	check(not seven.helper, "un composant ne suffit pas")
	hold(player, n("ancient_component") .. " 3")
	seven:on_rightclick(player)
	check(seven.helper == player:get_player_name() and player:get_wielded_item():get_count() == 1, "deux le réparent")
	hold(player, "")
	stand(0, -9)
	check(soon(function() return vector.distance(obj:get_pos(), player:get_pos()) < 5 end), "il vous suit")
	local prey, prey_self = put("filings_rat", 0, -3)
	check(soon(function() return not prey:get_pos() or prey_self.health < 10 end), "et vous défend")
	if prey:get_pos() then prey:remove() end
	seven.until_time = 0
	check(soon(function() return not seven.helper end), "son temps fini, il reprend son geste")
	obj:remove()

	-- Magnétare
	stand(0, -6)
	local magnet
	obj, magnet = put("magnetar", 0, 1)
	local bit = core.add_item(vector.offset(c, 5, 1, 1), "default:stone")
	local gap = vector.distance(bit:get_pos(), obj:get_pos())
	wait(1.5)
	check(not bit:get_pos() or vector.distance(bit:get_pos(), obj:get_pos()) < gap - 1.5,
		"le Magnétare attire ce qui traîne")
	-- il erre au hasard : tenu en place, on mesure l'aimant et non sa promenade
	magnet.walk_velocity, magnet.run_velocity, magnet.walk_chance = 0, 0, 0
	local function gap_after(seconds)
		stand(0, -5)
		wait(0.5)
		obj:set_velocity(vector.zero())
		obj:set_pos(vector.offset(c, 0, 1, 1))
		local before = vector.distance(player:get_pos(), obj:get_pos())
		wait(seconds)
		return vector.distance(player:get_pos(), obj:get_pos()) - before
	end
	hold(player, "")
	local bare = gap_after(1.5)
	hold(player, "default:pick_steel")
	local near = gap_after(1.5)
	check(math.abs(bare) < 0.3 and near < -0.6, ("et qui porte du fer : %.1f blocs, mains nues %.1f"):format(near, bare))
	strike(magnet, player, 4)
	check(magnet.away, "le frapper retourne sa polarité")
	local far = gap_after(1.5)
	check(far > 0.6, ("et il repousse : %.1f blocs"):format(far))

	-- Sifflet, noyau
	core.registered_tools[n("foreman_whistle")].on_use(ItemStack(n("foreman_whistle")), player)
	check((magnet.pause_timer or 0) > 2, "le sifflet fige les créatures")
	obj:remove()
	hold(player, "")
	stand(0, 0)
	bit = core.add_item(vector.offset(c, 6, 1, 0), "default:stone")
	core.registered_craftitems[n("magnet_core")].on_use(ItemStack(n("magnet_core")), player)
	wait(0.6)
	check(not bit:get_pos() or bit:get_pos().x < c.x + 4.5, "le noyau aimanté rappelle les objets")

	-- Vapeur
	set(vector.offset(c, 4, 0, 4), n("steam_grille"))
	local top = 0
	check(soon(function()
		if player:get_velocity().y < 1 and player:get_pos().y < c.y + 1 then stand(4, 4) end
		top = math.max(top, player:get_pos().y - c.y)
		return top > 3
	end), ("la vapeur soulève : %.1f blocs"):format(top))
	wait(2)
	check(player:get_hp() == 20, "et la chute ne blesse pas")
end

local function place(player, kind)
	local home, s = na.regions:find_nearest("mechanical", 0, 0, 8), nil
	for reach = 0, 5 do for i = -reach, reach do for j = -reach, reach do
		for _, q in ipairs(s and {} or na.structures.sites(na.regions:cell(home.stage, home.cx + i, home.cz + j))) do
			if q.kind == kind then s = s or q end
		end
	end end end
	check(s ~= nil, "un lieu trouvé : " .. kind)
	local ready = false
	na.structures.with_site(s, function() ready = true end)
	while not ready do wait(0.2) end
	local function to(x, y, z)
		player:set_pos(vector.offset(na.structures.world(s, x, y, z), 0, -0.45, 0))
		player:set_hp(20)
	end
	local missing, odd = 0, ""
	for _, cell in ipairs(na.structures.plan(s).cells) do
		local got = core.get_node(cell).name
		-- sous terre, un petit lieu laisse la roche profonde en place : ses fondations y sont inutiles
		local buried = cell[6] == n("slag_rock") and got == "nether:rack_deep" and cell.y < s.y
		if got ~= cell[6] and not buried then missing, odd = missing + 1, cell[6] .. " -> " .. got end
	end
	check(missing < 25, ("%s : bâti complet, %d écarts %s"):format(kind, missing, odd))
	return s, to
end

function parts.ateliers(player)
	local W = na.structures.world
	-- La gare
	local station = na.structures.kinds.railless
	local day = 0
	station.now = function() return day * 86400 + 100 end
	local s, to = place(player, "railless")
	while station.goal(s) ~= -15 do day = day + 1 end
	to(0, 7, -15)
	check(soon(function() return station.where(s) == -15 end), "le wagon est au départ")
	local function wagon() return #core.find_nodes_in_area(W(s, -3, 6, -20), W(s, 3, 12, 10), { n("opal_glass") })
		+ #core.find_nodes_in_area(W(s, 3, 6, -20), W(s, -3, 12, 10), { n("opal_glass") }) end
	local glass = wagon()
	day = day + 2
	-- quatre pas de deux secondes : dix secondes ne suffisent pas toujours sur une machine chargée
	local function arrived() return station.where(s) == -11 end
	check(soon(arrived) or soon(arrived), "deux jours plus tard : quatre blocs plus loin")
	local _, y, z = clock.unworld(s, player:get_pos())
	check(math.abs(z + 11) < 1.5 and y > 6 and player:get_hp() == 20, ("qui est à bord voyage avec lui : %.1f"):format(z))
	check(wagon() == glass, "le wagon est entier")

	-- La serre
	s, to = place(player, "greenhouse")
	to(0, 1, 6)
	local gardener
	check(soon(function() gardener = named(s, "gardener", 30)[1] return gardener end), "le jardinier est là")
	local at = gardener:get_pos()
	check(soon(function() return vector.distance(gardener:get_pos(), at) > 1.5 end), "il fait sa ronde")
	hold(player, "default:stone")
	gardener:get_luaentity():on_rightclick(player)
	check(not has(player, "last_flower"), "une pierre ne l'intéresse pas")
	for _ = 1, 2 do hold(player, "flowers:rose 2") gardener:get_luaentity():on_rightclick(player) end
	local cuttings = 0
	for _, stack in ipairs(player:get_inventory():get_list("main")) do
		if stack:get_name() == n("last_flower") then cuttings = cuttings + stack:get_count() end
	end
	check(cuttings == 1, "une fleur vivante contre une bouture, une seule fois : " .. cuttings)
	check(not core.registered_nodes[n("last_flower")].can_dig(W(s, 0, 2, 0), player), "la vraie fleur ne se cueille pas")

	-- L'hôpital
	s, to = place(player, "hospital")
	to(0, 1, 3)
	check(soon(function() return #named(s, "broken_seven", 30) == 3 end), "trois patients")
	hold(player, n("ancient_component") .. " 3")
	named(s, "broken_seven", 30)[1]:get_luaentity():on_rightclick(player)
	local friend = named(s, "number_seven", 30)[1]
	check(friend and friend:get_luaentity().helper == player:get_player_name(), "l'un d'eux se relève, et vous suit")
	wait(2)
	check(#named(s, "broken_seven", 30) == 2, "son lit reste vide")
	local bench, before = W(s, -7, 1, 3), friend:get_luaentity().until_time
	friend:set_pos(vector.offset(bench, 0, 1, 0))
	click(bench, player)
	check(friend:get_luaentity().until_time == before + 300 and player:get_wielded_item():is_empty(),
		"l'établi lui rend cinq minutes")
end

function parts.manege(player)
	local W, fair = na.structures.world, na.structures.kinds.carousel
	local later = 0
	fair.now = function() return os.time() + later end
	local s, to = place(player, "carousel")
	to(3, 1, 15)
	check(soon(function() return #named(s, "fair_mount", 30) == 12 end),
		"douze montures : " .. #named(s, "fair_mount", 30))
	local booth, motor = W(s, 3, 1, 13), W(s, -3, 1, 13)
	local OFF, ON = { n("bulb_off"), n("bulb_string_off") }, { n("bulb_on"), n("bulb_string") }
	local dark, bright = count(s, OFF), count(s, ON)
	click(booth, player)
	check(not player:get_attach(), "moteur froid : pas de tour")
	hold(player, n("ancient_component") .. " 2")
	click(motor, player)
	check(not fair.is_running(s), "deux composants ne suffisent pas")
	hold(player, n("ancient_component") .. " 3")
	click(motor, player)
	check(fair.is_running(s) and player:get_wielded_item():is_empty(), "trois relancent le moteur")
	click(booth, player)
	wait(0.5)
	check(player:get_attach() ~= nil, "en selle, pour de vrai")
	local axle = named(s, "fair_axle", 30)[1]
	check(soon(function() return axle:get_properties().automatic_rotate > 0.5 end), "le manège prend sa vitesse")
	later = fair.TURN * 3
	check(soon(function() return count(s, OFF) < dark end) and count(s, OFF) > 0, "trois tours : une partie des ampoules")
	check(not has(player, "fair_token"), "pas encore de souvenir")
	later = fair.TURN * 8
	check(soon(function() return count(s, OFF) == 0 end), "septième tour : toute la fête brille")
	check(soon(function() return has(player, "fair_token") and has(player, "toy_mount") end),
		"le jeton et la petite monture")
	check(soon(function() return #named(s, "fair_guest", 40) == 6 end), "six Numéros 7 viennent regarder")
	fair.dismount(player)
	wait(0.5)
	local x, y, z = clock.unworld(s, player:get_pos())
	check(not player:get_attach() and math.abs(x) < 2 and z > 12 and y < 3,
		("à terre, à l'entrée : %.1f, %.1f, %.1f"):format(x, y, z))
	later = 8 * 86400
	check(soon(function() return not fair.is_running(s) end), "sept jours plus tard, il se rendort")
	check(soon(function() return count(s, OFF) == dark and count(s, ON) == bright end), "et la fête avec lui")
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
