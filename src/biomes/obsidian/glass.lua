-- Relief du désert : dunes, bouquets de piliers, arches, éclairs figés. Le sable n'est qu'une peau : dessous, du grès,
-- pour que rien ne s'effondre quand on creuse.
return function()
	local floor, sin, cos, pi, sqrt, abs = math.floor, math.sin, math.cos, math.pi, math.sqrt, math.abs
	local function pick(p, k) return p:dice(k, 77, k * 3) end

	-- Une dune en croissant : pente douce au vent, abrupte de l'autre côté
	local function dune(R, H)
		return function(p)
			local high = H * (0.75 + 0.5 * pick(p, 1))
			for x = -R, R do for z = -R, R do
				-- le croissant : plus on s'écarte de l'axe, plus la crête est en avant
				local crest = R * 0.2 - x * x / (R * 1.5)
				local d = z - crest
				local side = 1 - (x / R) ^ 2
				local along = d < 0 and 1 + d / (R * 0.95) or 1 - d / (R * 0.42)
				if side > 0 and along > 0 then
					local h = high * side * (along * along * (3 - 2 * along))
					local top = floor(h + 0.5 + 0.35 * sin(z * 1.3 + x * 0.25))
					if h > 0.6 and top >= 0 then
						for y = -7, top - 1 do p:set(x, y, z, "black_sandstone") end
						p:set(x, top, z, h > high * 0.86 and "grey_ash" or "black_sand")
					end
				end
			end end
		end
	end

	-- Fût de verre soufflé, tordu, cœur d'obsidienne pure
	local function shaft(p, x0, z0, r, h, k)
		local lean, phase = 0.1 + 0.16 * pick(p, k), 6.28 * pick(p, k + 1)
		for y = -8, h do
			local t = math.max(0, y) / h
			local cx, cz = x0 + lean * y * cos(phase + t * 1.6), z0 + lean * y * sin(phase + t * 1.6)
			local rr = r * (1 - 0.62 * t) * (1 + 0.16 * sin(y * 0.55 + phase)) + (y < 3 and (3 - math.max(y, 0)) * 0.35 or 0)
			local reach = math.ceil(rr) + 1
			for x = floor(cx) - reach, floor(cx) + reach do for z = floor(cz) - reach, floor(cz) + reach do
				local d = sqrt((x - cx) ^ 2 + (z - cz) ^ 2)
				if d <= rr then
					local a = (math.atan2(z - cz, x - cx) / (2 * pi) * 5 + y * 0.055) % 1
					local name = "volcanic_glass"
					if d < rr * 0.42 and r > 2.4 and y > 1 and y < h * 0.8 then name = "pure_obsidian"
					elseif d > rr - 1.15 and a < 0.2 then name = "night_quartz"
					elseif d > rr - 1.15 and a > 0.58 and a < 0.66 and y > 1 then name = "ember_vein" end
					p:set(x, y, z, name)
				end
			end end
		end
	end
	local function pillars(count, r, low, high)
		return function(p)
			for i = 1, count do
				local a, d = i * 2.4 + 6 * pick(p, 1), i == 1 and 0 or 3.5 + r * 1.3 + 2 * pick(p, 3 + i)
				shaft(p, d * cos(a), d * sin(a), r * (i == 1 and 1 or 0.45 + 0.25 * pick(p, 9 + i)),
					floor((low + (high - low) * pick(p, 15 + i)) * (i == 1 and 1 or 0.6)), 20 + i * 2)
			end
		end
	end

	-- Une goutte de verre tirée d'un bord à l'autre
	local function arch(p)
		local half, high = 9 + floor(7 * pick(p, 1)), 11 + floor(12 * pick(p, 2))
		for i = 0, 160 do
			local t = i / 160 * pi
			local cx, cy = -half * cos(t), high * sin(t) ^ 0.8 - 2
			local cz, r = 2.5 * sin(t * 2), 1.5 + 1.5 * abs(cos(t)) ^ 1.5
			for x = floor(cx - r), math.ceil(cx + r) do for y = floor(cy - r), math.ceil(cy + r) do
				for z = floor(cz - r), math.ceil(cz + r) do
					local d = sqrt((x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2)
					if d <= r then
						local band = (i / 160 * 9 + math.atan2(z - cz, y - cy) / (2 * pi)) % 1
						p:set(x, y, z, d > r - 1.2 and (band < 0.2 and "night_quartz" or band > 0.6 and band < 0.68 and "ember_vein")
							or "volcanic_glass")
					end
				end
			end end
		end
		for _, x0 in ipairs({ -half, half }) do for x = -3, 3 do for z = -3, 3 do
			if x * x + z * z < 10 then for y = -8, 0 do p:set(x0 + x, y, z, "volcanic_glass") end end
		end end end
		p:set(0, floor(high - 4), 0, "ember_vein") -- la goutte, prête à tomber
		p:set(0, floor(high - 3), 0, "volcanic_glass")
	end

	-- Un éclair pris dans le sable, et qui s'est changé en verre avant de repartir
	local function bolt(p)
		local function branch(x, y, z, a, steps, r, k)
			for i = 1, steps do
				if i % 3 == 0 then a = a + (pick(p, k + i) - 0.5) * 3.4 end
				x, z, y = x + 0.75 * cos(a), z + 0.75 * sin(a), y + 1
				local rr = r * (1 - 0.6 * i / steps)
				for dx = -2, 2 do for dz = -2, 2 do
					if dx * dx + dz * dz <= rr * rr then
						p:set(floor(x + dx + 0.5), y, floor(z + dz + 0.5), dx == 0 and dz == 0 and "quartz_rib" or "fulgurite")
					end
				end end
				if r > 0.9 and i > 4 and i % 5 == 0 then branch(x, y, z, a + 1.6 + pick(p, k + 40 + i), floor(steps * 0.4), 0.8,
					k + 60 + i) end
			end
		end
		for x = -4, 4 do for z = -4, 4 do
			local d = sqrt(x * x + z * z)
			if d < 4.3 then for y = -7, 0 do p:set(x, y, z, y == 0 and d > 2.6 and "volcanic_glass" or "fulgurite") end end
		end end
		branch(0, 0, 0, 6.28 * pick(p, 1), 17 + floor(8 * pick(p, 2)), 1.7, 100)
	end

	return { chance = 0.95, kinds = {
		{ weight = 24, radius = 22, height = 12, build = dune(22, 8) }, { weight = 16, radius = 15, height = 9,
			build = dune(15, 5) },
		{ weight = 14, radius = 9, height = 34, build = pillars(4, 3.6, 24, 35) },
		{ weight = 22, radius = 7, height = 20, build = pillars(5, 2.5, 12, 22) },
		{ weight = 14, radius = 17, height = 24, build = arch }, { weight = 10, radius = 9, span = 14, height = 26,
			build = bolt },
	} }
end
