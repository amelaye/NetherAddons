-- Structures : où elles sont, et leur pose tranche par tranche.
--
-- PLACE. Fonction pure de la graine et de la région : on essaie des endroits tirés au hasard et on lit les cavernes par
-- le calcul (src/cave.lua), jamais sur la carte. Le résultat est le même quel que soit le chunk visité en premier.
-- PLAN. Un lieu est bâti une fois, en mémoire, par du code (src/structures/<lieu>.lua). Chaque chunk qu'il touche en
-- recopie sa part, dans minp..maxp seulement.
-- EN JEU. Tout ce qu'un mécanisme doit savoir se recalcule depuis le lieu (`site_at`) : rien n'est écrit sur la carte.

local floor = math.floor
local SPREAD = 0.35 -- les lieux restent dans ce rayon autour du centre, en part de la taille d'une région
local TRIES = 640 -- endroits essayés par lieu ; presque tous sont écartés dès la première lecture
local SLICE = 8 -- essais entre deux pauses de la recherche
local BUDGET = 6000 -- microsecondes de recherche en avance, par joueur et par quart de seconde
local APART = 70 -- distance minimale entre deux lieux
local HALF = 59 -- demi-emprise du plus grand des lieux

return function(dir, regions, cave, lakes, terraces, base, craft)
	local S = core.get_translator("netheraddons")
	local M = {}
	local kit = { S = S, structures = M, regions = regions, cave = cave, lakes = lakes, terraces = terraces, base = base,
		craft = craft }
	dofile(dir .. "blocks.lua")(kit)
	dofile(dir .. "alembic_blocks.lua")(kit)
	dofile(dir .. "titans_blocks.lua")(kit)
	dofile(dir .. "obsidian_blocks.lua")(kit)
	dofile(dir .. "mechanical_blocks.lua")(kit)
	local Plan = dofile(dir .. "plan.lua")(regions)
	local kinds, small, big = {}, {}, {} -- small, big : noms des lieux par biome
	kit.world, kit.unworld = Plan.world, Plan.unworld
	dofile(dir .. "upkeep.lua")(kit)
	for _, name in ipairs({ "baths", "caravan", "maw", "orchestra", "chalet", "knucklebones",
		"black_lighthouse", "glass_caravan", "fulgurite_garden", "railless", "greenhouse", "hospital" }) do
		kinds[name] = dofile(dir .. name .. ".lua")(kit)
		local biome = kinds[name].biome
		small[biome] = small[biome] or {}
		table.insert(small[biome], name)
	end
	kinds.alembic = dofile(dir .. "alembic.lua")(kit)
	kinds.nave = dofile(dir .. "nave.lua")(kit)
	kinds.palace = dofile(dir .. "palace.lua")(kit)
	kinds.clockzero = dofile(dir .. "clockzero.lua")(kit)
	for _, name in ipairs({ "alembic", "nave", "palace", "clockzero" }) do big[kinds[name].biome] = name end
	kinds.carousel = dofile(dir .. "carousel.lua")(kit)
	local wonders = { mechanical = "carousel" } -- la merveille d'une région, quand elle n'a pas de grand site
	M.kinds = kinds

	-- À appeler dans `fit` avant une étape coûteuse : la recherche reprendra au passage suivant
	kit.pause = coroutine.yield

	-- Pour un lieu rond et large (rayon `round`), dont le socle s'arrête tout seul au-dessus du manteau (`kit.footing`).
	-- Le sol du Nether est une croûte mince : neuf blocs dessous, c'est presque toujours le manteau. On lit donc le sol
	-- lui-même, sur son tour et au milieu, où une butte ne doit pas l'enterrer.
	function kit.is_level(round, x, y0, y1, z)
		for i = 0, 11 do
			local dx, dz = math.cos(i * math.pi / 6), math.sin(i * math.pi / 6)
			local px, pz = floor(x + round * dx + 0.5), floor(z + round * dz + 0.5)
			if not cave.can_carve(px, y0, pz) or not cave.can_carve(px, y1, pz) or not cave.is_safe(px, y0 - 3, pz) then
				return false
			end
			if i % 2 == 0 then
				px, pz = floor(x + round * dx / 2 + 0.5), floor(z + round * dz / 2 + 0.5)
				if not cave.is_air(px, y0 + 1, pz) or not cave.is_safe(px, y0 - 3, pz) then return false end
			end
		end
		return cave.is_air(x, y0 + 1, z) and cave.is_safe(x, y0 - 3, z)
	end
	-- Profondeur du socle sous une colonne du plan, au plus `most` blocs : il comble les creux, jamais le manteau
	function kit.footing(site, x, z, most)
		local w = kit.world(site, x, 0, z)
		for k = 1, most do if not cave.is_safe(w.x, w.y - k, w.z) then return k - 1 end end
		return most
	end

	-- Emprise d'un lieu : rien autour qui la gêne, et pas de roche à lave là où l'on dégage de l'air (de y0 à y1)
	function kit.is_clear(minp, maxp, y0, y1, round)
		if round then
			if not kit.is_level(round, (minp.x + maxp.x) / 2, y0, y1, (minp.z + maxp.z) / 2) then return false end
		else
			for _, x in ipairs({ minp.x, maxp.x }) do for _, z in ipairs({ minp.z, maxp.z }) do
				if not cave.can_carve(x, y0, z) or not cave.can_carve(x, y1, z) or not cave.is_safe(x, minp.y, z) then
					return false
				end
			end end
		end
		kit.pause()
		if #lakes.list(minp, maxp) > 0 then return false end
		kit.pause()
		return #terraces.list(minp, maxp) == 0
	end

	-- Terrain à peu près plat sous une caverne assez haute. o : radius, tall, drop et rise (écarts de sol admis), below,
	-- round (voir is_level)
	function kit.fit_flat(x, top, z, rnd, o)
		if not cave.is_air(x, top, z) then return nil end
		local y = cave.floor_below(x, top, z, 80)
		if not y or not cave.is_air(x, y + o.tall, z) then return nil end
		local sum = 0
		for i = 0, 7 do
			local a = i * math.pi / 4
			local px, pz = floor(x + o.radius * math.cos(a)), floor(z + o.radius * math.sin(a))
			local h = cave.height_near(px, y, pz)
			if not h or h - y < -o.drop or h - y > o.rise or not cave.is_air(px, y + math.min(9, o.tall), pz) then return nil end
			sum = sum + h - y
		end
		y = y + floor(sum / 8 + 0.5) + 1
		local reach = o.radius + 5
		local minp = { x = x - reach, y = y - o.below, z = z - reach }
		local maxp = { x = x + reach, y = y + o.tall, z = z + reach }
		if not kit.is_clear(minp, maxp, y + 1, y + 8, o.round) then return nil end
		return { x = x, y = y, z = z, turn = floor(rnd(4) * 4), minp = minp, maxp = maxp }
	end

	local function overlaps(a, list)
		for _, b in ipairs(list) do
			local apart = kinds[b.kind].apart or APART
			if (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 < apart * apart then return true end
		end
	end

	-- Un lieu reste près du centre de sa région (M.list compte dessus) et loin des régions voisines : ses voisins, qui
	-- l'ignorent, ne peuvent donc pas bâtir au même endroit.
	local function belongs(site, cell, margin)
		local reach = SPREAD * regions.size
		if math.abs(site.x - cell.x) > reach or math.abs(site.z - cell.z) > reach then return false end
		for i = cell.cx - 2, cell.cx + 2 do for j = cell.cz - 2, cell.cz + 2 do
			local o = regions:cell(cell.stage, i, j)
			if o ~= cell then
				local gap = math.sqrt((o.x - cell.x) ^ 2 + (o.z - cell.z) ^ 2)
				local border = ((o.x - site.x) ^ 2 + (o.z - site.z) ^ 2 - (cell.x - site.x) ^ 2 - (cell.z - site.z) ^ 2) / (2 * gap)
				if border < (margin or APART / 2) then return false end
			end
		end end
		return true
	end

	local function near_biome(x, z, cell)
		local owner, edge = regions:cell_at(cell.stage, x, z)
		return owner == cell and edge > 40
	end

	-- Petites structures d'une région : deux ou trois, toutes différentes. La recherche s'interrompt de temps en temps :
	-- M.prepare l'avance par tranches, M.sites la termine d'une traite. Le résultat est le même.
	local function search(cell, list)
		local choices = small[cell.biome] or {}
		local low, high = regions:stage_bounds(cell.stage)
		local salt = 700000 + cell.stage * 100000
		local first = floor(regions:hash(salt, cell.cx, cell.cz) * #choices)
		local wanted = regions:hash(salt + 1, cell.cx, cell.cz) < 0.5 and 2 or 3
		-- Le grand site d'abord, puis les petits, qui l'évitent
		local names, grand = {}, big[cell.biome]
		for i = 1, #choices do names[i] = choices[(first + i - 1) % #choices + 1] end
		if grand and regions:hash(salt + 2, cell.cx, cell.cz) < kinds[grand].chance then names[0] = grand end
		-- i choisit les tirages de ce lieu : ils ne dépendent pas des autres
		local function settle(name, i)
			local margin = kinds[name].half and kinds[name].half + APART / 2
			local x, y, z
			for try = 1, kinds[name].tries or TRIES do
				local function rnd(k) return regions:hash(salt + 10 + (i * 10000 + try) * 16 + k, cell.cx, cell.cz) end
				x = floor(cell.x + (rnd(1) - 0.5) * 2 * SPREAD * regions.size)
				z = floor(cell.z + (rnd(2) - 0.5) * 2 * SPREAD * regions.size)
				y = floor(low + 40 + rnd(3) * (high - low - 80))
				-- le tri gratuit d'abord : lire la caverne coûte bien plus cher
				local site = belongs({ x = x, z = z }, cell, margin) and near_biome(x, z, cell) and kinds[name].fit(x, y, z, rnd)
				if site and belongs(site, cell, margin) and site.y > low + 20 and site.y < high - 30 and site.minp.y > low
					and site.maxp.y < high and not overlaps(site, list) then
					site.kind, site.cell, site.seed = name, cell, floor(rnd(15) * 1000000)
					site.key = name .. ":" .. site.x .. "," .. site.y .. "," .. site.z
					list[#list + 1] = site
					return true
				end
				if try % SLICE == 0 then coroutine.yield() end
			end
		end
		if names[0] then settle(names[0], 0) end
		local wonder = wonders[cell.biome]
		if wonder and #list == 0 and regions:hash(salt + 3, cell.cx, cell.cz) < kinds[wonder].chance then
			settle(wonder, 9)
		end
		wanted = wanted + #list -- le grand site, ou la merveille, s'ajoute aux petits lieux
		for i = 1, #choices do
			if #list >= wanted then break end
			settle(names[i], i)
		end
	end

	-- Avance la recherche d'une tranche (quelques millisecondes). Vrai quand elle est finie.
	function M.prepare(cell)
		if cell.sites then return true end
		if not small[cell.biome] and not big[cell.biome] then cell.sites = {} return true end
		if not cell.search then
			cell.found = {}
			cell.search = coroutine.create(search)
		end
		local ok, err = coroutine.resume(cell.search, cell, cell.found)
		if not ok then error(err) end
		if coroutine.status(cell.search) ~= "dead" then return false end
		cell.sites, cell.search, cell.found = cell.found, nil, nil
		return true
	end

	-- Une région peut-elle avoir un lieu qui touche cette zone ?
	local function may_touch(cell, x0, z0, x1, z1)
		local reach = SPREAD * regions.size + HALF + 2
		return (small[cell.biome] or big[cell.biome]) ~= nil and cell.x + reach >= x0 and cell.x - reach <= x1
			and cell.z + reach >= z0 and cell.z - reach <= z1
	end

	-- Vrai si les lieux à moins de `around` blocs d'un point sont déjà cherchés. Une boucle de jeu attend qu'ils le soient
	-- (M.live s'en charge par tranches) : M.list finirait la recherche d'une traite, et figerait le serveur.
	function M.is_ready(pos, around)
		local stage = regions:stage_at(pos.x, pos.y, pos.z)
		if not stage then return true end -- dans la croûte, aucun lieu
		around = around or 0
		local cx, cz = floor(pos.x / regions.size), floor(pos.z / regions.size)
		for i = cx - 1, cx + 1 do for j = cz - 1, cz + 1 do
			local cell = regions:cell(stage, i, j)
			if not cell.sites and may_touch(cell, pos.x - around, pos.z - around, pos.x + around, pos.z + around) then
				return false
			end
		end end
		return true
	end

	function M.sites(cell)
		while not M.prepare(cell) do end -- luacheck: ignore 542
		return cell.sites
	end

	-- Lieux qui touchent une zone
	function M.list(minp, maxp)
		local list, size = {}, regions.size
		for stage = 1, 3 do
			local low, high = regions:stage_bounds(stage)
			if maxp.y >= low and minp.y <= high then
				for i = floor(minp.x / size) - 1, floor(maxp.x / size) + 1 do
					for j = floor(minp.z / size) - 1, floor(maxp.z / size) + 1 do
						local cell = regions:cell(stage, i, j)
						if may_touch(cell, minp.x, minp.z, maxp.x, maxp.z) then
							for _, s in ipairs(M.sites(cell)) do
								if terraces.touches(s, { minp = minp, maxp = maxp }) then list[#list + 1] = s end
							end
						end
					end
				end
			end
		end
		return list
	end

	function M.site_at(pos, kind)
		for _, s in ipairs(M.list(pos, pos)) do if not kind or s.kind == kind then return s end end
	end

	-- Grand site dont le centre est à moins de `reach` blocs, ou nil
	function M.big_near(pos, reach)
		for _, s in ipairs(M.list(vector.offset(pos, -reach, -reach, -reach), vector.offset(pos, reach, reach, reach))) do
			if kinds[s.kind].big
				and (s.x - pos.x) ^ 2 + (s.y + 20 - pos.y) ^ 2 + (s.z - pos.z) ^ 2 < reach * reach then return s end
		end
	end

	-- Vrai si un point est dans l'emprise d'un lieu (arrivée des portails)
	function M.covers(x, y, z) return M.site_at({ x = x, y = y, z = z }) ~= nil end

	-- Le plan d'un lieu, gardé en mémoire tant qu'il sert
	-- Un grand site demande jusqu'à une demi-seconde de dessin : il se bâtit par tranches quand un joueur approche
	-- (M.draw_ahead), ou d'une traite si un chunk n'attend pas.
	local plans, order, drawing = {}, {}, {}
	local function draw_slice(site)
		local job = drawing[site.key]
		if not job then
			job = { plan = Plan.new(site) }
			job.plan.sliced = true
			job.work = coroutine.create(function()
				kinds[site.kind].build(job.plan, site)
				job.plan:finish()
			end)
			drawing[site.key] = job
		end
		local ok, err = coroutine.resume(job.work)
		if not ok then error(debug.traceback(job.work, err)) end
		if coroutine.status(job.work) ~= "dead" then return end
		drawing[site.key], plans[site.key] = nil, job.plan
		order[#order + 1] = site.key
		if #order > 8 then plans[table.remove(order, 1)] = nil end
	end
	function M.plan(site)
		while not plans[site.key] do draw_slice(site) end
		return plans[site.key]
	end
	local AHEAD = 260
	function M.draw_ahead(pos, sites, stop)
		for _, s in ipairs(sites) do
			if (s.x - pos.x) ^ 2 + (s.y - pos.y) ^ 2 + (s.z - pos.z) ^ 2 < AHEAD * AHEAD then
				while not plans[s.key] do
					if core.get_us_time() > stop then return end
					draw_slice(s)
				end
			end
		end
	end
	-- Nom du bloc prévu par le plan à cet endroit, ou nil
	function M.planned(site, pos)
		local plan = M.plan(site)
		if not plan.index then
			plan.index = {}
			for _, c in ipairs(plan.cells) do plan.index[core.hash_node_position(c)] = c[6] end
		end
		return plan.index[core.hash_node_position(pos)]
	end

	-- Ce qu'une structure a le droit de remplacer : l'air, la roche du Nether et nos propres blocs. Jamais le manteau.
	-- Un grand site remplace aussi la roche profonde de son emprise : `fit` l'a tenu à distance de l'océan de lave.
	local replaceable, deep
	-- La roche profonde mise à nu est doublée de roche soufrée (épaisseur donnée par `hollow`) : elle cache de la lave.
	function M.place(site, data, vm, area, minp, maxp)
		if not replaceable then
			deep = core.get_content_id("nether:rack_deep")
			replaceable = { [core.get_content_id("air")] = true, [core.get_content_id("nether:rack")] = true }
			for name in pairs(core.registered_nodes) do
				if name:sub(1, 13) == "netheraddons:" then replaceable[core.get_content_id(name)] = true end
			end
		end
		local x0, y0, z0, x1, y1, z1 = minp.x, minp.y, minp.z, maxp.x, maxp.y, maxp.z
		-- Un grand site dégage d'abord sa salle : `hollow` donne, par colonne, le bas et le haut du vide
		local hollow, big_site = kinds[site.kind].hollow, kinds[site.kind].big
		if hollow then
			local c_air, c_rock = core.get_content_id("air"), core.get_content_id(kinds[site.kind].skin)
			local c_sand = core.get_content_id("netheraddons:black_sand") -- au-dessus du vide, il tomberait
			for z = math.max(z0, site.minp.z), math.min(z1, site.maxp.z) do
				for x = math.max(x0, site.minp.x), math.min(x1, site.maxp.x) do
					local low, high, wall, thick = hollow(site, x, z)
					if low then
						local from, to = math.max(low - thick, y0), math.min(high + thick, y1)
						local vi = area:index(x, from, z)
						for y = from, to do
							if wall or y < low or y > high then
								if data[vi] == deep or data[vi] == c_sand and y > high then data[vi] = c_rock end
							elseif replaceable[data[vi]] or data[vi] == deep then
								data[vi] = c_air
							end
							vi = vi + area.ystride
						end
					end
					local top, skin = kinds[site.kind].mound(site, x, z)
					if top then
						local c_skin, c_fill = core.get_content_id(skin), core.get_content_id(kinds[site.kind].fill)
						for y = math.max(site.minp.y, y0), math.min(top, y1) do
							local vi = area:index(x, y, z)
							if data[vi] == c_air then data[vi] = y == top and c_skin or c_fill end
						end
					end
				end
			end
		end
		for _, c in ipairs(M.plan(site).cells) do
			local x, y, z = c[1], c[2], c[3]
			if x >= x0 and x <= x1 and y >= y0 and y <= y1 and z >= z0 and z <= z1 then
				local vi = area:index(x, y, z)
				if replaceable[data[vi]] or big_site and data[vi] == deep then
					data[vi] = c[4]
					-- l'orientation passe par le VoxelManip : nether n'y écrira ensuite que les numéros de blocs
					if c[5] ~= 0 then vm:set_node_at(c, { name = c[6], param2 = c[5] }) end
				end
			end
		end
	end

	-- Coffres : remplis une fois le chunk écrit
	local function fill_chest(site, chest)
		local pos = chest.pos
		if core.get_node(pos).name ~= "default:chest" then return end
		local inv = core.get_meta(pos):get_inventory()
		local random = PcgRandom(site.seed + chest.index)
		local size = inv:get_size("main")
		for _, loot in ipairs(chest.loot) do
			if core.registered_items[loot[1]] and random:next(1, 1000) <= (loot[4] or 1) * 1000 then
				local slot = random:next(1, size)
				while not inv:get_stack("main", slot):is_empty() do slot = slot % size + 1 end
				inv:set_stack("main", slot, ItemStack(loot[1] .. " " .. random:next(loot[2], loot[3])))
			end
		end
	end
	local function inside(p, a, b)
		return p.x >= a.x and p.x <= b.x and p.y >= a.y and p.y <= b.y and p.z >= a.z and p.z <= b.z
	end
	core.register_on_generated(function(minp, maxp)
		if minp.y > nether.DEPTH_CEILING or maxp.y < nether.DEPTH_FLOOR then return end
		for _, site in ipairs(M.list(minp, maxp)) do
			local plan = M.plan(site)
			for _, p in ipairs(plan.constructs) do
				local def = inside(p, minp, maxp) and core.registered_nodes[core.get_node(p).name]
				if def and def.on_construct then def.on_construct(p) end
			end
			for _, chest in ipairs(plan.chests) do
				if inside(chest.pos, minp, maxp) then fill_chest(site, chest) end
			end
		end
	end)

	kit.site_at = M.site_at
	M.world = Plan.world

	function M.live(players)
		for _, kind in pairs(kinds) do if kind.live then kind.live(players) end end
		kit.start_upkeep(players)
		-- Chercher à l'avance les lieux des régions voisines : sinon le premier chunk qui les touche attendrait.
		-- D'abord ceux qui peuvent toucher le joueur : boss, manège et rouages n'attendent qu'eux (M.is_ready).
		players.register_watcher(function(_, state)
			if not state.pos or not state.biome then return end
			local size, stage = regions.size, regions:stage_at(state.pos.x, state.pos.y, state.pos.z)
			local cx, cz = floor(state.pos.x / size), floor(state.pos.z / size)
			local stop = core.get_us_time() + BUDGET
			for turn = 1, 2 do for i = cx - 1, cx + 1 do for j = cz - 1, cz + 1 do
				local cell = regions:cell(stage, i, j)
				if (turn == 1) == may_touch(cell, state.pos.x, state.pos.z, state.pos.x, state.pos.z) then
					while not cell.sites do
						if core.get_us_time() > stop then return end
						M.prepare(cell)
					end
					M.draw_ahead(state.pos, cell.sites, stop)
				end
			end end end
		end)
	end

	-- Travaux sur un lieu déjà bâti (victoire, renaissance) : toute l'emprise est d'abord chargée
	function M.with_site(site, fn)
		core.emerge_area(site.minp, { x = site.maxp.x, y = site.minp.y + (kinds[site.kind].load or 64),
			z = site.maxp.z }, function(_, _, left)
			if left == 0 then core.after(0, fn) end
		end)
	end

	-- Repeint les blocs d'un lieu par petits paquets. choose(cellule, nom présent) -> nouveau nom, ou nil pour laisser.
	local BATCH = 1500
	function M.repaint(site, choose, done)
		local cells, i, pass, changed = M.plan(site).cells, 0, 1, 0
		local function go()
			local groups, count, looked = {}, 0, 0
			while i < #cells and count < BATCH and looked < 12000 do
				i, looked = i + 1, looked + 1
				local c = cells[i]
				if c.what then
					local here = core.get_node(c).name
					local name = choose(c, here)
					if name and name ~= here then
						if c[5] ~= 0 and name == c[6] then
							core.swap_node(c, { name = name, param2 = c[5] })
						else
							groups[name] = groups[name] or {}
							table.insert(groups[name], { x = c.x, y = c.y, z = c.z })
						end
						count = count + 1
					end
				end
			end
			for name, list in pairs(groups) do core.bulk_set_node(list, { name = name }) end
			changed = changed + count
			if i < #cells then return core.after(0.1, go) end
			-- un chunk voisin qui finit d'être généré peut avoir réécrit d'anciens blocs : une seconde passe les rattrape
			if changed > 0 and pass < 3 then
				i, pass, changed = 0, pass + 1, 0
				return core.after(1, go)
			end
			if done then done() end
		end
		go()
	end

	-- Points de vue pour tools/apercu.sh
	function M.preview(site, where, width)
		local v = kinds[site.kind].views[where]
		if not v then return {} end
		width = v.wide or width
		local down, size = v.down or 20, { w = v.wide, h = v.tall, down = v.down }
		local function spot(x, y, z)
			local p = Plan.world(site, x, y, z)
			return p.x - site.x + width / 2 + 0.5, p.y - site.y + down + 0.5, p.z - site.z + width / 2 + 0.5
		end
		-- pièces mobiles du lieu : planètes, aiguilles, manège
		local entities
		if kinds[site.kind].model_pieces then
			local a, b = Plan.world(site, 0, 0, 0), Plan.world(site, 0, 0, 1)
			local yaw = math.atan2(-(b.x - a.x), b.z - a.z)
			entities = {}
			for i, e in ipairs(kinds[site.kind].model_pieces(where)) do
				local x, y, z = spot(e[3], e[4], e[5])
				entities[i] = { mesh = "netheraddons_" .. e[1] .. ".b3d", textures = { "netheraddons_" .. e[2] .. ".png" }, x = x,
					y = y, z = z, scale = e[6], roll = e[7], frame = e[8], yaw = yaw + (e[9] or 0), glow = e[10] or 9 }
			end
		end
		if v.orbit then
			local x, y, z = spot(unpack(v.orbit))
			local a, _, b = spot(v.orbit[1] + v.from[1], 0, v.orbit[3] + v.from[2])
			return { orbit = { x = x, y = y, z = z, reach = v.reach, up = v.up, wide = 0.5, from = math.atan2(b - z, a - x) },
				zoom = v.zoom, w = size.w, h = size.h, down = size.down, entities = entities }
		end
		local x, y, z = spot(unpack(v.eye))
		local a, b, c = spot(unpack(v.target))
		local flat = math.sqrt((a - x) ^ 2 + (c - z) ^ 2)
		return { camera = { x = x, y = y, z = z, yaw = math.atan2(c - z, a - x), pitch = (b - y) / flat }, zoom = v.zoom,
			w = size.w, h = size.h, down = size.down, entities = entities }
	end

	return M
end
