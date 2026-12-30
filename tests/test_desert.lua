local T = ...

-- Blocs du jeu de base que les plans citent
local function env()
	local e = T.env()
	core.registered_nodes = setmetatable({}, { __index = function(_, name)
		return e.nodes[name] or name == "air" and { walkable = false } or name:sub(1, 13) ~= "netheraddons:" and {} or nil
	end })
	return e
end

T.describe("Palais Renversé", function()
	local site = { x = 0, y = -7000, z = 0, turn = 0, seed = 4242, depth = 44, wave = 7.5, kind = "palace",
		key = "palace:test",
		minp = { x = -53, y = -7066, z = -53 }, maxp = { x = 53, y = -6948, z = 53 } }
	T.it("quatre différences, une par salle, sur des meubles qui ont un double ; toutes finissent par sortir", function()
		env()
		local palace, seen, kinds = netheraddons.structures.kinds.palace, {}, 0
		for seed = 1, 60000, 211 do
			local list = palace.oddities({ seed = seed })
			T.eq(#list, 4)
			for i, o in ipairs(list) do
				local room, at = palace.ROOMS[i], false
				T.ok((o.x - room[1] * 25) ^ 2 + (o.z - room[2] * 25) ^ 2 < 55, "hors de la salle " .. i)
				for _, f in ipairs(palace.furniture(i)) do at = at or f[1] == o.x and f[2] == o.y and f[3] == o.z
					and f[4] == o.name end
				T.ok(at, "meuble absent")
				T.ok(o.other ~= o.name, "aucune différence")
				if not seen[i .. o.name] then seen[i .. o.name], kinds = true, kinds + 1 end
			end
		end
		T.ok(kinds >= 12, "seulement " .. kinds .. " différences possibles")
	end)
	T.it("le dessous est le miroir du dessus, à quatre meubles près ; un brasero et une rosace par salle", function()
		env()
		local palace = netheraddons.structures.kinds.palace
		local at, differ, tags = {}, {}, {}
		local plan = netheraddons.structures.plan(site)
		for _, c in ipairs(plan.cells) do
			at[c.x .. "," .. c.y - site.y .. "," .. c.z] = c
			if c.what then tags[c.what] = (tags[c.what] or 0) + 1 end
		end
		for _, c in ipairs(plan.cells) do
			local y, below = c.y - site.y, at[c.x .. "," .. site.y - c.y .. "," .. c.z]
			-- les meubles seulement : fenêtres, lustres et braseros changent exprès
			if y > 0 and core.registered_nodes[c[6]].can_dig and c.x ^ 2 + c.z ^ 2 > 17 ^ 2 and (not below
				or below[6] ~= c[6]) then
				differ[#differ + 1] = c
			end
		end
		T.eq(#differ, 4, "meubles différents de leur reflet")
		for _, o in ipairs(palace.oddities(site)) do
			local found = false
			for _, c in ipairs(differ) do found = found or c.x == o.x and c.y - site.y == o.y and c.z == o.z end
			T.ok(found, o.name)
		end
		for i = 1, 4 do
			T.eq(tags["brazier" .. i], 1)
			T.ok(tags["rosette" .. i] >= 9)
		end
		T.eq(tags.mirror, 4)
		T.eq(tags.door, 4 * 17, "portes de la Fournaise")
		T.eq(at["20,27,-20"][6], "netheraddons:spire_tip") -- la dernière flèche à prendre feu (M.TOP)
	end)
	T.it("les quatre miroirs réglés ramènent le rayon à son départ, un seul de travers l'en empêche", function()
		env()
		local palace = netheraddons.structures.kinds.palace
		local y = site.y + 1 - palace.HALL.h
		for wrong = 0, 4 do
			core.get_node = function(p)
				for i, m in ipairs(palace.MIRRORS) do
					if p.y == y and p.x == m[1] and p.z == m[2] then
						local right = m[1] * m[2] > 0
						if i == wrong then right = not right end
						return { name = "netheraddons:turning_mirror_" .. (right and "b" or "a") }
					end
				end
				return { name = "air" }
			end
			for _, d in ipairs({ { 0, 6, 1, 0 }, { 0, 6, -1, 0 }, { 6, 0, 0, 1 }, { 6, 0, 0, -1 }, { 0, -6, 1, 0 }, { -6, 0, 0,
				-1 } }) do
				local points, back = palace.trace_beam(site, { x = d[1], y = y, z = d[2] }, { x = d[3], z = d[4] })
				T.eq(back, wrong == 0, "miroir " .. wrong)
				T.ok(#points >= 2 and #points <= 6)
			end
		end
	end)
	T.it("la dalle fendue forme une étoile à neuf branches, sans tout emporter", function()
		env()
		local palace, cracked, whole = netheraddons.structures.kinds.palace, 0, 0
		for x = -36, 36 do for z = -36, 36 do if x * x + z * z < 1296 then
			if palace.crack(x, z) then cracked = cracked + 1 else whole = whole + 1 end
		end end end
		T.ok(cracked > 150 and cracked < whole / 4, cracked .. " / " .. whole)
	end)
end)

T.describe("petits lieux du désert", function()
	local function build(kind, seed, turn)
		local site = { x = 0, y = -7000, z = 0, turn = turn or 0, seed = seed, kind = kind, key = kind .. seed .. (turn
			or 0) }
		local at = {}
		local plan = netheraddons.structures.plan(site)
		for _, c in ipairs(plan.cells) do at[c.x .. "," .. c.y + 7000 .. "," .. c.z] = c[6] end
		return at, plan
	end
	-- Un joueur (deux blocs de haut, un bloc de saut) va-t-il du bord au coffre ?
	local function reach(at, start, chest, radius)
		local function free(x, y, z)
			local name = at[x .. "," .. y .. "," .. z]
			local def = name and core.registered_nodes[name]
			return not name and y > 0 or name == "air" or def and def.walkable == false or false
		end
		local queue, seen, head = { start }, {}, 1
		while queue[head] do
			local x, y, z = queue[head][1], queue[head][2], queue[head][3]
			head = head + 1
			if math.abs(x - chest[1]) + math.abs(y - chest[2]) + math.abs(z - chest[3]) <= 2 then return true end
			for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				for dy = 1, -3, -1 do
					local nx, ny, nz = x + d[1], y + dy, z + d[2]
					local key = nx .. "," .. ny .. "," .. nz
					if ny > 0 and nx * nx + nz * nz < radius * radius and not seen[key] and free(nx, ny, nz) and free(nx, ny + 1, nz)
						and (ny == 1 or not free(nx, ny - 1, nz)) and (dy < 1 or free(x, y + 2, z)) then
						seen[key] = true
						queue[#queue + 1] = { nx, ny, nz }
						break
					end
				end
			end
		end
		return false
	end
	T.it("jardin de fulgurites : le coffre est toujours accessible, et il faut un détour", function()
		env()
		for seed = 1, 40 do
			local at = build("fulgurite_garden", seed)
			T.ok(reach(at, { 0, 1, 18 }, { 2, 1, 0 }, 19), "labyrinthe fermé, graine " .. seed)
		end
	end)
	T.it("phare noir : on entre, le coffre est à portée, et le feu est au sommet", function()
		env()
		local at, plan = build("black_lighthouse", 7)
		T.ok(reach(at, { 0, 1, 9 }, { 0, 1, -3 }, 12), "entrée murée")
		local fire = 0
		for _, c in ipairs(plan.cells) do if c.what == "fire" then fire = fire + 1 T.eq(c[6],
			"netheraddons:beacon_cold") end end
		T.ok(fire >= 8, fire .. " blocs de feu")
	end)
	T.it("caravane : le coffre-fort est scellé de tous côtés", function()
		env()
		local at = build("glass_caravan", 3)
		local x, y, z
		for key, name in pairs(at) do if name == "default:chest" then
			local a, b, c = key:match("(.-),(.-),(.+)")
			if at[a .. "," .. b + 1 .. "," .. c] == "netheraddons:storm_glass" then x, y, z = tonumber(a), tonumber(b),
				tonumber(c) end
		end end
		T.ok(x, "coffre-fort absent")
		for _, d in ipairs({ { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }) do
			T.eq(at[x + d[1] .. "," .. y + d[2] .. "," .. z + d[3]], "netheraddons:storm_glass")
		end
	end)
end)

T.describe("désert", function()
	T.it("tempête : calme de 8 à 15 minutes, 20 s d'annonce, 90 s de rage", function()
		env()
		local storms = netheraddons.storms
		T.ok(storms.left >= 480 and storms.left <= 900, storms.left)
		storms.advance()
		T.eq(storms.phase, "warn")
		T.eq(storms.left, 20)
		storms.advance()
		T.ok(storms.is_raging())
		T.eq(storms.left, 90)
		storms.advance()
		T.ok(not storms.is_raging() and storms.left >= 480)
	end)
	T.it("marchand : trois offres connues, aucune ne revient avant cinq tempêtes", function()
		local e = env()
		local merchant, last = netheraddons.merchant, {}
		for _, o in ipairs(merchant.OFFERS) do
			for _, k in ipairs({ 1, 3 }) do
				T.ok(o[k]:sub(1, 13) ~= "netheraddons:" or e.items[o[k]] or e.nodes[o[k]], "objet inconnu : " .. o[k])
			end
		end
		for storm = 0, 30 do
			for i = 0, 2 do
				local index = (storm * 3 + i) % #merchant.OFFERS + 1
				T.ok(not last[index] or storm - last[index] >= 5, "offre " .. index)
				last[index] = storm
			end
		end
	end)
end)
