-- Exécuté dans un VRAI serveur, monde jetable (tests/integration/run.sh). Dernière ligne : « FIN : <n> échec(s) ».
-- na_itest_order = 1 ou -1 : sens d'exploration. Les terrains des deux scénarios sont comparés par compare.lua.
local CHUNK, OFFSET = 80, -32
local failures = 0
local function log(text) core.log("action", "[itest] " .. text) end
local function check(ok, label)
	if not ok then failures = failures + 1 end
	core.log(ok and "action" or "error", "[itest] " .. (ok and "OK " or "ÉCHEC ") .. label)
end

local original_time = 0
do -- temps total des générateurs du thread principal, pour situer le coût de notre passe
	core.register_on_mods_loaded(function()
		for i, f in ipairs(core.registered_on_generateds) do
			local wrapped = function(...)
				local t0 = core.get_us_time()
				f(...)
				original_time = original_time + core.get_us_time() - t0
			end
			core.callback_origins[wrapped] = core.callback_origins[f]
			core.registered_on_generateds[i] = wrapped
		end
	end)
end

local function chunk_min(v) return math.floor((v - OFFSET) / CHUNK) * CHUNK + OFFSET end

local function emerge(minp, maxp, done)
	local errors = 0
	core.emerge_area(minp, maxp, function(_, action, remaining)
		if action == core.EMERGE_ERRORED or action == core.EMERGE_CANCELLED then errors = errors + 1 end
		if remaining == 0 then done(errors) end
	end)
end

local function read(minp, maxp)
	local vm = core.get_voxel_manip(minp, maxp)
	local emin, emax = vm:get_emerged_area()
	return vm:get_data(), VoxelArea:new({ MinEdge = emin, MaxEdge = emax }), vm:get_light_data()
end

