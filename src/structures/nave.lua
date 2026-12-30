-- LA NEF DES CÔTES. Une cathédrale bâtie DANS un titan agenouillé, front contre terre. Ses côtes sont les arcs, sa
-- colonne la voûte, son bassin le chœur. Une main ouverte tient une lanterne bleue grande comme une maison.
--
--   orbite -> gorge -> nef -> cryptes (trois battants d'os) -> cloche -> le titan respire, la grille s'ouvre -> bassin
--
-- Repère local : axe du corps le long de z, tête vers +z, y = 0 au sol de la nef. Le combat est dans src/bosses/.

local floor, ceil, abs, min, max, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.sqrt
local TALL = 40
local DEEPEST = 9
local ARENA = { z = -41, r = 14 }
local RIBS, FIRST, STEP = 8, 25, 6.5
local HEAD = { z = 45, R = 13 }
local SOCKETS = { { -3, 4 }, { 3, 4 }, { 0, 0 } }
local BELL = { z = 2, y = 17 }

-- Hauteur de l'épine au-dessus du sol
local function spine_y(z)
	local s = max(0, min(1, (34 - z) / 84))
	return 13 + 23 * math.sin(math.pi * (0.12 + 0.76 * s))
end
-- Demi-largeur de la cage à une hauteur donnée : { part de la hauteur, x }
local PROFILE = { { 1, 3 }, { 0.93, 11 }, { 0.72, 17.5 }, { 0.38, 19.5 }, { 0.1, 17 }, { -0.1, 14 } }
local function wall_x(share)
	for i = 2, #PROFILE do
		local a, b = PROFILE[i - 1], PROFILE[i]
		if share >= b[1] then return b[2] + (a[2] - b[2]) * (share - b[1]) / (a[1] - b[1]) end
	end
	return PROFILE[#PROFILE][2]
end

return function(kit)
	local cave, craft, regions = kit.cave, kit.craft, kit.regions
	local M = { biome = "titans", big = true, chance = 0.4, half = 57, apart = 115, tries = 3000, ARENA = ARENA,
		RIBS = RIBS,
		skin = "netheraddons:ossuary_rock", fill = "netheraddons:ossuary_rock" }

	function M.fit(x, top, z, rnd)
		if not cave.is_air(x, top, z) then return nil end
		local ground = cave.floor_below(x, top, z, 70)
		if not ground or not cave.is_air(x, ground + TALL, z) or not cave.is_air(x, ground + 20, z) then return nil end
		local turn = floor(rnd(4) * 4)
		local probe = { x = x, y = ground, z = z, turn = turn }
		local heights = {}
		for _, c in ipairs({ { 0, 50 }, { 0, 25 }, { 14, 10 }, { -14, 10 }, { 14, -15 }, { -14, -15 }, { 0, -35 }, { 12,
			-48 },
			{ -12, -48 }, { 34, 32 } }) do
			local p = kit.world(probe, c[1], 0, c[2])
			if cave.is_air(p.x, ground + 14, p.z) then
				local h = cave.floor_below(p.x, ground + 14, p.z, 34)
				if not h then return nil end
				heights[#heights + 1] = h
			end
		end
		if #heights < 7 then return nil end
		table.sort(heights)
		local y = heights[ceil(#heights * 0.65)] + 2
		if heights[#heights] - y > 10 or y - heights[1] > 15 then return nil end
		kit.pause()
		probe.y = y
		-- la voûte du dos dans le vide, les cryptes et les bords loin de l'océan de lave
		for _, c in ipairs({ { 0, 40, 24 }, { 0, 10, 36 }, { 0, -15, 36 }, { 0, -40, 22 }, { 16, 0, 24 }, { -16, 0, 24 } }) do
			local p = kit.world(probe, c[1], c[3], c[2])
			if not cave.is_air(p.x, p.y, p.z) then return nil end
		end
		for lx = -40, 40, 20 do for lz = -54, 54, 18 do
			local p = kit.world(probe, lx, 0, lz)
			if not cave.is_clear_of_mantle(p.x, y - (abs(lx) < 21 and abs(lz) < 40 and DEEPEST or 1), p.z)
				or not cave.is_clear_of_mantle(p.x, y + 34, p.z) then
				return nil
			end
		end kit.pause() end
		probe.minp = { x = x - 58, y = y - 18, z = z - 58 }
		probe.maxp = { x = x + 58, y = y + 46, z = z + 58 }
		if regions:stage_at(x, probe.maxp.y, z) ~= regions:stage_at(x, probe.minp.y, z) then return nil end
		return probe
	end

	-- La salle : tout ce qui gêne le corps est dégagé, sur un ovale
	local ox, oz, okey, oa, ob, oc -- dernière colonne : hollow et mound demandent la même
	local function oval(site, x, z)
		if x == ox and z == oz and site.key == okey then return oa, ob, oc end
		local lx, _, lz = kit.unworld(site, { x = x, y = 0, z = z })
ox, oz, okey = x, z, site.key
		oa, ob, oc = sqrt((lx / 46) ^ 2 + (lz / 55) ^ 2) + 0.05 * regions:noise(218, x / 11, z / 11), lx, lz
		return oa, ob, oc
	end
	function M.hollow(site, x, z)
		local r = oval(site, x, z)
		if r > 1.04 then return nil end
		if r > 0.97 then return site.y - 3, site.y + 44, true, 3 end
		local half = sqrt(1 - r * r)
		return site.y + max(1, floor((r - 0.8) * 40)), site.y + floor(16 + 28 * half), false, r > 0.75 and 9 or 3
	end
	function M.mound(site, x, z)
		local r = oval(site, x, z)
		if r > 1.03 then return nil end
		return site.y - (r < 0.78 and 0 or 2 * floor((r - 0.76) * 26)), r % 0.09 < 0.035 and "netheraddons:funeral_moss"
			or "netheraddons:bone_dust"
	end

	-- Le corps ----------------------------------------------------------------------------------------------------
	local function rib_points(side, z)
		local h, pts = spine_y(z), {}
		for i, c in ipairs(PROFILE) do pts[i] = { side * c[2], c[1] * h, z + (1 - c[1]) * 2.5 } end
		return pts
	end

	local function body(p)
		for i = 0, 12 do
			local z = 31 - i * STEP
			craft.vertebra(p, 0, spine_y(z) + 1, z, 0.95 + 0.25 * math.sin(math.pi * i / 12))
		end
		for i = 1, RIBS do for side = -1, 1, 2 do
			craft.limb(p, rib_points(side, FIRST - (i - 1) * STEP), 2, 1.5, { tag = "rib" .. i })
		end end
		-- vitraux d'ambre tendus entre les côtes, à résille d'os
		for i = 1, RIBS - 1 do
			local z0 = FIRST - (i - 1) * STEP
			for dz = 1, floor(STEP) do
				local z = floor(z0 - dz + 1.5)
				local h, last = spine_y(z), nil
				for y = floor(h * 0.9), 1, -1 do
					local x = floor(wall_x(y / h) + 0.5)
					for xx = min(x, last or x), max(x, last or x) do for side = -1, 1, 2 do
						if not p:get(side * xx, y, z) then
							local lead = y % 7 == 0 or y < 3
							p:set(side * xx, y, z, lead and "bone_polished" or (y + i) % 14 < 7 and "amber_glass" or "blue_glass")
						end
					end end
					last = x
				end
			end
		end
		-- bras droit tendu vers la lanterne, bras gauche replié sous le front
		craft.limb(p, { { 9, 23, 26 }, { 19, 20, 22 }, { 31, 9, 25 }, { 37, 5, 30 } }, 3, 2.4)
		craft.hand(p, 38, 5, 36, 1.55, 0.3)
		craft.limb(p, { { -9, 23, 26 }, { -19, 20, 22 }, { -29, 7, 28 }, { -20, 2, 42 } }, 3, 2.2)
		craft.blob(p, -18, 1.5, 45, 5, 3, 5, "petrified_bone")
		-- jambes pliées
		for side = -1, 1, 2 do
			craft.limb(p, { { side * 13, 9, -43 }, { side * 28, 5, -20 }, { side * 24, 1, -46 } }, 3.4, 2.2)
			craft.blob(p, side * 28, 5, -20, 4.4, 4, 4.4, "petrified_bone")
		end
	end

	local function head(p)
		craft.skull(p, 0, -7, HEAD.z, HEAD.R, { floor_y = 0, floor = "slate_brick", jaw = false, brow = true })
		-- la gorge : un boyau d'anneaux, du crâne à la nef
		p:draw(-6, 0, 26, 6, 9, 38, function(x, y, z)
			local d = sqrt(x * x + ((y - 4) * 1.05) ^ 2)
			if d > 5.8 then return end
			if y == 0 then return "slate_brick" end
			if d < 4.4 then return "air" end
			if z > 33 and p:get(x, y, z) == "air" then return end
			return z % 3 == 0 and "petrified_bone" or z < 34 and "ossuary_rock" or nil
		end)
		for z = 29, 38, 3 do p:set(0, 8, z, "marrow_lamp") end
		for _, c in ipairs({ { -7, 41 }, { 7, 41 }, { -8, 48 }, { 8, 48 }, { 0, 52 } }) do
			if p:get(c[1], 1, c[2]) == "air" then
				p:set(c[1], 1, c[2], "bone_polished")
				p:set(c[1], 2, c[2], "marrow_lamp")
			end
		end
		for y = 15, 12, -1 do if p:get(0, y, 45) == "air" then p:set(0, y, 45, y == 12 and "marrow_lamp"
			or "copper_chain") end end
		-- deux marches vers chaque orbite
		for side = -1, 1, 2 do for x = 4, 7 do
			p:set(side * x, 0, 58, "slate_brick")
			p:set(side * x, 1, 57, "stairs:stair_netheraddons_slate_brick", 2)
		end end
	end

	local function nave(p)
		p:draw(-14, -1, -27, 14, 0, 27, function(x, y, z)
			if y < 0 then return "ossuary_rock" end
			if abs(x) < 2 then return z % 4 == 0 and "marrow_lamp" and x == 0 and "marrow_lamp" or "bone_polished" end
			return (abs(x) == 2 or abs(x) == 13) and "bone_brick" or (floor(x / 3) + floor(z / 3)) % 2 == 0 and "slate_brick"
				or "bone_polished"
		end)
		-- bancs, à hauteur d'homme : quelqu'un venait donc prier ici
		for _, side in ipairs({ -1, 1 }) do for z = -18, 20, 4 do
			if abs(z - BELL.z) > 6 then for x = 4, 10 do
				p:set(side * x, 1, z, "stairs:stair_netheraddons_petrified_planks", 2)
			end end
		end end
		-- cierges de moelle le long des côtes
		for i = 1, RIBS do for side = -1, 1, 2 do
			local z = floor(FIRST - (i - 1) * STEP)
			p:set(side * 12, 1, z, "bone_polished")
			p:set(side * 12, 2, z, "marrow_lamp")
		end end
		-- la cloche, à la place du cœur
		p.tag = "bell"
		for y = 0, 9 do
			local r = y == 0 and 4.6 or 4 - 0.35 * y + (y < 3 and 0.4 or 0)
			for x = -5, 5 do for z = -5, 5 do
				local d = sqrt(x * x + z * z)
				if d <= r and (d > r - 1.2 or y == 9) then p:set(x, BELL.y + y, BELL.z + z, "bell_bone") end
			end end
		end
		p.tag = nil
		for y = BELL.y + 10, floor(spine_y(BELL.z)) - 2 do p:set(0, y, BELL.z, "copper_chain") end
		for _, s in ipairs(SOCKETS) do
			p:set(s[1], 1, s[2], "clapper_socket", 0, "socket")
		end
	end

	-- Cryptes : quinze cellules sous la nef, reliées au hasard mais toutes accessibles ---------------------------------
	local COLS, ROWS = { -10, 0, 10 }, { 20, 10, 0, -10, -20 }
	function M.crypts(site)
		local seed = site.seed
		local function roll(n)
			seed = (seed * 48271 + 11) % 2147483647 -- petit générateur propre au lieu, sans dépasser 2^53
			return floor(seed / 97) % n + 1
		end
		local rooms, doors, open, seen = {}, {}, { { 1, 1 } }, { ["1,1"] = 0 }
		while #open > 0 do
			local k = roll(#open)
			local c = open[k]
			local around = {}
			for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				local n = { c[1] + d[1], c[2] + d[2] }
				if COLS[n[1]] and ROWS[n[2]] and not seen[n[1] .. "," .. n[2]] then around[#around + 1] = n end
			end
			if #around == 0 then
				table.remove(open, k)
			else
				local n = around[roll(#around)]
				seen[n[1] .. "," .. n[2]] = seen[c[1] .. "," .. c[2]] + 1
				doors[#doors + 1] = { c, n }
				open[#open + 1] = n
			end
		end
		for i = 1, #COLS do for j = 1, #ROWS do
			rooms[#rooms + 1] = { i = i, j = j, x = COLS[i], z = ROWS[j], far = seen[i .. "," .. j], kind = roll(5) }
		end end
		-- les battants sont dans les trois cellules les plus éloignées, l'escalier exclu
		local order = {}
		for k, r in ipairs(rooms) do order[k] = r end
		table.sort(order, function(a, b) return a.far * 100 + a.i * 10 + a.j > b.far * 100 + b.i * 10 + b.j end)
		for k = 1, 3 do order[k].kind = "clapper" end
		return rooms, doors
	end

	local function crypts(p, site)
		local rooms, doors = M.crypts(site)
		p:box(-15, -8, -25, 15, -1, 25, "ossuary_rock")
		for _, r in ipairs(rooms) do
			p:box(r.x - 4, -7, r.z - 4, r.x + 4, -7, r.z + 4, "slate_brick")
			p:box(r.x - 3, -6, r.z - 3, r.x + 3, -3, r.z + 3, "air")
			for _, c in ipairs({ { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } }) do
				for y = -6, -3 do p:set(r.x + c[1], y, r.z + c[2], "bone_brick") end
			end
			p:set(r.x, -2, r.z, "marrow_glow")
		end
		for _, d in ipairs(doors) do
			local a, b = d[1], d[2]
			local x0, x1 = min(COLS[a[1]], COLS[b[1]]), max(COLS[a[1]], COLS[b[1]])
			local z0, z1 = min(ROWS[a[2]], ROWS[b[2]]), max(ROWS[a[2]], ROWS[b[2]])
			if x0 ~= x1 then p:box(x0 + 3, -6, z0 - 1, x1 - 3, -4, z0 + 1, "air")
			else p:box(x0 - 1, -6, z0 + 3, x0 + 1, -4, z1 - 3, "air") end
		end
		-- une porte sur le mur +x ? on n'y met pas d'étagères
		local east = {}
		for _, d in ipairs(doors) do
			if d[1][1] ~= d[2][1] then east[min(d[1][1], d[2][1]) .. "," .. d[1][2]] = true end
		end
		for _, r in ipairs(rooms) do
			local x, z = r.x, r.z
			local stairs = r.i == 1 and r.j == 1
			if r.kind == 2 and east[r.i .. "," .. r.j] then r.kind = 1 end
			if r.kind == "clapper" then
				p:set(x, -6, z, "bone_polished")
				p:set(x, -5, z, "bone_clapper", 0, "clapper")
				for _, c in ipairs({ { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } }) do p:set(x + c[1], -7, z + c[2], "marrow_lamp") end
			elseif stairs then
				-- l'escalier descend de la nef
				for s = 0, 5 do
					p:box(x - 1, -s, z + 3 - s, x + 1, 1, z + 3 - s, "air")
					for d = -1, 1 do p:set(x + d, -1 - s, z + 3 - s, "stairs:stair_netheraddons_bone_polished", 0) end
				end
				p:box(x - 1, -2, z - 2, x + 1, -2, z + 2, "air")
			elseif r.kind == 1 then -- deux gisants
				for _, d in ipairs({ -2, 2 }) do for e = -1, 1 do
					p:set(x + d, -6, z + e, "stairs:slab_netheraddons_bone_polished")
				end end
			elseif r.kind == 2 then -- ossuaire : des étagères de crânes
				for e = -2, 2 do for y = -6, -4 do
					p:set(x + 3, y, z + e, "bone_brick")
					if (e + y) % 2 == 0 then p:set(x + 3, y, z + e, "petrified_bone") end
				end end
			elseif r.kind == 3 then p:set(x, -6, z, "bone_nest")
			elseif r.kind == 4 then -- éboulis
				for d = -2, 2 do for e = -2, 2 do
					-- les deux allées restent libres
					local h = (abs(d) < 2 or abs(e) < 2) and 0 or floor(3 * p:dice(x + d, 9, z + e))
					for y = 1, h do p:set(x + d, -7 + y, z + e, "ossuary_rock") end
				end end
			else -- jardin d'herbes pâles
				for d = -2, 2 do for e = -2, 2 do
					p:set(x + d, -7, z + e, "funeral_moss")
					local roll = p:dice(x + d, 8, z + e)
					if roll < 0.6 then p:set(x + d, -6, z + e, roll < 0.12 and "ossicle_flower" or "grave_grass") end
				end end
			end
		end
	end

	-- Le bassin : l'arène -----------------------------------------------------------------------------------------------
	function M.pillars()
		local list = {}
		-- en fer à cheval, ouvert vers la grille et vers lui
		for i, degrees in ipairs({ 0, 30, 62, 118, 150, 180 }) do
			local a = math.rad(degrees)
			list[i] = { floor(9.5 * math.cos(a) + 0.5), floor(ARENA.z + 9.5 * math.sin(a) + 0.5) }
		end
		return list
	end
	local function basin(p)
		p.tag = "arena"
		p:draw(-17, -1, ARENA.z - 17, 17, 18, ARENA.z + 17, function(x, y, z)
			local dz = z - ARENA.z
			local r = sqrt(x * x + dz * dz)
			if r > 17 then return end
			if y < 0 then return "ossuary_rock" end
			if y == 0 then
				if r > 14.5 then return "ossuary_rock" end
				return floor(r / 2.4) % 2 == 0 and "slate_brick" or "bone_polished"
			end
			-- les ailes du bassin : hautes sur les côtés, ouvertes devant et derrière
			local top = 5 + 11 * abs(x / r) ^ 1.5
			local wall = r > 14.4 and r <= 16.4 and y <= top
			if wall and not (abs(x) < 4 and z > ARENA.z) then
				return (x + y * 2 + z) % 11 == 0 and "marrow_glow" or "petrified_bone"
			end
			if r <= 14.4 then return "air" end
		end)
		p.tag = "pillar"
		for _, c in ipairs(M.pillars()) do
			for y = 1, 6 do for dx = -1, 1 do for dz = -1, 1 do
				if abs(dx) + abs(dz) < 2 then p:set(c[1] + dx, y, c[2] + dz, "pillar_bone") end
			end end end
		end
		p.tag = "arena"
		for _, c in ipairs(M.pillars()) do p:set(c[1], 7, c[2], "marrow_lamp") end
		for i = 0, 7 do
			local a = i * math.pi / 4 + 0.39
			p:set(floor(13.4 * math.cos(a) + 0.5), 0, floor(ARENA.z + 13.4 * math.sin(a) + 0.5), "marrow_lamp")
		end
		p:set(0, 1, ARENA.z + 4, "last_chisel")
		-- la grille, au fond de la nef
		p.tag = "gate"
		for x = -4, 4 do for y = 1, 7 do
			if x * x + (y - 3) ^ 2 < 22 then p:set(x, y, -26, "bone_gate") else p:set(x, y, -26, "bone_brick", 0, "arena") end
		end end
		p.tag = nil
		for x = -4, 4 do for z = -28, -27 do p:set(x, 0, z, "bone_polished") end end
		for _, side in ipairs({ -1, 1 }) do for x = 5, 14 do for y = 1, 12 - floor(x / 3) do
			p:set(side * x, y, -26, y % 5 == 0 and "bone_polished" or "bone_brick")
		end end end
	end

	-- La lanterne : l'atelier du dernier sculpteur ----------------------------------------------------------------------
	local function lantern(p)
		local x, y, z = 38, 9, 37
		p:box(x - 5, y, z - 5, x + 5, y, z + 5, "slate_brick")
		p:box(x - 5, y + 10, z - 5, x + 5, y + 10, z + 5, "slate_brick")
		for h = 1, 9 do for d = -5, 5 do for e = -5, 5 do
			local edge = max(abs(d), abs(e)) == 5
			local post = abs(d) == 5 and abs(e) == 5 or edge and (d == 0 and abs(e) == 5 or e == 0 and abs(d) == 5) and h > 4
			p:set(x + d, y + h, z + e, post and "slate_brick" or edge and "blue_glass" or "air")
		end end end
		for d = -3, 3 do for e = -3, 3 do
			if abs(d) + abs(e) < 5 then p:set(x + d, y + 11, z + e, "slate_brick") end
			if abs(d) + abs(e) < 2 then p:set(x + d, y + 12, z + e, "bone_polished") p:set(x + d, y + 13, z + e,
				"bone_polished") end
		end end
		p:box(x - 1, y + 1, z - 5, x + 1, y + 3, z - 5, "air") -- entrée, du côté du poignet
		for h = 0, y do p:set(x - 6, h, z - 3, "copper_chain") end
		for d = -6, -5 do p:set(x + d, y, z - 3, "slate_brick") end
		p:set(x - 6, y, z - 3, "copper_chain")
		p:box(x - 5, y + 1, z - 3, x - 5, y + 2, z - 3, "air")
		-- établi, ébauches de mains, un portrait en pied d'un os à l'autre
		p:set(x + 3, y + 1, z + 3, "stairs:slab_netheraddons_petrified_planks", 20)
		p:set(x + 2, y + 1, z + 3, "stairs:slab_netheraddons_petrified_planks", 20)
		p:set(x + 3, y + 2, z + 3, "bone_clapper")
		p:set(x - 3, y + 1, z + 3, "default:bookshelf", 3)
		for i, d in ipairs({ -2, 0, 2 }) do for h = 1, i + 1 do p:set(x + d, y + h, z, "bone_polished") end end
		p:set(x, y + 9, z, "copper_chain")
		p:set(x, y + 8, z, "marrow_lamp")
		p:chest(x + 3, y + 1, z - 2, 3, { { "netheraddons:petrified_bone", 10, 24 }, { "netheraddons:blue_glass", 6, 14 },
			{ "netheraddons:marrow_lamp", 4, 8 }, { "netheraddons:bone_pick", 1, 1, 0.5 }, { "netheraddons:helmet_skull", 1, 1,
				0.3 },
			{ "netheraddons:ringing_vertebra", 2, 4 }, { "default:diamond", 1, 3, 0.5 }, { "default:gold_ingot", 3, 8 } })
	end

	function M.build(p, site)
		crypts(p, site)
		body(p)
		basin(p)
		nave(p)
		head(p)
		lantern(p)
		-- l'ouverture de l'escalier traverse le dallage
		local x, z = COLS[1], ROWS[1]
		for s = 0, 5 do p:box(x - 1, -s, z + 3 - s, x + 1, 1, z + 3 - s, "air") end
		for s = 0, 5 do for d = -1, 1 do p:set(x + d, -1 - s, z + 3 - s, "stairs:stair_netheraddons_bone_polished", 0) end end
	end

	-- En jeu ------------------------------------------------------------------------------------------------------------
	function M.in_arena(site, pos, shell)
		local x, y, z = kit.unworld(site, pos)
		local r = sqrt(x * x + (z - ARENA.z) ^ 2)
		return y > -1.5 and y < 17 and (r < (shell and 16.6 or 14.4) or shell and abs(x) < 5 and z > -28 and z < -25.5)
	end
	function M.is_gate_open(site) return core.get_node(kit.world(site, 0, 2, -26)).name ~= "netheraddons:bone_gate" end

	-- Le titan respire : chaque côte s'écarte d'un bloc puis revient, l'une après l'autre, de la tête au bassin.
	-- Seules les faces bougent ; une case occupée par quelqu'un attend le retour.
	local function occupied(pos)
		for _, obj in ipairs(core.get_objects_inside_radius(pos, 1.7)) do if obj:is_player() then return true end end
	end
	function M.breathe(site, done)
		local ribs = {}
		for _, c in ipairs(kit.structures.plan(site).cells) do
			local i = c.what and tonumber(c.what:match("^rib(%d)$"))
			if i then ribs[i] = ribs[i] or {} table.insert(ribs[i], c) end
		end
		local move
		function move(i, out)
			local here, add, clear = {}, {}, {}
			for _, c in ipairs(ribs[i]) do here[core.hash_node_position(c)] = true end
			for _, c in ipairs(ribs[i]) do
				local x, y, z = kit.unworld(site, c)
				local side = x < 0 and -1 or 1
				local beyond, behind = kit.world(site, x + side, y, z), kit.world(site, x - side, y, z)
				if not here[core.hash_node_position(beyond)] then add[#add + 1] = beyond end
				if not here[core.hash_node_position(behind)] and abs(x) > 3 then clear[#clear + 1] = c end
			end
			local bone, on, off = "netheraddons:petrified_bone", {}, {}
			if out then
				for _, p in ipairs(add) do if core.get_node(p).name == "air" and not occupied(p) then on[#on + 1] = p end end
				for _, c in ipairs(clear) do if core.get_node(c).name == bone then off[#off + 1] = { x = c.x, y = c.y,
					z = c.z } end end
				ribs[i].added = on
				ribs[i].cleared = off
			else
				-- au retour, on ne touche qu'à ce qui n'a pas changé entre-temps
				for _, p in ipairs(ribs[i].added) do if core.get_node(p).name == bone then off[#off + 1] = p end end
				local late = {}
				for _, p in ipairs(ribs[i].cleared) do
					if occupied(p) then late[#late + 1] = p elseif core.get_node(p).name == "air" then on[#on + 1] = p end
				end
				-- quelqu'un est dans le trou : on repassera
				if #late > 0 and (ribs[i].tries or 0) < 60 then
					ribs[i].added, ribs[i].cleared, ribs[i].tries = {}, late, (ribs[i].tries or 0) + 1
					core.after(1, move, i, false)
				end
			end
			core.bulk_set_node(on, { name = bone })
			core.bulk_set_node(off, { name = "air" })
			core.sound_play("netheraddons_bone_clack", { pos = kit.world(site, 0, 12, FIRST - (i - 1) * STEP), gain = 0.8,
				pitch = 0.4, max_hear_distance = 60 }, true)
		end
		core.sound_play("netheraddons_titan", { pos = kit.world(site, 0, 10, 0), gain = 1, pitch = 0.6,
			max_hear_distance = 90 }, true)
		for i = 1, RIBS do
			core.after(i * 0.25, move, i, true)
			core.after(3.5 + i * 0.25, move, i, false)
		end
		core.after(4 + RIBS * 0.25, function() if done then done() end end)
	end

	-- Les trois battants posés, la cloche sonne
	local ringing = {}
	function M.ring(site)
		if ringing[site.key] then return end
		ringing[site.key] = true
		-- une respiration coupée par un arrêt du serveur a pu laisser des trous dans les côtes
		kit.structures.repaint(site, function(c, here)
			return c.what and here == "air" and c.what:find("^rib") and c[6] or nil
		end)
		core.sound_play("netheraddons_great_bell", { pos = kit.world(site, 0, BELL.y, BELL.z), gain = 1,
			max_hear_distance = 130 }, true)
		core.after(2, function()
			M.breathe(site, function()
				ringing[site.key] = nil
				-- les battants retombent : ils serviront peut-être encore
				for _, s in ipairs(SOCKETS) do
					core.set_node(kit.world(site, s[1], 1, s[2]), { name = "netheraddons:clapper_socket" })
					core.add_item(kit.world(site, s[1], 2, s[2]), "netheraddons:bone_clapper")
				end
				kit.structures.repaint(site, function(c, here)
					return c.what == "gate" and here == "netheraddons:bone_gate" and "air" or nil
				end)
				core.sound_play("netheraddons_seal", { pos = kit.world(site, 0, 3, -26), gain = 1, pitch = 0.7,
					max_hear_distance = 60 }, true)
			end)
		end)
	end
	local function all_full(site)
		for _, s in ipairs(SOCKETS) do
			if core.get_node(kit.world(site, s[1], 1, s[2])).name ~= "netheraddons:clapper_socket_full" then return false end
		end
		return true
	end
	-- Le serveur s'est arrêté pendant que la cloche sonnait : toucher un lutrin garni la fait sonner de nouveau
	core.override_item("netheraddons:clapper_socket_full", { on_rightclick = function(pos)
		local site = kit.site_at(pos, "nave")
		if site and all_full(site) then M.ring(site) end
	end })
	M.SOCKETS = SOCKETS
	core.override_item("netheraddons:clapper_socket", { on_rightclick = function(pos, node, player, stack)
		local site = kit.site_at(pos, "nave")
		if not site or stack:get_name() ~= "netheraddons:bone_clapper" then
			if player then
				core.chat_send_player(player:get_player_name(),
					kit.S("Le lutrin attend quelque chose. Au-dessus, la cloche n'a pas de battant."))
			end
			return stack
		end
		stack:take_item()
		core.set_node(pos, { name = "netheraddons:clapper_socket_full", param2 = node.param2 })
		core.sound_play("netheraddons_small_bell", { pos = pos, gain = 0.8, pitch = 0.7, max_hear_distance = 30 }, true)
		if all_full(site) then M.ring(site) end
		return stack
	end })

	M.views = {
		outside = { orbit = { 4, 12, 4 }, from = { 1, 0.35 }, reach = { 50, 54 }, up = { 10, 16, 22 } },
		inside = { eye = { 0, 5, 23 }, target = { 0, 9, -10 }, zoom = 1.15 },
		lantern = { eye = { 54, 17, 56 }, target = { 36, 12, 34 }, zoom = 1.1 },
		combat = { eye = { 0, 3.4, -29 }, target = { 0, 5, -50 }, zoom = 1.2 },
		crypt = { eye = { 2.6, -3.6, 2.6 }, target = { -4, -5.5, -5 }, zoom = 1.3 },
		head = { eye = { 6, 7, 56.5 }, target = { -6, 4, 46 }, zoom = 1.2 },
	}
	return M
end
