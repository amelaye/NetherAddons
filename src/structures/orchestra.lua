-- L'ORCHESTRE DES CÔTES. Cinq côtes dressées en demi-cercle devant des gradins vides. Une stèle porte cinq encoches
-- lumineuses, de gauche à droite : la hauteur de chacune désigne la côte à frapper. Le public manque, pas la musique.
local floor, abs = math.floor, math.abs
local SCALE = { 0, 3, 5, 7, 10 } -- de la plus grande côte (grave) à la plus petite

return function(kit)
	local craft = kit.craft
	local M = { biome = "titans" }

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 13, tall = 17, drop = 7, rise = 5, below = 7 })
	end
	M.order = function(site) -- cinq côtes, toutes différentes : une permutation tirée de la graine
		local left, order, seed = { 1, 2, 3, 4, 5 }, {}, site.seed
		for i = 5, 1, -1 do
			order[#order + 1] = table.remove(left, seed % i + 1)
			seed = floor(seed / i) + i
		end
		return order
	end
	local function foot(i) -- pied de la côte i, en arc au fond
		local a = math.pi * (1.12 + 0.19 * (i - 1))
		return floor(9 * math.cos(a) + 0.5), floor(9 * math.sin(a) + 0.5)
	end

	function M.build(p, site)
		p:draw(-14, -7, -14, 14, 0, 14, function(x, y, z)
			local r = math.sqrt(x * x + z * z)
			if r > 14 + y * 0.5 + p:dice(x, y, z) then return end
			if y < 0 then return "ossuary_rock" end
			return r < 6.5 and ((x + z) % 2 == 0 and "slate_brick" or "bone_brick") or r > 12.5 and "slate_brick"
				or "bone_polished"
		end)
		p:draw(-13, 1, -13, 13, 16, 13, function(x, _, z) if x * x + z * z < 170 then return "air" end end)
		-- gradins, côté +z
		for step = 0, 2 do for x = -11, 11 do for z = 7 + step * 2, 8 + step * 2 do
			local r = math.sqrt(x * x + z * z)
			if r < 13.5 and r > 7.5 and abs(x) > 1 then
				for y = 1, step do p:set(x, y, z, "slate_brick") end
				p:set(x, step + 1, z, "stairs:slab_netheraddons_bone_polished")
			end
		end end end
		for i = 1, 5 do
			local x, z = foot(i)
			local h, lean = 17 - 2.3 * i, 0.32
			craft.limb(p, { { x, -2, z }, { x * 1.02, h * 0.45, z * 1.02 }, { x * (1 - lean), h * 0.8, z * (1 - lean) },
				{ x * (1 - 2 * lean), h, z * (1 - 2 * lean) } }, 1.5 - i * 0.08, 0.7, { bone = "singing_bone", tag = "rib" .. i })
			p:set(floor(x * 0.72), 0, floor(z * 0.72), "marrow_lamp") -- feux de rampe
		end
		-- La stèle : une rangée par rang de côte, une colonne par note
		local order = M.order(site)
		for x = -4, 4 do for y = 1, 7 do p:set(x, y, -12, "slate_brick") p:set(x, y, -13, "slate_brick") end end
		for n = 1, 5 do for rank = 1, 5 do
			p:set((n - 3) * 1, 1 + rank, -11, order[n] == rank and "marrow_lamp" or "bone_polished")
		end end
		for _, x in ipairs({ -3, 3 }) do for y = 1, 7 do p:set(x, y, -11, "slate_brick") end end
		-- la cache, sous le centre de la scène
		p:box(-2, -5, -2, 2, -1, 2, "bone_brick")
		p:box(-1, -4, -1, 1, -1, 1, "air")
		p:box(-1, 0, -1, 1, 0, 1, "bone_seal")
		p:set(-1, -3, 0, "marrow_lamp")
		p:chest(0, -4, 0, 0, { { "netheraddons:petrified_bone", 6, 16 }, { "netheraddons:mandible", 2, 4 },
			{ "netheraddons:ringing_vertebra", 2, 4 }, { "netheraddons:bone_meal", 6, 14 }, { "default:mese_crystal", 1, 3,
				0.4 },
			{ "default:gold_ingot", 2, 6, 0.7 }, { "netheraddons:bone_pick", 1, 1, 0.3 } })
		-- de quoi remonter
		for y = -4, -1 do p:set(1, y, 1, "copper_chain") end
	end

	local played = {}
	function M.is_open(site) return core.get_node(kit.world(site, 0, 0, 0)).name ~= "netheraddons:bone_seal" end
	function M.strike(site, i, pos)
		core.sound_play("netheraddons_bone_note", { pos = pos, gain = 1, pitch = 2 ^ (SCALE[i] / 12 - 0.9),
			max_hear_distance = 48 }, true)
		core.add_particlespawner({ amount = 10, time = 0.2, glow = 10, minpos = vector.offset(pos, -0.5, -0.5, -0.5),
			maxpos = vector.offset(pos, 0.5, 0.5, 0.5), minvel = { x = -1, y = 0, z = -1 }, maxvel = { x = 1, y = 2, z = 1 },
			minexptime = 0.4, maxexptime = 0.8, minsize = 1, maxsize = 2,
				texture = "netheraddons_spark.png^[colorize:#7FC4FF:200" })
		if M.is_open(site) then return false end
		local notes, order = played[site.key] or {}, M.order(site)
		played[site.key] = notes
		notes[#notes + 1] = i
		if #notes > 5 then table.remove(notes, 1) end
		for k = 1, 5 do if notes[k] ~= order[k] then return false end end
		played[site.key] = nil
		core.after(1.5, function()
			local cells = {}
			for x = -1, 1 do for z = -1, 1 do cells[#cells + 1] = kit.world(site, x, 0, z) end end
			core.bulk_set_node(cells, { name = "air" })
			core.sound_play("netheraddons_seal", { pos = cells[5], gain = 1, max_hear_distance = 40 }, true)
			if netheraddons.on_discovery then netheraddons.on_discovery("orchestra", cells[5]) end
		end)
		return true
	end
	-- Quelle côte ? La plus proche par le pied et le corps, dans le repère du lieu
	function M.rib_at(site, pos)
		for _, c in ipairs(kit.structures.plan(site).cells) do
			if c.what and c.x == pos.x and c.y == pos.y and c.z == pos.z then return tonumber(c.what:match("^rib(%d)$")) end
		end
	end
	local function touch(pos)
		local site = kit.site_at(pos, "orchestra")
		local i = site and M.rib_at(site, pos)
		if i then M.strike(site, i, pos) end
	end
	core.override_item("netheraddons:singing_bone", { on_punch = function(pos) touch(pos) end,
		on_rightclick = function(pos) touch(pos) end })

	M.views = { outside = { orbit = { 0, 5, 0 }, from = { 0.5, 1 }, reach = { 20, 24 }, up = { 6, 9 } },
		inside = { eye = { 3, 4, 9 }, target = { -1, 4, -10 }, zoom = 1.1 } }
	return M
end
