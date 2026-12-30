-- LE PALAIS RENVERSÉ. Neuf flèches de verre noir, et leur double exact, tête en bas, sous une dalle de verre. Le tout
-- tient en équilibre sur la pointe de son propre reflet, plantée dans les dunes. On y monte par une tempête de sable
-- que le maître des lieux a changée en verre : une vague figée qui s'enroule autour du palais.
--
-- En haut, tout est somptueux et désert. Sous chaque sol, la même pièce, à l'envers... à un détail près. Toucher ce
-- détail ouvre la rosace. En bas, les fenêtres sont éteintes : quatre braseros les rallument, et ouvrent la Fournaise.
--
-- Repère local : y = 0 est la dalle, origine au centre. Un seul palais est dessiné (y > 0) ; l'autre est son miroir,
-- calculé.

local floor, ceil, abs, min, max, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.sqrt
local cos, sin, pi, atan2 = math.cos, math.sin, math.pi, math.atan2
local DISC = 36
local HALL = { r = 13.6, h = 17, roof = 32 } -- salle centrale ; son double est la Fournaise
local ROOM = { d = 25, r = 7.4, h = 12, roof = 23 }
local TURRET = { d = 28, r = 4.8, h = 9, roof = 17 }
local LEDGE = 6 -- corniche des murs : en bas, c'est le chemin de ronde
local WAVE = { r = 40.5, fall = 6.1, width = 2.6 } -- la vague : rayon, descente par radian, demi-largeur du chemin
local MIRRORS = { { 6, 6 }, { -6, 6 }, { -6, -6 }, { 6, -6 } }
local LUSTRES = { { 10, 0 }, { 0, 10 }, { -10, 0 }, { 0, -10 } }
-- Les quatre salles, dans l'ordre des directions : +z (vestibule), +x, -z, -x
local ROOMS = { { 0, 1, "hall" }, { 1, 0, "music" }, { 0, -1, "library" }, { -1, 0, "banquet" } }

