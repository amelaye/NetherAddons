-- L'HORLOGE ZÉRO. Une usine bâtie autour d'un ciel mécanique. Le cadran mesure quarante blocs, ses aiguilles tournent
-- vraiment, et l'on entre par le chiffre VI. Derrière : une coupole d'émail où six planètes de laiton tournent autour
-- d'un soleil de cuivre, et quatre pavillons reliés par un anneau de verre.
--
-- Toutes les quatre-vingt-dix secondes, l'heure change et les portes avec elle. Remonter les trois ressorts en même
-- temps arrête l'horloge sur midi : le ciel s'allume, le sol s'ouvre, et le contremaître monte.
--
-- Repère local : y = 0 est le sol, +z le cadran. On regarde le cadran depuis +z : la droite du visiteur est -x.
-- Rien n'est écrit sur la carte. L'heure se lit dans le temps du serveur, midi dans le bloc du soleil, un ressort
-- remonté dans son bloc. Ce qui doit bouger est rattrapé chaque seconde par `tend` (src/structures/upkeep.lua).

local floor, ceil, abs, min, max, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.sqrt
local cos, sin, pi, atan2 = math.cos, math.sin, math.pi, math.atan2
local HALL = { r = 17, y = 3 } -- coupole : rayon intérieur, hauteur du centre
local IRIS, PIT = 4.6, 12
local SUN = { y = 13, r = 2.4 }
local WING = { d = 31, r = 8, h = 11 }
local DIAL = { y = 21, z = 42, r = 20 }
local GATE = 21 -- distance des portes rayonnantes
local HOUR, WARN = 90, 10
-- Pavillons, dans l'ordre de l'anneau : +z, -x, -z, +x. La porte rayonnante i mène au pavillon i ; la porte d'anneau
-- 4 + i relie i au suivant.
local WINGS = { { 0, 1, "quay", "VI" }, { -1, 0, "archives", "III" }, { 0, -1, "clocks", "XII" },
	{ 1, 0, "foundry", "IX" } }
-- Aux heures paires, VI et XII touchent le centre ; aux heures impaires, III et IX. L'anneau relie toujours les deux
-- autres : aucun pavillon n'est jamais isolé.
local OPEN = { [0] = { true, false, true, false, false, true, false, true }, { false, true, false, true, true, false,
	true, false } }
-- Planètes : hauteur, vitesse en tours par minute (rayons dans tools/make_models.py)
local PLANETS = { { 13, 3.2 }, { 11.6, 2.3 }, { 14.6, -1.7 }, { 10, 1.4 }, { 11.2, -0.9 }, { 8.6, 0.65 } }
local GEARS = { { 0, DIAL.y, 36, 2, 1 }, { 0, DIAL.y, 28, 2, 1 }, { 0, DIAL.y, 20, 2, 1 }, { 25, 9, 40, 2.9, -1 },
	{ -25, 9, 40, 2.9, -1 } }
-- Ouvriers : place, direction du regard
local POSTS = { { 4, 1, 34, 0, 1 }, { 2, 1, -28, -1, -1 }, { 27, 1, -2, 0, -1 }, { 29, 1, 5, -1, 0 } }
local GLYPH = { I = { "1", "1", "1", "1", "1" }, V = { "101", "101", "101", "101", "010" },
	X = { "101", "101", "010", "101", "101" } }
