-- Génération : donne à chaque région la roche, le sol et la lumière de son biome.
--
-- QUAND. Dans son register_on_generated, le mod nether creuse ses cavernes dans un tableau, le passe en dernier à
-- nether.mapgen.decorate_dungeons, l'écrit, puis génère minerais et décorations et calcule la lumière. On peint à la
-- suite de decorate_dungeons, dans ce même tableau. Conséquences :
--   * aucune copie du chunk en plus : c'est ce qui coûterait le plus cher ;
--   * or, pierre lumineuse, stalactites, arbres de xnether se posent sur nether:rack : ils restent d'eux-mêmes dans le
--     Nether classique, il n'y a rien à effacer dans nos biomes ;
--   * lumière et écriture ne sont faites qu'une fois, par nether.
-- Si une future version de nether changeait cela, le contrôle en bas de fichier le signalerait.
--
-- OÙ. Uniquement dans minp..maxp. Le débord du VoxelManip appartient à des chunks voisins, peut-être déjà explorés.
-- Seul nether:rack est remplacé : manteau (rack_deep, lave), géodes et donjons ne sont jamais touchés.
--
-- Tout est fonction de la graine et de la position : le résultat ne dépend pas de l'ordre d'exploration.

local floor, ceil, min, max, abs = math.floor, math.ceil, math.min, math.max, math.abs
local bxor, band, rshift, tobit = bit.bxor, bit.band, bit.rshift, bit.tobit

local BLEND = 12 -- largeur du mélange de part et d'autre d'une frontière, en nœuds
local SOLID = 99 -- profondeur « loin de toute caverne »
local LOOK_UP = 3 -- couches regardées au-dessus du chunk pour savoir si l'on est sous une caverne
local LAMP_CELL = 8 -- un amas de lampes au plus par cube de cette taille
local LAMP_REACH = 2 -- rayon maximal d'un amas

