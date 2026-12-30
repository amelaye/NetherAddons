-- Les ossements du cimetière : ce qu'on prend d'abord pour des collines.
return function(craft)
	local function pick(p, k) return p:dice(k, 77, k * 3) end

	-- Cage thoracique renversée : l'épine au sol, les côtes en arches
	local function ribs(p)
		local count, half, height = 4 + math.floor(pick(p, 1) * 3), 9 + pick(p, 2) * 6, 16 + pick(p, 3) * 16
		local first = -(count - 1) * 3.5
		for i = 0, count - 1 do
			local z = first + i * 7
			local size = 0.72 + 0.28 * math.sin(math.pi * (i + 0.7) / (count + 0.4))
			for side = -1, 1, 2 do
				local roll = pick(p, 10 + i * 2 + side)
				local reach = roll < 0.22 and 0.35 + roll or roll < 0.4 and 0.75 or 1
				craft.rib(p, side, z, half * size, height * size, reach, 1.9 * size + 0.3)
			end
			craft.vertebra(p, 0, -1, z, 0.8)
		end
	end

	-- Colonne vertébrale qui sort de terre, en gradins que l'on grimpe
	local function spine(p)
		local count, bend = 6 + math.floor(pick(p, 1) * 3), (pick(p, 2) - 0.5) * 0.35
		local x, z, a = -2, -20, math.pi / 2 - bend * count / 2
		for i = 0, count - 1 do
			local lift = math.sin(math.pi * i / (count - 0.5))
			craft.vertebra(p, x, -2 + 11 * lift, z, 0.78 + 0.25 * lift)
			x, z, a = x + 5 * math.cos(a), z + 5 * math.sin(a), a + bend
		end
	end

	-- Main à demi enfouie, qui a voulu saisir quelque chose
	local function hand(p)
		local s = 0.95 + pick(p, 1) * 0.55
		craft.hand(p, 0, 3, -3, s, 0.15 + pick(p, 2) * 0.6)
		craft.limb(p, { { 0, 2.5, -6 * s }, { 0, -5, -16 * s } }, 2.4 * s, 3 * s)
	end

	local function skull(R, sunk)
		return function(p)
			local habited = pick(p, 5) < 0.34
			craft.skull(p, 0, -sunk, 0, R, { crack = pick(p, 4) < 0.6, jaw = pick(p, 6) < 0.7, tilt = (pick(p, 7) - 0.5) * 0.4,
				floor_y = 0 })
			-- à l'intérieur : de la moelle au plafond, et parfois quelqu'un
			for i = 1, math.floor(R / 3) do
				local x, z = math.floor((pick(p, 20 + i) - 0.5) * R), math.floor((pick(p, 40 + i) - 0.5) * R)
				for y = math.floor(R * 1.9) - sunk, 2, -1 do
					if p:get(x, y, z) == "air" then p:set(x, y + 1, z, "marrow_glow") break end
				end
			end
			if habited and R > 5 then p:set(1, 1, -2, "bone_nest") end
		end
	end

	return { chance = 0.85, kinds = {
		{ weight = 26, radius = 21, height = 30, build = ribs }, { weight = 18, radius = 21, height = 18, build = spine },
		{ weight = 20, radius = 14, span = 28, height = 16, build = hand },
		{ weight = 18, radius = 6, height = 9, build = skull(4.5,
			1) },
		{ weight = 13, radius = 10, height = 17, build = skull(8.5, 3) }, { weight = 7, radius = 16, height = 27,
			build = skull(14.5, 5) },
	} }
end
