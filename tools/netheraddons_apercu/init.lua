-- Génère quelques lieux et écrit leurs blocs, pour tools/apercu.lua.
-- na_apercu_only : vues voulues, séparées par des virgules.
local W, H = 112, 72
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
local MARSH_FOG = { 178, 138, 40, 60, 0.12 }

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

local views = {
	sulfur = function() return lake("sulfur") end, sulfur2 = function() return cavern("sulfur") end,
	titans = function() return cavern("titans") end, obsidian = function() return cavern("obsidian") end,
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
		local entities = {}
		for i, t in ipairs(troupe) do
			entities[i] = { mesh = "netheraddons_" .. t[1] .. ".b3d",
				textures = { "netheraddons_" .. (t[6] or t[1]) .. ".png" },
				x = W / 2 + 0.5 + t[2], y = 21, z = W / 2 + 0.5 + t[3], yaw = math.rad(t[4]), frame = t[5], glow = 6,
				alpha = t[1] == "gall_wraith" and 0.6 or nil }
		end
		return (cavern("sulfur")), { entities = entities, zoom = 0.68, fog = { 178, 138, 40, 150, 0.2 },
			camera = { x = W / 2 + 0.5, y = 23.9, z = W / 2 - 7.5, yaw = math.pi / 2, pitch = -0.17 },
			prepare = function(minp)
				local c = vector.offset(minp, W / 2, 20, W / 2)
				for x = -12, 12 do for z = -11, 14 do for y = 0, 9 do
					core.set_node(vector.offset(c, x, y, z), { name = y > 0 and "air" or (x * x + z * 3) % 7 < 3
						and "netheraddons:sulfur_mud" or "netheraddons:sulfur_crust" })
				end end end
				for x = -9, 9, 6 do for z = -9, 9, 6 do
					core.set_node(vector.offset(c, x, 9, z), { name = "netheraddons:lampion_cap" })
				end end
			end }
	end
end

-- Petites structures : la plus proche de chaque sorte, dehors puis dedans
for _, kind in ipairs({ "baths", "caravan", "maw", "alembic" }) do
	local function find()
		local best, best_d
		local home = na.regions:find_nearest("sulfur", 0, 0, 8)
		for i = -3, 3 do for j = -3, 3 do
			for _, s in ipairs(na.structures.sites(na.regions:cell(1, home.cx + i, home.cz + j))) do
				local d = (s.x - home.x) ^ 2 + (s.z - home.z) ^ 2
				if s.kind == kind and (not best or d < best_d) then best, best_d = s, d end
			end
		end end
		return best
	end
	for suffix, where in pairs({ [""] = "outside", ["2"] = "inside", nave = "nave", dorm = "dorm", herbs = "herbs",
		spire = "spire", garden = "garden", combat = "combat" }) do
		views[kind .. suffix] = function()
			local s = find()
			if not s then return nil end
			local head = na.structures.preview(s, where, W)
			if na.structures.kinds[kind].big then head.fog = { 178, 138, 40, na.ambiance.moods.sulfur.open, 0.12 } end
			if where == "combat" then
				-- deuxième phase : verre ambré, acide monté, la Dame qui annonce une charge
				local p = na.structures.world(s, -2, 7.5, -3)
				head.entities = { { mesh = "netheraddons_lady_vitriol.b3d", textures = { "netheraddons_lady_vitriol_red.png" },
					frame = 150,
					x = p.x - s.x + W / 2 + 0.5, y = 26.5, z = p.z - s.z + W / 2 + 0.5, yaw = math.rad(225) + s.turn * math.pi / -2,
					glow = 9 } }
				head.prepare = function()
					local arena = na.structures.kinds.alembic
					for _, c in ipairs(na.structures.plan(s).cells) do
						if c.what == "glass" and arena.in_arena(s, c, true) then
							core.swap_node(c, { name = "netheraddons:amber_glass" })
						elseif c.what == "arena" and c[6] == "air" and c.y > s.y + 2 and c.y <= s.y + 6 then
							core.swap_node(c, { name = "netheraddons:acid_source" })
						end
					end
				end
			end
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
		local center, head = views[name]()
		if not center then
			core.log("action", "[apercu] " .. name .. " : aucun lieu trouvé")
			return core.after(0, next_view)
		end
		if na.regions:locate(center.x, center.y, center.z).biome == "sulfur" then head.fog = head.fog or MARSH_FOG end
		local minp = vector.offset(center, -W / 2, -20, -W / 2)
		core.emerge_area(minp, vector.offset(minp, W - 1, H - 1, W - 1), function(_, _, remaining)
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