-- extras : { terraces, details = { [biome] = fonction }, structures } ; voir les fichiers du même nom
return function(regions, palette, lakes, extras)
	local stats = { chunks = 0, painted = 0, time_us = 0, parts = {} }
	-- Temps par étape, pour savoir où il passe (tools/apercu.sh l'affiche)
	local clock
	local function lap(part)
		local now = core.get_us_time()
		stats.parts[part] = (stats.parts[part] or 0) + now - clock
		clock = now
	end
	local terraces, structures, relics = extras.terraces, extras.structures, extras.relics
	local c_air, c_rack = core.get_content_id("air"), core.get_content_id("nether:rack")

	-- Palette traduite en numéros de blocs. mine : tous les blocs que nous posons, donc que nous pouvons remplacer.
	local STRATA, VEINS, ZONE, PANELS = 1, 2, 3, 4
	local code = { strata = STRATA, veins = VEINS, zone = ZONE, panels = PANELS }
	local paint, lamp_of, mine = {}, {}, {}
	for biome, p in pairs(palette) do
		local light = { id = core.get_content_id(p.light), chance = p.lamps }
		local function own(name)
			if not name then return nil end
			local id = core.get_content_id(name)
			lamp_of[id], mine[id] = light, true
			return id
		end
		local q = { rock = own(p.rock), floor = own(p.floor), floor2 = own(p.floor2), depth = p.depth, roof = own(p.roof),
			shore = own(p.shore), layers = {}, liquid = {},
			details = extras.details[biome] and true or nil }
		for i, layer in ipairs(p.layers) do
			q.layers[i] = { own(layer.node), code[layer.by], layer.period or layer.at or layer.above or layer.chance,
				layer.thickness, 20 + i }
		end
		for _, name in ipairs(p.lakes and p.lakes.liquids or {}) do q.liquid[name] = core.get_content_id(name) end
		if p.terraces then q.spring = core.get_content_id(p.terraces.liquid) end
		paint[biome] = q
		mine[light.id] = true
	end

	local salt = floor(regions:hash(200, 0, 0) * 2147483647)
	-- Tirage rapide dans [0, 1[ pour une position. Les produits restent sous 2^53, donc exacts.
	local function dice(x, y, z, k)
		local n = bxor(tobit(x * 374761393 + k), tobit(y * 668265263), tobit(z * 1274126177 + salt))
		n = bxor(n, rshift(n, 15))
		n = tobit(band(n, 0x1fffff) * 1103515245 + rshift(n, 21) * 12345)
		return band(bxor(n, rshift(n, 13)), 0xffffff) / 16777216
	end

	-- Une seule octave et une couche sur deux pour les filons : le bruit des étendues, ajouté plus bas, suffit à les
	-- faire serpenter
	local np_veins = { offset = 0, scale = 1, spread = { x = 30, y = 10, z = 30 }, seed = 70411, octaves = 1,
		persist = 0.5, lacunarity = 2 }
	-- Les étendues varient lentement : un point sur deux dans chaque direction, donc huit fois moins de calcul
	local np_zones = { offset = 0, scale = 1, spread = { x = 37, y = 22, z = 37 }, seed = 9127, octaves = 2,
		persist = 0.55, lacunarity = 2.3 }
	local vein_map, zone_map, above_map
	local veins, zones, above = {}, {}, {}

	-- Lampes : petits amas dont le centre est tiré dans une grille, y compris ceux des chunks voisins qui débordent ici
	local function add_lamps(data, area, x0, y0, z0, x1, y1, z1)
		for gx = floor((x0 - LAMP_REACH) / LAMP_CELL), floor((x1 + LAMP_REACH) / LAMP_CELL) do
			for gy = floor((y0 - LAMP_REACH) / LAMP_CELL), floor((y1 + LAMP_REACH) / LAMP_CELL) do
				for gz = floor((z0 - LAMP_REACH) / LAMP_CELL), floor((z1 + LAMP_REACH) / LAMP_CELL) do
					local rank = dice(gx, gy, gz, 11)
					if rank < 0.95 then
						local cx = gx * LAMP_CELL + floor(dice(gx, gy, gz, 12) * LAMP_CELL)
						local cy = gy * LAMP_CELL + floor(dice(gx, gy, gz, 13) * LAMP_CELL)
						local cz = gz * LAMP_CELL + floor(dice(gx, gy, gz, 14) * LAMP_CELL)
						local r2 = 1.5 + 3.5 * dice(gx, gy, gz, 15)
						for z = max(cz - LAMP_REACH, z0), min(cz + LAMP_REACH, z1) do
							for y = max(cy - LAMP_REACH, y0), min(cy + LAMP_REACH, y1) do
								for x = max(cx - LAMP_REACH, x0), min(cx + LAMP_REACH, x1) do
									local lamp = (x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2 <= r2
										and lamp_of[data[area:index(x, y, z)]]
									if lamp and rank < lamp.chance then data[area:index(x, y, z)] = lamp.id end
								end
							end
						end
					end
				end
			end
		end
	end

	-- Biomes de chaque colonne : jusqu'à trois tranches (une par étage) de six valeurs, rangées à plat et réutilisées
	-- d'un chunk à l'autre. En créer 6 400 petites tables à chaque fois coûterait plus que tout le reste.
	local columns, counts = {}, {}
	-- Sols et plafonds rencontrés, pour les petits décors : x, y, z à la suite
	local floors, roofs = {}, {}
	local SLICE, COLUMN = 5, 15

	-- Au milieu d'une région, tout un carré de colonnes a le même biome : on ne le calcule qu'une fois.
	-- La distance à la frontière varie d'au plus 3,6 par nœud (ondulation comprise), d'où la marge.
	local TILE = 8
	local TILE_MARGIN = BLEND + 3.6 * (TILE / 2) * math.sqrt(2)
	local tiles = { {}, {}, {} }

	local function read_tiles(minp, maxp)
		local n = 0
		for z = minp.z, maxp.z, TILE do
			for x = minp.x, maxp.x, TILE do
				n = n + 1
				for stage = 1, 3 do
					local cell, edge = regions:cell_at(stage, x + TILE / 2, z + TILE / 2)
					tiles[stage][n] = edge > TILE_MARGIN and (paint[cell.biome] or false) or nil
				end
			end
		end
		return ceil((maxp.x - minp.x + 1) / TILE)
	end

	local function read_columns(minp, maxp, y0, y1)
		local useful, ci = false, 0
		local tiles_wide = read_tiles(minp, maxp)
		-- Loin des limites entre étages, inutile d'en calculer l'ondulation
		local single = regions:single_stage(y0, y1)
		for z = minp.z, maxp.z do
			local tile_row = floor((z - minp.z) / TILE) * tiles_wide + 1
			for x = minp.x, maxp.x do
				local tile = tile_row + floor((x - minp.x) / TILE)
				local limit1, limit2
				if not single then
					limit1, limit2 = regions:stage_limits(x, z)
					limit1, limit2 = floor(limit1), floor(limit2)
				end
				local n = 0
				for stage = single or 1, single or 3 do
					local high = single and y1 or min(y1, stage == 1 and y1 or stage == 2 and limit1 or limit2)
					local low = single and y0 or max(y0, stage == 3 and y0 or (stage == 1 and limit1 or limit2) + 1)
					if low <= high then
						local own, other, share = tiles[stage][tile], false, 0
						if own == nil then
							local cell, edge, near = regions:cell_at(stage, x, z)
							own = paint[cell.biome] or false
							if near and edge < BLEND then
								other, share = paint[near.biome] or false, 0.5 * (1 - edge / BLEND)
							end
						end
						useful = useful or own or other
						local k = ci * COLUMN + n * SLICE
						columns[k + 1], columns[k + 2], columns[k + 3] = high, low, own
						columns[k + 4], columns[k + 5] = other, share
						n = n + 1
					end
				end
				ci = ci + 1
				counts[ci] = n
			end
		end
		return useful
	end

	local function paint_chunk(data, area, minp, maxp)
		local y0, y1 = max(minp.y, floor(regions.bottom)), min(maxp.y, floor(regions.top))
		if y0 > y1 then return end
		clock = core.get_us_time()
		local sites = structures.list({ x = minp.x, y = y0, z = minp.z }, { x = maxp.x, y = y1, z = maxp.z })
		lap("sites")
		local useful = read_columns(minp, maxp, y0, y1)
		lap("colonnes")
		if not useful and #sites == 0 then return end

		local width, ystride = maxp.x - minp.x + 1, area.ystride
		local size = { x = width, y = maxp.y - minp.y + 1, z = width }
		local half, half_height = ceil(width / 2), ceil(size.y / 2)
		vein_map = vein_map or core.get_value_noise_map(np_veins, { x = width, y = half_height, z = width })
		vein_map:get_3d_map_flat({ x = minp.x, y = floor(minp.y / 2), z = minp.z }, veins)
		zone_map = zone_map or core.get_value_noise_map(np_zones, { x = half, y = half_height, z = half })
		zone_map:get_3d_map_flat({ x = floor(minp.x / 2), y = floor(minp.y / 2), z = floor(minp.z / 2) }, zones)
		-- Au-dessus du chunk, la carte n'est peut-être pas générée : on redemande au bruit de nether où est le vide
		above_map = above_map or core.get_value_noise_map(nether.mapgen.np_cave, { x = width, y = LOOK_UP, z = width })
		above_map:get_3d_map_flat({ x = minp.x, y = y1 + 1, z = minp.z }, above)
		local limit_above = {}
		for k = 1, LOOK_UP do
			limit_above[k] = nether.mapgen.TCAVE + nether.mapgen.get_mapgenblend_adjustments(y1 + k)
		end

		lap("bruits")
		local ci, floor_count, roof_count = 0, 0, 0
		for z = minp.z, maxp.z do
			for x = minp.x, maxp.x do
				local dx, dz = x - minp.x, z - minp.z
				-- depth : nombre de blocs de roche entre ici et la caverne du dessus
				local depth = SOLID
				for k = LOOK_UP, 1, -1 do
					if above[dz * width * LOOK_UP + (k - 1) * width + dx + 1] > limit_above[k] then depth = k - 1 end
				end
				local wave = 6 * regions:noise(201, x / 47, z / 47)
				local patch = regions:noise(202, x / 19, z / 19) + 0.5 * regions:noise(204, x / 7, z / 7)
				local ni_base = dz * width * half_height + dx + 1
				local zi_base = floor(dz / 2) * half * half_height + floor(dx / 2) + 1
				local vi = area:index(x, y1, z)
				local roof -- peau du plafond à poser si le bloc suivant, en descendant, est du vide
				local hang -- vrai si le bloc du dessus est à nous, dans un biome qui a des décors
				for n = 0, counts[ci + 1] - 1 do
					local k = ci * COLUMN + n * SLICE
					local own, other, share = columns[k + 3], columns[k + 4], columns[k + 5]
					local high, low = columns[k + 1], columns[k + 2]
					if not own and not other then
						-- Nether classique : rien à peindre, seul le bas compte pour l'étage du dessous
						local start = min(high, low + LOOK_UP)
						if start < high then depth = SOLID end
						vi = vi - (high - start) * ystride
						high = start
					end
					for y = high, low, -1 do
						local id = data[vi]
						if id == c_rack then
							depth = depth + 1
							local p = own
							if share > 0 and dice(x, y, z, 1) < share then p = other end
							roof, hang = nil, nil
							if p then
								local block = p.rock
								hang = p.details
								if depth == 1 and hang then
									floors[floor_count + 1], floors[floor_count + 2], floors[floor_count + 3] = x, y, z
									floor_count = floor_count + 3
								end
								if depth <= p.depth then
									block = patch > 0.42 and p.floor2 or p.floor
								else
									local layers = p.layers
									local layer = rshift(y - minp.y, 1)
									local zone = zones[zi_base + layer * half]
									local vein = veins[ni_base + layer * width] + 0.4 * zone
									for i = 1, #layers do
										local l = layers[i]
										local kind, here = l[2]
										if kind == VEINS then
											here = abs(vein - l[3]) < l[4]
										elseif kind == STRATA then
											here = (y + wave) % l[3] < l[4]
										elseif kind == ZONE then
											here = zone > l[3]
										else -- PANELS : plaques nettes de 5 blocs de côté, comme un blindage enseveli
											here = dice(floor(x / 5), floor(y / 5), floor(z / 5), l[5]) < l[3]
										end
										if here then block = l[1] break end
									end
									if patch < -0.25 then roof = p.roof end
								end
								data[vi] = block
							end
						elseif id == c_air then
							if roof then data[vi + ystride] = roof end
							if hang and y < y1 then
								roofs[roof_count + 1], roofs[roof_count + 2], roofs[roof_count + 3] = x, y + 1, z
								roof_count = roof_count + 3
							end
							depth, roof, hang = 0, nil, nil
						else
							depth, roof, hang = SOLID, nil, nil
						end
						vi = vi - ystride
					end
				end
				ci = ci + 1
			end
		end
		local low, high = { x = minp.x, y = y0, z = minp.z }, { x = maxp.x, y = y1, z = maxp.z }
		lap("peinture")
		for _, l in ipairs(lakes.list(low, high)) do
			lakes.dig(l, paint[l.biome], mine, c_air, data, area, minp, maxp, y0, y1)
		end
		lap("lacs")
		for _, t in ipairs(terraces.list(low, high)) do
			terraces.dig(t, paint[t.biome], mine, c_air, data, area, minp, maxp, y0, y1)
		end
		for _, r in ipairs(relics.list(low, high)) do relics.place(r, mine, c_air, data, area, low, high) end
		lap("terrasses")
		add_lamps(data, area, minp.x, y0, minp.z, maxp.x, y1, maxp.z)
		lap("lampes")
		if floor_count + roof_count > 0 then
			for _, details in pairs(extras.details) do -- chacun ne reconnaît que ses propres sols : l'ordre n'importe pas
				details(data, area, dice, floors, floor_count, roofs, roof_count, low, high)
			end
		end
		lap("decors")
		if #sites > 0 then
			local vm = core.get_mapgen_object("voxelmanip")
			for _, site in ipairs(sites) do structures.place(site, data, vm, area, low, high) end
		end
		lap("structures")
		stats.painted = stats.painted + 1
	end

	local seen
	local decorate_dungeons = nether.mapgen.decorate_dungeons
	nether.mapgen.decorate_dungeons = function(data, area, ...)
		decorate_dungeons(data, area, ...)
		local t0 = core.get_us_time()
		-- area couvre le chunk et un débord d'un mapblock de chaque côté
		local minp, maxp = vector.add(area.MinEdge, 16), vector.subtract(area.MaxEdge, 16)
		paint_chunk(data, area, minp, maxp)
		seen = core.hash_node_position(minp)
		stats.chunks = stats.chunks + 1
		stats.time_us = stats.time_us + core.get_us_time() - t0
	end

	local warned = false
	core.register_on_generated(function(minp, maxp)
		if minp.y > nether.DEPTH_CEILING or maxp.y < nether.DEPTH_FLOOR then return end
		if seen ~= core.hash_node_position(minp) and not warned then
			warned = true
			core.log("error", "[netheraddons] le mod nether n'a pas appelé decorate_dungeons comme prévu : les biomes ne "
				.. "sont plus peints. Version de nether incompatible ?")
		end
	end)

	-- Portails : nether devine le sol avec son bruit, sans connaître nos lacs, nos vasques ni nos lieux. S'il en vise
	-- un, on cherche plus bas. Geysers et gaz, eux, s'effacent près d'un portail (src/biomes/sulfur/).
	local find_ground = nether.find_nether_ground_y
	nether.find_nether_ground_y = function(x, z, start_y, player_name, ...)
		local y = find_ground(x, z, start_y, player_name, ...)
		for _ = 1, 12 do
			if not (lakes.covers(x, y, z) or terraces.covers(x, y, z) or structures.covers(x, y, z)
				or relics.covers(x, y, z)) then
				return y
			end
			y = find_ground(x, z, y - 24, player_name, ...)
		end
		return y
	end

	return stats
end
