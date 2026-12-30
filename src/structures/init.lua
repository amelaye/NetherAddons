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
local HALF = 19 -- demi-emprise maximale d'une petite structure

return function(dir, regions, cave, lakes, terraces, base)
	local S = core.get_translator("netheraddons")
	local M = {}
	local kit = { S = S, regions = regions, cave = cave, lakes = lakes, terraces = terraces, base = base }
	dofile(dir .. "blocks.lua")(kit)
	local Plan = dofile(dir .. "plan.lua")(regions)
	local kinds, small = {}, {}
	for _, name in ipairs({ "baths", "caravan", "maw" }) do
		kinds[name] = dofile(dir .. name .. ".lua")(kit)
		local biome = kinds[name].biome
		small[biome] = small[biome] or {}
		table.insert(small[biome], name)
	end
	M.kinds = kinds

	-- À appeler dans `fit` avant une étape coûteuse : la recherche reprendra au passage suivant
	kit.pause = coroutine.yield

	-- Emprise d'un lieu : rien autour qui la gêne, et pas de roche à lave là où l'on dégage de l'air (de y0 à y1)
	function kit.is_clear(minp, maxp, y0, y1)
		for _, x in ipairs({ minp.x, maxp.x }) do for _, z in ipairs({ minp.z, maxp.z }) do
			if not cave.can_carve(x, y0, z) or not cave.can_carve(x, y1, z) or not cave.is_safe(x, minp.y, z) then
				return false
			end
		end end
		kit.pause()
		if #lakes.list(minp, maxp) > 0 then return false end
		kit.pause()
		return #terraces.list(minp, maxp) == 0
	end

	local function overlaps(a, list)
		for _, b in ipairs(list) do
			if (a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2 < APART * APART then return true end
		end
	end

	-- Un lieu reste près du centre de sa région (M.list compte dessus) et loin des régions voisines : ses voisins, qui
	-- l'ignorent, ne peuvent donc pas bâtir au même endroit.
	local function belongs(site, cell)
		local reach = SPREAD * regions.size
		if math.abs(site.x - cell.x) > reach or math.abs(site.z - cell.z) > reach then return false end
		for i = cell.cx - 2, cell.cx + 2 do for j = cell.cz - 2, cell.cz + 2 do
			local o = regions:cell(cell.stage, i, j)
			if o ~= cell then
				local gap = math.sqrt((o.x - cell.x) ^ 2 + (o.z - cell.z) ^ 2)
				local border = ((o.x - site.x) ^ 2 + (o.z - site.z) ^ 2 - (cell.x - site.x) ^ 2 - (cell.z - site.z) ^ 2) / (2 * gap)
				if border < APART / 2 then return false end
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
		local choices = small[cell.biome]
		local low, high = regions:stage_bounds(cell.stage)
		local salt = 700000 + cell.stage * 100000
		local first = floor(regions:hash(salt, cell.cx, cell.cz) * #choices)
		local wanted = regions:hash(salt + 1, cell.cx, cell.cz) < 0.5 and 2 or 3
		for i = 0, #choices - 1 do
			if #list >= wanted then break end
			local name = choices[(first + i) % #choices + 1]
			local x, y, z
			for try = 1, kinds[name].tries or TRIES do
				local function rnd(k) return regions:hash(salt + 10 + (i * 10000 + try) * 16 + k, cell.cx, cell.cz) end
				x = floor(cell.x + (rnd(1) - 0.5) * 2 * SPREAD * regions.size)
				z = floor(cell.z + (rnd(2) - 0.5) * 2 * SPREAD * regions.size)
				y = floor(low + 40 + rnd(3) * (high - low - 80))
				-- le tri gratuit d'abord : lire la caverne coûte bien plus cher
				local site = belongs({ x = x, z = z }, cell) and near_biome(x, z, cell) and kinds[name].fit(x, y, z, rnd)
				if site and belongs(site, cell) and site.y > low + 20 and site.y < high - 30 and not overlaps(site, list) then
					site.kind, site.cell, site.seed = name, cell, floor(rnd(15) * 1000000)
					site.key = name .. ":" .. site.x .. "," .. site.y .. "," .. site.z
					list[#list + 1] = site
					break
				end
				if try % SLICE == 0 then coroutine.yield() end
			end
		end
	end

	-- Avance la recherche d'une tranche (quelques millisecondes). Vrai quand elle est finie.
	function M.prepare(cell)
		if cell.sites then return true end
		if not small[cell.biome] then cell.sites = {} return true end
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

	function M.sites(cell)
		while not M.prepare(cell) do end -- luacheck: ignore 542
		return cell.sites
	end

	-- Lieux qui touchent une zone
	function M.list(minp, maxp)
		local list = {}
		local size, reach = regions.size, SPREAD * regions.size + HALF + 2
		for stage = 1, 3 do
			local low, high = regions:stage_bounds(stage)
			if maxp.y >= low and minp.y <= high then
				for i = floor(minp.x / size) - 1, floor(maxp.x / size) + 1 do
					for j = floor(minp.z / size) - 1, floor(maxp.z / size) + 1 do
						local cell = regions:cell(stage, i, j)
						if small[cell.biome] and cell.x + reach >= minp.x and cell.x - reach <= maxp.x
							and cell.z + reach >= minp.z and cell.z - reach <= maxp.z then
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

	-- Vrai si un point est dans l'emprise d'un lieu (arrivée des portails)
	function M.covers(x, y, z) return M.site_at({ x = x, y = y, z = z }) ~= nil end

	-- Le plan d'un lieu, gardé en mémoire tant qu'il sert
	local plans, order = {}, {}
	function M.plan(site)
		local plan = plans[site.key]
		if not plan then
			plan = Plan.new(site)
			kinds[site.kind].build(plan, site)
			plan:finish()
			plans[site.key] = plan
			order[#order + 1] = site.key
			if #order > 6 then plans[table.remove(order, 1)] = nil end
		end
		return plan
	end

	-- Ce qu'une structure a le droit de remplacer : l'air, la roche du Nether et nos propres blocs. Jamais le manteau.
	local replaceable
	function M.place(site, data, vm, area, minp, maxp)
		if not replaceable then
			replaceable = { [core.get_content_id("air")] = true, [core.get_content_id("nether:rack")] = true }
			for name in pairs(core.registered_nodes) do
				if name:sub(1, 13) == "netheraddons:" then replaceable[core.get_content_id(name)] = true end
			end
		end
		local x0, y0, z0, x1, y1, z1 = minp.x, minp.y, minp.z, maxp.x, maxp.y, maxp.z
		for _, c in ipairs(M.plan(site).cells) do
			local x, y, z = c[1], c[2], c[3]
			if x >= x0 and x <= x1 and y >= y0 and y <= y1 and z >= z0 and z <= z1 then
				local vi = area:index(x, y, z)
				if replaceable[data[vi]] then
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

	-- Position du monde d'un point du plan d'un lieu
	function kit.world(site, x, y, z) return Plan.world(site, x, y, z) end
	kit.site_at = M.site_at

	function M.live(players)
		for _, kind in pairs(kinds) do if kind.live then kind.live(players) end end
		-- Chercher à l'avance les lieux des régions voisines : sinon le premier chunk qui les touche attendrait
		players.register_watcher(function(_, state)
			if not state.pos or not state.biome then return end
			local size, stage = regions.size, regions:stage_at(state.pos.x, state.pos.y, state.pos.z)
			local cx, cz = floor(state.pos.x / size), floor(state.pos.z / size)
			local stop = core.get_us_time() + BUDGET
			for i = cx - 1, cx + 1 do for j = cz - 1, cz + 1 do
				local cell = regions:cell(stage, i, j)
				while not cell.sites do
					if core.get_us_time() > stop then return end
					M.prepare(cell)
				end
			end end
		end)
	end

	-- Points de vue pour tools/apercu.sh
	function M.preview(site, where, width)
		local v = kinds[site.kind].views[where]
		local function spot(x, y, z)
			local p = Plan.world(site, x, y, z)
			return p.x - site.x + width / 2 + 0.5, p.y - site.y + 20.5, p.z - site.z + width / 2 + 0.5
		end
		if v.orbit then
			local x, y, z = spot(unpack(v.orbit))
			local a, _, b = spot(v.orbit[1] + v.from[1], 0, v.orbit[3] + v.from[2])
			return { orbit = { x = x, y = y, z = z, reach = v.reach, up = v.up, wide = 0.5, from = math.atan2(b - z, a - x) } }
		end
		local x, y, z = spot(unpack(v.eye))
		local a, b, c = spot(unpack(v.target))
		local flat = math.sqrt((a - x) ^ 2 + (c - z) ^ 2)
		return { camera = { x = x, y = y, z = z, yaw = math.atan2(c - z, a - x), pitch = (b - y) / flat }, zoom = v.zoom }
	end

	return M
end
