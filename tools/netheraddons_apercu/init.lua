-- Pour chaque biome : génère une grande caverne près du centre de la région la plus proche, et écrit ses blocs.
local W, H = 112, 72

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

core.after(0, function()
	local regions = netheraddons.regions
	-- « abyss* » : une seconde vue, dans la plus grande caverne au lieu du lac
	local order = { "sulfur", "titans", "obsidian", "mechanical", "entrails", "abyss", "abyss*" }
	local only = core.settings:get("na_apercu_only")
	if only and only ~= "" then order = only:split(",") end
	local index = 0
	local function next_biome()
		index = index + 1
		local biome = order[index]
		if not biome then
			local s = netheraddons.mapgen_stats
			core.log("action", ("[apercu] %d chunks, %.1f ms chacun pour nous, %.1f ms pour nether"):format(s.chunks,
				s.time_us / 1000 / s.chunks, (total - s.time_us) / 1000 / s.chunks))
			return core.request_shutdown()
		end
		local file, no_lake = biome:gsub("%*", "2"), biome:find("*", 1, true)
		biome = biome:gsub("%*", "")
		local cell = regions:find_nearest(biome, 0, 0, 8)
		local low, high = regions:stage_bounds(cell.stage)
		local best, view = nil, "auto"
		-- S'il y a des lacs : le plus grand, vu depuis sa rive la plus dégagée
		local lake
		for _, l in ipairs(netheraddons.lakes.list(vector.new(cell.x - 300, low, cell.z - 300),
				vector.new(cell.x + 300, high, cell.z + 300))) do
			if l.biome == biome and (not lake or l.rx * l.rz > lake.rx * lake.rz) then lake = l end
		end
		if lake and not no_lake then
			best = vector.new(lake.x, lake.level + 1, lake.z)
			view = ("lac,%d,%d"):format(math.floor(lake.rx), math.floor(lake.rz))
		else
			local best_noise
			for i = 0, 4000 do
				local p = vector.new(cell.x + (i * 37) % 161 - 80, low + 60 + (i * 53) % (high - low - 120),
					cell.z + (i * 71) % 161 - 80)
				local n = nether.mapgen.get_cave_perlin_at(p)
				if not best or n > best_noise then best, best_noise = p, n end
			end
			-- descendre au sol : au plus près du bas de la caverne
			while nether.mapgen.get_cave_perlin_at(best) > nether.mapgen.TCAVE do best.y = best.y - 1 end
			best.y = best.y + 1
		end
		local minp = vector.offset(best, -W / 2, -20, -W / 2)
		local maxp = vector.offset(minp, W - 1, H - 1, W - 1)
		core.emerge_area(minp, maxp, function(_, _, remaining)
			if remaining > 0 then return end
			local vm = core.get_voxel_manip(minp, maxp)
			local emin, emax = vm:get_emerged_area()
			local area = VoxelArea:new({ MinEdge = emin, MaxEdge = emax })
			local data, light = vm:get_data(), vm:get_light_data()
			local ids, names, cells = {}, {}, {}
			for z = minp.z, maxp.z do for y = minp.y, maxp.y do for x = minp.x, maxp.x do
				local i = area:index(x, y, z)
				local id = data[i]
				if not ids[id] then
					names[#names + 1] = core.get_name_from_content_id(id)
					ids[id] = #names
				end
				cells[#cells + 1] = string.char(ids[id], math.floor(light[i] / 16))
			end end end
			core.safe_file_write(core.get_worldpath() .. "/apercu_" .. file,
				W .. " " .. H .. " " .. view .. " " .. table.concat(names, ",") .. "\n" .. table.concat(cells))
			core.log("action", "[apercu] " .. file .. " " .. core.pos_to_string(best))
			core.after(0, next_biome)
		end)
	end
	next_biome()
end)
