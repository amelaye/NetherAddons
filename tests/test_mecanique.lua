local T = ...

local function env(opts)
	local e = T.env(opts)
	core.registered_nodes = setmetatable({}, { __index = function(_, name)
		return e.nodes[name] or name == "air" and { walkable = false } or name:sub(1, 13) ~= "netheraddons:" and {} or nil
	end })
	core.get_gametime = function() return e.time or 0 end
	core.wallmounted_to_dir = function(p)
		return ({ [2] = { x = 1, y = 0, z = 0 }, [3] = { x = -1, y = 0, z = 0 }, [4] = { x = 0, y = 0, z = 1 },
			[5] = { x = 0, y = 0, z = -1 } })[p]
	end
	core.dir_to_wallmounted = function(d) return d.x > 0 and 2 or d.x < 0 and 3 or d.z > 0 and 4 or 5 end
	core.hash_node_position = function(p) return p.x .. "," .. p.y .. "," .. p.z end
	return e
end
local function site_of(kind, reach, seed, turn)
	return { x = 0, y = 0, z = 0, turn = turn or 0, seed = seed or 4242, kind = kind,
		key = kind .. ":" .. (seed or 0) .. (turn or 0),
		minp = { x = -reach, y = -18, z = -reach }, maxp = { x = reach, y = 48, z = reach } }
end

