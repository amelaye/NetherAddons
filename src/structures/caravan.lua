-- LA ROULOTTE SUR ÉCHASSES. Un herboriste a voulu quitter le marais. L'acide montait ; il a rallongé les pieds.
-- Les roues pendent dans le vide depuis. Il a laissé son carnet, son lit, son jardin suspendu et sa lampe bleue.

local floor = math.floor
local DECK = 5 -- hauteur du plancher au-dessus de l'acide

return function(kit)
	local S, cave, lakes, terraces = kit.S, kit.cave, kit.lakes, kit.terraces
	local M = { biome = "sulfur" }

	-- On vise un lac, pas un point : beaucoup d'essais, chacun presque gratuit
	M.tries = 1600
	local function suits(l)
		return l.biome == "sulfur" and math.min(l.rx, l.rz) >= 6.5 and cave.is_air(l.x, l.level + DECK + 8, l.z)
			and cave.is_air(l.x + 5, l.level + DECK + 5, l.z) and cave.is_air(l.x - 5, l.level + DECK + 5, l.z)
	end

	function M.fit(x, y, z, rnd)
		local best = lakes.pick(x, y, z, suits, kit.pause)
		if not best then return nil end
		-- la passerelle part du côté où la rive est la plus proche ; elle est en +x dans le plan
		local along_x = best.rx <= best.rz
		local turn = (along_x and 0 or 1) + (rnd(5) < 0.5 and 2 or 0)
		local minp = { x = best.x - 19, y = best.level - 6, z = best.z - 19 }
		local maxp = { x = best.x + 19, y = best.level + 16, z = best.z + 19 }
		kit.pause()
		if #terraces.list(minp, maxp) > 0 then return nil end
		return { x = best.x, y = best.level, z = best.z, turn = turn, minp = minp, maxp = maxp,
			bank = floor((along_x and best.rx or best.rz) + 3) }
	end

	function M.build(p, site)
		-- Pieds : quatre troncs qui plongent dans l'acide, étayés de travers
		for _, x in ipairs({ -3, 3 }) do for _, z in ipairs({ -2, 2 }) do
			for y = -5, DECK - 1 do p:set(x, y, z, "petrified_log") end
			p:set(x + (x > 0 and -1 or 1), DECK - 2, z, "petrified_log", 5)
		end end
		for z = -1, 1 do
			p:set(-3, DECK - 3, z, "petrified_log", 4)
			p:set(3, 1, z, "petrified_log", 4)
		end

		-- Caisse : plancher, parois à clins, fenêtres, porte côté +x
		p:box(-5, DECK, -2, 5, DECK, 2, "petrified_planks")
		p:box(-4, DECK + 1, -2, 4, DECK + 5, 2, "air")
		for x = -4, 4 do for y = DECK + 1, DECK + 3 do for z = -2, 2, 4 do
			local window = y == DECK + 2 and (x == -2 or x == -1 or x == 1 or x == 2)
			p:set(x, y, z, window and "default:glass" or (x == -4 or x == 4 or x == 0) and "petrified_log" or "petrified_planks")
		end end end
		for z = -1, 1 do for y = DECK + 1, DECK + 3 do
			p:set(-4, y, z, y == DECK + 2 and z == 0 and "default:glass" or "petrified_planks")
			p:set(4, y, z, (z ~= 0 or y == DECK + 3) and "petrified_planks" or "air")
		end end

		-- Toit bombé en toile rapiécée, avec un auvent de chaque côté
		for x = -5, 5 do
			p:set(x, DECK + 4, -3, "stairs:slab_netheraddons_canvas")
			p:set(x, DECK + 4, 3, "stairs:slab_netheraddons_canvas")
			p:set(x, DECK + 4, -2, "canvas")
			p:set(x, DECK + 4, 2, "canvas")
			for z = -1, 1 do p:set(x, DECK + 5, z, "stairs:slab_netheraddons_canvas") end
			for z = -1, 1 do if x == -5 or x == 5 then p:set(x, DECK + 4, z, "canvas") end end
		end
		-- Tuyau de poêle
		p:set(-2, DECK + 5, 1, "travertine_brick")
		p:set(-2, DECK + 6, 1, "travertine_brick")
		p:set(-2, DECK + 7, 1, "stairs:slab_netheraddons_travertine_brick")

		-- Les roues, inutiles, pendent de chaque côté
		for _, x in ipairs({ -3, 3 }) do
			p:set(x, DECK - 0, -3, "cart_wheel")
			p:set(x, DECK - 0, 3, "cart_wheel")
		end

		-- Intérieur : lit de toile, établi, bibliothèque, coffre, lampe bleue
		p:set(-3, DECK + 1, -1, "stairs:slab_netheraddons_canvas")
		p:set(-2, DECK + 1, -1, "stairs:slab_netheraddons_canvas")
		p:set(-3, DECK + 1, 1, "default:bookshelf", 1)
		p:set(-3, DECK + 2, 1, "default:bookshelf", 1)
		p:set(-2, DECK + 1, 1, "default:furnace", 2)
		p:set(1, DECK + 1, -1, "stairs:slab_netheraddons_petrified_planks", 20)
		p:set(2, DECK + 1, -1, "stairs:slab_netheraddons_petrified_planks", 20)
		p:set(1, DECK + 2, -1, "herbalist_notebook", 0)
		if core.registered_nodes["vessels:glass_bottle"] then p:set(2, DECK + 2, -1, "vessels:glass_bottle") end
		p:chest(2, DECK + 1, 1, 2, { { "netheraddons:lampion_mushroom", 3, 8 }, { "netheraddons:hollow_reed", 4, 10 },
			{ "netheraddons:sulfur_lily", 2, 5 }, { "netheraddons:sulfur_beard", 2, 5 },
			{ "netheraddons:antiacid_mucus", 1, 3 }, { "netheraddons:smoke_charge", 1, 3, 0.7 },
			{ "netheraddons:gas_vial", 1, 2, 0.5 }, { "vessels:glass_bottle", 2, 5 }, { "default:apple", 2, 6 },
			{ "default:diamond", 1, 1, 0.15 } })
		p:set(0, DECK + 3, 0, "blue_torch_ceiling", 0)

		-- Jardin suspendu : une jardinière à l'arrière, des plantes qui débordent
		for z = -2, 2 do
			p:set(-6, DECK, z, "petrified_planks")
			p:set(-6, DECK + 1, z, "sulfur_mud")
			p:set(-7, DECK + 1, z, "stairs:slab_netheraddons_petrified_planks", 20)
			p:set(-6, DECK + 2, z, z % 2 == 0 and "lampion_mushroom" or "amber_grass")
			p:set(-6, DECK - 1, z, "sulfur_beard")
			p:set(-6, DECK - 2, z, z % 2 == 0 and "sulfur_beard" or "sulfur_beard_tip")
			if z % 2 == 0 then p:set(-6, DECK - 3, z, "sulfur_beard_tip") end
		end

		-- Perron, escalier, passerelle aux planches manquantes
		for z = -1, 1 do p:set(6, DECK, z, "petrified_planks") end
		p:set(6, DECK + 1, 1, "petrified_log")
		p:set(6, DECK + 2, 1, "blue_torch", 1)
		for step = 0, 3 do
			for z = -1, 0 do p:set(7 + step, DECK - 1 - step, z, "stairs:stair_netheraddons_petrified_planks", 3) end
			for y = 0, 3 do for z = -1, 0 do p:set(7 + step, DECK - step + y, z, "air") end end
		end
		for x = 11, math.max(12, math.min(18, site.bank)) do
			for z = -1, 0 do
				if p:dice(x, 0, z) > 0.16 then p:set(x, 1, z, "stairs:slab_netheraddons_petrified_planks") end
				for y = 2, 4 do p:set(x, y, z, "air") end
			end
			if x % 3 == 2 then
				for y = -4, 1 do p:set(x, y, 1, "petrified_log") end
				if x % 2 == 1 then p:set(x, 2, 1, "blue_torch", 1) end
			end
		end
	end

	-- Le carnet : ce que l'herboriste a compris du marais. Des indices de jeu, pas de l'histoire du serveur.
	local PAGES = {
		S("La Bavombre n'est pas méchante. Elle goûte tout ce qu'on lui tend, et elle devient ce qu'elle mange : pierre lumineuse, glace, obsidienne, charbon."),
		S("L'échassier n'a qu'un œil, et il ne voit que ce qui court. Je passe à côté de lui accroupi, tous les matins."),
		S("Trois secondes de bulles avant le jet. Debout au milieu, on vole. Qui s'attarde cuit."),
		S("Le crapaud gonfle avant de souffler. Devant lui, ça brûle. Derrière lui, c'est un ascenseur."),
		S("Si quelqu'un vous suit et qu'il a votre allure, continuez à marcher. Il n'aime ni les flammes, ni les geysers."),
		S("Ne jamais descendre dans un creux jaune avec une torche. La flamme bleue du soufre, elle, ne craint rien."),
		S("L'acide monte. J'ai rallongé les pieds de la roulotte. Je les rallongerai encore."),
	}
	M.pages = #PAGES
	core.override_item("netheraddons:herbalist_notebook", { on_rightclick = function(_, _, player)
		local text = {}
		for i, page in ipairs(PAGES) do text[i] = "— " .. core.get_translated_string(
			core.get_player_information(player:get_player_name()).lang_code or "fr", page) end
		core.show_formspec(player:get_player_name(), "netheraddons:notebook", "formspec_version[4]size[11,9]"
			.. "bgcolor[#2a2418;true]" .. "label[0.6,0.7;" .. core.formspec_escape(S("Carnet de l'herboriste")) .. "]"
			.. "textarea[0.5,1.2;10,6.6;;;" .. core.formspec_escape(table.concat(text, "\n\n")) .. "]"
			.. "button_exit[4,8;3,0.7;close;" .. core.formspec_escape(S("Refermer")) .. "]")
	end })

	M.views = {
		outside = { orbit = { 0, 5, 0 }, from = { 0.5, 1 }, reach = { 13, 16, 19 }, up = { 2, 4, 7 } },
		inside = { eye = { 3.4, DECK + 2.6, 0 }, target = { -3, DECK + 1.4, 0 }, zoom = 1.2 },
	}
	return M
end
