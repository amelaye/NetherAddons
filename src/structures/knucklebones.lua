-- LA PARTIE INTERROMPUE. Deux squelettes de géants, assis de part et d'autre de cinq osselets grands comme des
-- chariots. On peut finir la partie : tourner un osselet entraîne son voisin. Quand la moelle luit sur les cinq, la
-- main du perdant s'ouvre et lâche l'enjeu.
return function(kit)
	local craft = kit.craft
	local M = { biome = "titans" }
	local SPOTS = { { 0, 5 }, { 5, 1 }, { 3, -5 }, { -3, -5 }, { -5, 1 } } -- en cercle : chacun entraîne le suivant

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 16, tall = 24, drop = 8, rise = 5, below = 6 })
	end

	local function start_face(site, i) return math.floor(site.seed / 3 ^ i) % 3 end

	local function giant(p, side)
		local x = side * 13
		craft.blob(p, x, 1.5, 0, 3, 2.5, 5, "petrified_bone") -- bassin
		local spine = {}
		for i = 0, 6 do spine[#spine + 1] = { x + side * (0.6 * math.sin(i * 0.5)), 3 + 2 * i, 0 } end
		craft.limb(p, spine, 1.7, 1.5)
		for i = 0, 3 do for _, k in ipairs({ -1, 1 }) do
			craft.limb(p, { { x, 8 + 2 * i, 0 }, { x - side, 8 + 2 * i, k * 3.6 }, { x - side * 3.4, 7.2 + 2 * i, k * 2.6 } },
				0.9, 0.6)
		end end
		craft.skull(p, x - side, 16, 0, 4.4, { eyes = "marrow_lamp", turn = side == 1 and 3 or 1 })
		for y = 7, 13, 3 do p:set(x - side * 2, y, 0, "marrow_lamp") end -- la moelle, derrière les côtes
		-- jambes en tailleur
		for _, k in ipairs({ -1, 1 }) do
			craft.limb(p, { { x, 1.5, k * 3 }, { x - side * 6, 2.5, k * 8 }, { x - side * 4, 0.8, k * 1.5 } }, 1.5, 1.1)
		end
		-- bras : l'un posé sur le genou, l'autre en avant
		craft.limb(p, { { x, 14, 4 }, { x + side, 9, 7 }, { x - side * 4, 5, 8 } }, 1.2, 0.9)
		craft.limb(p, { { x, 14, -4 }, { x - side * 2, 10, -7 }, { x - side * 6, 8, -5 } }, 1.2, 0.9)
		craft.blob(p, x - side * 7, 8, -4.5, 2.2, 1.6, 2.2, "petrified_bone")
	end

	function M.build(p, site)
		p:draw(-20, -6, -13, 20, 0, 13, function(x, y, z)
			local d = (x / 20) ^ 2 + (z / 13) ^ 2
			if d > 1 + y * 0.04 then return end
			if y < 0 then return "ossuary_rock" end
			return d < 0.2 and "bone_polished" or p:dice(x, 0, z) < 0.4 and "funeral_moss" or "bone_dust"
		end)
		p:draw(-20, 1, -13, 20, 22, 13, function(x, _, z) if (x / 20) ^ 2 + (z / 13) ^ 2 < 1 then return "air" end end)
		giant(p, -1)
		giant(p, 1)
		for i, s in ipairs(SPOTS) do
			-- un osselet : deux bosses et un creux
			craft.blob(p, s[1] - 1.2, 1, s[2], 1.3, 1.2, 1.2, "bone_polished")
			craft.blob(p, s[1] + 1.2, 1, s[2], 1.3, 1.2, 1.2, "bone_polished")
			p:set(s[1], 2, s[2], "knuckle_face_" .. start_face(site, i))
		end
		-- l'enjeu, dans le poing fermé du géant de droite
		p.tag = "fist"
		p:box(4, 7, -7, 8, 10, -3, "bone_seal")
		p.tag = nil
		p:chest(6, 8, -5, 1, { { "netheraddons:petrified_bone", 8, 18 }, { "netheraddons:skull_shell", 2, 4 },
			{ "netheraddons:ringing_vertebra", 1, 3 }, { "default:gold_ingot", 3, 8 }, { "default:diamond", 1, 2, 0.35 },
			{ "netheraddons:marrow_lamp", 3, 6 } })
		p:set(6, 9, -4, "marrow_lamp")
		for _, c in ipairs({ { 0, 11 }, { 0, -11 }, { 9, 9 }, { -9, -9 }, { -9, 9 }, { 9, -9 }, { 0, 0 } }) do
			p:set(c[1], 0, c[2], "marrow_lamp") end
	end

	function M.face(site, i)
		return tonumber(core.get_node(kit.world(site, SPOTS[i][1], 2, SPOTS[i][2])).name:match("knuckle_face_(%d)"))
	end
	function M.is_won(site)
		for i = 1, 5 do if M.face(site, i) ~= 0 then return false end end
		return true
	end
	function M.is_open(site) return core.get_node(kit.world(site, 4, 7, -7)).name ~= "netheraddons:bone_seal" end
	function M.toss(site, i)
		if M.is_open(site) then return false end
		for _, k in ipairs({ i, i % 5 + 1 }) do
			local pos = kit.world(site, SPOTS[k][1], 2, SPOTS[k][2])
			core.set_node(pos, { name = "netheraddons:knuckle_face_" .. (M.face(site, k) + 1) % 3 })
			core.sound_play("netheraddons_bone_clack", { pos = pos, gain = 1, pitch = 0.6 + 0.1 * k, max_hear_distance = 30 },
				true)
		end
		if not M.is_won(site) then return false end
		core.after(1, function()
			kit.structures.repaint(site, function(c, here)
				return c.what == "fist" and here == "netheraddons:bone_seal" and "air" or nil
			end)
			local pos = kit.world(site, 6, 8, -5)
			core.sound_play("netheraddons_seal", { pos = pos, gain = 1, pitch = 0.8, max_hear_distance = 48 }, true)
			if netheraddons.on_discovery then netheraddons.on_discovery("knucklebones", pos) end
		end)
		return true
	end
	for face = 0, 2 do
		core.override_item("netheraddons:knuckle_face_" .. face, { on_rightclick = function(pos)
			local site = kit.site_at(pos, "knucklebones")
			for i, s in ipairs(site and SPOTS or {}) do
				if vector.equals(kit.world(site, s[1], 2, s[2]), pos) then return M.toss(site, i) end
			end
		end })
	end

	M.views = { outside = { orbit = { 0, 8, 0 }, from = { 0.3, 1 }, reach = { 24, 28 }, up = { 3, 7 } },
		inside = { eye = { 0, 5, 11 }, target = { 5, 6, -6 }, zoom = 1.2 } }
	return M
end
