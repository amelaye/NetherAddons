-- Relief des Terres mécaniques : ce qui reste d'une machine trop grande. Roues plantées comme des falaises, ressorts
-- dont on gravit les spires, chaudières ensevelies, grues, et des tuyaux assez larges pour y marcher.
-- « aim » : ce relief se tourne vers le lieu le plus proche de sa région (src/relics.lua). Suivre un tuyau mène
-- toujours quelque part.
return function()
	local floor, ceil, sin, cos, pi, sqrt, abs, max, atan2 = math.floor, math.ceil, math.sin, math.cos, math.pi,
		math.sqrt, math.abs, math.max, math.atan2
	local function pick(p, k) return p:dice(k, 79, k * 3) end
	local function round(v) return floor(v + 0.5) end

	-- Roue dentée debout, penchée, à demi enterrée. Le long de x ; z est son épaisseur.
	local function wheel(p, cx, cy, cz, R, teeth, o)
		local lean, half = o.lean or 0, o.half or 1
		for x = -R - 3, R + 3 do for y = -R - 3, R + 3 do
			local yy = cy + y
			if yy >= -8 then
				local r, a = sqrt(x * x + y * y), atan2(y, x) / (2 * pi) * teeth + (o.phase or 0)
				local tooth = r <= R + 2.6 and a % 1 < 0.5
				local count = o.spokes or 6
				local spoke = abs((atan2(y, x) / (2 * pi) * count) % 1 - 0.5) > 0.5 - 0.18 * count / max(1, r)
				local name
				if r > R + 0.4 then name = tooth and "brass_plate"
				elseif r > R - 3 then name = r > R - 2 and "verdigris_plate" or "brass_trim"
				elseif r < R * 0.24 then
					name = r < 1.6 and "furnace_eye" or r > R * 0.24 - 1.1 and "brass_trim" or "verdigris_plate"
				elseif spoke then name = "rusted_plate" end
				-- la rouille a mangé un morceau
				local eaten = (atan2(y, x) / (2 * pi) - (o.gap or 0.2)) % 1
				if name and eaten < (o.missing or 0) and r > R * 0.5 + 3 * sin(eaten * 60) then name = nil end
				if name then
					local zz = round(cz + lean * y)
					for z = -half, half do
						if name ~= "furnace_eye" or abs(z) == half then p:set(round(cx + x), yy, zz + z, name) end
					end
				end
			end
		end end
	end
	local function mound(p, r, name)
		for x = -ceil(r), ceil(r) do for z = -ceil(r), ceil(r) do
			local d = sqrt(x * x + z * z) + 1.5 * p:dice(x, 3, z)
			if d < r then
				for y = -7, floor((1 - d / r) * 3) do p:set(x, y, z, p:dice(x, y, z) < 0.4 and "scrap_block" or "cog_gravel") end
			end
		end end
	end

	local function great_wheel(p)
		local R = 13 + floor(5 * pick(p, 1))
		mound(p, 7, "scrap_block")
		wheel(p, 0, floor(R * 0.45), 0, R, 14, { lean = 0.12 + 0.16 * pick(p, 2), half = 2, gap = pick(p, 3) * 0.4,
			missing = 0.13 })
	end
	-- Deux roues engrenées, et une troisième à plat, sur laquelle on monte
	local function train(p)
		wheel(p, -7, 7, 0, 8, 10, { half = 1, missing = 0.1, gap = 0.3 })
		wheel(p, 8, 5, 0, 5, 6, { half = 1, phase = 0.5, spokes = 5 })
		local cx, cz, y = 6, 10, 4
		for x = -8, 8 do for z = -8, 8 do
			local r, a = sqrt(x * x + z * z), atan2(z, x) / (2 * pi) * 9
			if r <= 5.6 or r <= 7.6 and a % 1 < 0.5 then
				p:set(cx + x, y, cz + z, r < 1.6 and "furnace_eye" or r > 5.6 and "brass_plate" or r > 4 and "verdigris_plate"
					or "rusted_plate")
			end
			if r < 1.8 then for yy = -7, y - 1 do p:set(cx + x, yy, cz + z, "spring_steel") end end
		end end
	end

	-- Un ressort sorti de terre : ses spires font un escalier jusqu'à la lampe du sommet
	local function spring(p)
		local R, H = 6 + floor(2 * pick(p, 1)), 20 + floor(9 * pick(p, 2))
		local pitch = 6 -- blocs par tour : une marche tous les six ou sept blocs de chemin
		local lx, lz = 0.12 * (pick(p, 3) - 0.5), 0.12 * (pick(p, 4) - 0.5)
		for i = 0, floor(H / pitch * 90) + 40 do
			local a, y = (i - 40) / 90 * 2 * pi, (i - 40) / 90 * pitch
			for r = R - 1.4, R + 1.4, 0.7 do
				local x, z = round(r * cos(a) + lx * max(0, y) * 2), round(r * sin(a) + lz * max(0, y) * 2)
				p:set(x, floor(y), z, abs(r - R) > 1.2 and "brass_trim" or "spring_steel")
				p:set(x, floor(y) - 1, z, "spring_steel")
			end
		end
		mound(p, 4, "scrap_block")
		local tx, tz = round(lx * H * 2), round(lz * H * 2)
		for x = -2, 2 do for z = -2, 2 do if x * x + z * z < 6 then p:set(tx + x, H, tz + z, "brass_plate") end end end
		-- une planche relie la dernière spire au plateau
		for r = 2, R do for w = -1, 1 do
			local a = (H / pitch) * 2 * pi
			p:set(round(tx + r * cos(a) - w * sin(a) * 0.8), H, round(tz + r * sin(a) + w * cos(a) * 0.8), "brass_plate")
		end end
		p:set(tx, H + 1, tz, "amber_lamp")
		for y = 3, H - 1 do if y % 7 < 2 then p:set(tx, y, tz, "chain_link") end end
		for y = 1, H - 1 do p:set(tx, y, tz, "chain_link") end
	end

	-- Chaudière ensevelie : un ventre de fer, deux yeux rouges, des cheminées
	local function boiler(p)
		local R, L = 6, 11
		for x = -L, L do for y = -6, R + 3 do for z = -R - 1, R + 1 do
			local r = sqrt((y - 2) ^ 2 + z * z)
			local cap = abs(x) > L - 2 and R - (abs(x) - L + 2) * 1.2 or R
			local hoop = x % 5 == 0
			if r <= cap + (hoop and 0.9 or 0) then
				local eaten = p:dice(floor(x / 3), floor(y / 2), floor(z / 3)) < 0.1 and y > 0
				if r > cap - 1.1 then
					if not eaten or hoop then
						p:set(x, y, z, hoop and "brass_trim" or y < 1 and "rusted_plate" or "verdigris_plate")
					end
				elseif y > -3 then p:set(x, y, z, "air") else p:set(x, y, z, "iron_grate") end
			end
		end end end
		for _, z in ipairs({ -3, 3 }) do for x = L, L + 1 do for dy = -1, 1 do for dz = -1, 1 do
			local edge = abs(dy) + abs(dz)
			p:set(x, 3 + dy, z + dz, edge == 0 and "furnace_eye" or edge == 1 and "brass_trim" or "iron_frame")
		end end end end
		for y = 0, 2 do for z = -1, 1 do for x = L - 2, L + 1 do
			p:set(x, y - 1, z, y == 0 and "iron_grate" or "air")
		end end end
		for i, c in ipairs({ { -6, 0 }, { 0, 2 }, { 5, -2 } }) do
			local h = 14 + floor(12 * pick(p, 4 + i))
			for y = R + 1, R + h do for x = -2, 2 do for z = -2, 2 do
				local d = x * x + z * z
				if d < 6 and (d > 2 or y < R + 2) then
					p:set(c[1] + x + round(0.12 * (i - 2) * (y - R)), y, c[2] + z, (y - R) % 6 == 0 and "brass_trim"
						or y > R + h - 2 and "iron_frame" or "rusted_plate")
				end
			end end end
		end
		p:set(-7, -1, 2, "amber_lamp")
		p:set(6, -1, -2, "amber_lamp")
	end

	-- Une grue : elle tient toujours sa charge, une lampe grande comme une maison
	local function crane(p)
		local H = 22 + floor(6 * pick(p, 1))
		mound(p, 6, "scrap_block")
		for y = -7, H do for _, c in ipairs({ { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } }) do
			p:set(c[1], y, c[2], "iron_frame")
		end
			if y % 5 == 0 then for k = -2, 2 do
				for _, s in ipairs({ -2, 2 }) do p:set(k, y, s, "rusted_plate") p:set(s, y, k, "rusted_plate") end
			end end
			local k = y % 5 - 2
			for _, s in ipairs({ -2, 2 }) do p:set(k, y, s, "rusted_plate") p:set(s, y, -k, "rusted_plate") end
		end
		for y = 1, H do p:set(0, y, 0, "chain_link") end
		for x = -9, 18 do
			for _, z in ipairs({ -1, 1 }) do p:set(x, H + 1, z, "brass_plate") end
			p:set(x, H + 1 + (x > 0 and floor((18 - x) / 5) or 2), 0, "iron_frame")
			if x % 3 == 0 then p:set(x, H + 1, 0, "iron_frame") end
		end
		for x = -10, -7 do for y = H - 2, H + 2 do for z = -2, 2 do p:set(x, y, z, "scrap_block") end end end
		local drop = 7 + floor(5 * pick(p, 2))
		for y = H - drop, H do p:set(16, y, 0, "chain_link") end
		local c = H - drop - 3
		for x = -3, 3 do for y = -3, 3 do for z = -3, 3 do
			local d = sqrt(x * x + y * y + z * z)
			if d < 3.4 then
				p:set(16 + x, c + y, z, (x == 0 or z == 0 or y == 0) and d > 2.3 and "brass_trim" or d > 2.3 and "opal_glass"
					or d < 1.5 and "amber_lamp" or "air")
			end
		end end end
	end

	-- Le tuyau : on y marche debout. Il sort du sol, court, et replonge ; brisé par endroits, il laisse voir dedans.
	-- Son axe (+z) pointe vers un lieu ; le souffle qui y passe aussi (steam.lua).
	local function pipe(R)
		return function(p)
			local L = 27
			for z = -L, L do
				local t = z / L
				local bend, y0 = 2.5 * sin(t * 2.2 + 3 * pick(p, 1)), -1 - max(0, abs(t) - 0.72) * 14
				local hoop = z % 9 == 0
				local broken = abs((z + 40 * pick(p, 2)) % 21 - 10) < 3
				for x = -R - 1, R + 1 do for y = -R - 1, R + 1 do
					local r = sqrt(x * x + y * y)
					local xx, yy = round(bend + x), round(y0 + R - 1 + y)
					if yy >= -9 then
						if r <= R - 0.6 then
							p:set(xx, yy, z, y <= -R + 2 and "iron_grate" or "air")
						elseif r <= R + 0.4 or hoop and r <= R + 1.2 then
							local open = broken and y > 1 - 2 * p:dice(x, y, z)
							if hoop then p:set(xx, yy, z, "brass_trim")
							elseif not open then p:set(xx, yy, z, p:dice(floor(x / 2), y, floor(z / 3)) < 0.45 and "rusted_plate"
								or "verdigris_plate") end
						end
					end
				end end
				if hoop and not broken then p:set(round(bend), round(y0 + 2 * R - 2), z, "amber_lamp") end
			end
			for _, z in ipairs({ -L + 6, 0, L - 6 }) do for y = -8, 0 do for x = -1, 1 do
				if not p:get(x, y, z) then p:set(x, y, z, "iron_frame") end
			end end end
		end
	end

	-- Un tas de ferraille où brille encore de l'alliage
	local function heap(p)
		for x = -9, 9 do for z = -9, 9 do
			local d = sqrt(x * x + z * z)
			local h = (1 - d / 9.5) * 7 + 2.4 * (p:dice(floor(x / 2), 1, floor(z / 2)) - 0.5) * 2
			if d < 9.2 then
				for y = -6, floor(h) do
					local k = p:dice(floor(x / 2), floor(y / 2), floor(z / 2))
					p:set(x, y, z, k < 0.13 and "alloy_vein" or k < 0.4 and "rusted_plate" or k < 0.5 and "verdigris_plate"
						or "scrap_block")
				end
			end
		end end
		wheel(p, 2, 6, -2, 5, 7, { lean = 0.35, half = 1, spokes = 5, missing = 0.2, gap = 0.1 })
		p:set(-3, 6, 2, "amber_lamp")
		for y = 1, 5 do p:set(-3, y, 2, "iron_frame") end
	end

	return { chance = 0.95, kinds = {
		{ weight = 20, radius = 17, height = 24, build = great_wheel },
		{ weight = 14, radius = 15, height = 16, build = train },
		{ weight = 18, radius = 9, height = 24, build = spring }, { weight = 12, radius = 13, height = 22, build = boiler },
		{ weight = 10, radius = 18, height = 24, build = crane },
		{ weight = 26, radius = 16, span = 27, height = 12, aim = true, build = pipe(4) },
		{ weight = 16, radius = 10, height = 14, build = heap },
	} }
end
