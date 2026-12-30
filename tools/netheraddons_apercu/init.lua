-- Génère quelques lieux et écrit leurs blocs, pour tools/apercu.lua.
-- na_apercu_only : vues voulues, séparées par des virgules.
local WIDE, HIGH = 122, 72 -- taille d'un extrait ; une vue peut en demander une autre (head.w, head.h)
local W, H = WIDE, HIGH
local describe = dofile(core.get_modpath("netheraddons_apercu") .. "/shapes.lua")
local na = netheraddons

-- Temps passé dans les générateurs du thread principal, sur des zones contiguës : proche d'une vraie exploration
local total = 0
core.register_on_mods_loaded(function()
	for i, f in ipairs(core.registered_on_generateds) do
		local wrapped = function(...)
			local t0 = core.get_us_time()
			f(...)
			total = total + core.get_us_time() - t0
		end
		core.callback_origins[wrapped] = core.callback_origins[f]
		core.registered_on_generateds[i] = wrapped
	end
end)

local function extract(file, minp, head)
	W, H = head.w or WIDE, head.h or HIGH
	local maxp = vector.offset(minp, W - 1, H - 1, W - 1)
	local vm = core.get_voxel_manip(minp, maxp)
	local emin, emax = vm:get_emerged_area()
	local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
	local data, light, param2 = vm:get_data(), vm:get_light_data(), vm:get_param2_data()
	local seen, nodes, cells = {}, {}, {}
	for z = minp.z, maxp.z do for y = minp.y, maxp.y do for x = minp.x, maxp.x do
		local i = area:index(x, y, z)
		local key = data[i] * 256 + param2[i]
		if not seen[key] then
			nodes[#nodes + 1] = describe(core.get_name_from_content_id(data[i]), param2[i])
			seen[key] = #nodes
		end
		local n = seen[key]
		cells[#cells + 1] = string.char(math.floor(n / 256), n % 256, math.floor(light[i] / 16))
	end end end
	head.w, head.h, head.nodes = W, H, nodes
	for _, e in ipairs(head.entities or {}) do
		local p = vector.floor(vector.add(minp, vector.new(e.x, e.y + 1, e.z)))
		local l = area:containsp(p) and math.floor(light[area:indexp(p)] / 16) or 8
		e.light = (math.max(l, e.glow or 0) / 15) ^ 1.15 * 0.97 + 0.05
	end
	local text = core.serialize(head):gsub("\n", " ")
	core.safe_file_write(core.get_worldpath() .. "/apercu_" .. file, text .. "\n" .. table.concat(cells))
	core.log("action", "[apercu] " .. file .. " " .. core.pos_to_string(vector.offset(minp, W / 2, 20, W / 2)))
end

-- Vues : chacune renvoie le centre de l'extrait (à 20 blocs du bas) et les indications de caméra --------------------

local function biome_cell(biome)
	local cell = na.regions:find_nearest(biome, 0, 0, 8)
	return cell, na.regions:stage_bounds(cell.stage)
end
local function around(cell, low, high, reach)
	return vector.new(cell.x - reach, low, cell.z - reach), vector.new(cell.x + reach, high, cell.z + reach)
end
local function cavern(biome)
	local cell, low, high = biome_cell(biome)
	local best, best_noise
	for i = 0, 4000 do
		local p = vector.new(cell.x + (i * 37) % 161 - 80, low + 60 + (i * 53) % (high - low - 120),
			cell.z + (i * 71) % 161 - 80)
		local n = nether.mapgen.get_cave_perlin_at(p)
		if not best or n > best_noise then best, best_noise = p, n end
	end
	while nether.mapgen.get_cave_perlin_at(best) > nether.mapgen.TCAVE do best.y = best.y - 1 end
	best.y = best.y + 1
	return best, {}
end
local function lake(biome)
	local best
	local cell, low, high = biome_cell(biome)
	for _, l in ipairs(na.lakes.list(around(cell, low, high, 300))) do
		if l.biome == biome and (not best or l.rx * l.rz > best.rx * best.rz) then best = l end
	end
	if not best then return cavern(biome) end
	return vector.new(best.x, best.level + 1, best.z), { lake = { math.floor(best.rx), math.floor(best.rz) } }
end

-- Le plus proche grand ossement d'une sorte (numéro dans src/biomes/titans/bones.lua)
local function relic(kind, biome)
	local cell, low, high = biome_cell(biome or "titans")
	for _, r in ipairs(na.relics.list(around(cell, low, high, 200))) do
		if r.kind == kind then
			-- de face : +z dans le repère de l'os
			local face = ({ [0] = math.pi / 2, 0, -math.pi / 2, math.pi })[r.turn]
			local size = r.reach
			return vector.new(r.x, r.y, r.z), { orbit = { x = W / 2 + 0.5, y = 20 + size * 0.7, z = W / 2 + 0.5,
				reach = { size * 1.6, size * 2, size * 2.4 }, up = { 0, 4, 8 }, wide = 0.5, from = face + 0.5 } }
		end
	end
end

local views = {
	sulfur = function() return lake("sulfur") end, sulfur2 = function() return cavern("sulfur") end,
	titans = function() return cavern("titans") end,
	titans2 = function() return relic(1) end, titans3 = function() return relic(6) end,
		titans4 = function() return relic(3) end,
	dune = function() return relic(1, "obsidian") end, pillars = function() return relic(3, "obsidian") end,
	pillars2 = function() return relic(4, "obsidian") end, arch = function() return relic(5, "obsidian") end,
	bolt = function() return relic(6, "obsidian") end,
	cogwheel = function() return relic(1, "mechanical") end, cogtrain = function() return relic(2, "mechanical") end,
	spring = function() return relic(3, "mechanical") end, boiler = function() return relic(4, "mechanical") end,
	crane = function() return relic(5, "mechanical") end, pipe = function() return relic(6, "mechanical") end,
	scrapheap = function() return relic(7, "mechanical") end,
	titans5 = function() return relic(2) end, obsidian = function() return cavern("obsidian") end,
	mechanical = function() return cavern("mechanical") end, entrails = function() return lake("entrails") end,
	abyss = function() return lake("abyss") end, abyss2 = function() return cavern("abyss") end,
	terraces = function()
		local best
		local cell, low, high = biome_cell("sulfur")
		local list = na.terraces.list(around(cell, low, high, 300))
		core.log("action", ("[apercu] %d terrasses et %d lacs dans la région"):format(#list,
			#na.lakes.list(around(cell, low, high, 300))))
		for _, t in ipairs(list) do if not best or t.width > best.width then best = t end end
		if not best then return nil end
		return vector.new(math.floor(best.x + best.ax * 18), best.level[4], math.floor(best.z + best.az * 18)),
			{ orbit = { x = W / 2, y = 20, z = W / 2, reach = { 20, 26, 32 }, up = { 6, 10, 15 }, wide = 0.6,
				from = math.atan2(best.az, best.ax) } }
	end,
}

-- Créatures : une scène dégagée dans une caverne. { nom, x, z, lacet en degrés, image de l'animation, peau }
local TROUPES = {
	bestiaire = { { "skull_bearer", -4, -1, 215, 10 }, { "marrow_cruncher", -1.6, -2.4, 160, 36 }, { "bell_spine", 0.4,
		0.5, 190, 60 },
		{ "gravedigger", 3, 0.5, 205, 1 } },
	acheve = { { "unfinished", 0, 5.5, 180, 70 }, { "unfinished_arm", -3.6, 5, 195, 8 }, { "unfinished_arm", 3.6, 5, 165,
		62 } },
	acheve2 = { { "unfinished", 0, 5.5, 180, 235 }, { "shade_slug", -3, 0, 200, 10 } },
	souffleur = { { "glassblower", -2.6, 1.5, 200, 80 }, { "glassblower", 1.8, 1.5, 165, 164 },
		{ "faceless_merchant", 4.8, 0.5, 215, 20 } },
	desert = { { "glass_scorpion", -3.8, -1.5, 215, 10 }, { "glass_scorpion", -1, -2, 160, 10, "glass_scorpion_ashen" },
		{ "ash_dervish", 1.8, -0.5, 200, 10 }, { "ash_dervish", 4.4, 0.5, 170, 50 }, { "thunder_worm", 0.2, 6, 180, 50 } },
	ateliers = { { "riveter", -4.2, -1.5, 215, 10 }, { "riveter", -1.8, 1.5, 40, 100 },
		{ "number_seven", 0.4, -1.5, 190, 14 },
		{ "gardener", 2.4, -0.5, 170, 20 }, { "magnetar", 4.4, 0, 200, 10 }, { "magnetar", 5.6, 3, 160, 30, "magnetar_blue" },
		{ "filings_rat", -0.9, -3.6, 235, 45 }, { "filings_rat", 1.6, -3.8, 130, 48 },
		{ "number_seven", -2.6, -3, 200, 200 } },
	zero = { { "foreman", -4.4, 5, 195, 80 }, { "foreman", 0.4, 5, 180, 170 }, { "foreman", 5, 5.5, 165, 280 },
		{ "number_seven", -1.8, -0.5, 190, 120 } },
	zero2 = { { "foreman", -4.4, 5, 195, 30 }, { "foreman", 0.4, 5, 180, 208 }, { "foreman", 5, 5.5, 165, 348 },
		{ "number_seven", -1.8, -0.5, 190, 120 } },
	boss = { { "lady_vitriol", -3.4, 3.5, 215, 70, "lady_vitriol_green" },
		{ "lady_vitriol", 3.6, 4, 140, 150, "lady_vitriol_red" },
		{ "shade_slug", 0, -2.5, 200, 10 } },
	creatures = { { "shade_slug", -3.6, -1.5, 238, 50 }, { "steam_toad", -1.4, -0.5, 155, 1 },
		{ "one_eyed_wader", 1.4, 1, 212, 60 }, { "gall_wraith", 3.7, -1, 165, 20 } },
	creatures2 = { { "shade_slug", -3.4, -2.5, 40, 10, "shade_slug_light" },
		{ "shade_slug", -1.4, -2, 70, 50, "shade_slug_ice" },
		{ "shade_slug", 0.8, -2, 120, 80, "shade_slug_obsidian" }, { "shade_slug", 3, -2.5, 145, 10, "shade_slug_coal" },
		{ "steam_toad", -3, 2.5, 200, 92 }, { "one_eyed_wader", 3, 2.5, 120, 121 } },
}
for name, troupe in pairs(TROUPES) do
	views[name] = function()
		local entities, dark = {}, false
		for i, t in ipairs(troupe) do
			entities[i] = { mesh = "netheraddons_" .. t[1] .. ".b3d",
				textures = { "netheraddons_" .. (t[6] or t[1]) .. ".png" },
				x = W / 2 + 0.5 + t[2], y = 21, z = W / 2 + 0.5 + t[3], yaw = math.rad(t[4]), frame = t[5], glow = 6,
				alpha = t[1] == "gall_wraith" and 0.6 or nil }
			dark = dark or t[1] == "glassblower" or t[1] == "glass_scorpion" or t[1] == "foreman" or t[1] == "riveter"
		end
		return (cavern("sulfur")), { entities = entities, zoom = 0.68,
			camera = { x = W / 2 + 0.5, y = 23.9, z = W / 2 - 7.5, yaw = math.pi / 2, pitch = -0.17 },
			prepare = function(minp)
				local c = vector.offset(minp, W / 2, 20, W / 2)
				for x = -12, 12 do for z = -11, 14 do for y = 0, 9 do
					core.set_node(vector.offset(c, x, y, z), { name = y > 0 and "air" or dark and "netheraddons:black_sand"
						or (x * x + z * 3) % 7 < 3 and "netheraddons:sulfur_mud" or "netheraddons:sulfur_crust" })
				end end end
				for x = -9, 9, 6 do for z = -9, 9, 6 do
					core.set_node(vector.offset(c, x, 9, z), { name = "netheraddons:lampion_cap" })
				end end
			end }
	end
end

-- Ossements seuls, sur une scène dégagée : { sorte, x, z, graine }
views.osteo = function()
	return (cavern("titans")), { zoom = 0.9,
		camera = { x = W / 2 + 0.5, y = 36, z = W / 2 + 54, yaw = -math.pi / 2, pitch = -0.2 },
		prepare = function(minp)
			local c = vector.offset(minp, W / 2, 20, W / 2)
			local vm = core.get_voxel_manip(vector.offset(minp, 2, 14, 2), vector.offset(minp, W - 3, H - 3, W - 3))
			local e0, e1 = vm:get_emerged_area()
			local area, data = VoxelArea:new({ MinEdge = e0, MaxEdge = e1 }), vm:get_data()
			local air, dust = core.get_content_id("air"), core.get_content_id("netheraddons:bone_dust")
			local lamp = core.get_content_id("netheraddons:marrow_lamp")
			for i in area:iterp(vector.offset(minp, 2, 14, 2), vector.offset(minp, W - 3, H - 3, W - 3)) do
				local p = area:position(i)
				data[i] = p.y == c.y and p.x % 9 == 0 and p.z % 9 == 0 and lamp or p.y <= c.y and dust or p.y > minp.y + H - 6
					and p.x % 5 == 0 and p.z % 5 == 0 and lamp or air
			end
			for _, o in ipairs({ { 1, -34, 0, 11 }, { 6, 2, -14, 5 }, { 5, 22, 8, 8 }, { 4, 34, 18, 3 }, { 3, 38, -10, 2 },
				{ 2, -12, 14, 4 }, { 3, 2, 22, 9 } }) do
				local r = { x = c.x + o[2], y = c.y, z = c.z + o[3], turn = 0, seed = o[4], biome = "titans", kind = o[1] }
				for _, q in ipairs(na.relics.plan(r).cells) do
					if area:containsp(q) then data[area:indexp(q)] = q[4] end
				end
			end
			vm:set_data(data)
			vm:set_lighting({ day = 0, night = 0 })
			vm:calc_lighting()
			vm:write_to_map()
		end }
end

local n_lit = { ["netheraddons:bulb_off"] = "netheraddons:bulb_on",
	["netheraddons:bulb_string_off"] = "netheraddons:bulb_string" }
-- Petites structures : la plus proche de chaque sorte, dehors puis dedans
for _, kind in ipairs({ "baths", "caravan", "maw", "alembic", "orchestra", "chalet", "knucklebones", "nave",
	"palace", "black_lighthouse", "glass_caravan", "fulgurite_garden", "clockzero",
	"railless", "greenhouse", "hospital", "carousel" }) do
	local function find()
		local best, best_d
		local home = na.regions:find_nearest(na.structures.kinds[kind].biome, 0, 0, 8)
		for i = -3, 3 do for j = -3, 3 do
			for _, s in ipairs(na.structures.sites(na.regions:cell(home.stage, home.cx + i, home.cz + j))) do
				local d = (s.x - home.x) ^ 2 + (s.z - home.z) ^ 2
				if s.kind == kind and (not best or d < best_d) then best, best_d = s, d end
			end
		end end
		return best
	end
	for suffix, where in pairs({ [""] = "outside", ["2"] = "inside", nave = "nave", dorm = "dorm", herbs = "herbs",
		spire = "spire", garden = "garden", combat = "combat",
		lantern = "lantern", crypt = "crypt", head = "head",
		court = "court", wave = "wave", banquet = "banquet", below = "below", furnace = "furnace", under = "under",
		dial = "dial", back = "back", sky = "sky", noon = "noon", quay = "quay", archives = "archives", clocks = "clocks",
		office = "office", foundry = "foundry", ring = "ring", ride = "ride", lit = "lit" }) do
		views[kind .. suffix] = function()
			local s = find()
			if not s then return nil end
			local head = na.structures.preview(s, where, W)
			-- le phare se montre allumé, comme en pleine tempête
			if kind == "black_lighthouse" and where == "outside" then head.prepare = function()
				for _, c in ipairs(na.structures.plan(s).cells) do
					if c.what == "fire" then core.set_node(c, { name = "netheraddons:beacon_lit" }) end
				end
			end end
			-- midi : le ciel allumé, comme après les douze coups
			if kind == "clockzero" and where == "noon" then head.prepare = function()
				for _, c in ipairs(na.structures.plan(s).cells) do
					if c.what == "star" then core.set_node(c, { name = "netheraddons:star_lit" })
					elseif c.what == "sun" then core.set_node(c, { name = "netheraddons:sun_noon" }) end
				end
			end end
			-- la fête au septième tour
			if kind == "carousel" and where ~= "inside" then head.prepare = function()
				for _, c in ipairs(na.structures.plan(s).cells) do
					if c.what and c.what:find("^bulb") then
						core.set_node(c, { name = n_lit[c[6]] or c[6], param2 = c[5] })
					end
				end
			end end
			return vector.new(s.x, s.y, s.z), head
		end
	end
end

core.after(0, function()
	local only = core.settings:get("na_apercu_only")
	local order = only and only ~= "" and only:split(",") or { "sulfur", "sulfur2", "terraces", "creatures",
		"creatures2", "baths", "baths2", "caravan", "caravan2", "maw", "maw2", "titans", "obsidian", "mechanical",
		"entrails", "abyss", "abyss2" }
	local index = 0
	local function next_view()
		index = index + 1
		local name = order[index]
		if not name then
			local s = na.mapgen_stats
			core.log("action", ("[apercu] %d chunks, %.1f ms chacun pour nous, %.1f ms pour nether"):format(s.chunks,
				s.time_us / 1000 / s.chunks, (total - s.time_us) / 1000 / s.chunks))
			local parts = {}
			for part, us in pairs(s.parts) do parts[#parts + 1] = ("%s %.1f"):format(part, us / 1000 / s.chunks) end
			table.sort(parts)
			core.log("action", "[apercu] détail : " .. table.concat(parts, ", "))
			return core.request_shutdown()
		end
		W, H = WIDE, HIGH
		local center, head = views[name]()
		if not center then
			core.log("action", "[apercu] " .. name .. " : aucun lieu trouvé")
			return core.after(0, next_view)
		end
		local wide, tall = head.w or W, head.h or H
		local minp = vector.offset(center, -wide / 2, -(head.down or 20), -wide / 2)
		core.emerge_area(minp, vector.offset(minp, wide - 1, tall - 1, wide - 1), function(_, _, remaining)
			if remaining > 0 then return end
			if head.prepare then head.prepare(minp) end
			head.prepare = nil
			core.after(head.lake and 0 or 1, function() -- laisser l'eau des vasques couler
				extract(name, minp, head)
				core.after(0, next_view)
			end)
		end)
	end
	next_view()
end)
