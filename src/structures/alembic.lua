-- L'ALAMBIC NOYÉ. Une cathédrale-distillerie suspendue à l'envers au-dessus d'un lac d'acide : cinq fioles de verre
-- géantes, pendues à des chaînes, reliées par des serpentins de cuivre. On la descend.
--
--   piton de geysers -> Clocher des vapeurs -(rouge)-> Nef -(jaune)-> Herbier -> Dortoir -(vert)-> Grande Fiole
--
-- Chaque vanne fait fondre le sirop d'un serpentin, qui devient un toboggan. La troisième éclaircit le verre fumé de la
-- Grande Fiole : on voit enfin ce qui dormait au fond. Le combat est dans src/bosses/.
-- Repère local : y = 0 à la surface du lac, origine à la verticale de la Grande Fiole.

local floor, ceil, abs, min, max, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.sqrt
local LAKE = 28
local DEEPEST = 8 -- rien n'est posé plus bas que cela sous la surface du lac
local TALL = 42 -- hauteur de vide exigée au-dessus du lac
local ARENA = { r = 16, v = 12, y = 10, floor = 2, ring = 7 }

-- Fioles : centre, rayon, demi-hauteur, plancher
local FLASKS = {
	bell = { -23, 36, 2, 6.5, 7, 32 }, nave = { 0, 33, 0, 10, 8, 28 }, herbs = { 21, 30, 8, 6.5, 7, 26 },
	dorm = { 5, 27, -21, 6.5, 7, 23 }, great = { 0, ARENA.y, 0, ARENA.r, ARENA.v, ARENA.floor },
}
local ORDER = { "great", "nave", "bell", "herbs", "dorm" }

-- Serpentins : points de passage de l'axe, du haut vers le bas
local TUBES = {
	{ color = "red", path = { { -17.5, 34, 2 }, { -14, 32, 7 }, { -9, 30.6, 6 }, { -6, 30.4, 2 } }, valve = { -23, 33,
		-2 } },
	{ color = "yellow", path = { { 7, 30, 2 }, { 12, 29, -2 }, { 17, 28.4, 1 }, { 19, 28, 4 } }, valve = { 0, 29, -6 } },
	{ color = "green", path = { { 5, 25, -16 }, { 9, 23.4, -12 }, { 7, 21, -7 }, { 3, 18.6, -4 } }, valve = { 5, 24,
		-25 } },
}