local ROMAN = { "I", "II", "III", "IIII", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII" }

-- Un chiffre romain : fn(colonne centrée, ligne depuis le bas), de gauche à droite pour qui le lit
local function write_roman(text, fn)
	local width = -1
	for c in text:gmatch(".") do width = width + #GLYPH[c][1] + 1 end
	local at = -floor(width / 2)
	for c in text:gmatch(".") do
		for row, line in ipairs(GLYPH[c]) do for k = 1, #line do
			if line:sub(k, k) == "1" then fn(at + k - 1, 5 - row) end
		end end
		at = at + #GLYPH[c][1] + 1
	end
end

return function(kit)
	local S, cave, regions = kit.S, kit.cave, kit.regions
	local M = { biome = "mechanical", big = true, chance = 0.9, half = 52, apart = 112, tries = 3000, load = 80,
		HALL = HALL, IRIS = IRIS, PIT = PIT, WINGS = WINGS, OPEN = OPEN, HOUR = HOUR, SUN = SUN, POSTS = POSTS,
		skin = "netheraddons:slag_rock", fill = "netheraddons:slag_rock" }

	-- Place ---------------------------------------------------------------------------------------------------------
	function M.fit(x, top, z, rnd)
		if not cave.is_air(x, top, z) then return nil end
		local ground = cave.floor_below(x, top, z, 70)
		if not ground or not cave.is_air(x, ground + 34, z) or not cave.is_air(x, ground + 16, z) then return nil end
		local probe = { x = x, y = ground, z = z, turn = floor(rnd(4) * 4) }
		local heights, walls = {}, 0
		for i = 0, 11 do
			local reach, a = i % 2 == 0 and 22 or 40, i * pi / 6
			local p = kit.world(probe, floor(reach * cos(a)), 0, floor(reach * sin(a)))
			if cave.is_air(p.x, ground + 14, p.z) then
				local h = cave.floor_below(p.x, ground + 14, p.z, 34)
				if not h then return nil end
				heights[#heights + 1] = h
			else
				walls = walls + 1
				if walls > 5 then return nil end -- le bâtiment s'encastre volontiers dans une paroi
			end
		end
		table.sort(heights)
		local y = heights[ceil(#heights * 0.65)] + 2
		if heights[#heights] - y > 13 or y - heights[1] > 17 then return nil end
		kit.pause()
		probe.y = y
		-- le cadran et la lanterne dans le vide, l'allée dégagée
		for _, c in ipairs({ { 0, 36, 43 }, { 0, 20, 50 }, { 0, 30, 0 } }) do
			local p = kit.world(probe, c[1], c[2], c[3])
			if not cave.is_air(p.x, p.y, p.z) then return nil end
		end
		kit.pause()
		for lx = -45, 45, 15 do for lz = -45, 45, 15 do
			if lx * lx + lz * lz < 52 * 52 then
				local p = kit.world(probe, lx, 0, lz)
				local deep = lx * lx + lz * lz < 100 and PIT + 3 or 4
				-- jusqu'au plus haut de ce que `hollow` dégage
				local high = lz > 30 and 45 or 16 + floor(26 * sqrt(max(0, 1 - (lx * lx + lz * lz) / 2601)))
				if not cave.is_clear_of_mantle(p.x, y - deep, p.z) or not cave.is_clear_of_mantle(p.x, y + high, p.z) then
					return nil
				end
			end
		end end
		probe.minp = { x = x - 54, y = y - 18, z = z - 54 }
		probe.maxp = { x = x + 54, y = y + 48, z = z + 54 }
		if regions:stage_at(x, probe.maxp.y, z) ~= regions:stage_at(x, probe.minp.y, z) then return nil end
		return probe
	end

	-- La salle : un ovale dégagé, relevé en avant pour le cadran
	local lx, lz, lkey, lr, la, lb -- dernière colonne : hollow et mound demandent la même
	local spot = { x = 0, y = 0, z = 0 } -- une seule table pour toutes les colonnes
	local function column(site, x, z)
		if x == lx and z == lz and site.key == lkey then return lr, la, lb end
		spot.x, spot.z = x, z
		local a, _, b = kit.unworld(site, spot)
		lx, lz, lkey = x, z, site.key
		lr, la, lb = sqrt(a * a + b * b) + 2.5 * regions:noise(233, x / 11, z / 11), a, b
		return lr, la, lb
	end
	function M.hollow(site, x, z)
		local r, a, b = column(site, x, z)
		if r > 53 then return nil end
		if r > 50 then return site.y - 3, site.y + 22, true, 3 end
		local up = 14 + 26 * sqrt(max(0, 1 - (r / 51) ^ 2))
		if b > 33 and abs(a) < 27 then up = max(up, 45 - 0.35 * max(0, abs(a) - 16)) end
		return site.y + max(1, floor((r - 44) * 1.3)), site.y + floor(up), false, r > 38 and 8 or 4
	end
	function M.mound(site, x, z)
		local r = column(site, x, z)
		if r > 53 then return nil end
		return site.y - 1 - (r < 45 and 0 or 2 * floor((r - 45) * 0.7)), r % 7 < 1.6 and "netheraddons:oil_gravel"
			or "netheraddons:cog_gravel"
	end

	-- Coupole -------------------------------------------------------------------------------------------------------
	local function hall(p)
		local R, cy = HALL.r, HALL.y
		p:draw(-20, 1, -20, 20, cy + 20, 20, function(x, y, z)
			local r = sqrt(x * x + z * z)
			local d = y > cy and sqrt(r * r + (y - cy) ^ 2) or r
			if d > R + 2.1 then return end
			local a = atan2(z, x) / (2 * pi)
			local rib = min(a * 12 % 1, 1 - a * 12 % 1) * r * 2 * pi / 12
			if d < R then return "air" end
			if r < 3.2 and y > cy then return "air" end -- l'oculus, sous la lanterne
			if d < R + 1 then
				if y <= 4 then return rib < 0.9 and "brass_trim" or y == 4 and "brass_plate" or y == 2 and "copper_scales"
					or "iron_frame" end
				if rib < 0.8 then return "brass_trim" end
				-- la voie lactée : une bande penchée, plus dense en étoiles
				local band = abs(x * 0.55 + (y - cy) * 0.35 - z * 0.5) / R
				local dice = p:dice(x, y, z)
				if dice < (band < 0.16 and 0.17 or 0.03) then
					return dice * 97 % 1 < 0.3 and "star_lit" or "star_dim", 0, "star"
				end
				return "night_enamel"
			end
			return rib < 0.75 and "brass_plate" or (y - cy) % 6 == 0 and y > cy + 3 and "brass_trim" or "copper_scales"
		end)
		-- lanterne, et la flèche qui la coiffe
		p:draw(-6, cy + 17, -6, 6, cy + 32, 6, function(x, y, z)
			local r, h = sqrt(x * x + z * z), y - cy - 17
			local a = atan2(z, x) / (2 * pi) * 8 % 1
			if h < 8 then
				if r < 3.4 then return "air" end
				if r < 4.6 then return (h == 0 or h == 7) and "brass_trim" or min(a, 1 - a) < 0.14 and "brass_plate" or h > 1
					and "opal_glass" or "copper_scales" end
				return
			end
			local cap = max(0.5, 5.4 * (1 - (h - 8) / 8) ^ 1.6)
			if r <= cap then return h > 12 and "brass_trim" or r > cap - 1.2 and min(a, 1 - a) < 0.14 and "brass_trim"
				or "copper_scales" end
		end)
		-- l'axe, le soleil
		for y = PLANETS[6][1] - 1, cy + 25 do p:set(0, floor(y), 0, "brass_trim") end
		for x = -3, 3 do for y = -3, 3 do for z = -3, 3 do
			local d = sqrt(x * x + y * y + z * z)
			if d <= SUN.r + 0.1 then p:set(x, SUN.y + y, z, "sun_core", 0, "sun") end
		end end end
		-- le nom de chaque pavillon, en étoiles, au-dessus de sa porte
		for _, w in ipairs(WINGS) do
			write_roman(w[4], function(c, row)
				local y = 8 + row
				for r = 10, R + 1 do
					-- du centre, on lit de gauche à droite
					local x, z = w[1] * r - w[2] * -c, w[2] * r - w[1] * c
					if p:get(x, y, z) and p:get(x, y, z) ~= "air" then p:set(x, y, z, "star_lit", 0, "numeral") break end
				end
			end)
		end
	end

	local function floors(p)
		p:draw(-18, 0, -18, 18, 0, 18, function(x, _, z)
			local r = sqrt(x * x + z * z)
			if r > 17.9 then return end
			if r <= IRIS then return "iris_leaf", 0, "iris" end
			if r <= IRIS + 1.1 then return "brass_trim" end
			local a = atan2(z, x) / (2 * pi)
			local hour = min(a * 12 % 1, 1 - a * 12 % 1) * r * 2 * pi / 12
			local main = min(a * 4 % 1, 1 - a * 4 % 1) * r * 2 * pi / 4
			if r > 11.4 and r < 14.2 and (hour < 0.75 or main < 1.7) then return "hour_plate" end
			if r > 15 and r < 15.9 then return a * 60 % 1 < 0.5 and "brass_plate" or "clock_floor" end
			if abs(r - 10.4) < 0.5 then return "brass_plate" end
			return "clock_floor"
		end)
		for k = 0, 7 do
			local a = k * pi / 4
			local cx, cz = floor(8 * cos(a) + 0.5), floor(8 * sin(a) + 0.5)
			for x = -1, 1 do for z = -1, 1 do p:set(cx + x, 0, cz + z, k % 2 == 1 and "blue_plate" or "red_plate") end end
		end
		p:draw(-18, -2, -18, 18, -1, 18, function(x, _, z)
			local r = sqrt(x * x + z * z)
			if r < 17.9 and r > 5.6 then return "iron_frame" end
		end)
		-- la fosse, et son berceau
		p:draw(-7, -PIT - 2, -7, 7, -1, 7, function(x, y, z)
			local r = sqrt(x * x + z * z)
			if r > 6.7 then return end
			if y <= -PIT then return r < IRIS and "cradle" or "iron_frame" end
			if r <= IRIS then return "air" end
			return y % 4 == 0 and "brass_trim" or (y % 4 == 2 and (x == 0 or z == 0)) and "amber_lamp" or "iron_frame"
		end)
		for y = 1 - PIT, -1 do p:set(4, y, 0, "brass_ladder", 2) end
	end

	-- Tubes de verre : section commune aux rayons et à l'anneau. u : écart à l'axe, y ; along : position le long
	local function tube(p, x, y, z, u, along, tag)
		local d = sqrt(u * u + (y - 2.2) ^ 2)
		if d > 3.4 and not (y == 0 and abs(u) < 3) then return end
		local here = p:get(x, y, z)
		if y >= 1 and d <= 2.5 then
			if here ~= "air" and tag then p:set(x, y, z, "service_door", 0, tag)
			elseif here ~= "service_door" then p:set(x, y, z, "air") end
		elseif not here then
			local hoop = floor(along) % 4 == 0 or tag
			p:set(x, y, z, y == 0 and (abs(u) < 1 and "hour_plate" or "clock_floor") or y < 0 and "iron_frame" or hoop
				and "brass_trim" or "tube_glass")
		end
	end
	local function ring(p)
		for x = -36, 36 do for z = -36, 36 do
			local r = sqrt(x * x + z * z)
			local u = r - WING.d
			if abs(u) < 3.6 then
				local a = (atan2(z, x) / (pi / 2)) % 1 -- 0 à 1 d'un pavillon à l'autre
				local along = (a - 0.5) * WING.d * pi / 2
				if abs(along) < 18.5 then
					local tag
					if abs(along) <= 0.95 then
						-- -x et +z : entre VI et III ; -x et -z : III et XII ; +x et -z : XII et IX ; +x et +z : IX et VI
						tag = "gate" .. (x < 0 and (z > 0 and 5 or 6) or (z < 0 and 7 or 8))
					end
					for y = -1, 6 do
						-- la porte d'abord : l'air du tube ne doit pas l'effacer
						local d = sqrt(u * u + (y - 2.2) ^ 2)
						if tag and y >= 1 and d <= 2.5 then p:set(x, y, z, "service_door", 0, tag) else tube(p, x, y, z, u, along) end
					end
				end
			end
		end end
		-- pieds du tube
		for k = 0, 23 do
			local a = k * pi / 12
			local x, z = floor(WING.d * cos(a) + 0.5), floor(WING.d * sin(a) + 0.5)
			for y = -6, -1 do if not p:get(x, y, z) then p:set(x, y, z, y == -1 and "brass_trim" or "iron_frame") end end
		end
	end
	local function spokes(p)
		for i, w in ipairs(WINGS) do
			for along = HALL.r - 1, WING.d - WING.r + 1 do for u = -3, 3 do for y = -1, 6 do
				local x, z = w[1] * along + w[2] * u, w[2] * along + w[1] * u
				local d = sqrt(u * u + (y - 2.2) ^ 2)
				if y >= 1 and d <= 2.5 then
					p:set(x, y, z, along == GATE and "service_door" or "air", 0, along == GATE and "gate" .. i or nil)
				elseif d <= 3.4 and along < HALL.r + 2.1 and y >= 1 then
					p:set(x, y, z, "brass_trim") -- l'encadrement, dans le mur de la coupole
				else
					tube(p, x, y, z, u, along == GATE and 0 or along)
				end
			end end end
		end
	end

	-- Pavillons -----------------------------------------------------------------------------------------------------
	-- Corps commun : un tambour à pilastres et hautes fenêtres. roof(r, h) dessine la toiture.
	local function drum(p, cx, cz, roof)
		local R, H = WING.r, WING.h
		p:draw(-10, -5, -10, 10, H, 10, function(x, y, z)
			local r, a = sqrt(x * x + z * z), atan2(z, x) / (2 * pi) * 8 + 0.5
			if r > R + 1.3 then return end
			local side = min(a % 1, 1 - a % 1) * r * 2 * pi / 8
			local pilaster = side < 0.9
			local here
			if y < 0 then here = r < R + 0.5 and "iron_frame"
			elseif y == 0 then
				here = r < R - 1 and ((x + z) % 4 == 0 and "brass_plate" or "clock_floor") or r < R + 0.5 and "iron_frame"
			elseif r < R - 0.9 then here = "air"
			elseif r < R + 0.4 then
				local arch = y > 3 and y < H - 1 - max(0, 2.2 - side) * 0.8
				here = pilaster and "brass_trim" or y == H and "brass_plate" or arch and side > 1.5 and "opal_glass"
					or y < 3 and "iron_frame" or "copper_scales"
			elseif pilaster and y < H then here = "brass_plate"
			elseif y == H then here = "brass_trim" end
			if here then p:set(cx + x, y, cz + z, here) end
		end)
		for h = 1, 26 do for x = -10, 10 do for z = -10, 10 do
			local r = sqrt(x * x + z * z)
			local name = roof(r, h, x, z)
			if name then p:set(cx + x, H + h, cz + z, name) end
		end end end
	end
	local function bulb(top, tall)
		return function(r, h)
			if h > tall then return h <= tall + 4 and r < 0.8 and "brass_trim" or nil end
			local edge = top * sqrt(max(0, 1 - (h / (tall + 0.5)) ^ 2))
			if r <= edge then return r > edge - 1.3 and (h % 4 == 0 and "brass_trim" or "copper_scales") or "air" end
		end
	end

	-- Un ressort-moteur contre le mur du fond : trois blocs de large, le cœur au milieu
	function M.spring_pos(i)
		local w = WINGS[i]
		return w[1] * (WING.d + 6), 2, w[2] * (WING.d + 6)
	end
	local FACING = { 0, 3, 2, 1 } -- facedir qui regarde le centre, par pavillon
	local function mainspring(p, i)
		local w, f = WINGS[i], FACING[i]
		local d = WING.d + 6
		local function at(u, y, back, name, p2, what)
			p:set(w[1] * (d + back) + w[2] * u, y, w[2] * (d + back) + w[1] * u, name, p2, what)
		end
		for u = -2, 2 do for y = 1, 5 do
			at(u, y, 1, (abs(u) == 2 or y == 5) and "brass_trim" or "iron_frame")
			if abs(u) == 2 then at(u, y, 0, y == 5 and "amber_lamp" or "brass_plate") end
		end end
		for u = -1, 1 do at(u, 1, 0, "iron_frame") at(u, 5, 0, "brass_trim") end
		at(0, 2, 0, "mainspring", f, "spring")
		at(-1, 2, 0, "cog_wheel", f) at(1, 2, 0, "cog_wheel", f)
		at(-1, 3, 0, "brass_gauge", f) at(0, 3, 0, "cog_wheel", f) at(1, 3, 0, "brass_gauge", f)
	end

	-- VI, le quai : une voie, un wagonnet encore chargé, et l'échelle de la galerie
	local function quay(p)
		local cz = WING.d
		drum(p, 0, cz, bulb(8.6, 4))
		for x = -5, -3 do for z = cz + 3, cz + 5 do
			p:set(x, 1, z, x == -4 and "iron_track" or "catwalk")
			local edge = x ~= -4 or z ~= cz + 4
			for y = 2, 3 do p:set(x, y, z, edge and (y == 3 and "brass_plate" or "rusted_plate") or "scrap_block") end
		end end
		p:chest(-4, 4, cz + 4, 1, { { "netheraddons:ancient_alloy", 4, 10 }, { "netheraddons:rivets", 4, 12 },
			{ "netheraddons:ancient_component", 1, 2, 0.6 }, { "default:steel_ingot", 3, 9 }, { "default:apple", 2, 6 },
			{ "netheraddons:brass_ladder", 6, 14 }, { "default:mese_crystal", 1, 3, 0.4 } })
		for _, c in ipairs({ { 5, -4 }, { 4, -4 }, { 4, -5 } }) do
			for y = 1, 1 + floor(2.4 * p:dice(c[1], 1, c[2])) do
				p:set(c[1], y, cz + c[2], y % 2 == 1 and "scrap_block" or "rusted_plate")
			end
		end
		p:set(4, 1, cz + 5, "work_bench", 0)
		p:set(4, 2, cz + 5, "desk_lamp")
	end

	-- III, les archives : un puits de tiroirs, rangés par matricule en tournant depuis la porte
	local COLUMNS, ROWS = 26, 8
	local function drawer_cell(col)
		-- la colonne 0 est tout de suite à gauche de la porte, puis on tourne
		local a = (col + 2.2) / (COLUMNS + 3.4) * 2 * pi
		return floor(-WING.d + 6.4 * cos(a) + 0.5), floor(6.4 * sin(a) + 0.5), a
	end
	-- Numéro du tiroir à cet endroit, ou nil. Dix cartes par tiroir.
	function M.drawer_number(x, y, z)
		if y < 1 or y > ROWS then return nil end
		for col = 0, COLUMNS - 1 do
			local cx, cz = drawer_cell(col)
			if cx == x and cz == z then return col * ROWS + y - 1 end
		end
	end
	local function archives(p)
		local cx = -WING.d
		drum(p, cx, 0, function(r, h)
			-- un dôme, puis une lunette braquée vers un ciel qui n'existe pas
			return bulb(8.6, 8)(r, h)
		end)
		for col = 0, COLUMNS - 1 do
			local x, z, a = drawer_cell(col)
			local c, s = cos(a), sin(a)
			local f = abs(c) > abs(s) and (c > 0 and 1 or 3) or (s > 0 and 0 or 2)
			local spring = abs(z) <= 2 and x < cx
			if not spring then for y = 1, ROWS do p:set(x, y, z, "card_drawer", f, "drawer") end end
		end
		for y = 1, 14 do
			p:set(cx, y, 0, y == 14 and "brass_trim" or "spring_steel")
			-- un colimaçon de passerelles autour du poteau
			for k = 0, 1 do
				local a = y * 0.75 + k * 0.38
				for r = 1, 3.4, 0.6 do
					local x, z = floor(cx + r * cos(a) + 0.5), floor(r * sin(a) + 0.5)
					if y < 9 and (x ~= cx or z ~= 0) then p:set(x, y, z, k == 0 and "catwalk" or "air") end
				end
			end
		end
		p:set(cx + 3, 1, 4, "work_bench", 0)
		p:set(cx + 3, 2, 4, "desk_lamp")
		p:set(cx + 2, 1, 4, "work_stool")
		p:set(cx + 4, 1, 4, "punch_cards")
		p:set(cx - 3, 1, -4, "punch_cards")
		p:set(cx - 3, 2, -4, "punch_cards")
		p:set(cx - 2, 1, -4, "punch_cards")
		mainspring(p, 2)
	end

	-- XII, les pointeuses : des vestiaires alignés, une horloge sur pied, et au-dessus, derrière une armoire, le bureau
	local function clocks(p)
		local cz = -WING.d
		drum(p, 0, cz, function(r, h, x, z)
			-- un beffroi : l'étage du bureau, les baies de la cloche, une flèche
			if h <= 7 then
				if r <= 6.9 then
					if h == 7 then return "brass_plate" end
					if r < 5.8 then return "air" end
					local a = atan2(z, x) / (2 * pi) * 8 % 1
					return min(a, 1 - a) < 0.12 and "brass_trim" or h > 2 and h < 6 and "opal_glass" or "copper_scales"
				end
				return h == 1 and r <= 8.6 and "copper_scales" or nil
			elseif h <= 13 then
				if h == 13 then return r <= 6 and "brass_trim" or nil end
				local corner = abs(x) == 4 and abs(z) == 4 or abs(x) == 4 and abs(z) == 3 or abs(x) == 3 and abs(z) == 4
				return corner and "brass_plate" or nil
			end
			local edge = max(0.4, 5.6 * (1 - (h - 13) / 11) ^ 1.4)
			return h < 25 and r <= edge and (h > 20 and "brass_trim" or "copper_scales") or nil
		end)
		-- la cloche
		for y = 0, 4 do
			local R = ({ 2.6, 2.3, 1.9, 1.6, 1 })[y + 1]
			for x = -3, 3 do for z = -3, 3 do
				local r = sqrt(x * x + z * z)
				if r <= R and (r > R - 1.1 or y == 4) then p:set(x, WING.h + 8 + y, cz + z, "brass_trim") end
			end end
		end
		-- vestiaires dans les angles : les portes restent libres
		for _, side in ipairs({ -1, 1 }) do for x = 3, 5 do for y = 1, 2 do
			p:set(side * x, y, cz - 4, "locker", 2, "locker")
			p:set(side * x, y, cz + 4, "locker", 0, "locker")
		end end end
		p:set(-1, 1, cz, "work_stool")
		p:set(1, 1, cz, "work_stool")
		p:set(0, 1, cz, "brass_plate")
		p:set(0, 2, cz, "punch_clock", 2, "punch")
		p:set(0, 3, cz, "brass_trim")
		p:set(0, 4, cz, "amber_lamp")
		mainspring(p, 3)
		-- l'armoire du milieu, au fond à gauche, cache une échelle : une carte la fait glisser
		local top = WING.h + 1
		M.office(p, cz, top)
		for y = 1, top do
			p:set(-4, y, cz - 5, "iron_frame")
			if y > 2 then
				p:set(-4, y, cz - 4, "brass_ladder", 5)
				if y < WING.h then for _, c in ipairs({ { -5, -4 }, { -3, -4 }, { -4, -3 } }) do
					p:set(c[1], y, cz + c[2], y % 4 == 3 and "brass_trim" or "iron_frame")
				end end
			else
				p:set(-4, y, cz - 4, "locker", 2, "secret")
			end
		end
	end

	-- Le bureau du directeur, resté comme au dernier jour. y : son plancher
	function M.office(p, cz, y)
		for x = -6, 6 do for z = -6, 6 do
			if x * x + z * z < 34 then
				p:set(x, y - 1, cz + z, "iron_frame")
				p:set(x, y, cz + z, "old_wood")
			end
		end end
		for x = -1, 1 do p:set(x, y + 1, cz - 2, "desk", 0) end
		p:set(1, y + 2, cz - 2, "desk_lamp")
		p:set(-1, y + 2, cz - 2, "cold_cup")
		p:set(0, y + 2, cz - 2, "signed_order", 0, "order")
		p:set(0, y + 1, cz - 4, "work_stool")
		p:set(4, y + 2, cz + 3, "coat_hook", 0)
		p:set(4, y + 1, cz - 2, "punch_cards")
		p:set(4, y + 2, cz - 2, "punch_cards")
		p:set(4, y + 1, cz - 1, "punch_cards")
		p:set(0, y + 6, cz, "amber_lamp")
		p:chest(3, y + 1, cz + 3, 0, { { "netheraddons:ancient_component", 2, 4 }, { "netheraddons:ancient_alloy", 6, 14 },
			{ "default:gold_ingot", 4, 9 }, { "netheraddons:opal_glass", 6, 16 }, { "netheraddons:star_lit", 4, 10 },
			{ "netheraddons:spring_shears", 1, 1, 0.5 }, { "default:diamond", 2, 4, 0.6 }, { "default:mese_crystal", 2, 6,
				0.7 } })
	end

	-- IX, la fonderie : un creuset penché, une coulée qui ne s'arrête pas, une presse
	local function foundry(p)
		local cx = WING.d
		drum(p, cx, 0, function(r, h, x, z)
			for _, c in ipairs({ { 4, 3, 20 }, { 3, -4, 15 } }) do
				local d = sqrt((x - c[1]) ^ 2 + (z - c[2]) ^ 2)
				if d < 2.6 and h <= c[3] and (h > 5 or d > 1.4) then
					return d < 1.4 and "air" or h % 6 == 0 and "brass_trim" or h > c[3] - 2 and "iron_frame" or "rusted_plate"
				end
			end
			return bulb(8.6, 6)(r, h)
		end)
		-- creuset, pendu à ses chaînes
		for x = -3, 3 do for y = 0, 4 do for z = -3, 3 do
			local r, R = sqrt(x * x + z * z), 1.6 + y * 0.45
			if r <= R then
				p:set(cx + 1 + x, 6 + y, 3 + z, y == 0 and "iron_frame" or r > R - 1 and (y == 4 and "brass_trim" or "iron_frame")
					or y < 4 and "molten_brass" or "air")
			end
		end end end
		for y = 11, 15 do for _, x in ipairs({ -2, 4 }) do p:set(cx + x, y, 3, "chain_link") end end
		-- la coulée, et la rigole qui l'emporte sous un verre
		for y = 1, 9 do p:set(cx - 3, y, 3, "molten_brass") end
		p:set(cx - 2, 9, 3, "molten_brass")
		for x = -3, 5 do
			p:set(cx + x, -1, 3, "molten_brass")
			p:set(cx + x, 0, 3, x == -3 and "molten_brass" or "tube_glass")
		end
		for x = -4, -2 do for z = 2, 4 do if x ~= -3 or z ~= 3 then
			p:set(cx + x, 1, z, (x == -3 or z == 3) and "brass_plate" or "iron_frame")
		end end end
		-- la presse
		for y = 1, 6 do for _, x in ipairs({ -5, -3 }) do p:set(cx + x, y, -4, "brass_plate") end end
		for x = -5, -3 do p:set(cx + x, 7, -4, "iron_frame") end
		p:set(cx - 4, 1, -4, "iron_frame")
		p:set(cx - 4, 4, -4, "iron_frame")
		for y = 5, 6 do p:set(cx - 4, y, -4, "spring_steel") end
		p:set(cx + 4, 1, -4, "scrap_block")
		p:set(cx + 5, 1, -3, "scrap_block")
		p:set(cx + 4, 2, -4, "rusted_plate")
		for _, z in ipairs({ -3, 3 }) do p:set(cx + 6, 2, z, "furnace_eye") end
		mainspring(p, 4)
	end

	-- Cadran --------------------------------------------------------------------------------------------------------
	local function dial(p)
		local Z, Y, R = DIAL.z, DIAL.y, DIAL.r
		for x = -R - 3, R + 3 do for h = -R - 3, R + 3 do
			local r, y = sqrt(x * x + h * h), Y + h
			-- v : angle de l'heure, 0 en haut, dans le sens des aiguilles pour qui regarde
			local v = atan2(-x, h) / (2 * pi) % 1
			if y >= 1 then
				local tooth = v * 40 % 1 < 0.5
				if r > R + 0.5 then
					if r < R + 2.4 and tooth then for z = Z - 1, Z do p:set(x, y, z, "brass_plate") end end
				elseif r > R - 1.6 then
					for z = Z - 2, Z + 1 do
						p:set(x, y, z, z == Z + 1 and "brass_trim" or r > R - 0.6 and "copper_scales" or "iron_frame")
					end
				else
					-- la rouille a mangé les environs de quatre heures
					local rot = 1 - abs(v - 0.36) * 8 + 0.6 * p:dice(floor(x / 2), y, 3) + (r - 12) * 0.05
					local width = floor(v * 60 + 0.5) % 5 == 0 and 0.9 or 0.35
					local tick = r > R - 2.6 and min(v * 60 % 1, 1 - v * 60 % 1) * r * 2 * pi / 60 < width
					local name = tick and "iron_frame" or abs(r - 9) < 0.5 and "brass_plate" or r < 2 and "brass_trim"
						or rot > 0.95 and "air" or rot > 0.45 and "opal_dead" or "opal_glass"
					p:set(x, y, Z, name, 0, name == "opal_dead" and "pane" or nil)
				end
			end
		end end
		for h = 1, 12 do
			local a = h * pi / 6
			local cx, cy = -13.2 * sin(a), Y + 13.2 * cos(a)
			write_roman(ROMAN[h], function(c, row) p:set(floor(cx + 0.5) - c, floor(cy + 0.5) + row - 2, Z, "iron_frame") end)
		end
		-- contreforts
		for _, side in ipairs({ -1, 1 }) do for y = -5, 24 do
			local reach = max(0, (24 - y) * 0.28)
			for z = floor(Z - 3 - reach), Z do for w = 0, 2 do
				local x = side * (R - 3 + w + floor(max(0, 8 - y) * 0.2))
				local face = z == Z or z == floor(Z - 3 - reach)
				if not p:get(x, y, z) then p:set(x, y, z, face and "brass_plate" or w == 1 and "iron_frame" or "rusted_plate") end
			end end
		end end
		-- la porte, sous le VI
		for x = -3, 3 do for y = 1, 5 do for z = Z - 4, Z + 2 do
			local roof = 4.6 - max(0, abs(x) - 1) * 0.9
			if abs(x) < 3 and y <= roof then p:set(x, y, z, "air")
			elseif z == Z + 2 and y <= roof + 1.2 then p:set(x, y, z, "brass_trim") end
		end end end
	end

	-- La tour derrière le cadran : le passage en bas, l'échelle, et la galerie à contre-jour
	local GALLERY = 17
	local function tower(p)
		local z0, z1 = WING.d + WING.r - 1, DIAL.z - 1
		for x = -6, 6 do for z = z0, z1 do
			for y = -5, 0 do if not p:get(x, y, z) then p:set(x, y, z, y == 0 and "clock_floor" or "iron_frame") end end
			for y = 1, GALLERY - 2 do
				local wall = abs(x) == 6 or z == z1 and y > 6
				local lower = z == z0 and y < WING.h
				if wall and not (z == z1 and abs(x) < 6) then p:set(x, y, z, y % 5 == 0 and "brass_trim" or "iron_frame")
				elseif not wall and not lower then p:set(x, y, z, "air") end
			end
		end end
		-- jambages du passage
		for z = z0, z1 do for x = -3, 3 do for y = 1, 6 do
			local roof = 4.6 - max(0, abs(x) - 1) * 0.9
			if abs(x) < 3 and y <= roof then p:set(x, y, z, "air") end
		end end end
		for x = -10, 10 do for z = z0, z1 do
			if z < z1 or abs(x) < 9 then p:set(x, GALLERY - 1, z, "catwalk") end
			if z == z0 and x % 2 == 0 then p:set(x, GALLERY, z, "brass_rail", 0) end
		end end
		for _, x in ipairs({ -10, 10 }) do for z = z0, z1 do p:set(x, GALLERY, z, "brass_rail", 1) end end
		for y = 1, GALLERY - 1 do p:set(5, y, z0 + 1, "brass_ladder", 2) end
		p:set(-8, GALLERY, z0 + 1, "work_stool")
		p:chest(-9, GALLERY, z0 + 2, 1, { { "netheraddons:opal_glass", 4, 10 }, { "netheraddons:rivets", 3, 9 },
			{ "netheraddons:ancient_alloy", 2, 6 }, { "default:book", 1, 2, 0.5 }, { "netheraddons:star_lit", 2, 6 },
			{ "netheraddons:ancient_component", 1, 1, 0.5 } })
		-- le grand arbre : du cadran à la lanterne, porté par deux chevalets
		for z = 5, DIAL.z - 1 do
			for x = -1, 1 do for y = -1, 1 do
				if abs(x) + abs(y) < 2 then p:set(x, DIAL.y + y, z, z % 8 == 4 and "brass_trim" or "spring_steel") end
			end end
		end
		for _, z in ipairs({ 24, 32 }) do for y = z == 24 and 15 or 16, DIAL.y - 1 do
			for _, x in ipairs({ -1, 1 }) do
				local xx = x * (1 + floor((DIAL.y - 1 - y) * 0.6))
				p:set(xx, y, z, "iron_frame")
			end
		end end
	end

	-- L'allée : une rampe d'horloger, bordée de lampes
	local function avenue(p)
		for z = DIAL.z + 1, 53 do for x = -4, 4 do
			local low = -1 - floor(max(0, z - 47) / 2)
			for y = low - 5, low do p:set(x, y + 1, z, y == low and (abs(x) == 4 and "brass_plate" or (z % 4 == 0
				and abs(x) < 3 and "hour_plate" or "clock_floor")) or "iron_frame") end
			for y = low + 2, low + 6 do if not p:get(x, y, z) then p:set(x, y, z, "air") end end
			if abs(x) == 4 and z % 4 == 1 then
				for y = low + 2, low + 4 do p:set(x, y, z, "brass_rail") end
				p:set(x, low + 2, z, "brass_trim") p:set(x, low + 3, z, "brass_trim") p:set(x, low + 4, z, "amber_lamp")
			end
		end end
	end

	-- Cours : entre la coupole et l'anneau, ce qui a poussé
	local function yards(p)
		for x = -30, 30 do for z = -30, 30 do
			local r = sqrt(x * x + z * z)
			if r > 20 and r < 27 and abs(x) > 5 and abs(z) > 5 and p:dice(x, 9, z) < 0.05 and not p:get(x, 0, z) then
				p:set(x, 0, z, p:dice(x, 10, z) < 0.6 and "copper_mushroom" or "oil_moss")
			end
		end end
	end

	function M.build(p)
		hall(p)
		floors(p)
		quay(p)
		archives(p)
		clocks(p)
		foundry(p)
		spokes(p)
		ring(p)
		-- les pavillons s'ouvrent sur l'anneau : deux portes en arche chacun
		for _, w in ipairs(WINGS) do for _, side in ipairs({ -1, 1 }) do for d = WING.r - 2, WING.r + 2 do for v = -2, 2 do
			for y = 1, 4 do
				local bend = floor(d * d / (2 * WING.d) + 0.5) -- l'anneau se courbe vers le centre
				local along, off = WING.d - bend + v, side * d
				local x, z = w[1] * along + w[2] * off, w[2] * along + w[1] * off
				if y <= 4.4 - abs(v) * 0.5 then p:set(x, y, z, "air") end
			end
		end end end end
		tower(p)
		dial(p)
		avenue(p)
		yards(p)
		local x, z = 9, -11
		p:set(x, 1, z, "brass_plate")
		p:set(x, 2, z, "wake_clock", 2, "wake")
		p:set(x, 3, z, "amber_lamp")
	end

	-- En jeu ---------------------------------------------------------------------------------------------------------
	M.wake_pos, M.unworld = { 9, 2, -11 }, kit.unworld
	function M.in_arena(site, pos, shell)
		local x, y, z = kit.unworld(site, pos)
		local r = sqrt(x * x + z * z)
		if shell then return r < 19.6 and y > -PIT - 3 and y < 36 end
		return r < HALL.r and y > -0.6 and y < 17
	end
	local function sound(name, pos, gain, pitch, reach)
		core.sound_play("netheraddons_" .. name, { pos = pos, gain = gain or 1, pitch = pitch,
			max_hear_distance = reach or 70 }, true)
	end
	local function tell_near(site, text)
		for _, player in ipairs(core.get_connected_players()) do
			if vector.distance(player:get_pos(), kit.world(site, 0, 8, 0)) < 62 then
				core.chat_send_player(player:get_player_name(), text)
			end
		end
	end

	-- L'heure : la même pour toutes les Horloges du monde. shift : décalage, pour les tests
	M.shift = 0
	function M.clock()
		local t = core.get_gametime() + M.shift
		return floor(t / HOUR), HOUR - t % HOUR
	end
	function M.is_noon(site)
		return core.get_node(kit.world(site, 0, SUN.y, 0)).name == "netheraddons:sun_noon"
	end
	M.is_done = function() return false end -- remplacée par le boss : l'horloge a-t-elle été délivrée ?

	-- Blocs d'une famille, par étiquette, gardés avec le plan
	function M.tagged(site, what)
		local plan = kit.structures.plan(site)
		if not plan.tags then
			plan.tags = {}
			for _, c in ipairs(plan.cells) do if c.what then
				plan.tags[c.what] = plan.tags[c.what] or {}
				table.insert(plan.tags[c.what], c)
			end end
		end
		return plan.tags[what] or {}
	end

	-- Portes --------------------------------------------------------------------------------------------------------
	local DOOR = "netheraddons:service_door"
	-- Quelqu'un dans la porte, ou sur son seuil ? Alors elle attend.
	local function is_free(cells)
		local a, b = vector.new(cells[1]), vector.new(cells[1])
		for _, c in ipairs(cells) do for _, k in ipairs({ "x", "y", "z" }) do
			a[k], b[k] = min(a[k], c[k]), max(b[k], c[k])
		end end
		for _, obj in ipairs(core.get_objects_in_area(vector.offset(a, -1.4, -1.6, -1.4), vector.offset(b, 1.4, 1, 1.4))) do
			local entity = obj:get_luaentity()
			if obj:is_player() or entity and entity._cmi_is_mob then return false end
		end
		return true
	end
	function M.is_open(site, i)
		local cell = M.tagged(site, "gate" .. i)[1]
		return cell and core.get_node(cell).name ~= DOOR
	end
	function M.set_gate(site, i, open)
		local cells = M.tagged(site, "gate" .. i)
		local wrong, from = {}, open and DOOR or "air"
		for _, c in ipairs(cells) do
			local node = core.get_node_or_nil(c)
			if not node then return false end
			if node.name == from then wrong[#wrong + 1] = { x = c.x, y = c.y, z = c.z } end
		end
		if #wrong == 0 then return true end
		if not open and not is_free(cells) then return false end
		core.bulk_set_node(wrong, { name = open and "air" or DOOR })
		sound(open and "gate_open" or "gate_shut", cells[1], 0.6, 1, 28)
		return true
	end
	function M.wanted(site, i)
		if M.is_noon(site) then return true end
		return OPEN[M.clock() % 2][i]
	end

	-- Ressorts ------------------------------------------------------------------------------------------------------
	local IDLE, WOUND, RUNS = "netheraddons:mainspring", "netheraddons:mainspring_wound", 200
	M.RUNS = RUNS
	function M.wound_count(site)
		local count = 0
		for i = 2, 4 do
			if core.get_node(kit.world(site, M.spring_pos(i))).name == WOUND then count = count + 1 end
		end
		return count
	end
	function M.wind(site, pos)
		if M.is_noon(site) then return "noon" end
		local node = core.get_node(pos)
		core.swap_node(pos, { name = WOUND, param2 = node.param2 })
		core.get_node_timer(pos):start(RUNS)
		sound("winding", pos, 1, 1, 40)
		local count = M.wound_count(site)
		tell_near(site, count == 1
			and S("Un ressort tourne. Les deux autres dorment encore, et celui-ci ne tiendra pas longtemps.")
			or count == 2 and S("Deux ressorts tournent. Un dernier, vite.") or S("Les trois ressorts tournent ensemble."))
		if count == 3 then M.strike_noon(site) end
		return count
	end
	core.override_item(IDLE, { on_rightclick = function(pos)
		local site = kit.site_at(pos, "clockzero")
		if site then M.wind(site, pos) end
	end })
	core.override_item(WOUND, {
		on_rightclick = function(pos)
			local site = kit.site_at(pos, "clockzero")
			-- un clic remonte encore : le compte repart
			if site and not M.is_noon(site) then M.wind(site, pos) end
		end,
		on_timer = function(pos)
			local site = kit.site_at(pos, "clockzero")
			if site and M.is_noon(site) then return false end
			core.swap_node(pos, { name = IDLE, param2 = core.get_node(pos).param2 })
			sound("clank", pos, 1, 0.6, 30)
			return false
		end })

	-- Midi ----------------------------------------------------------------------------------------------------------
	local rising = {} -- [lieu] = vrai pendant que le contremaître monte
	local lit = {} -- [lieu] = planètes allumées pendant les douze coups ; ensuite, toutes
	M.rising = rising
	local function iris(site, open)
		local list, from = {}, open and "netheraddons:iris_leaf" or "air"
		for _, c in ipairs(M.tagged(site, "iris")) do
			local node = core.get_node_or_nil(c)
			if not node then return end
			if node.name == from then list[#list + 1] = c end
		end
		if #list == 0 then return end
		-- il s'ouvre du centre vers le bord, et se referme dans l'autre sens
		for ring_at = 0, 4 do
			core.after((open and ring_at or 4 - ring_at) * 0.22, function()
				local cells = {}
				for _, c in ipairs(list) do
					local x, _, z = kit.unworld(site, c)
					if floor(sqrt(x * x + z * z)) == ring_at then cells[#cells + 1] = { x = c.x, y = c.y, z = c.z } end
				end
				core.bulk_set_node(cells, { name = open and "air" or "netheraddons:iris_leaf" })
			end)
		end
		sound(open and "gate_open" or "gate_shut", kit.world(site, 0, 0, 0), 1, 0.6, 50)
	end
	local function hole_is_free(site)
		for _, player in ipairs(core.get_connected_players()) do
			local x, y, z = kit.unworld(site, player:get_pos())
			if x * x + z * z < (IRIS + 1) ^ 2 and y > -PIT - 1 and y < 1.2 then return false end
		end
		return true
	end
	M.on_noon = function() end -- le boss y fait monter le contremaître
	function M.strike_noon(site)
		if M.is_noon(site) then return false end
		for _, c in ipairs(M.tagged(site, "sun")) do core.swap_node(c, { name = "netheraddons:sun_noon" }) end
		lit[site.key], rising[site.key] = 0, true
		kit.structures.repaint(site, function(c, here)
			return c.what == "star" and here == "netheraddons:star_dim" and "netheraddons:star_lit" or nil
		end)
		tell_near(site, S("L'horloge s'arrête sur midi."))
		for stroke = 1, 12 do
			core.after(stroke * 1.25, function()
				sound("great_bell", kit.world(site, 0, 20, 0), 1, 1.2, 110)
				if stroke <= #PLANETS then lit[site.key] = stroke end
				if stroke == 7 then iris(site, true) end
				if stroke == 8 then M.on_noon(site) end
			end)
		end
		core.after(17, function() rising[site.key], lit[site.key] = nil, nil end)
		if netheraddons.on_discovery then netheraddons.on_discovery("noon", kit.world(site, 0, 1, 0)) end
		return true
	end

	-- Pièces mobiles ------------------------------------------------------------------------------------------------
	-- Le moteur les fait tourner sans que le serveur calcule rien. Elles ne sont pas sauvegardées : `tend` les remet.
	local function piece(name, mesh, textures, size, glow)
		core.register_entity("netheraddons:" .. name, { initial_properties = { visual = "mesh", mesh = "netheraddons_" .. mesh
				.. ".b3d", textures = { "netheraddons_" .. textures .. ".png" }, visual_size = { x = size, y = size, z = size },
			physical = false, pointable = false, static_save = false, backface_culling = false, glow = glow,
			collisionbox = { 0, 0, 0, 0, 0, 0 } } })
	end
	for i in ipairs(PLANETS) do piece("planet_" .. i, "planet_" .. i, "planet_" .. i .. "_dim", 2, 2) end
	piece("clock_gear", "clock_gear", "clock_gear", 2, 5)
	piece("hand_hour", "hand_hour", "hand_hour", 2, 9)
	piece("hand_minute", "hand_minute", "hand_minute", 2, 9)
	-- Angles des aiguilles, en tours. Vaincue, l'horloge donne l'heure du serveur.
	function M.hands(site)
		if M.is_done(site) then
			local day = core.get_timeofday()
			return day * 2 % 1, day * 24 % 1
		elseif M.is_noon(site) then
			return 0, 0
		end
		local hour, left = M.clock()
		local minute = 1 - left / HOUR
		return ((hour + minute) / 12) % 1, minute % 1
	end
	local function move_pieces(site, set)
		local yaw, noon, done = kit.yaw_toward(site, 0, 1), M.is_noon(site), M.is_done(site)
		local running = not noon or done
		for i, g in ipairs(GEARS) do
			local speed = g[5] * (g[4] > 2.5 and 14 or 20)
			local obj = kit.ensure(set, "gear" .. i, "netheraddons:clock_gear", kit.world(site, g[1], g[2], g[3]), function(obj)
				obj:set_yaw(yaw)
				obj:set_properties({ visual_size = { x = g[4], y = g[4], z = g[4] } })
				obj:set_animation({ x = 1, y = 121 }, speed, 0, true)
			end)
			if obj then obj:set_animation_frame_speed(running and speed or 0) end
		end
		local bright = noon and (lit[site.key] or #PLANETS) or 0
		for i, o in ipairs(PLANETS) do
			local obj, new = kit.ensure(set, "planet" .. i, "netheraddons:planet_" .. i, kit.world(site, 0, o[1], 0),
				function(obj)
					obj:set_yaw(i * 2.1)
					obj:set_properties({ automatic_rotate = o[2] * 2 * pi / 60 })
					obj:set_animation({ x = 1, y = 241 }, 20, 0, true)
				end)
			local want = i <= bright
			if obj and (new or set["lit" .. i] ~= want) then
				set["lit" .. i] = want
				obj:set_properties({ textures = { "netheraddons_planet_" .. i .. (want and "" or "_dim") .. ".png" },
					glow = want and 14 or 2 })
				if want and lit[site.key] then sound("glass_note", kit.world(site, 0, o[1], 0), 0.8, 0.7 + 0.12 * i, 40) end
			end
		end
		local hour, minute = M.hands(site)
		for name, turn in pairs({ hand_hour = hour, hand_minute = minute }) do
			local at = kit.world(site, 0, DIAL.y, DIAL.z + (name == "hand_hour" and 1 or 1.45))
			local obj = kit.ensure(set, name, "netheraddons:" .. name, at)
			if obj then obj:set_rotation({ x = 0, y = yaw, z = -turn * 2 * pi }) end
		end
	end

	-- Ouvriers du site : un par poste, remplacé vingt minutes après son départ
	local present, back = {}, {} -- [lieu .. poste] : vu à son poste ; heure de la relève
	local function staff(site)
		for i, w in ipairs(POSTS) do
			local pos, key, now = kit.world(site, w[1], w[2], w[3]), site.key .. i, core.get_gametime()
			pos.y = pos.y - 0.49
			local here = false
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 5)) do
				local entity = obj:get_luaentity()
				here = here or entity and entity.name == "netheraddons:number_seven"
			end
			if here then present[key] = true
			elseif present[key] then present[key], back[key] = nil, now + 1200
			elseif now > (back[key] or 0) and core.get_node_or_nil(pos) then
				local obj = core.add_entity(pos, "netheraddons:number_seven")
				local entity = obj and obj:get_luaentity()
				if entity then
					local to = kit.world(site, w[1] + w[4], w[2], w[3] + w[5])
					entity.post, entity.post_yaw = vector.new(pos), atan2(-(to.x - pos.x), to.z - pos.z)
					obj:set_yaw(entity.post_yaw)
					present[key] = true
				end
			end
		end
	end

	-- Une fois par seconde, tant que quelqu'un est là
	local last_hour, last_left = {}, {}
	function M.tend(site, pieces)
		local hour, left = M.clock()
		local noon = M.is_noon(site)
		for i = 1, 8 do M.set_gate(site, i, M.wanted(site, i)) end
		if not noon then
			if last_left[site.key] and last_left[site.key] > WARN and left <= WARN then
				sound("small_bell", kit.world(site, 0, 12, 0), 0.9, 0.8, 90)
			end
			if last_hour[site.key] and last_hour[site.key] ~= hour then
				sound("great_bell", kit.world(site, 0, 20, 0), 0.8, 1.2, 100)
			end
		elseif not rising[site.key] and core.get_node(kit.world(site, 0, 0, 0)).name == "air" and hole_is_free(site) then
			iris(site, false)
		end
		last_hour[site.key], last_left[site.key] = hour, left
		if not noon or M.is_done(site) then
			sound("tock", kit.world(site, 0, DIAL.y, DIAL.z), 0.5, floor(left) % 2 == 0 and 0.8 or 0.7, 60)
		end
		move_pieces(site, pieces or kit.pieces_of(site))
	end
	kit.upkeep("clockzero", 76, function(site, pieces, turn)
		M.tend(site, pieces)
		if turn % 5 == 0 then staff(site) end
	end)

	-- Le secret : le matricule 0000 ----------------------------------------------------------------------------------
	core.register_craftitem("netheraddons:card_zero", { description = S("Carte du matricule 0000") .. "\n"
			.. S("Elle n'a jamais été perforée"), inventory_image = "netheraddons_card_zero.png", stack_max = 1 })
	core.register_craftitem("netheraddons:stop_order", { description = S("Ordre d'arrêt, signé") .. "\n"
			.. S("Personne ne l'a jamais remis"), inventory_image = "netheraddons_stop_order.png", stack_max = 1 })
	local function give_once(player, item)
		local inv = player:get_inventory()
		if inv:contains_item("main", item) then return false end
		return inv:add_item("main", ItemStack(item)):is_empty()
	end
	core.override_item("netheraddons:card_drawer", { on_rightclick = function(pos, _, player)
		local site = player and kit.site_at(pos, "clockzero")
		local number = site and M.drawer_number(kit.unworld(site, pos))
		if not number then return end
		local name = player:get_player_name()
		sound("drawer", pos, 0.6, 0.9 + (number % 5) * 0.05, 14)
		if number > 0 then
			core.chat_send_player(name, S("Matricules @1 à @2. Tous présents, tous perforés.", ("%04d"):format(number * 10),
				("%04d"):format(number * 10 + 9)))
		elseif give_once(player, "netheraddons:card_zero") then
			core.chat_send_player(name, S("Le premier tiroir ne contient qu'une carte : 0000. Elle est vierge."))
		else
			core.chat_send_player(name, S("Le premier tiroir est vide."))
		end
	end })
	-- Les tiroirs et les vestiaires d'origine sont scellés : sans eux, le secret serait perdu pour les suivants
	local function can_dig(pos)
		local site = kit.site_at(pos, "clockzero")
		return not site or kit.structures.planned(site, pos) ~= core.get_node(pos).name
	end
	core.override_item("netheraddons:card_drawer", { can_dig = can_dig })
	core.override_item("netheraddons:locker", { can_dig = can_dig })
	function M.is_office_open(site)
		local cell = M.tagged(site, "secret")[1]
		return cell and core.get_node(cell).name ~= "netheraddons:locker"
	end
	function M.open_office(site)
		local list = {}
		for _, c in ipairs(M.tagged(site, "secret")) do list[#list + 1] = { x = c.x, y = c.y, z = c.z } end
		core.bulk_set_node(list, { name = "air" })
		sound("gate_open", list[1], 1, 0.8, 40)
		-- au pied de l'échelle, qui commençait derrière l'armoire
		local foot = kit.world(site, -4, 3, -WING.d - 4)
		local param2 = core.get_node(foot).param2
		for y = 1, 2 do
			core.set_node(kit.world(site, -4, y, -WING.d - 4), { name = "netheraddons:brass_ladder", param2 = param2 })
		end
		if netheraddons.on_discovery then netheraddons.on_discovery("director_office", list[1]) end
	end
	core.override_item("netheraddons:punch_clock", { on_rightclick = function(pos, _, player, stack)
		local site = player and kit.site_at(pos, "clockzero")
		if not site then return end
		local name = player:get_player_name()
		sound("punch", pos, 0.9, 1, 20)
		if stack and stack:get_name() == "netheraddons:card_zero" then
			if M.is_office_open(site) then
				core.chat_send_player(name, S("0000. Déjà pointé."))
			else
				M.open_office(site)
				core.chat_send_player(name,
					S("0000. « Bonjour, Monsieur le Directeur. » Une armoire glisse au fond de la salle."))
			end
		else
			core.chat_send_player(name, S("La pointeuse attend une carte. Les archives en gardent une par matricule."))
		end
	end })
	core.override_item("netheraddons:signed_order", { on_rightclick = function(pos, _, player)
		if not player or not kit.site_at(pos, "clockzero") then return end
		local name = player:get_player_name()
		core.chat_send_player(name,
			S("« Au contremaître : arrêtez les machines, et rentrez chez vous. Signé : le directeur. »"))
		core.chat_send_player(name, give_once(player, "netheraddons:stop_order")
			and S("L'encre est sèche depuis mille ans. La feuille n'est jamais partie. Vous la prenez.")
			or S("Vous en avez déjà une copie."))
	end })

	-- Renaissance : tout ce que l'heure, l'énigme et la victoire ont changé revient
	local CHANGED = { iris = { air = true }, sun = { ["netheraddons:sun_noon"] = true }, star = {
		["netheraddons:star_lit"] = true }, secret = { air = true, ["netheraddons:brass_ladder"] = true },
		spring = { [WOUND] = true }, pane = { ["netheraddons:opal_glass"] = true } }
	function M.restore(site, done)
		kit.structures.repaint(site, function(c, here)
			local set = CHANGED[c.what] or c.what:find("^gate") and CHANGED.iris
			return set and here ~= c[6] and set[here] and c[6] or nil
		end, done)
	end
	-- Délivrée, l'horloge se répare d'elle-même : les vitres mortes se rallument
	function M.mend(site)
		kit.structures.repaint(site, function(c, here)
			return c.what == "pane" and here == "netheraddons:opal_dead" and "netheraddons:opal_glass" or nil
		end)
	end

	-- Aperçu --------------------------------------------------------------------------------------------------------
	-- Les pièces mobiles, pour les images : { modèle, peau, x, y, z, échelle, roulis, image }
	function M.model_pieces(where)
		local list, noon = {}, where == "noon"
		for i, g in ipairs(GEARS) do list[i] = { "clock_gear", "clock_gear", g[1], g[2], g[3], g[4], 0, 10 * i } end
		for i, o in ipairs(PLANETS) do
			list[#list + 1] = { "planet_" .. i, "planet_" .. i .. (noon and "" or "_dim"), 0, o[1], 0, 2, 0, 20, i * 2.1,
				noon and 14 or 5 }
		end
		list[#list + 1] = { "hand_hour", "hand_hour", 0, DIAL.y, DIAL.z + 1, 2, noon and 0 or -2 * pi * 10.2 / 12, 1 }
		list[#list + 1] = { "hand_minute", "hand_minute", 0, DIAL.y, DIAL.z + 1.45, 2, noon and 0 or -2 * pi * 0.17, 1 }
		return list
	end
	local BIG = { wide = 160, tall = 76, down = 20 }
	local function orbit(at, from, reach, up, zoom)
		return { orbit = at, from = from, reach = reach, up = up, zoom = zoom, wide = BIG.wide, tall = BIG.tall,
			down = BIG.down }
	end
	local function view(eye, target, zoom)
		return { eye = eye, target = target, zoom = zoom, wide = BIG.wide, tall = BIG.tall, down = BIG.down }
	end
	M.views = {
		outside = orbit({ 0, 18, 26 }, { 0.42, 1 }, { 56, 62, 50 }, { 2, 8, 14 }, 1.15),
		dial = view({ 1, 12, 74 }, { 0, 21, 42 }, 1.25),
		back = orbit({ 0, 14, 0 }, { 0.8, -1 }, { 58, 62, 54 }, { 12, 18, 6 }, 0.95),
		inside = view({ 11, 3.5, 9 }, { -3, 8, -4 }, 1.35), sky = view({ -3, 1.8, 13 }, { 0, 13, -3 }, 1.4),
		noon = view({ 10, 6, 11 }, { -2, 8, -4 }, 1.35),
		quay = view({ 5, 3.5, 26 }, { -3, 2, 35 }, 1.4), archives = view({ -26, 6, 3 }, { -34, 3, -3 }, 1.4),
		clocks = view({ 3, 3.4, -26 }, { -3, 2, -34 }, 1.4), office = view({ 4, 15.4, -29 }, { -1, 13.4, -33 }, 1.4),
		foundry = view({ 26, 3, 4.5 }, { 33, 3.6, -3 }, 1.4), ring = view({ -11, 2.6, 28.5 }, { -20.5, 2.4, 23 }, 1.35),
	}
	return M
end