T.describe("Horloge Zéro", function()
	-- Le bâtiment vu par un marcheur : ce qui est plein, ce qui se traverse, ce qui se grimpe
	local function walker(site, open)
		local solid, climb, gates = {}, {}, {}
		local function key(x, y, z) return (x + 60) * 65536 + (y + 60) * 256 + z + 60 end
		for _, c in ipairs(netheraddons.structures.plan(site).cells) do
			local def, k = core.registered_nodes[c[6]], key(c.x, c.y, c.z)
			solid[k] = def.walkable ~= false and c[6] ~= "air"
			if def.climbable then climb[k] = true end
			local gate = c.what and tonumber(c.what:match("^gate(%d)$"))
			if gate then gates[gate], solid[k] = (gates[gate] or 0) + 1, not open[gate] end
		end
		local function full(x, y, z)
			local s = solid[key(x, y, z)]
			if s == nil then return y < 0 end -- hors du plan : le sol des environs
			return s
		end
		-- Où peut-on aller à pied depuis (x, y, z), sans creuser ni poser ? Marches d'un bloc, chutes de trois
		return function(x, y, z)
			local seen, queue = { [key(x, y, z)] = true }, { { x, y, z } }
			local function visit(a, b, c)
				if math.abs(a) > 50 or math.abs(c) > 54 or b < -13 or b > 30 or full(a, b, c) or full(a, b + 1, c) then return end
				local k = key(a, b, c)
				if not seen[k] then seen[k] = true queue[#queue + 1] = { a, b, c } end
			end
			local head = 1
			while queue[head] do
				local a, b, c = unpack(queue[head])
				head = head + 1
				local k = key(a, b, c)
				if climb[k] or climb[key(a, b - 1, c)] then visit(a, b + 1, c) visit(a, b - 1, c) end
				if not full(a, b - 1, c) and not climb[k] then
					visit(a, b - 1, c)
				else
					for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
						visit(a + d[1], b, c + d[2])
						if not full(a, b + 2, c) then visit(a + d[1], b + 1, c + d[2]) end
					end
				end
			end
			return function(a, b, c) return seen[key(a, b, c)] == true end
		end, gates
	end
	local PLACES = { quay = { 0, 1, 31 }, archives = { -28, 1, 3 }, clocks = { 0, 1, -28 }, foundry = { 31, 1, 0 },
		hall = { 6, 1, 6 }, outside = { 0, 1, 45 } }

	T.it("à chaque heure, tout se rejoint à pied depuis l'allée, et de partout on ressort", function()
		env()
		local clock = netheraddons.structures.kinds.clockzero
		for state = 0, 1 do
			local from, gates = walker(site_of("clockzero", 54), clock.OPEN[state])
			for i = 1, 8 do T.ok((gates[i] or 0) >= 8, "porte " .. i .. " : " .. (gates[i] or 0) .. " blocs") end
			for start, a in pairs(PLACES) do
				local reached = from(unpack(a))
				for goal, b in pairs(PLACES) do
					T.ok(reached(unpack(b)), ("heure %d : de %s à %s"):format(state, start, goal))
				end
			end
		end
	end)
	T.it("les portes ferment vraiment : tout clos, un pavillon est isolé ; et chacune sert à une heure", function()
		env()
		local clock = netheraddons.structures.kinds.clockzero
		local from = walker(site_of("clockzero", 54), {})
		local inside = from(unpack(PLACES.archives))
		T.ok(not inside(unpack(PLACES.hall)) and not inside(unpack(PLACES.clocks)) and not inside(unpack(PLACES.quay)),
			"une fuite dans les tubes")
		for i = 1, 8 do T.ok(clock.OPEN[0][i] ~= clock.OPEN[1][i], "porte " .. i .. " toujours dans le même état") end
	end)
	T.it("galerie du cadran, fosse et archives : on y monte, on en ressort", function()
		env()
		local from = walker(site_of("clockzero", 54), netheraddons.structures.kinds.clockzero.OPEN[0])
		T.ok(from(unpack(PLACES.quay))(-7, 17, 39), "la galerie derrière le cadran")
	end)
	T.it("trois ressorts, un soleil, un iris, une armoire secrète, un ordre sur le bureau, quel que soit le quart de tour",
		function()
			env()
			local clock = netheraddons.structures.kinds.clockzero
			for turn = 0, 3 do
				local site = site_of("clockzero", 54, 7, turn)
				local tags, out = {}, 0
				for _, c in ipairs(netheraddons.structures.plan(site).cells) do
					if c.what then tags[c.what] = (tags[c.what] or 0) + 1 end
					if math.abs(c.x) > 54 or math.abs(c.z) > 54 or c.y < -18 or c.y > 48 then out = out + 1 end
				end
				T.eq(out, 0, "blocs hors de l'emprise")
				T.eq(tags.spring, 3) T.eq(tags.secret, 2) T.eq(tags.order, 1) T.eq(tags.wake, 1) T.eq(tags.punch, 1)
				T.ok(tags.iris > 50 and tags.sun > 30 and tags.star > 60, "ciel incomplet")
				local at = {}
				for _, c in ipairs(clock.tagged(site, "spring")) do at[c.x .. "," .. c.y .. "," .. c.z] = true end
				for i = 2, 4 do
					local p = netheraddons.structures.world(site, clock.spring_pos(i))
					T.ok(at[p.x .. "," .. p.y .. "," .. p.z], "ressort " .. i .. " introuvable")
				end
			end
		end)
	T.it("tiroirs : un numéro chacun, et le premier existe", function()
		env()
		local clock, seen, count = netheraddons.structures.kinds.clockzero, {}, 0
		for _, c in ipairs(netheraddons.structures.plan(site_of("clockzero", 54)).cells) do
			if c.what == "drawer" then
				local n = T.ok(clock.drawer_number(c.x, c.y, c.z), "tiroir sans numéro")
				T.ok(not seen[n], "numéro en double : " .. n)
				seen[n], count = true, count + 1
			end
		end
		T.ok(seen[0], "le tiroir 0000 est absent")
		T.ok(count > 120, count .. " tiroirs")
	end)
	T.it("l'heure : quatre-vingt-dix secondes, deux dispositions, aiguilles continues", function()
		local e = env()
		local clock = netheraddons.structures.kinds.clockzero
		clock.is_noon = function() return false end
		local site, last = site_of("clockzero", 54), nil
		for t = 0, 1080 do
			e.time = t
			local hour, left = clock.clock()
			T.eq(hour, math.floor(t / 90))
			T.ok(left > 0 and left <= 90)
			local h, m = clock.hands(site)
			T.ok(h >= 0 and h < 1 and m >= 0 and m < 1)
			if last then T.ok((h - last) % 1 < 0.002, "l'aiguille des heures saute") end
			last = h
		end
		e.time = 0
		T.eq(clock.wanted(site, 1), true)
		e.time = 90
		T.eq(clock.wanted(site, 1), false)
		clock.is_noon = function() return true end
		for i = 1, 8 do T.eq(clock.wanted(site, i), true) end
	end)
end)

T.describe("Contremaître Zéro", function()
	T.it("chaque ordre laisse au moins deux secondes, et se juge d'une seule façon", function()
		env()
		local count = 0
		for name, order in pairs(netheraddons.structures.kinds.clockzero.ORDERS) do
			count = count + 1
			T.ok(order.time * 0.78 >= 2, name)
			T.ok((order.place ~= nil) ~= (order.fail ~= nil), name)
		end
		T.eq(count, 7)
	end)
end)

T.describe("petits lieux mécaniques", function()
	T.it("gare : le wagon avance de deux blocs par jour, arrive, puis repart", function()
		env()
		local station, site = netheraddons.structures.kinds.railless, site_of("railless", 30, 0)
		local docked, last = 0, nil
		for day = 0, 23 do
			station.now = function() return day * 86400 + 5000 end
			local z = station.goal(site)
			T.ok(z >= -15 and z <= 5)
			if last and z > last then T.eq(z - last, 2) end
			if station.days_left(site) == 0 then docked = docked + 1 end
			last = z
		end
		T.eq(docked, 4)
	end)
	T.it("manège : sept rangées d'ampoules, une sur dix encore allumée, un moteur, un guichet, douze montures", function()
		env()
		local rows, lit, all, tags = {}, 0, 0, {}
		for _, c in ipairs(netheraddons.structures.plan(site_of("carousel", 27)).cells) do
			local row = c.what and c.what:match("^bulb(%d)$")
			if row then
				rows[row], all = (rows[row] or 0) + 1, all + 1
				if c[6]:find("bulb_on") or c[6]:find("bulb_string$") then lit = lit + 1 end
			elseif c.what then tags[c.what] = (tags[c.what] or 0) + 1 end
		end
		for i = 1, 7 do T.ok(rows[tostring(i)], "rangée " .. i .. " vide") end
		T.ok(lit / all > 0.05 and lit / all < 0.16, ("%d allumées sur %d"):format(lit, all))
		T.eq(tags.engine, 1) T.eq(tags.booth, 1)
		T.eq(#netheraddons.structures.kinds.carousel.MOUNTS, 12)
	end)
	T.it("manège : le socle comble les creux et s'arrête au-dessus du manteau", function()
		-- roche sûre partout, sauf à droite où le manteau commence cinq blocs sous la place
		env({ cave = function(p) return p.x > 0 and p.y < -4 and 0.3 or 0.55 end })
		local left, right = 0, 0
		for _, c in ipairs(netheraddons.structures.plan(site_of("carousel", 27)).cells) do
			if c.x > 0 then right = math.min(right, c.y) else left = math.min(left, c.y) end
		end
		T.eq(left, -8) T.eq(right, -4)
	end)
	T.it("serre, hôpital, gare, manège : bâtis dans leur emprise", function()
		env({ cave = function() return 0.55 end }) -- roche sûre : les socles descendent jusqu'au bout
		-- rayon demandé à fit_flat, plus cinq : c'est l'emprise que les chunks voisins connaissent
		for kind, r in pairs({ greenhouse = 16, hospital = 16, railless = 22, carousel = 26 }) do
			local count = 0
			for _, c in ipairs(netheraddons.structures.plan(site_of(kind, r)).cells) do
				count = count + 1
				T.ok(math.abs(c.x) <= r and math.abs(c.z) <= r and c.y >= -9 and c.y <= 23, kind .. " déborde")
			end
			T.ok(count > 1500, kind .. " : " .. count)
		end
	end)
end)