return function(kit)
	local S, cave, regions = kit.S, kit.cave, kit.regions
	local M = { biome = "sulfur", big = true, chance = 0.5, half = 40, apart = 95, tries = 3000, ARENA = ARENA,
		TUBES = TUBES }

	function M.fit(x, top, z, rnd)
		-- la plupart des points tombent dans la roche : une seule lecture les écarte
		if not cave.is_air(x, top, z) then return nil end
		local ground = cave.floor_below(x, top, z, 70)
		if not ground or not cave.is_air(x, ground + TALL, z) or not cave.is_air(x, ground + 22, z) then return nil end
		-- le lac se règle sur le sol des environs ; on comble ou l'on taille le reste. Quelques parois sont permises.
		local heights, walls = {}, 0
		for _, reach in ipairs({ 14, 29 }) do for i = 0, 7 do
			local a = i * math.pi / 4
			local px, pz = floor(x + reach * math.cos(a)), floor(z + reach * math.sin(a))
			local h
			if cave.is_air(px, ground + 14, pz) then h = cave.floor_below(px, ground + 14, pz, 30) else walls = walls + 1 end
			if h then heights[#heights + 1] = h elseif walls > 4 or cave.is_air(px, ground + 14, pz) then return nil end
		end end
		table.sort(heights)
		-- une cuvette posée sur le sol, plus haute que presque tout ce qui l'entoure
		local y = heights[ceil(#heights * 0.7)] + 4
		if heights[#heights] - y > 9 or y - heights[1] > 16 or not cave.is_air(x, y + TALL, z) then return nil end
		kit.pause()
		-- les fioles doivent pendre dans le vide, le lac et la salle rester loin de la roche à lave
		-- (un grand site a le droit de remplacer la roche profonde, voir place dans init.lua, jamais d'approcher le manteau)
		if not cave.is_clear_of_mantle(x, y - DEEPEST, z) then return nil end
		for i = 0, 11 do
			local a = i * math.pi / 6
			local px, pz = floor(x + 38 * math.cos(a)), floor(z + 38 * math.sin(a))
			local qx, qz = floor(x + 24 * math.cos(a)), floor(z + 24 * math.sin(a))
			if not cave.is_clear_of_mantle(qx, y - DEEPEST, qz) or not cave.is_clear_of_mantle(px, y - 2, pz)
				or not cave.is_clear_of_mantle(px, y + 40, pz)
				or not cave.is_air(floor(x + 27 * math.cos(a)), y + 31, floor(z + 27 * math.sin(a))) then
				return nil
			end
		end
		kit.pause()
		-- les chaînes montent jusqu'à la vraie voûte
		local turn, ceiling = floor(rnd(4) * 4), {}
		local site = { x = x, y = y, z = z, turn = turn }
		for _, name in ipairs(ORDER) do
			if name ~= "great" then
				local f = FLASKS[name]
				local p = kit.world(site, f[1], f[2], f[3])
				local h = f[2] + f[5]
				while cave.is_air(p.x, y + h, p.z) do
					h = h + 2
					if h > 130 then return nil end
				end
				ceiling[name] = h
			end
		end
		site.ceiling = ceiling
		site.minp = { x = x - 41, y = y - 18, z = z - 41 }
		site.maxp = { x = x + 41, y = y + max(ceiling.bell, ceiling.nave, ceiling.herbs, ceiling.dorm) + 1, z = z + 41 }
		if regions:stage_at(x, site.maxp.y, z) ~= 1 then return nil end
		kit.pause()
		if #kit.lakes.list(site.minp, { x = site.maxp.x, y = y + 46, z = site.maxp.z }) > 0 then return nil end
		kit.pause()
		if #kit.terraces.list(site.minp, { x = site.maxp.x, y = y + 46, z = site.maxp.z }) > 0 then return nil end
		return site
	end

	-- La salle : un œuf de vide autour des fioles, aux parois irrégulières, posé sur la pente des berges.
	-- Ensuite : vrai si la colonne n'est qu'une paroi, à doubler sans la creuser ; épaisseur du doublage.
	function M.hollow(site, x, z)
		local dx, dz = x - site.x, z - site.z
		local r = sqrt(dx * dx + dz * dz) + 2.5 * regions:noise(215, x / 9, z / 9)
		if r > 39 then return nil end
		if r > 36 then return site.y - 5, site.y + 46, true, 3 end
		local half = 26 * sqrt(1 - (r / 36.5) ^ 2)
		-- près des parois, la colonne voisine peut être sept blocs plus basse : doubler plus épais
		return site.y + max(1, floor((r - LAKE - 3) * 1.2), floor(20 - half * 1.6)), site.y + floor(20 + half), false,
			r > 29 and 9 or 3
	end

	-- Les flancs de la cuvette : des gradins qui descendent jusqu'au sol. Ils ne remplacent que de l'air. Trop nombreux
	-- pour tenir dans le plan : calculés colonne par colonne. Renvoie le haut du gradin et sa matière.
	function M.mound(site, x, z)
		local dx, dz = x - site.x, z - site.z
		local r = sqrt(dx * dx + dz * dz) + 1.6 * regions:noise(214, x / 7, z / 7)
		if r > 40.5 then return nil end
		local top = r < LAKE and -DEEPEST or r < LAKE + 3 and 0 or -2 * floor((r - LAKE - 1) / 2.2)
		return site.y + top, floor(r / 2.2) % 3 == 0 and "netheraddons:sulfur_crust" or "netheraddons:travertine_polished"
	end

	local function depth_in(f, x, y, z) -- 1 sur la paroi, moins à l'intérieur
		return sqrt(((x - f[1]) / f[4]) ^ 2 + ((y - f[2]) / f[5]) ^ 2 + ((z - f[3]) / f[4]) ^ 2)
	end

	-- Axe d'un serpentin, échantillonné finement
	local function axis(tube)
		local pts, out = tube.path, {}
		for i = 1, #pts - 1 do
			local a, b, c, d = pts[max(1, i - 1)], pts[i], pts[i + 1], pts[min(#pts, i + 2)]
			for k = 0, 11 do
				local t, q = k / 12, {}
				for n = 1, 3 do
					q[n] = 0.5 * (2 * b[n] + (c[n] - a[n]) * t + (2 * a[n] - 5 * b[n] + 4 * c[n] - d[n]) * t * t
						+ (3 * b[n] - a[n] - 3 * c[n] + d[n]) * t * t * t)
				end
				out[#out + 1] = q
			end
		end
		out[#out + 1] = pts[#pts]
		return out
	end

	M.axis = function(index) return axis(TUBES[index]) end

	-- Cases intérieures d'un serpentin, du haut vers le bas : { x, y, z }
	function M.bore(index)
		local seen, cells = {}, {}
		for _, q in ipairs(axis(TUBES[index])) do
			for x = floor(q[1] - 1.5), floor(q[1] + 2) do for y = floor(q[2] - 1.5), floor(q[2] + 2) do
				for z = floor(q[3] - 1.5), floor(q[3] + 2) do
					local key = x * 10000 + y * 100 + z
					if not seen[key] and (x - q[1]) ^ 2 + (y - q[2]) ^ 2 + (z - q[3]) ^ 2 <= 1.65 ^ 2 then
						seen[key] = true
						cells[#cells + 1] = { x, y, z }
					end
				end
			end end
		end
		return cells
	end

	local function lake(p)
		p.tag = "lake"
		p:draw(-34, -DEEPEST, -34, 34, 0, 34, function(x, y, z)
			local w = kit.world(p.site, x, 0, z)
			local r = sqrt(x * x + z * z) + 1.6 * regions:noise(214, w.x / 7, w.z / 7)
			if r < LAKE then
				local deep = -max(1, floor(4.5 * (1 - (r / LAKE) ^ 3) + 0.5))
				if y > deep then return "acid_source", 0, "acid" end
				return y > deep - 3 and "travertine" or nil
			end
			if r < LAKE + 3.2 and y > -5 then return "travertine" end
		end)
		p.tag = nil
	end

	-- Piton de travertin : trois corniches décalées, un geyser sur chacune sauf la dernière. L'escalier du marais.
	local SPIRE = { -33, 2 }
	local LEDGES = { { 0, 150 }, { 10, 215 }, { 20, 285 }, { 31, 360 } }
	local function spire(p)
		p:draw(-39, -16, -4, -27, 34, 8, function(x, y, z)
			local r = sqrt((x - SPIRE[1]) ^ 2 + (z - SPIRE[2]) ^ 2)
			local wide = 3.6 - y * 0.055 + 1.2 * (p:dice(floor(x / 2), floor(y / 3), floor(z / 2)) - 0.5) + max(0, 2 - y) * 0.8
			if r <= max(1.2, wide) then return (y + 40) % 7 == 0 and "vermilion_rock" or "travertine" end
		end)
		for i, l in ipairs(LEDGES) do
			local a = math.rad(l[2])
			local cx, cz = SPIRE[1] + 4.6 * math.cos(a), SPIRE[2] + 4.6 * math.sin(a)
			for x = floor(cx - 4), floor(cx + 4) do for z = floor(cz - 4), floor(cz + 4) do
				local r = sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
				for dy = 0, -3, -1 do
					if r <= 3.1 + dy * 0.7 then p:set(x, l[1] + dy, z, dy == 0 and "travertine_polished" or "travertine") end
				end
				if r <= 3.1 then for dy = 1, 3 do
					if not p:get(x, l[1] + dy, z) then p:set(x, l[1] + dy, z, "air") end
				end end
			end end
			if i < #LEDGES then
				local vx, vz = floor(cx + 0.5), floor(cz + 0.5)
				p:set(vx, l[1], vz, "geyser_vent")
				p:set(vx, l[1] - 1, vz, "travertine")
				-- la colonne du jet reste libre, jusqu'à hauteur de la corniche suivante
				for dy = 1, 13 do for dx = -1, 1 do for dz = -1, 1 do
					local under = p:get(vx + dx, l[1] + dy, vz + dz)
					if under == "travertine" or under == "vermilion_rock" then p:set(vx + dx, l[1] + dy, vz + dz, "air") end
				end end end
				local lx, lz = floor(cx + 2.2 * math.cos(a + 1.6) + 0.5), floor(cz + 2.2 * math.sin(a + 1.6) + 0.5)
				p:set(lx, l[1] + 1, lz, "bile_lantern")
			end
		end
		-- une chaîne pour qui préfère grimper
		for y = 1, 32 do p:set(-29, y, 6, "copper_chain") end
		p:set(-29, 33, 6, "copper_plate")
		for x = -30, -29 do for z = 3, 5 do p:set(x, 31, z, "copper_grate") end end
		p:set(-29, 31, 6, "copper_chain")
	end

	local function flask(p, name, site)
		local f = FLASKS[name]
		local great = name == "great"
		p.tag = great and "arena" or nil
		local r, v = f[4], f[5]
		p:draw(floor(f[1] - r - 1), floor(f[2] - v - 1), floor(f[3] - r - 1), floor(f[1] + r + 1), floor(f[2] + v + 1),
			floor(f[3] + r + 1), function(x, y, z)
				local d = depth_in(f, x, y, z)
				if d > 1 then return end
				-- épaisseur constante d'environ un bloc et demi
				local shell = d > 1 - (great and 0.085 or 0.17)
				if y == f[6] and not shell then return great and "travertine_polished" or "copper_grate" end
				if shell then
					local band = (y - f[2]) == floor(-v * 0.55) or (y - f[2]) == floor(v * 0.6)
					if band then return p:dice(x, y, z) < 0.3 and "copper_patina" or "copper_plate" end
					if great then return "smoked_glass", 0, "glass" end
					return "amber_glass", 0, "glass"
				end
				if great and y < f[6] then return "syrup_green" end
				if y < f[6] then return "acid_source", 0, "acid" end
				return "air"
			end)
		p.tag = nil
		if great then return end
		-- col de cuivre, puis la chaîne jusqu'à la voûte
		local top = f[2] + v
		for y = top - 1, top + 3 do for x = -2, 2 do for z = -2, 2 do
			if x * x + z * z <= (y > top + 1 and 1.5 or 4.5) then p:set(f[1] + x, y, f[3] + z, "copper_patina") end
		end end end
		for y = top + 4, site.ceiling[name] do
			p:set(f[1], y, f[3], "copper_chain")
			if name == "nave" then
				p:set(f[1] - 2, y, f[3], "copper_chain")
				p:set(f[1] + 2, y, f[3], "copper_chain")
			end
		end
	end

	local function serpentine(p, index)
		local tube = TUBES[index]
		local inside = {}
		for _, c in ipairs(M.bore(index)) do inside[c[1] * 10000 + c[2] * 100 + c[3]] = true end
		for _, c in ipairs(M.bore(index)) do
			for dx = -1, 1 do for dy = -1, 1 do for dz = -1, 1 do
				local x, y, z = c[1] + dx, c[2] + dy, c[3] + dz
				if not inside[x * 10000 + y * 100 + z] then
					local here = p:get(x, y, z)
					-- à l'intérieur d'une fiole, le tuyau s'arrête à la paroi
					local free = here == nil or here == "amber_glass" or here == "smoked_glass" or here == "copper_plate"
						or here == "copper_patina"
					if free then p:set(x, y, z, dy < 0 and "copper_slide" or p:dice(x, y, z) < 0.25 and "copper_patina"
						or "copper_plate") end
				end
			end end end
		end
		p.tag = "syrup"
		for _, c in ipairs(M.bore(index)) do p:set(c[1], c[2], c[3], "syrup_" .. tube.color) end
		p.tag = "valve"
		p:set(tube.valve[1], tube.valve[2], tube.valve[3], "brew_valve_" .. tube.color, 2)
		p.tag = nil
	end

	-- Passerelle couverte, de plain-pied ou presque
	local function gangway(p, a, b)
		local n = max(abs(b[1] - a[1]), abs(b[3] - a[3]))
		for i = 0, n do
			local t = i / n
			local x, y, z = floor(a[1] + (b[1] - a[1]) * t + 0.5), floor(a[2] + (b[2] - a[2]) * t + 0.5),
				floor(a[3] + (b[3] - a[3]) * t + 0.5)
			for d = -1, 1 do for e = -1, 1 do
				p:set(x + d, y, z + e, "copper_grate")
				for h = 1, 3 do
					if p:get(x + d, y + h, z + e) ~= "copper_grate" then p:set(x + d, y + h, z + e, "air") end
				end
			end end
			if i % 5 == 2 then
				for _, s in ipairs({ -2, 2 }) do
					for h = 0, 4 do p:set(x + s, y + h, z, "copper_patina") end
				end
				for d = -1, 1 do p:set(x + d, y + 4, z, "copper_patina") end
				p:set(x, y + 4, z, "bile_lantern")
			end
		end
	end

	-- Salles : trois variantes par emplacement, tirées du lieu ---------------------------------------------------------
	local function lamp(p, x, y, z) p:set(x, y, z, "copper_chain") p:set(x, y - 1, z, "lampion_cap") end
	local rooms = {
		bell = {
			function(p, x, y, z) -- la cloche des vapeurs
				for d = -1, 1 do for e = -1, 1 do p:set(x + d, y + 6, z + e, "copper_plate") end end
				for _, c in ipairs({ { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }) do for h = 4, 5 do p:set(x + c[1], y + h,
					z + c[2], "copper_plate") end end
				p:set(x, y + 5, z, "copper_chain")
				p:set(x, y + 4, z, "lampion_cap")
			end,
			function(p, x, y, z) -- rangée de cuves
				for d = -3, 3, 2 do p:set(x + d, y + 1, z + 3, "copper_vat") p:set(x + d, y + 2, z + 3, "copper_patina") end
				lamp(p, x, y + 6, z)
			end,
			function(p, x, y, z) -- la table des essences, encore mise
				for d = -1, 1 do p:set(x + d, y + 1, z + 2, "stairs:slab_netheraddons_petrified_planks", 20) p:set(x + d, y + 2,
					z + 2, "retort", d + 1) end
				p:set(x + 3, y + 1, z, "copper_vat")
				lamp(p, x, y + 6, z)
			end,
		},
		nave = {
			function(p, x, y, z) -- nef : deux rangées de colonnes-cuves
				for _, d in ipairs({ -5, 5 }) do for e = -4, 4, 4 do for h = 1, 5 do
					p:set(x + d, y + h, z + e, h % 3 == 0 and "copper_patina" or "copper_vat")
				end p:set(x + d, y + 6, z + e, "lampion_cap") end end
			end,
			function(p, x, y, z) -- grand serpentin d'ornement, en spirale autour de l'axe
				for i = 0, 40 do
					local a = i * 0.42
					local px, pz = floor(x + 4.5 * math.cos(a) + 0.5), floor(z + 4.5 * math.sin(a) + 0.5)
					p:set(px, y + 3 + floor(i / 9), pz, i % 6 == 0 and "copper_patina" or "copper_plate")
				end
				for h = 4, 9 do p:set(x, y + h, z, h == 6 and "lampion_cap" or "copper_chain") end
			end,
			function(p, x, y, z) -- alambic mort, crevé, sa flaque de croûte
				for d = -2, 2 do for e = -1, 3 do for h = 1, 4 do
					local r = sqrt(d * d + (e - 1) ^ 2 + (h - 2) ^ 2)
					if r <= 2.4 and r > 1.5 and p:dice(x + d, y + h, z + e) < 0.8 then p:set(x + d, y + h, z + e, "copper_patina") end
				end end end
				for d = -4, 4 do for e = -3, 5 do
					if p:dice(x + d, 5, z + e) < 0.3 and p:get(x + d, y, z + e) == "copper_grate" then p:set(x + d, y, z + e,
						"sulfur_crust") end
				end end
				for _, d in ipairs({ -5, 5 }) do lamp(p, x + d, y + 7, z) end
			end,
		},
		herbs = {
			function(p, x, y, z) -- plates-bandes en damier
				for d = -4, 4 do for e = -3, 3, 3 do if d * d + e * e < 20 and abs(d) > 1 then
					p:set(x + d, y, z + e, "sulfur_mud")
					p:set(x + d, y + 1, z + e, d % 3 == 0 and "lampion_mushroom" or d % 2 == 0 and "amber_grass" or "hollow_reed_tip")
				end end end
				lamp(p, x, y + 7, z)
			end,
			function(p, x, y, z) -- un seul lampion géant, devenu trop grand
				p:box(x - 2, y, z - 2, x + 2, y, z + 2, "sulfur_mud")
				for h = 1, 6 do p:set(x, y + h, z, "lampion_stem") end
				for d = -3, 3 do for e = -3, 3 do if d * d + e * e <= 9 then p:set(x + d, y + 7, z + e, "lampion_cap") end end end
			end,
			function(p, x, y, z) -- jardins suspendus
				for _, c in ipairs({ { -3, 0 }, { 3, 0 }, { 0, -3 }, { 0, 3 } }) do
					p:set(x + c[1], y + 5, z + c[2], "sulfur_mud")
					p:set(x + c[1], y + 6, z + c[2], "lampion_mushroom")
					p:set(x + c[1], y + 4, z + c[2], "sulfur_beard")
					p:set(x + c[1], y + 3, z + c[2], "sulfur_beard_tip")
				end
				lamp(p, x, y + 7, z)
			end,
		},
		dorm = {
			function(p, x, y, z) -- lits au carré
				for _, d in ipairs({ -4, 4 }) do for e = -2, 2, 2 do
					p:set(x + d, y + 1, z + e, "stairs:slab_netheraddons_canvas")
				end end
				lamp(p, x, y + 7, z)
			end,
			function(p, x, y, z) -- le dortoir a servi d'atelier jusqu'au bout
				for d = -3, 3, 2 do p:set(x + d, y + 1, z + 3, "stairs:slab_netheraddons_petrified_planks", 20) p:set(x + d, y + 2,
					z + 3, "retort", 1) end
				p:set(x + 4, y + 1, z, "default:bookshelf", 1)
				p:set(x + 4, y + 2, z, "default:bookshelf", 1)
				lamp(p, x, y + 7, z)
			end,
			function(p, x, y, z) -- hamacs entre les chaînes
				for _, e in ipairs({ -2, 2 }) do
					for d = -1, 1 do p:set(x + d, y + 2, z + e, "stairs:slab_netheraddons_canvas") end
					for h = 2, 8 do p:set(x - 2, y + h, z + e, "copper_chain") p:set(x + 2, y + h, z + e, "copper_chain") end
				end
				lamp(p, x, y + 7, z)
			end,
		},
	}
	M.rooms = rooms

	local function great(p)
		local a = ARENA
		p.tag = "arena"
		-- Coursive de cuivre au-dessus du niveau que l'acide atteindra, quatre rampes
		for x = -16, 16 do for z = -16, 16 do
			local r = sqrt(x * x + z * z)
			if r > 11.4 and r < 14.6 and p:get(x, a.ring, z) == "air" then p:set(x, a.ring, z, "copper_grate") end
		end end
		for i = 0, 3 do
			local dx, dz = ({ 1, 0, -1, 0 })[i + 1], ({ 0, 1, 0, -1 })[i + 1]
			for step = 0, 4 do
				for side = -1, 1 do
					local reach = 7 + step
					local x, z = dx * reach - dz * side, dz * reach + dx * side
					p:set(x, a.floor + 1 + step, z, "stairs:stair_netheraddons_travertine_polished", dx == 1 and 1 or dx == -1 and 3
						or dz == 1 and 0 or 2)
					for y = a.floor + 1, a.floor + step do p:set(x, y, z, "travertine_brick") end
				end
			end
		end
		-- Deux vannes de vidange, sur la coursive, en diagonale
		p:set(9, a.ring + 1, 9, "brew_valve_green", 0)
		p:set(-9, a.ring + 1, -9, "brew_valve_green", 2)
		-- Appliques, sous la coursive et au-dessus
		for i = 0, 7 do
			local b = (i + 0.5) * math.pi / 4
			local x, z = floor(12 * math.cos(b) + 0.5), floor(12 * math.sin(b) + 0.5)
			p:set(x, a.ring - 1, z, "bile_lantern")
			x, z = floor(14 * math.cos(b) + 0.5), floor(14 * math.sin(b) + 0.5)
			if p:get(x, a.ring + 4, z) == "air" then p:set(x, a.ring + 4, z, "bile_lantern") end
		end
		-- Rosace du sol, et la coupe au bord
		for x = -5, 5 do for z = -5, 5 do
			local r = x * x + z * z
			if r <= 27 then p:set(x, a.floor, z, r <= 5 and "mosaic_ochre" or r <= 14 and "mosaic_white"
				or "vermilion_brick") end
		end end
		p:set(0, a.floor + 1, 6, "tasting_cup")
		-- Écoutille, quai et passerelle vers la rive, côté +z
		for x = -1, 1 do for y = 0, 3 do for z = 11, 16 do
			local here = p:get(x, a.floor + y, z)
			if x == 0 and (y == 1 or y == 2) then
				if here == "smoked_glass" or here == "copper_plate" or here == "copper_patina" then p:set(x, a.floor + y, z,
					"brass_hatch") end
			elseif here == "smoked_glass" then p:set(x, a.floor + y, z, "copper_plate") end
		end end end
		p.tag = nil
		for z = 15, 32 do for x = -1, 1 do
			local y = a.floor - min(a.floor - 1, max(0, floor((z - 24) / 3)))
			if not p:get(x, y, z) or p:get(x, y, z) == "air" then p:set(x, y, z, "copper_grate") end
			for h = 1, 3 do if not p:get(x, y + h, z) then p:set(x, y + h, z, "air") end end
			if z % 6 == 3 and x ~= 0 then
				for h = -6, y - 1 do p:set(x, h, z, "copper_patina") end
				p:set(x, y + 1, z, "copper_patina")
				p:set(x, y + 2, z, "bile_lantern")
			end
		end end
	end

	-- Le secret : derrière un rideau d'acide, un jardin que rien n'a touché
	local function garden(p)
		p:draw(-6, -1, -40, 6, 9, -29, function(x, y, z)
			local d = (x / 5.8) ^ 2 + ((y - 1) / 6.6) ^ 2 + ((z + 34.5) / 5.4) ^ 2
			if d > 1.12 then return end
			if d > 0.62 or y < 0 then return "travertine" end
			if y == 0 then return "default:dirt_with_grass" end
			return "air"
		end)
		for x = -1, 1 do for y = 1, 3 do for z = -31, -28 do p:set(x, y, z, "air") end end end
		for x = -2, 2 do
			for z = -30, -29 do p:set(x, 5, z, "travertine") end
			p:set(x, 0, -29, "travertine") p:set(x, 0, -28, "travertine")
		end
		p.tag = "lake"
		for x = -1, 1 do p:set(x, 4, -29, "acid_source", 0, "acid") p:set(x, 4, -28, "travertine") p:set(x, 5, -28,
			"travertine") end
		for _, x in ipairs({ -2, 2 }) do p:set(x, 4, -29, "travertine") p:set(x, 4, -28, "travertine") p:set(x, 4, -30,
			"travertine") end
		for x = -1, 1 do p:set(x, 4, -30, "travertine") end
		p.tag = nil
		for x = -3, 3 do for z = -37, -32 do
			if p:get(x, 0, z) == "default:dirt_with_grass" then
				local d = p:dice(x, 1, z)
				if x * x + (z + 35) ^ 2 <= 2 then p:set(x, 0, z, "mineral_water_source") p:set(x, -1, z, "travertine")
				elseif d < 0.5 then p:set(x, 1, z, "default:grass_" .. 2 + floor(d * 7.9)) end
			end
		end end
		p:set(0, 5, -34, "copper_chain")
		p:set(0, 4, -34, "default:meselamp")
		p:chest(-3, 1, -34, 1, { { "default:apple", 3, 8 }, { "netheraddons:boots_waxed", 1, 1, 0.5 },
			{ "netheraddons:antiacid_mucus", 2, 5 }, { "netheraddons:steam_bladder", 2, 4 }, { "default:diamond", 1, 2, 0.4 },
			{ "netheraddons:amber_glass", 6, 14 }, { "netheraddons:copper_plate", 4, 10, 0.8 } })
	end

	function M.build(p, site)
		lake(p)
		for _, name in ipairs(ORDER) do flask(p, name, site) end
		-- portes : piton vers Clocher, Herbier vers Dortoir
		spire(p)
		gangway(p, { -29, 31, 2 }, { -26, 32, 2 })
		gangway(p, { 19, 26, 3 }, { 8, 23, -17 })
		for i = 1, #TUBES do serpentine(p, i) end
		great(p)
		local digits = site.seed
		for i, name in ipairs({ "bell", "nave", "herbs", "dorm" }) do
			local f = FLASKS[name]
			local before = {}
			for k, b in pairs(p.blocks) do before[k] = b end
			rooms[name][floor(digits / 3 ^ i) % 3 + 1](p, f[1], f[6], f[3])
			-- un meuble ne doit ni percer le verre, ni boucher un serpentin ou une vanne
			for k, b in pairs(p.blocks) do
				local was = before[k]
				if was ~= b and not (was and (was[4] == "air" or was[4] == "netheraddons:copper_grate")) then p.blocks[k] = was end
			end
		end
		p:set(3, 29, 5, "marsh_nest")
		p:set(22, 27, 11, "marsh_nest")
		garden(p)
		p:chest(3, 24, -24, 0, { { "netheraddons:sulfur_crystal", 6, 14 }, { "netheraddons:copper_plate", 4, 12 },
			{ "netheraddons:gas_vial", 2, 4 }, { "netheraddons:smoke_charge", 2, 4 }, { "netheraddons:antiacid_mucus", 2, 5 },
			{ "default:mese_crystal", 1, 3, 0.4 }, { "default:gold_ingot", 2, 6, 0.8 }, { "default:ice", 1, 3, 0.8 },
			{ "default:obsidian", 1, 3, 0.8 } })
	end

	-- En jeu ----------------------------------------------------------------------------------------------------------
	local function local_pos(site, pos) -- inverse de kit.world
		local dx, dz = pos.x - site.x, pos.z - site.z
		if site.turn == 1 then dx, dz = -dz, dx elseif site.turn == 2 then dx, dz = -dx, -dz
		elseif site.turn == 3 then dx, dz = dz, -dx end
		return dx, pos.y - site.y, dz
	end
	M.local_pos = local_pos

	-- Dans la Grande Fiole ? `shell` : paroi comprise
	function M.in_arena(site, pos, shell)
		local dx, dy, dz = pos.x - site.x, pos.y - site.y - ARENA.y, pos.z - site.z
		local d = (dx / ARENA.r) ^ 2 + (dy / ARENA.v) ^ 2 + (dz / ARENA.r) ^ 2
		return shell and d <= 1.15 or d <= 0.93 and pos.y - site.y > ARENA.floor - 0.5
	end

	function M.is_clear_glass(site)
		return core.get_node(kit.world(site, unpack(TUBES[3].valve))).name:find("_open$") ~= nil
	end

	local GLASS = { ["netheraddons:amber_glass"] = true, ["netheraddons:smoked_glass"] = true,
		["netheraddons:white_glass"] = true }
	function M.paint_glass(site, name, only_arena, done)
		kit.structures.repaint(site, function(c, here)
			if c.what == "glass" and GLASS[here] and (not only_arena or M.in_arena(site, c, true)) then
				return "netheraddons:" .. name
			end
		end, done)
	end

	-- Le sirop fond de haut en bas. Rejouable : si le serveur s'est arrêté en route, un nouveau tour de vanne finit.
	function M.melt(site, index)
		local cells, i, pass, left = M.bore(index), 0, 1, 0
		local function go()
			local batch = {}
			while i < #cells and #batch < 9 do
				i = i + 1
				local w = kit.world(site, cells[i][1], cells[i][2], cells[i][3])
				local name = core.get_node(w).name
				if name:find("^netheraddons:syrup_") then batch[#batch + 1] = w end
				if name == "ignore" then left = left + 1 end
			end
			if #batch > 0 then
				left = left + #batch
				core.bulk_set_node(batch, { name = "air" })
				if i % 3 == 0 then
					core.sound_play("netheraddons_plop", { pos = batch[1], gain = 0.7, max_hear_distance = 30 }, true)
				end
			end
			if i < #cells then return core.after(0.1, go) end
			-- un chunk voisin qui finit d'être généré peut réécrire du sirop : on repasse tant qu'il en restait
			if left > 0 and pass < 8 then
				i, pass, left = 0, pass + 1, 0
				core.after(1, go)
			end
		end
		core.after(0.6, go)
	end

	-- Une vanne : le sirop fond de haut en bas, et le serpentin devient un toboggan
	function M.turn(site, index, pos)
		local tube = TUBES[index]
		core.swap_node(pos, { name = "netheraddons:brew_valve_" .. tube.color .. "_open",
			param2 = core.get_node(pos).param2 })
		core.sound_play("netheraddons_valve", { pos = pos, gain = 1, max_hear_distance = 24 }, true)
		M.melt(site, index)
		if index == 3 then
			core.sound_play("netheraddons_drain", { pos = kit.world(site, 0, 12, 0), gain = 1, max_hear_distance = 60 }, true)
			core.after(3, function()
				M.paint_glass(site, "amber_glass", true)
				core.sound_play("netheraddons_lady", { pos = kit.world(site, 0, 6, 0), gain = 0.8, pitch = 0.7,
					max_hear_distance = 60 }, true)
			end)
		end
	end

	for index, tube in ipairs(TUBES) do
		local name = "netheraddons:brew_valve_" .. tube.color
		core.override_item(name, { on_rightclick = function(pos)
			local site = kit.site_at(pos, "alembic")
			if not site then return end
			if vector.equals(kit.world(site, unpack(tube.valve)), pos) then return M.turn(site, index, pos) end
			if M.on_arena_valve then M.on_arena_valve(site, pos) end
		end })
	end

	for index, tube in ipairs(TUBES) do
		core.override_item("netheraddons:brew_valve_" .. tube.color .. "_open", { on_rightclick = function(pos)
			local site = kit.site_at(pos, "alembic")
			if site and vector.equals(kit.world(site, unpack(tube.valve)), pos) then M.melt(site, index) end
		end })
	end

	core.override_item("netheraddons:brass_hatch", { on_rightclick = function(pos, _, player)
		local site = kit.site_at(pos, "alembic")
		if not site or not player then return end
		local inside = M.in_arena(site, player:get_pos())
		if not inside and not M.is_clear_glass(site) then
			core.chat_send_player(player:get_player_name(), S("Fermée. Le verre est si sombre qu'on ne voit rien au travers."))
			return
		end
		for _, p in ipairs(core.find_nodes_in_area(vector.offset(pos, -5, -2, -5), vector.offset(pos, 5, 2, 5),
				{ "netheraddons:brass_hatch" })) do
			core.set_node(p, { name = "netheraddons:brass_hatch_open" })
		end
		core.sound_play("netheraddons_valve", { pos = pos, gain = 0.8, pitch = 0.8, max_hear_distance = 16 }, true)
	end })

	M.views = {
		outside = { orbit = { 0, 20, 0 }, from = { -0.4, 1 }, reach = { 44, 49, 53 }, up = { -12, -6, 0 } },
		combat = { eye = { 10.5, 9.6, 9 }, target = { -2, 5, -3 }, zoom = 1.1 },
		inside = { eye = { 7, 11, 9 }, target = { -4, 4, -6 }, zoom = 1.2 },
		nave = { eye = { 1, 32, 7 }, target = { -1, 31, -4 }, zoom = 1.3 },
		dorm = { eye = { 8, 25, -18 }, target = { 2, 25, -25 }, zoom = 1.3 },
		herbs = { eye = { 24, 29, 11 }, target = { 18, 27, 4 }, zoom = 1.3 },
		spire = { eye = { -20, 13, 22 }, target = { -32, 20, 2 }, zoom = 1 },
		garden = { eye = { 2, 3, -33 }, target = { -2, 1.5, -36 }, zoom = 1.3 },
	}
	return M
end