core.after(0, function()
	local na = netheraddons
	local regions = na.regions
	local order = tonumber(core.settings:get("na_itest_order"))
	check(na.realm_enabled, "royaume du Nether actif")
	check(nether.DEPTH_CEILING == -5000 and nether.DEPTH_FLOOR == -10000, "Nether de -5000 à -10000")
	check(core.registered_chatcommands.na_ou and core.registered_chatcommands.na_cherche, "commandes enregistrées")
	local want = core.settings:get("na_itest_technic") == "true"
	check((core.get_modpath("technic") ~= nil) == want, want and "Technic chargé" or "Technic absent")

	-- Le calcul doit donner la même chose dans le moteur et avec luajit : comparé par run.sh
	local out = {}
	for i = 1, 200 do
		local x, y, z = (i * 7919) % 60000 - 30000, -5128 - (i * 613) % 4745, (i * 104729) % 60000 - 30000
		local r = regions:locate(x, y, z)
		out[i] = ("%d%s%d,%d"):format(r.stage, r.biome, r.cell.x, r.cell.z)
	end
	log("CARTE " .. core.get_mapgen_setting("seed") .. " " .. core.sha1(table.concat(out, " ")))

	-- Par biome : deux chunks voisins, dans la plus grande caverne trouvée près du centre de la région
	local names = {}
	local function name_of(id)
		names[id] = names[id] or core.get_name_from_content_id(id)
		return names[id]
	end
	local jobs = {}
	for _, biome in ipairs(na.biomes.order) do
		local cell = regions:find_nearest(biome, 0, 0, 8)
		local low, high = regions:stage_bounds(cell.stage)
		local best, best_noise
		for i = 0, 1500 do
			local p = vector.new(cell.x + (i * 37) % 121 - 60, low + 90 + (i * 53) % (high - low - 180),
				cell.z + (i * 71) % 121 - 60)
			local n = nether.mapgen.get_cave_perlin_at(p)
			if not best or n > best_noise then best, best_noise = p, n end
		end
		local minp = vector.apply(best, chunk_min)
		jobs[#jobs + 1] = { biome = biome, minp = minp, second = vector.offset(minp, CHUNK, 0, 0) }
	end
	if order < 0 then
		local reversed = {}
		for i = #jobs, 1, -1 do reversed[#reversed + 1] = jobs[i] end
		jobs = reversed
	end

	-- Un octet par bloc du mod, le même dans tous les mondes. Au-delà de 223 blocs, quelques-uns partagent le leur.
	local sorted, letters = {}, {}
	for name in pairs(core.registered_nodes) do
		if name:sub(1, 13) == "netheraddons:" then sorted[#sorted + 1] = name end
	end
	table.sort(sorted)
	for i, name in ipairs(sorted) do letters[name] = string.char(33 + (i - 1) % 223) end
	local function letter(name) return letters[name] end

	local function inspect(job)
		local minp, maxp = job.minp, vector.offset(job.minp, 2 * CHUNK - 1, CHUNK - 1, CHUNK - 1)
		local data, area, light = read(minp, maxp)
		local count, foreign, ours, dark, zone = {}, 0, 0, 0, {}
		local prefix = "netheraddons:"
		for z = minp.z, maxp.z do
			for y = minp.y, maxp.y do
				local row = {}
				for x = minp.x, maxp.x do
					local i = area:index(x, y, z)
					local name = name_of(data[i])
					local mine = name:sub(1, #prefix) == prefix
					count[name] = (count[name] or 0) + 1
					if mine then ours = ours + 1 end
					row[#row + 1] = mine and letter(name) or " "
					if mine and (core.registered_nodes[name].light_source or 0) > 9
						and math.floor(light[i] / 16) == 0 and y < maxp.y and x < maxp.x and z < maxp.z then
						dark = dark + 1
					end
					-- les arbres bleus et le mese de xnether vivent dans le manteau : ils doivent y rester
					if name == "nether:rack" or name == "xnether:rack_with_gold" or name:find("^xnether:purple") then
						local here = regions:locate(x, y, z)
						if here and here.biome ~= "classic" and here.edge > 20 then foreign = foreign + 1 end
					end
				end
				zone[#zone + 1] = table.concat(row)
			end
		end
		core.safe_file_write(core.get_worldpath() .. "/zone_" .. job.biome, table.concat(zone))
		if job.biome == "classic" then
			check((count["nether:rack"] or 0) > 1000, "classic : la roche du Nether est toujours là")
		else
			check(ours > 1000, job.biome .. " : " .. ours .. " blocs peints")
			check(foreign == 0, job.biome .. " : aucun bloc classique au cœur du biome (" .. foreign .. ")")
		end
		check(dark == 0, job.biome .. " : lampes éclairées (" .. dark .. " éteintes)")
		check(not count["nether:native_mapgen"] and not count.ignore, job.biome .. " : chunk complet")
	end

	-- Un lac par biome qui en a : plein, étanche, et évité par les portails
	local lake_jobs = {}
	for _, biome in ipairs(na.biomes.order) do
		local cell = regions:find_nearest(biome, 0, 0, 8)
		local low, high = regions:stage_bounds(cell.stage)
		local best
		for _, l in ipairs(na.lakes.list(vector.new(cell.x - 350, low, cell.z - 350),
				vector.new(cell.x + 350, high, cell.z + 350))) do
			if l.biome == biome and (not best or l.rx * l.rz > best.rx * best.rz) then best = l end
		end
		if best then lake_jobs[#lake_jobs + 1] = best end
	end
	check(#lake_jobs == 3, "biomes avec des lacs : " .. #lake_jobs)

	local function next_lake(done)
		local l = table.remove(lake_jobs, order > 0 and 1 or nil)
		local minp = vector.new(l.x - l.reach_x, l.level - l.depth - 4, l.z - l.reach_z)
		local maxp = vector.new(l.x + l.reach_x, l.level + 12, l.z + l.reach_z)
		local west, east = vector.new(l.x, maxp.y, maxp.z), vector.new(l.x + 1, minp.y, minp.z)
		local first, second = { minp, west }, { east, maxp }
		if order < 0 then first, second = second, first end
		emerge(first[1], first[2], function()
			emerge(second[1], second[2], function()
				core.after(2, function() -- laisser aux liquides le temps de couler, s'ils le peuvent
					local data, area = read(vector.subtract(minp, 1), vector.add(maxp, 1))
					local full, leaks, zone = 0, 0, {}
					for z = minp.z, maxp.z do for y = minp.y, maxp.y do for x = minp.x, maxp.x do
						local name = name_of(data[area:index(x, y, z)])
						zone[#zone + 1] = letter(name) or " "
						if name:find("^netheraddons:.*_flowing$") then leaks = leaks + 1 end
						if name:find("^netheraddons:.*_source$") then
							full = full + 1
							for _, d in ipairs({ { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 }, { 0, -1, 0 } }) do
								local id = data[area:index(x + d[1], y + d[2], z + d[3])]
								if id == core.CONTENT_AIR then leaks = leaks + 1 end
							end
						end
					end end end
					core.safe_file_write(core.get_worldpath() .. "/zone_lac_" .. l.biome, table.concat(zone))
					check(full > 100, ("lac de %s : %d blocs de liquide, %d x %d nœuds, %s"):format(l.biome, full,
						2 * l.rx, 2 * l.rz, core.pos_to_string(vector.new(l.x, l.level, l.z))))
					check(leaks == 0, "lac de " .. l.biome .. " : étanche (" .. leaks .. " fuites)")
					local y = nether.find_nether_ground_y(l.x, l.z, l.level + 25, "personne")
					check(not na.lakes.covers(l.x, y, l.z), "lac de " .. l.biome .. " : un portail l'évite")
					done()
				end)
			end)
		end)
	end

	-- Terrasses et petites structures : une moitié, puis l'autre, dans un sens ou dans l'autre selon le scénario
	local place_jobs = {}
	do
		local cell = regions:find_nearest("sulfur", 0, 0, 8)
		local low, high = regions:stage_bounds(1)
		local t = na.terraces.list(vector.new(cell.x - 200, low, cell.z - 200),
			vector.new(cell.x + 200, high, cell.z + 200))[1]
		if t then place_jobs[1] = { name = "terraces", minp = t.minp, maxp = t.maxp } end
		local found = {}
		for i = -4, 4 do for j = -4, 4 do
			for _, s in ipairs(na.structures.sites(regions:cell(1, cell.cx + i, cell.cz + j))) do
				if not found[s.kind] and s.cell.biome == "sulfur" then
					found[s.kind] = true
					place_jobs[#place_jobs + 1] = { name = s.kind, minp = s.minp, maxp = s.maxp }
				end
			end
		end end
		-- et ceux des Titans, avec un grand ossement
		local grave = regions:find_nearest("titans", 0, 0, 8)
		local found_titans = {}
		for i = -4, 4 do for j = -4, 4 do
			for _, s in ipairs(na.structures.sites(regions:cell(grave.stage, grave.cx + i, grave.cz + j))) do
				if not found_titans[s.kind] and s.cell.biome == "titans" then
					found_titans[s.kind] = true
					place_jobs[#place_jobs + 1] = { name = s.kind, minp = s.minp, maxp = s.maxp }
				end
			end
		end end
		local glow, ghigh = regions:stage_bounds(grave.stage)
		local relic = na.relics.list(vector.new(grave.x - 150, glow, grave.z - 150),
			vector.new(grave.x + 150, ghigh, grave.z + 150))[1]
		if relic then place_jobs[#place_jobs + 1] = { name = "relic", minp = relic.minp, maxp = relic.maxp } end
		-- le désert : son relief de verre et ses trois petits lieux. Le palais, trop vaste ici, a sa partie de joueur
		local dune = regions:find_nearest("obsidian", 0, 0, 8)
		local dlow, dhigh = regions:stage_bounds(dune.stage)
		local glass = na.relics.list(vector.new(dune.x - 150, dlow, dune.z - 150), vector.new(dune.x + 150, dhigh,
			dune.z + 150))[1]
		if glass then place_jobs[#place_jobs + 1] = { name = "glass", minp = glass.minp, maxp = glass.maxp } end
		local found_desert = { palace = true }
		for i = -4, 4 do for j = -4, 4 do
			for _, s in ipairs(na.structures.sites(regions:cell(dune.stage, dune.cx + i, dune.cz + j))) do
				if not found_desert[s.kind] and s.cell.biome == "obsidian" then
					found_desert[s.kind] = true
					place_jobs[#place_jobs + 1] = { name = s.kind, minp = s.minp, maxp = s.maxp }
				end
			end
		end end
		-- les Terres mécaniques : une pièce du relief, trois petits lieux, le manège. L'Horloge a sa partie de joueur
		local works = regions:find_nearest("mechanical", 0, 0, 8)
		local wlow, whigh = regions:stage_bounds(works.stage)
		local cog = na.relics.list(vector.new(works.x - 150, wlow, works.z - 150), vector.new(works.x + 150, whigh,
			works.z + 150))[1]
		if cog then place_jobs[#place_jobs + 1] = { name = "works", minp = cog.minp, maxp = cog.maxp } end
		local found_works = { clockzero = true }
		for i = -5, 5 do for j = -5, 5 do
			local near = regions:cell(works.stage, works.cx + i, works.cz + j)
			for _, s in ipairs(near.biome == "mechanical" and na.structures.sites(near) or {}) do
				if not found_works[s.kind] then
					found_works[s.kind] = true
					place_jobs[#place_jobs + 1] = { name = s.kind, minp = s.minp, maxp = s.maxp }
				end
			end
		end end
		table.sort(place_jobs, function(a, b) return (a.name < b.name) == (order > 0) end)
		check(#place_jobs == 19, "terrasses, trois reliefs, douze petits lieux, deux grands sites, une merveille : "
			.. #place_jobs)
	end
	local function next_place(done)
		local job = table.remove(place_jobs)
		local a, b = vector.copy(job.minp), vector.copy(job.maxp)
		local mid = math.floor((a.x + b.x) / 2)
		local first, second = { a, vector.new(mid, b.y, b.z) }, { vector.new(mid + 1, a.y, a.z), b }
		if order < 0 then first, second = second, first end
		emerge(first[1], first[2], function()
			emerge(second[1], second[2], function()
				core.after(2, function()
					local data, area = read(a, b)
					local zone, lava = {}, 0
					for z = a.z, b.z do for y = a.y, b.y do for x = a.x, b.x do
						local name = name_of(data[area:index(x, y, z)])
						-- une source au repos dans la roche profonde est normale ; une coulée veut dire qu'on l'a ouverte. Sauf
						-- dans le manteau (bruit sous 0,42), où nous n'écrivons jamais : là, un donjon de nether peut avoir
						-- son puits de lave au-dessus du vide.
						if name == "default:lava_flowing" and nether.mapgen.get_cave_perlin_at({ x = x, y = y, z = z }) >= 0.42 then
							lava = lava + 1
						end
						-- une eau qui coule peut différer d'un bloc selon l'ordre des calculs du moteur
						zone[#zone + 1] = not name:find("_flowing$") and letter(name) or " "
					end end end
					core.safe_file_write(core.get_worldpath() .. "/zone_lieu_" .. job.name, table.concat(zone))
					check(lava == 0, job.name .. " : aucune coulée de lave (" .. lava .. ")")
					done()
				end)
			end)
		end)
	end

	-- Portails : cinquante arrivées dans le marais, calculées avant que la zone existe, comme en jeu
	local portals_left, portal_faults = want and 0 or 50, {}
	local function next_portal(done)
		if portals_left == 50 then
			for i = 1, 50 do
				local cell = regions:find_nearest("sulfur", 0, 0, 8)
				local x, z = cell.x + (i * 37) % 160 - 80, cell.z + (i * 53) % 160 - 80
				local y = nether.find_nether_ground_y(x, z, -5500 - (i * 97) % 1000, "personne")
				portal_faults[i] = { x = x, y = y, z = z }
			end
		end
		local p = portal_faults[portals_left]
		portals_left = portals_left - 1
		local a, b = vector.offset(p, -1, -1, -1), vector.offset(p, 2, 4, 2)
		emerge(a, b, function()
			for _, node in ipairs(core.find_nodes_in_area(a, b, { "group:liquid", "group:lava" })) do
				p.fault = core.get_node(node).name
			end
			local under = core.get_node(vector.offset(p, 0, -1, 0)).name
			if core.registered_nodes[under].walkable == false then p.fault = p.fault or "vide sous le portail : " .. under end
			if na.structures.covers(p.x, p.y, p.z) then p.fault = "dans une structure" end
			if portals_left == 0 then
				local faults, first = 0, ""
				for _, q in ipairs(portal_faults) do
					if q.fault then faults, first = faults + 1, q.fault .. " " .. core.pos_to_string(q) end
				end
				check(faults == 0, "portails : 50 arrivées sûres dans le marais (" .. faults .. " mauvaises) " .. first)
			end
			done()
		end)
	end

	-- Le chunk voisin est généré APRÈS qu'un joueur a creusé et construit au bord du premier
	local index = 0
	local function next_job()
		index = index + 1
		local job = jobs[index]
		if not job and #lake_jobs > 0 then return next_lake(next_job) end
		if not job and #place_jobs > 0 then return next_place(next_job) end
		if not job and portals_left > 0 then return next_portal(next_job) end
		if not job then
			local s = na.mapgen_stats
			local ours, all = s.time_us / 1000 / s.chunks, original_time / 1000 / s.chunks
			log(("TEMPS %d chunks, %d peints : %.1f ms par chunk pour nous, %.1f ms pour nether"):format(
				s.chunks, s.painted, ours, all - ours))
			local parts = {}
			for part, us in pairs(s.parts) do parts[#parts + 1] = ("%s %.1f"):format(part, us / 1000 / s.chunks) end
			table.sort(parts)
			log("DÉTAIL " .. table.concat(parts, ", "))
			log("FIN : " .. failures .. " échec(s)")
			return core.request_shutdown()
		end
		local first, second = job.minp, job.second
		if order < 0 then first, second = second, first end
		local far = vector.new(CHUNK - 1, CHUNK - 1, CHUNK - 1)
		emerge(first, vector.add(first, far), function(errors1)
			local edge = order > 0 and first.x + CHUNK - 1 or first.x
			local touched = {}
			if job.biome == "titans" then
				for i = 0, 70, 7 do
					local p = vector.new(edge, first.y + i, first.z + i)
					touched[#touched + 1] = { p, core.get_node(p) }
					core.set_node(p, { name = i % 2 == 0 and "nether:rack" or "default:goldblock" })
				end
			end
			emerge(second, vector.add(second, far), function(errors2)
				check(errors1 + errors2 == 0, job.biome .. " : génération sans erreur")
				local kept = 0
				for i, t in ipairs(touched) do
					local expect = ((i - 1) * 7) % 2 == 0 and "nether:rack" or "default:goldblock"
					if core.get_node(t[1]).name == expect then kept = kept + 1 end
					core.set_node(t[1], t[2])
				end
				if #touched > 0 then
					check(kept == #touched, "constructions au bord d'un chunk conservées : " .. kept .. "/" .. #touched)
				end
				inspect(job)
				core.after(0, next_job)
			end)
		end)
	end
	next_job()
end)