return function(kit)
	local cave, regions = kit.cave, kit.regions
	local M = { biome = "obsidian", big = true, chance = 0.6, half = 52, apart = 110, tries = 3000, load = 136,
		HALL = HALL, TOP = { 20, 27, -20 }, -- pointe de la neuvième flèche, la dernière à prendre feu
		ROOMS = ROOMS, MIRRORS = MIRRORS, LUSTRES = LUSTRES, skin = "netheraddons:black_sandstone",
		fill = "netheraddons:black_sandstone" }

	function M.fit(x, y, z, rnd)
		if cave.noise(x, y, z) < 0.7 then return nil end
		-- un double cône de vide : la couronne en haut, la couronne en bas
		local air = 0
		for k = -4, 4 do
			local f = 1 - abs(k) / 4.7
			for a = 0, 7 do
				local n = cave.noise(floor(x + 44 * f * cos(a * pi / 4)), floor(y + 10.5 * k), floor(z + 44 * f * sin(a * pi / 4)))
				if n < 0.45 then return nil end
				if n > 0.6 then air = air + 1 end
			end
		end
		if air < 64 then return nil end
		kit.pause()
		if not cave.is_air(x, y + 49, z) then return nil end
		-- la pointe du reflet doit toucher le sol, et la vague y prendre naissance
		local ground = cave.floor_below(x, y - 38, z, 26)
		if not ground or y - ground < 41 then return nil end
		local site = { x = x, y = y, z = z, turn = floor(rnd(4) * 4), depth = y - ground }
		kit.pause()
		local last
		for i = 40, 66 do -- où la vague sort des dunes : dixièmes de radian parcourus depuis la dalle
			local a = pi / 2 + i / 10 * 1.55
			local drop = floor(i / 10 * 1.55 * WAVE.fall)
			local p = kit.world(site, floor(WAVE.r * cos(a)), 0, floor(WAVE.r * sin(a)))
			if not cave.is_air(p.x, y - drop, p.z) then last = i / 10 * 1.55 break end
		end
		if not last then return nil end
		site.wave = last + 0.12
		for a = 0, 7 do
			local px, pz = floor(x + 48 * cos(a * pi / 4)), floor(z + 48 * sin(a * pi / 4))
			if not cave.is_clear_of_mantle(px, y - 34, pz) or not cave.is_clear_of_mantle(px, y + 4, pz) then return nil end
		end
		site.minp = { x = x - 53, y = y - max(site.depth + 10, floor(site.wave * WAVE.fall) + 5), z = z - 53 }
		site.maxp = { x = x + 53, y = y + 57, z = z + 53 }
		if regions:stage_at(x, site.minp.y, z) ~= regions:stage_at(x, site.maxp.y, z) then return nil end
		return site
	end

	-- La salle : tout ce qui gênerait la couronne ou la vague
	function M.hollow(site, x, z)
		local dx, dz = x - site.x, z - site.z
		local r = sqrt(dx * dx + dz * dz) + 2 * regions:noise(219, x / 10, z / 10)
		if r > 52 then return nil end
		if r > 49 then return site.y - 38, site.y + 14, true, 3 end
		local up = r < 40 and 14 + 38 * (1 - r / 40) ^ 0.8 or 14 - (r - 40) * 0.4
		return site.y - 34, site.y + floor(up), false, r > 38 and 6 or 4
	end
	function M.mound() return nil end

	-- Matières d'une tour : nervures qui tournent autour du fût comme sur du verre filé, fenêtres en lancette entre elles
	local function skin(a, y, twist, sectors, window_low, window_high, tag)
		local s = (a / (2 * pi) * sectors + twist * y) % 1
		if s < 0.17 then return "quartz_rib", tag end
		if window_low and y >= window_low and y <= window_high then
			local t = (y - window_low) / (window_high - window_low)
			local half = 0.24 * (t < 0.6 and 1 or sqrt(max(0, 1 - ((t - 0.6) / 0.42) ^ 2)))
			if abs(s - 0.585) < half then return "ember_glass", "window" end
		end
		return "mirror_obsidian"
	end

	-- Une tour entière : fût, plafond plat, bulbe soufflé, aiguille à perles
	local function tower(p, cx, cz, R, h, index, o)
		local tag = "rib" .. index
		local reach = ceil(R + 3)
		-- le profil au-dessus du mur : une flèche en accolade, un peu renflée comme une goutte de verre étirée
		local function profile(y)
			local u = (y - h) / o.roof
			return max(0.45, (R + 0.5) * (1 - u) ^ 2.7 * (1 + 0.75 * sin(pi * min(1, u * 1.1))) + 0.7 * (1 - u))
		end
		for y = 1, h + o.roof do
			local r = y <= h and R or profile(y)
			local thick = y <= h and 1.05 or r > 2.2 and 1.35 or 9
			for x = -reach, reach do for z = -reach, reach do
				local d = sqrt(x * x + z * z)
				if d <= r + 0.15 then
					local a = atan2(z, x)
					if d > r - thick then
						local name, what = skin(a, y, y <= h and 0 or 0.045, o.sectors, y < h and 2 or nil, h - 2, tag)
						-- les toits : un ruban sur deux laisse passer la lumière
						if y > h and name == "mirror_obsidian" and r > 1.6 then
							local s = (a / (2 * pi) * o.sectors + 0.045 * y) % 1
							if s > 0.17 and s < 0.52 then name = "violet_glass" end
						end
						p:set(cx + x, y, cz + z, name, 0, what)
					elseif y == h then
						-- plafond : une étoile de quartz sur du verre. En bas, ce sera le sol
						local s = (a / (2 * pi) * o.sectors) % 1
						local star = min(s, 1 - s) * d * 2 * pi / o.sectors < 0.55 or d < 1.5
						p:set(cx + x, y, cz + z, star and "quartz_rib" or "soft_vault", 0, star and tag or nil)
					elseif y < h then
						p:set(cx + x, y, cz + z, "air")
					end
				end
			end end
		end
		-- corniche extérieure en couronne, perles de braise enfilées sur l'aiguille, pointe
		for x = -reach, reach do for z = -reach, reach do
			local d = sqrt(x * x + z * z)
			if d > R + 0.15 and d <= R + 1.2 then
				p:set(cx + x, h, cz + z, "quartz_rib", 0, tag)
				if floor((atan2(z, x) / (2 * pi) * o.sectors * 2) % 2) == 0 then p:set(cx + x, h + 1, cz + z, "quartz_rib", 0,
					tag) end
			end
		end end
		local top = h + o.roof
		for i, share in ipairs({ 0.66, 0.83 }) do
			local y, r = h + floor(o.roof * share), (o.bead or 1.7) - 0.45 * (i - 1)
			for x = -2, 2 do for yy = -2, 2 do for z = -2, 2 do
				if x * x + yy * yy + z * z <= r * r then p:set(cx + x, y + yy, cz + z, "ember_glass", 0, "bead") end
			end end end
		end
		p:set(cx, top + 1, cz, "spire_tip", 0, "tip" .. index)
		p:set(cx, top, cz, "spire_tip", 0, "tip" .. index)
	end

	-- Ouverture en lancette dans un mur : centre, direction (0 : le mur est perpendiculaire à x, 1 : à z)
	local function arch(p, cx, cz, along_x, half, tall, depth)
		for u = -half - 1, half + 1 do for y = 1, tall + 1 do for d = -depth, depth do
			local roof = tall - max(0, abs(u) - half * 0.35) * 1.7
			local x, z = cx + (along_x and u or d), cz + (along_x and d or u)
			if abs(u) <= half and y <= roof then p:set(x, y, z, "air")
			elseif p:get(x, y, z) and y <= roof + 1.4 then p:set(x, y, z, "quartz_rib", 0, "rib0") end
		end end end
	end

	-- Arc-boutant : une courbe de quartz tendue entre deux points
	local function buttress(p, ax, ay, az, bx, by, bz, sag)
		local n = 26
		for i = 0, n do
			local t = i / n
			local x, z = ax + (bx - ax) * t, az + (bz - az) * t
			local y = ay + (by - ay) * t + sag * sin(pi * t)
			for w = 0, 1 do
				p:set(floor(x + 0.5), floor(y + 0.5) - w, floor(z + 0.5), "quartz_rib", 0, "rib0")
			end
			if i % 4 == 2 then -- larmes de verre pendues à l'arc
				for d = 2, 2 + i % 3 do p:set(floor(x + 0.5), floor(y + 0.5) - d, floor(z + 0.5), "violet_glass") end
			end
		end
	end

	-- La dalle : verre de nuit, cercles et rayons de quartz, comme un cadran
	local function slab(p)
		p:draw(-DISC - 1, 0, -DISC - 1, DISC + 1, 0, DISC + 1, function(x, _, z)
			local r = sqrt(x * x + z * z)
			if r > DISC + 0.4 then return end
			if r > DISC - 1.2 then return "quartz_rib", 0, "rib0" end
			local a = atan2(z, x) / (2 * pi) * 16 % 1
			if abs(r - 20.5) < 0.55 or min(a, 1 - a) * r * 2 * pi / 16 < 0.5 and r > 20 then return "quartz_rib", 0,
				"slab_line" end
			return "night_glass", 0, "slab"
		end)
	end

	-- Garde-corps et arcades de la cour
	local function court(p)
		for i = 0, 143 do
			local a = i / 144 * 2 * pi
			local x, z = floor((DISC - 0.4) * cos(a) + 0.5), floor((DISC - 0.4) * sin(a) + 0.5)
			if not (z > 30 and abs(x) < 4) then
				p:set(x, 1, z, i % 4 == 0 and "quartz_rib" or "violet_glass", 0, i % 4 == 0 and "rib0" or nil)
				if i % 8 == 0 then p:set(x, 2, z, "candelabrum", floor(-a / (pi / 2) + 0.5) % 4) end
			end
		end
		-- arcades en lancette entre les tours, sur le grand cercle
		for i = 0, 7 do
			local a0, a1 = i * pi / 4, (i + 1) * pi / 4
			for k = 0, 60 do
				local t = k / 60
				local a = a0 + (a1 - a0) * t
				local r = 28 + 1.5 * sin(pi * t)
				local bay = (t * 4) % 1 -- quatre travées par intervalle
				local rise = 7 - 5.5 * (2 * abs(bay - 0.5)) ^ 2.2
				local x, z = floor(r * cos(a) + 0.5), floor(r * sin(a) + 0.5)
				local column = bay < 0.09 or bay > 0.91
				for y = 1, 8 do
					if not p:get(x, y, z) then
						if column and y < 8 then p:set(x, y, z, "mirror_obsidian")
						elseif y >= rise and y < rise + 1.5 then p:set(x, y, z, "quartz_rib", 0, "rib0")
						elseif y == 8 then p:set(x, y, z, "mirror_obsidian") end
					end
				end
			end
		end
	end

	-- Salles --------------------------------------------------------------------------------------------------------
	-- Chaque meuble posé par `put` est noté : ce sont les candidats aux quatre différences.
	local SWAP = { glass_statue = "glass_statue_bowed", candelabrum = "candelabrum_blue", glass_chair = "air",
		goblet = "goblet_spilled",
		lectern_open = "lectern_shut", glass_globe = "glass_globe_dark", glass_harp = "glass_harp_mute",
			glass_rose_bed = "air" }

	local function furnish(room, put)
		-- u : vers l'extérieur de la salle, v : vers la droite ; f : orientation (0 regarde vers l'extérieur)
		if room == "hall" then
			for _, v in ipairs({ -5, 5 }) do for _, u in ipairs({ -3, 0, 3 }) do put(u, 1, v, "glass_statue", v < 0 and 1
				or 3) end end
			for _, c in ipairs({ { -5, -3 }, { -5, 3 }, { 5, -4 }, { 5, 4 } }) do put(c[1], 1, c[2], "candelabrum", 0) end
		elseif room == "banquet" then
			for _, v in ipairs({ -4, 4 }) do for u = -3, 3 do
				put(u, 1, v, "glass_table", 0)
				if u % 2 == 0 then put(u, 2, v, "goblet", 0) end
				if u % 3 == 0 then put(u, 2, v, u == 0 and "goblet" or "candelabrum", 1) end
				if u % 2 ~= 0 then put(u, 1, v + (v < 0 and -1 or 1), "glass_chair", v < 0 and 3 or 1) end
			end end
			put(-5, 1, -2, "glass_statue", 0)
			put(-5, 1, 2, "glass_statue", 0)
		elseif room == "library" then
			for _, c in ipairs({ { -5, -3 }, { -5, 3 }, { 5, -3 }, { 5, 3 } }) do put(c[1], 1, c[2], "lectern_open", c[1] < 0
				and 0 or 2) end
			for _, c in ipairs({ { -2, -5 }, { 2, 5 }, { 2, -5 }, { -2, 5 } }) do put(c[1], 1, c[2], "glass_globe", 0) end
			put(0, 1, -5, "glass_chair", 3)
			put(0, 1, 5, "glass_chair", 1)
			put(-5, 1, 0, "candelabrum", 0)
		else -- musique
			for i = -2, 2 do put(-4 + abs(i), 1, i * 2.5 > 0 and ceil(i * 2.5) or floor(i * 2.5), "glass_harp", 0) end
			for _, c in ipairs({ { 3, -5 }, { 3, 5 }, { 5, -3 }, { 5, 3 } }) do put(c[1], 1, c[2], "glass_chair", 2) end
			put(0, 1, -5, "candelabrum", 1)
			put(0, 1, 5, "candelabrum", 1)
			put(5, 1, 0, "lectern_open", 2)
		end
	end
	-- Meubles d'une salle en coordonnées locales du palais : { x, y, z, nom, param2 }
	function M.furniture(i)
		local room, list, index = ROOMS[i], {}, {}
		local ox, oz = room[1] * ROOM.d, room[2] * ROOM.d
		local face = room[2] == 1 and 0 or room[1] == 1 and 1 or room[2] == -1 and 2 or 3
		furnish(room[3], function(u, y, v, name, f)
			-- (u, v) -> monde local : u le long de la direction de la salle
			local x, z = ox + room[1] * u + room[2] * v, oz + room[2] * u - room[1] * v
			local key = x .. "," .. y .. "," .. z
			local piece = { x, y, z, name, (f + face) % 4 }
			if index[key] then list[index[key]] = piece else list[#list + 1] = piece index[key] = #list end
		end)
		return list
	end
	-- Les quatre différences du lieu : un meuble par salle, d'une sorte tirée parmi celles qui ont un double
	function M.oddities(site)
		local list, seed = {}, site.seed
		for i = 1, 4 do
			local by_kind, order = {}, {}
			for _, f in ipairs(M.furniture(i)) do
				if SWAP[f[4]] then
					if not by_kind[f[4]] then by_kind[f[4]] = {} order[#order + 1] = f[4] end
					table.insert(by_kind[f[4]], f)
				end
			end
			seed = (seed * 48271 + 11) % 2147483647
			local pool = by_kind[order[seed % #order + 1]]
			seed = (seed * 48271 + 11) % 2147483647
			local f = pool[seed % #pool + 1]
			list[i] = { x = f[1], y = f[2], z = f[3], name = f[4], other = SWAP[f[4]] }
		end
		return list
	end

	local function rooms(p)
		for i, room in ipairs(ROOMS) do
			local cx, cz = room[1] * ROOM.d, room[2] * ROOM.d
			-- corniche intérieure (le chemin de ronde d'en bas), quatre lustres, une rosace au centre
			for x = -7, 7 do for z = -7, 7 do
				local d = sqrt(x * x + z * z)
				if d > 5 and d <= 6.4 then p:set(cx + x, LEDGE, cz + z, "quartz_rib", 0, "rib" .. i) end
				if d < 2 then p:set(cx + x, 0, cz + z, "rosette", 0, "rosette" .. i) end
			end end
			for _, c in ipairs({ { 3, 3 }, { -3, 3 }, { 3, -3 }, { -3, -3 } }) do
				p:set(cx + c[1], ROOM.h - 1, cz + c[2], "glass_chain")
				p:set(cx + c[1], ROOM.h - 2, cz + c[2], "ember_glass", 0, "lamp" .. i)
			end
			-- une chaîne de la corniche au plafond : inutile en haut, indispensable en bas
			local side = { room[2] * 5.0, -room[1] * 5.0 }
			for y = LEDGE, ROOM.h - 1 do p:set(cx + side[1], y, cz + side[2], "glass_chain") end
			for _, f in ipairs(M.furniture(i)) do p:set(f[1], f[2], f[3], f[4], f[5]) end
		end
	end

	local function turrets(p)
		-- petites tours : observatoire, serre, galerie des souffles, penderie. Une curiosité chacune
		for i = 1, 4 do
			local a = pi / 4 + (i - 1) * pi / 2
			local cx, cz = floor(TURRET.d * cos(a) + 0.5), floor(TURRET.d * sin(a) + 0.5)
			if i == 1 then
				p:set(cx, 1, cz, "glass_globe")
				for k = 0, 7 do
					local b = k * pi / 4
					p:set(cx + floor(3 * cos(b) + 0.5), 1 + k % 4, cz + floor(3 * sin(b) + 0.5), k % 2 == 0 and "ember_glass"
						or "quartz_rib")
				end
			elseif i == 2 then
				for x = -3, 3 do for z = -3, 3 do if (x + z) % 2 == 0 and x * x + z * z < 13 and x * x + z * z > 1 then
					p:set(cx + x, 1, cz + z, "glass_rose_bed", (x * 3 + z) % 4)
				end end end
			elseif i == 3 then
				for k = 0, 5 do
					local b = k * pi / 3
					local x, z = cx + floor(2.6 * cos(b) + 0.5), cz + floor(2.6 * sin(b) + 0.5)
					local y = 2 + k % 3
					p:set(x, y, z, "violet_glass")
					for yy = y + 1, TURRET.h - 1 do p:set(x, yy, z, "glass_chain") end
				end
			else
				for k = 0, 3 do
					local b = k * pi / 2 + pi / 4
					p:set(cx + floor(2.7 * cos(b) + 0.5), 1, cz + floor(2.7 * sin(b) + 0.5), k == 0 and "glass_statue_bowed"
						or "glass_statue", k)
				end
			end
		end
	end

	-- La grande salle. Ses escaliers partent de la corniche et montent... dans le plafond. En bas, ils servent.
	local function hall(p)
		for x = -14, 14 do for z = -14, 14 do
			local d = sqrt(x * x + z * z)
			if d > 11 and d <= 12.95 then p:set(x, LEDGE, z, "quartz_rib", 0, "rib5") end
		end end
		for _, start in ipairs({ pi / 4, pi / 4 + pi }) do
			for k = 0, 40 do
				local a = start + k * 0.045
				local y = LEDGE + 1 + floor(k / 4)
				for r = 11, 12.9, 0.6 do
					local x, z = floor(r * cos(a) + 0.5), floor(r * sin(a) + 0.5)
					if y < HALL.h then p:set(x, y, z, "mirror_obsidian", 0, "stair") end
				end
			end
		end
		for i, c in ipairs(LUSTRES) do
			p.tag = "lustre" .. i
			p:set(c[1], HALL.h - 1, c[2], "lustre_anchor", 20)
			for y = HALL.h - 4, HALL.h - 2 do p:set(c[1], y, c[2], "lustre_chain") end
			for _, d in ipairs({ { 0, 0, 0 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 }, { 0, -1, 0 }, { 1, 1, 0 },
				{ -1, 1, 0 },
				{ 0, 1, 1 }, { 0, 1, -1 } }) do
				if not (d[1] == 0 and d[3] == 0 and d[2] == 1) then p:set(c[1] + d[1], HALL.h - 5 + d[2], c[2] + d[3], "lustre") end
			end
			p.tag = nil
		end
	end

	-- La chambre aux roses, sous la grande flèche. Son reflet fleurit sous le sol de verre de la Fournaise.
	local function rose_chamber(p)
		for x = -9, 9 do for z = -9, 9 do
			local d = sqrt(x * x + z * z)
			if d > 2.4 and d < 9.4 and p:get(x, HALL.h + 1, z) ~= "mirror_obsidian" and p:get(x, HALL.h + 1, z) ~= "quartz_rib"
				and p:get(x, HALL.h + 1, z) ~= "violet_glass" and (floor(d) + floor(atan2(z, x) * 5)) % 2 == 0 then
				p:set(x, HALL.h + 1, z, "glass_rose_bed", (x * 3 + z) % 4)
			end
		end end
		for i = 0, 3 do
			local a = i * pi / 2 + 0.6
			p:set(floor(5 * cos(a) + 0.5), HALL.h + 1, floor(5 * sin(a) + 0.5), "candelabrum", i)
		end
	end

	local function galleries(p)
		for i, room in ipairs(ROOMS) do
			-- couloir voûté entre la salle et la grande salle
			for d = floor(HALL.r) - 1, ceil(ROOM.d - ROOM.r) + 1 do for v = -3, 3 do for y = 1, 6 do
				local roof = 5.5 - max(0, abs(v) - 1) * 1.6
				local x, z = room[1] * d + room[2] * v, room[2] * d + room[1] * v
				if abs(v) < 3 and y <= roof then p:set(x, y, z, "air")
				elseif y <= roof + 1.4 and not p:get(x, y, z) then p:set(x, y, z, d % 2 == 0 and "quartz_rib" or "violet_glass", 0,
					"rib0") end
			end end end
			-- portes : vers la grande salle, vers la salle, et deux vers la cour
			local near_hall, near_room = floor(HALL.r), ceil(ROOM.d - ROOM.r)
			arch(p, room[1] * near_hall, room[2] * near_hall, room[1] == 0, 2, 5, 1)
			arch(p, room[1] * near_room, room[2] * near_room, room[1] == 0, 2, 5, 1)
			for _, side in ipairs({ -1, 1 }) do
				local away = side * floor(ROOM.r)
				arch(p, room[1] * ROOM.d + room[2] * away, room[2] * ROOM.d + room[1] * away, room[1] ~= 0, 1, 4, 1)
			end
			if i == 1 then arch(p, 0, ROOM.d + 7, true, 3, 8, 1) end
		end
		for i = 1, 4 do
			local a = pi / 4 + (i - 1) * pi / 2
			local cx, cz = floor(TURRET.d * cos(a) + 0.5), floor(TURRET.d * sin(a) + 0.5)
			-- porte vers le centre, taillée en biais
			for d = TURRET.r - 1.6, TURRET.r + 0.6, 0.5 do for v = -1, 1, 0.5 do for y = 1, 4 - floor(abs(v)) do
				p:set(floor(cx - d * cos(a) - v * sin(a) + 0.5), y, floor(cz - d * sin(a) + v * cos(a) + 0.5), "air")
			end end end
			buttress(p, 13.5 * cos(a), HALL.h - 1, 13.5 * sin(a), (TURRET.d - 4) * cos(a), TURRET.h + 3,
				(TURRET.d - 4) * sin(a), 5)
		end
	end

	-- Le reflet : chaque bloc de y > 0 reparaît à -y, meubles et escaliers retournés. Les fenêtres y sont éteintes.
	local FLIP = { ember_glass = { window = "dark_window" } }
	local function reflect(p)
		local copy = {}
		for _, b in pairs(p.blocks) do if b[2] > 0 then copy[#copy + 1] = b end end
		for _, b in ipairs(copy) do
			local name, p2, what = b[4], b[5], b[6]
			local def = core.registered_nodes[name]
			if def and def.paramtype2 == "facedir" then p2 = p2 < 4 and 20 + (4 - p2) % 4 or (24 - p2) % 4 end
			local short = name:gsub("^netheraddons:", "")
			local swap = FLIP[short] and FLIP[short][what or ""]
			p:set(b[1], -b[2], b[3], swap or name, p2, what and "low_" .. what or nil)
		end
	end

	-- Ce qui n'existe qu'en bas
	local function underside(p, site)
		for i, o in ipairs(M.oddities(site)) do
			local below = p:get(o.x, -o.y, o.z)
			if below then
				local old
				for _, f in ipairs(M.furniture(i)) do if f[1] == o.x and f[2] == o.y and f[3] == o.z then old = f[5] end end
				p:set(o.x, -o.y, o.z, o.other, o.other ~= "air" and 20 + (4 - (old or 0)) % 4 or 0)
			end
		end
		for i, room in ipairs(ROOMS) do
			local cx, cz = room[1] * ROOM.d, room[2] * ROOM.d
			p:set(cx + room[1] * 4, 1 - ROOM.h, cz + room[2] * 4, "cold_brazier", 0, "brazier" .. i)
			-- la porte de la Fournaise ferme chaque couloir
			for v = -3, 3 do for y = 1, 6 do
				local x, z = room[1] * (floor(HALL.r) + 1) + room[2] * v, room[2] * (floor(HALL.r) + 1) + room[1] * v
				if p:get(x, -y, z) == "air" then p:set(x, -y, z, "furnace_door", 0, "door") end
			end end
		end
		-- la Fournaise : la seule salle allumée, ses fenêtres se voient de partout
		for _, b in pairs(p.blocks) do
			if b[2] < 0 and b[1] * b[1] + b[3] * b[3] <= (HALL.r + 0.5) ^ 2 and b[4] == "netheraddons:dark_window" then
				b[4], b[6] = "netheraddons:ember_glass", "furnace_window"
			end
			if b[2] < 0 and b[2] >= -HALL.h and b[1] * b[1] + b[3] * b[3] <= (HALL.r - 1) ^ 2 then b[6] = b[6] or "arena" end
		end
		for i, c in ipairs(MIRRORS) do
			local wrong = floor(site.seed / 2 ^ i) % 2 == 0
			p:set(c[1], 1 - HALL.h, c[2], wrong and "turning_mirror_a" or "turning_mirror_b", 0, "mirror")
		end
		p:set(0, 1 - HALL.h, 3, "blowpipe_stand", 0, "arena")
	end

	-- L'aiguille du reflet, prolongée jusqu'au cœur des dunes, et son cratère de verre
	local function balance(p, site)
		local tip = -(HALL.h + HALL.roof)
		for y = tip + 6, -site.depth - 2, -1 do
			local r = 1.1 + 0.4 * sin(y * 0.5)
			for x = -2, 2 do for z = -2, 2 do
				if x * x + z * z <= r * r + 0.3 then
					local s = (atan2(z, x) / (2 * pi) * 3 + 0.06 * y) % 1
					p:set(x, y, z, s < 0.4 and "quartz_rib" or "mirror_obsidian", 0, "rib5")
				end
			end end
		end
		for x = -7, 7 do for z = -7, 7 do
			local d = sqrt(x * x + z * z)
			if d > 1.6 and d < 7.4 then
				local lift = d > 5 and 2 or d > 3 and 1 or 0
				for y = -site.depth - 2, -site.depth + lift - 1 do
					p:set(x, y, z, p:dice(x, y, z) < 0.2 and "ember_crack" or "volcanic_glass")
				end
				if d > 5.2 and p:dice(x, 1, z) < 0.4 then
					for y = 1, floor(2 + 4 * p:dice(x, 2, z)) do p:set(x, -site.depth + lift - 1 + y, z, "volcanic_glass") end
				end
			end
		end end
	end

	-- La vague : un chemin en hélice, et sa crête qui se recourbe au-dessus
	local CREST = { { 2.6, 0 }, { 3.8, 1 }, { 5, 2.8 }, { 5.9, 5 }, { 6, 7.4 }, { 5.2, 9.4 }, { 3.7, 10.6 }, { 1.9,
		10.7 }, { 0.4, 9.8 },
		{ -0.5, 8.4 }, { -0.4, 7.2 } }
	local function wave(p, site)
		local span, step = site.wave, 0.011
		for i = 0, floor(span / step) do
			local turn = i * step
			local a, y = pi / 2 + turn, -turn * WAVE.fall
			local ca, sa = cos(a), sin(a)
			local ease = min(1, turn * 2.2) -- la crête naît doucement à l'arrivée, le chemin rejoint la dalle
			local center = WAVE.r - (1 - min(1, turn * 1.6)) * 3.2
			local fy = floor(y + 0.5)
			for u = -WAVE.width - 0.4, WAVE.width + 0.5, 0.5 do
				local x, z = floor((center + u) * ca + 0.5), floor((center + u) * sa + 0.5)
				if sqrt(x * x + z * z) > DISC + 0.4 then
					for h = 1, 4 do if not p:get(x, fy + h, z) then p:set(x, fy + h, z, "air") end end
					p:set(x, fy, z, abs(u) > WAVE.width - 0.3 and "quartz_rib" or "fulgurite", 0, abs(u) > WAVE.width - 0.3
						and "wave_rib" or nil)
					p:set(x, fy - 1, z, "volcanic_glass")
				end
			end
			-- la crête : nappe de verre, veines de braise, écume de quartz à la pointe, plus haute par houles
			local swell = ease * (0.78 + 0.27 * sin(turn * 4.1) + 0.12 * sin(turn * 11))
			for k = 2, #CREST do
				local q0, q1 = CREST[k - 1], CREST[k]
				for s = 0, 5 do
					local t = s / 6
					local u, h = q0[1] + (q1[1] - q0[1]) * t, (q0[2] + (q1[2] - q0[2]) * t) * swell
					local x, z, yy = floor((center + u) * ca + 0.5), floor((center + u) * sa + 0.5), floor(y + h + 0.5)
					if yy >= fy and (h > 0.4 or k == 2) then
						-- le courant monte en biais le long de la nappe : écume, verre violet, verre noir, un liseré de braise
						local flow = (h * 0.09 - turn * 1.9 + 0.22 * regions:noise(220, turn * 3, h / 6)) % 1
						local name = k >= #CREST - 1 and "quartz_rib" or flow < 0.13 and "quartz_rib" or flow < 0.55 and "violet_glass"
							or flow < 0.6 and "ember_crack" or flow < 0.9 and "fulgurite" or "violet_glass"
						if yy > fy + 3 or u > WAVE.width then p:set(x, yy, z, name) end
						if k == #CREST and s == 5 and p:dice(x, yy, z) < 0.4 then
							for d = 1, 1 + floor(3 * p:dice(z, yy, x)) do if yy - d > fy + 3 then p:set(x, yy - d, z, "night_quartz") end end
						end
					end
				end
			end
		end
		-- éclairs de verre : la vague tient au sol par des troncs de fulgurite, brisés comme la foudre
		for k = 1, floor(span / 0.8) do
			local turn = k * 0.8
			local a, top = pi / 2 + turn, floor(-turn * WAVE.fall) - 2
			local x, z, y = WAVE.r * cos(a), WAVE.r * sin(a), top
			while y > -site.depth - 6 and y > top - 50 do
				local nx, nz = x + 3.4 * (p:dice(k, y, 1) - 0.5) * 2, z + 3.4 * (p:dice(k, y, 2) - 0.5) * 2
				-- ramener vers l'aplomb
				nx, nz = nx + (WAVE.r * cos(a) - nx) * 0.35, nz + (WAVE.r * sin(a) - nz) * 0.35
				kit.craft.limb(p, { { x, y, z }, { nx, y - 5, nz } }, 1, 1, { bone = "volcanic_glass",
					marrow = "ember_crack" })
				x, z, y = nx, nz, y - 5
			end
		end
	end

	function M.build(p, site)
		wave(p, site)
		slab(p)
		court(p)
		for i, room in ipairs(ROOMS) do
			tower(p, room[1] * ROOM.d, room[2] * ROOM.d, ROOM.r, ROOM.h, i, { roof = ROOM.roof, sectors = 8 })
		end
		for i = 1, 4 do
			local a = pi / 4 + (i - 1) * pi / 2
			tower(p, floor(TURRET.d * cos(a) + 0.5), floor(TURRET.d * sin(a) + 0.5), TURRET.r, TURRET.h, 5 + i,
				{ roof = TURRET.roof, sectors = 6, bead = 1.4 })
		end
		tower(p, 0, 0, HALL.r, HALL.h, 5, { roof = HALL.roof, sectors = 12, bead = 2.4 })
		galleries(p)
		hall(p)
		rooms(p)
		turrets(p)
		rose_chamber(p)
		reflect(p)
		underside(p, site)
		balance(p, site)
		-- le coffre de la chambre : en haut seulement, le reflet n'en montre rien
		p:chest(-6, HALL.h + 1, 0, 1, { { "netheraddons:pure_obsidian", 6, 14 }, { "netheraddons:glass_rose", 3, 8 },
			{ "netheraddons:violet_glass", 8, 20 }, { "netheraddons:ember_glass", 8, 20 }, { "netheraddons:quartz_rib", 6, 16 },
			{ "netheraddons:ash_cloak", 1, 1, 0.5 }, { "default:diamond", 2, 4, 0.6 }, { "default:mese_crystal", 2, 6, 0.7 } })
	end

	-- En jeu --------------------------------------------------------------------------------------------------------
	function M.in_arena(site, pos, shell)
		local x, y, z = kit.unworld(site, pos)
		local r = sqrt(x * x + z * z)
		if shell then return r < 15.4 and y > -HALL.h - 1 and y < 0.6 end
		return r < 13 and y > -HALL.h - 0.6 and y < -0.4
	end
	local function chime(pos, pitch, gain)
		core.sound_play("netheraddons_glass_note", { pos = pos, gain = gain or 0.8, pitch = pitch, max_hear_distance = 40 },
			true)
	end
	local function room_center(i, y) return ROOMS[i][1] * ROOM.d, y, ROOMS[i][2] * ROOM.d end
	function M.is_passage_open(site, i)
		return core.get_node(kit.world(site, room_center(i, 0))).name ~= "netheraddons:rosette"
	end

	-- La rosace s'efface, une chaîne descend jusqu'au sol du dessous
	function M.open_passage(site, i)
		local cx, _, cz = room_center(i, 0)
		local cells, chain = {}, {}
		for x = -2, 2 do for z = -2, 2 do
			if x * x + z * z < 4 then cells[#cells + 1] = kit.world(site, cx + x, 0, cz + z) end
		end end
		for y = 1 - ROOM.h, 0 do chain[#chain + 1] = kit.world(site, cx, y, cz) end
		core.bulk_set_node(cells, { name = "air" })
		core.bulk_set_node(chain, { name = "netheraddons:glass_chain" })
		core.sound_play("netheraddons_glass_open", { pos = cells[1], gain = 1, max_hear_distance = 50 }, true)
		core.add_particlespawner({ amount = 60, time = 0.4, glow = 12, minpos = vector.offset(cells[5], -1.5, 0, -1.5),
			maxpos = vector.offset(cells[5], 1.5, 0.3, 1.5), minvel = { x = -1, y = -5, z = -1 }, maxvel = { x = 1, y = -1,
				z = 1 },
			minexptime = 0.6, maxexptime = 1.4, minsize = 1, maxsize = 3, texture = "netheraddons_shard.png" })
	end

	-- Toucher un meuble : est-ce lui, le détail qui diffère de son reflet ?
	function M.touch(site, pos, player)
		local x, y, z = kit.unworld(site, pos)
		for i, o in ipairs(M.oddities(site)) do
			if o.x == x and o.y == y and o.z == z then
				if M.is_passage_open(site, i) then return "open" end
				M.open_passage(site, i)
				return "found"
			end
		end
		if y > 0 and player then chime(pos, 0.7, 0.5) end
		return "same"
	end
	for name in pairs(SWAP) do
		core.override_item("netheraddons:" .. name, { on_rightclick = function(pos, _, player)
			local site = kit.site_at(pos, "palace")
			if site then M.touch(site, pos, player) end
		end })
	end

	-- Les braseros du dessous : chacun rallume sa salle ; le quatrième ouvre la Fournaise
	function M.lit_count(site)
		local count = 0
		for i, room in ipairs(ROOMS) do
			local x, _, z = room_center(i, 0)
			local pos = kit.world(site, x + room[1] * 4, 1 - ROOM.h, z + room[2] * 4)
			if core.get_node(pos).name == "netheraddons:lit_brazier" then count = count + 1 end
		end
		return count
	end
	function M.light(site, pos)
		core.set_node(pos, { name = "netheraddons:lit_brazier" })
		chime(pos, 1.2, 1)
		local px, _, pz = kit.unworld(site, pos)
		local all = M.lit_count(site) == 4
		kit.structures.repaint(site, function(c, here)
			if c.what == "low_window" and here == "netheraddons:dark_window" then
				local x, _, z = kit.unworld(site, c)
				if all or (x - px) ^ 2 + (z - pz) ^ 2 < 13 * 13 then return "netheraddons:ember_glass" end
			elseif all and c.what == "door" and here == "netheraddons:furnace_door" then
				return "air"
			end
		end)
		if all then
			core.sound_play("netheraddons_glass_open", { pos = kit.world(site, 0, -8, 0), gain = 1, pitch = 0.6,
				max_hear_distance = 70 }, true)
			for _, player in ipairs(core.get_connected_players()) do
				if vector.distance(player:get_pos(), kit.world(site, 0, 0, 0)) < 60 then
					core.chat_send_player(player:get_player_name(), kit.S("Tout le reflet s'est rallumé. La Fournaise est ouverte."))
				end
			end
		end
		return all
	end
	-- allumé, il répond encore : si le serveur s'est arrêté au milieu des travaux, un clic les termine
	for _, name in ipairs({ "cold_brazier", "lit_brazier" }) do
		core.override_item("netheraddons:" .. name, { on_rightclick = function(pos)
			local site = kit.site_at(pos, "palace")
			if site then M.light(site, pos) end
		end })
	end

	-- Les chaînes du palais ne se récoltent pas : ce sont ses escaliers
	function M.is_chain(site, pos)
		local x, y, z = kit.unworld(site, pos)
		if x == 0 and z == 0 then return y >= 2 and y <= HALL.h + 1 end
		for i = 1, 4 do
			local cx, _, cz = room_center(i, 0)
			if x == cx and z == cz then return y >= 1 - ROOM.h and y <= 0 end
		end
		return false
	end
	core.override_item("netheraddons:glass_chain", { can_dig = function(pos)
		local site = kit.site_at(pos, "palace")
		return not (site and M.is_chain(site, pos))
	end })

	-- À l'intérieur d'une tour, en haut comme en bas : la tempête reste dehors
	function M.is_inside(site, pos)
		local x, y, z = kit.unworld(site, pos)
		y = abs(y)
		if x * x + z * z < HALL.r ^ 2 then return y < HALL.h + 8 end
		for _, room in ipairs(ROOMS) do
			if (x - room[1] * ROOM.d) ^ 2 + (z - room[2] * ROOM.d) ^ 2 < ROOM.r ^ 2 then return y < ROOM.h + 4 end
		end
		return false
	end

	-- Le secret : se tenir au centre du miroir pendant une tempête. Une chaîne descend de la voûte.
	function M.is_chamber_open(site) return core.get_node(kit.world(site, 0, HALL.h,
		0)).name == "netheraddons:glass_chain" end
	function M.open_chamber(site)
		local hole, chain = {}, {}
		for x = -1, 1 do for z = -1, 1 do hole[#hole + 1] = kit.world(site, x, HALL.h, z) end end
		for y = 2, HALL.h + 1 do chain[#chain + 1] = kit.world(site, 0, y, 0) end
		core.bulk_set_node(hole, { name = "air" })
		core.bulk_set_node(chain, { name = "netheraddons:glass_chain" })
		core.sound_play("netheraddons_glass_open", { pos = chain[8], gain = 1, pitch = 1.3, max_hear_distance = 40 }, true)
		if netheraddons.on_discovery then netheraddons.on_discovery("rose_chamber", chain[1]) end
	end
	function M.live(players)
		netheraddons.storms.register_shelter(function(pos)
			local site = kit.site_at(pos, "palace")
			return site and M.is_inside(site, pos)
		end)
		players.register_watcher(function(_, state)
			if state.biome ~= "obsidian" or state.count % 4 ~= 0 or not netheraddons.storms.is_raging() then return end
			local site = kit.site_at(state.pos, "palace")
			if not site then return end
			local x, y, z = kit.unworld(site, state.pos)
			if x * x + z * z < 5 and y >= 1 and y < 3 and not M.is_chamber_open(site) then M.open_chamber(site) end
		end)
	end

	-- Après la victoire : la dalle se fend en étoile, puis une braise monte de flèche en flèche
	function M.crack(x, z)
		local r, a = sqrt(x * x + z * z), atan2(z, x)
		local ray = a / (2 * pi) * 9 % 1
		local off = min(ray, 1 - ray) * 2 * pi / 9 * r + 0.8 * sin(r * 0.9 + floor(a * 9 / (2 * pi) + 0.5) * 2)
		return r > 1 and abs(off) < 0.75
	end
	function M.ignite(site)
		kit.structures.repaint(site, function(c, here)
			if c.what ~= "slab" or here ~= "netheraddons:night_glass" then return nil end
			local x, _, z = kit.unworld(site, c)
			return M.crack(x, z) and "netheraddons:ember_crack" or nil
		end)
		for step, i in ipairs({ 5, 1, 6, 2, 7, 3, 8, 4, 9 }) do
			core.after(1 + step * 1.6, function()
				kit.structures.repaint(site, function(c, here)
					local w = c.what
					if not w then return nil end
					if (w == "rib" .. i or w == "low_rib" .. i) and here == "netheraddons:quartz_rib"
						or (w == "tip" .. i or w == "low_tip" .. i) and here == "netheraddons:spire_tip" then
						return "netheraddons:ember_rib"
					end
				end)
				local a = i <= 4 and 0 or 1
				chime(kit.world(site, 0, 20 * (1 - a), 0), 0.6 + step * 0.12, 1)
			end)
		end
	end
	-- Renaissance : tout ce que l'énigme et la victoire ont changé revient
	local CHANGED = { ["netheraddons:ember_crack"] = true, ["netheraddons:ember_rib"] = true,
		["netheraddons:lit_brazier"] = true,
		["netheraddons:glass_chain"] = true, air = true, ["netheraddons:ember_glass"] = true,
			["netheraddons:molten_glass"] = true }
	local function unchain(pos)
		if core.get_node(pos).name == "netheraddons:glass_chain" then core.set_node(pos, { name = "air" }) end
	end
	function M.restore(site, done)
		kit.structures.repaint(site, function(c, here)
			local w = c.what
			if not w or here == c[6] or not CHANGED[here] then return nil end
			if w == "slab" or w == "door" or w == "low_window" or w:find("^rosette") or w:find("^brazier") or w:find("rib%d$")
				or w:find("tip%d$") or w:find("^low_lustre") then
				return c[6]
			end
		end, function()
			for i = 1, 4 do -- les chaînes des passages
				local cx, _, cz = room_center(i, 0)
				for y = 1 - ROOM.h, -1 do unchain(kit.world(site, cx, y, cz)) end
			end
			for y = 2, HALL.h + 1 do unchain(kit.world(site, 0, y, 0)) end
			if done then done() end
		end)
	end

	local BIG = { wide = 200, tall = 124, down = 66 }
	local function view(eye, target, zoom, wide)
		return { eye = eye, target = target, zoom = zoom, wide = wide and BIG.wide, tall = BIG.tall, down = BIG.down }
	end
	M.views = {
		outside = { orbit = { 0, 6, 0 }, from = { 0.5, 1 }, reach = { 82, 90, 96 }, up = { -16, -6, 4 }, zoom = 0.95,
			wide = BIG.wide, tall = BIG.tall, down = BIG.down },
		under = { orbit = { 0, -6, 0 }, from = { -1, 0.6 }, reach = { 64, 72, 80 }, up = { -36, -30, -24 }, zoom = 1.05,
			wide = BIG.wide, tall = BIG.tall, down = BIG.down },
		court = view({ 2.5, 3, 35.5 }, { 0, 15, 0 }, 1.35), wave = view({ -31.7, -2.8, 25.1 }, { -40.8, -3.4, 3 }, 1.35),
		inside = view({ 0, 7.5, 11 }, { 0, 1, -4 }, 1.25), banquet = view({ -20.6, 4.4, 4 }, { -28, -0.8, -2.5 }, 1.3),
		below = view({ 4.6, -9.6, 27.5 }, { -5, -4.5, 23 }, 1.4), furnace = view({ 9, -12.5, 6 }, { -4, -12.6, -4 }, 1.3),
	}
	return M
end
