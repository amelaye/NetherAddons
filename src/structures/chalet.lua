-- LE CHALET DU CRÂNE. Une maison dans un crâne : feu allumé, table mise pour une personne, bouilloire tiède. Personne.
-- Rien à résoudre. Un endroit où souffler, dans un biome qui n'en offre aucun autre.
return function(kit)
	local craft = kit.craft
	local M = { biome = "titans" }
	local R = 12.5

	function M.fit(x, top, z, rnd)
		return kit.fit_flat(x, top, z, rnd, { radius = 12, tall = 25, drop = 7, rise = 6, below = 7 })
	end

	function M.build(p)
		p:draw(-13, -7, -15, 13, -1, 15, function(x, y, z)
			if (x / 13) ^ 2 + (z / 15) ^ 2 < 1 + y * 0.05 then return "ossuary_rock" end
		end)
		craft.skull(p, 0, -4, 0, R, { floor_y = 0, floor = "petrified_planks", eyes = "amber_glass", jaw = true })
		-- la mâchoire sert de porche ; une porte dans la bouche
		for x = -5, 5 do for y = 1, 4 do for z = 8, 13 do
			if p:get(x, y, z) == "air" then p:set(x, y, z, z == 10 and (x == 0 and y < 3 and "air" or "petrified_planks")
				or "air") end
		end end end
		for x = -2, 2 do p:set(x, 0, 15, "stairs:stair_netheraddons_bone_polished", 2) for y = 1, 3 do p:set(x, y, 15,
			"air") end end
		for _, x in ipairs({ -3, 3 }) do p:set(x, 1, 12, "marrow_lamp") end
		-- étage en demi-cercle, contre la nuque, échelle de chaîne
		p:draw(-11, 7, -13, 11, 7, 1, function(x, y, z)
			if p:get(x, y, z) == "air" and z < 0 then return z == -1 and "petrified_log" or "petrified_planks" end
		end)
		for y = 1, 8 do p:set(6, y, -4, "copper_chain") end
		-- cheminée : âtre, conduit qui sort par la fontanelle
		for x = -9, -7 do for y = 1, 19 do for z = -2, 0 do
			p:set(x, y, z, (x == -8 and z == -1 or x == -7 and z == -1 and y < 3) and "air" or "slate_brick")
		end end end
		p:set(-8, 0, -1, "slate_brick")
		p:set(-8, 1, -1, "cosy_fire")
		p:set(-7, 3, -1, "bone_polished")
		for _, x in ipairs({ -7, 7 }) do for z = 13, 16, 3 do p:set(x, 0, z, "marrow_lamp") end end
		p:set(0, 20, 0, "marrow_lamp")
		-- table pour une personne, fauteuil devant le feu, tapis
		for x = -5, -1 do for z = -3, 2 do if p:get(x, 1, z) == "air" then p:set(x, 1, z, "bone_rug") end end end
		p:set(-5, 1, 1, "stairs:stair_netheraddons_petrified_planks", 1)
		for x = 3, 4 do p:set(x, 1, 3, "stairs:slab_netheraddons_petrified_planks", 20) end
		p:set(5, 1, 3, "stairs:stair_netheraddons_petrified_planks", 1)
		p:set(3, 2, 3, "vessels:glass_bottle")
		p:set(4, 2, 3, "ossicle_flower")
		-- cuisine, étagères, coffre
		p:set(8, 1, 1, "default:furnace", 3)
		p:set(8, 1, 2, "copper_vat")
		for z = -1, 0 do if p:get(8, 1, z) == "air" then p:set(8, 1, z, "stairs:slab_netheraddons_slate_brick", 20) end end
		for x = -3, 3 do if p:get(x, 1, -9) == "air" then p:set(x, 1, -9, "default:bookshelf") p:set(x, 2, -9,
			"default:bookshelf") end end
		p:chest(5, 1, -7, 0, { { "netheraddons:petrified_bone", 3, 9 }, { "netheraddons:bone_meal", 4, 10 },
			{ "default:apple", 3, 8 },
			{ "netheraddons:marrow_lamp", 2, 5 }, { "netheraddons:skull_shell", 1, 2, 0.6 }, { "netheraddons:antiacid_mucus", 1,
				3, 0.6 },
			{ "default:book", 1, 3 }, { "netheraddons:bone_shovel", 1, 1, 0.12 } })
		-- là-haut : un lit, une lampe, une fenêtre sur le cimetière
		for z = -8, -7 do p:set(-3, 8, z, "stairs:slab_netheraddons_canvas") p:set(-2, 10, z,
			"stairs:slab_netheraddons_canvas") end
		p:set(0, 8, -9, "marrow_lamp")
		for _, c in ipairs({ { 0, 4, 7 }, { 5, 2, 9 }, { -4, 3, 10 }, { 3, -6, 5 }, { -5, -6, 5 } }) do
			p:set(c[1], c[3], c[2], "lampion_cap")
			for y = c[3] + 1, 20 do if p:get(c[1], y, c[2]) == "air" then p:set(c[1], y, c[2], "copper_chain") end end
		end
	end

	M.views = { outside = { orbit = { 0, 9, 0 }, from = { 0.5, 1 }, reach = { 24, 28 }, up = { 2, 5 } },
		inside = { eye = { 5, 4.5, 5 }, target = { -5, 2.2, -4 }, zoom = 1.3 } }
	return M
end
