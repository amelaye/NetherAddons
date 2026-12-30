-- Blocs propres aux petites structures du marais. Leur comportement est branché par chaque lieu.
return function(kit)
	local S, base = kit.S, kit.base
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.is_ground_content = false
		core.register_node("netheraddons:" .. name, def)
	end

	-- Mosaïques : cinq teintes
	kit.colors = { "azure", "ochre", "rose", "violet" }
	for color, title in pairs({ azure = S("Mosaïque azur"), ochre = S("Mosaïque ocre"), rose = S("Mosaïque rose"),
		violet = S("Mosaïque violette"), white = S("Mosaïque blanche") }) do
		register("mosaic_" .. color, { description = title, tiles = { { name = tex("mosaic_" .. color) } },
			groups = { cracky = 3 }, sounds = base.snd.stone })
	end
	register("limescale", { description = S("Croûte de calcaire"), tiles = { { name = tex("limescale") } },
		groups = { cracky = 2 }, sounds = base.snd.stone })

	-- Eaux des bains. L'eau minérale du marais sert de bassin azur.
	kit.waters = { azure = "netheraddons:mineral_water_source" }
	for name, def in pairs({
		ochre = { S("Eau ocre"), S("Eau ocre qui coule"), { a = 140, r = 200, g = 130, b = 50 } },
		rose = { S("Eau rose"), S("Eau rose qui coule"), { a = 140, r = 210, g = 120, b = 130 } },
		violet = { S("Eau violette"), S("Eau violette qui coule"), { a = 140, r = 130, g = 90, b = 180 } },
		murky = { S("Eau trouble"), S("Eau trouble qui coule"), { a = 200, r = 90, g = 80, b = 60 } },
	}) do
		kit.waters[name] = base.liquid("bath_" .. name, def[1], def[2],
			{ light = 5, viscosity = 1, damage = 0, length = 4.4, color = def[3] })
	end

	-- Vanne de bronze : un volant sur son pied. Ouverte, le volant est couché.
	local post = { -0.1, -0.5, -0.1, 0.1, 0.1, 0.1 }
	local function valve(name, boxes, hidden)
		register(name, { description = S("Vanne des bains"), drawtype = "nodebox", tiles = { { name = tex("valve") } },
			node_box = { type = "fixed", fixed = boxes }, paramtype = "light", paramtype2 = "facedir",
			groups = { cracky = 1, not_in_creative_inventory = hidden }, drop = "netheraddons:bath_valve",
			sounds = base.snd.metal })
	end
	valve("bath_valve", { post, { -0.4, 0, 0.1, 0.4, 0.12, 0.2 }, { -0.4, 0.38, 0.1, 0.4, 0.5, 0.2 },
		{ -0.4, 0.12, 0.1, -0.28, 0.38, 0.2 }, { 0.28, 0.12, 0.1, 0.4, 0.38, 0.2 }, { -0.06, 0, 0.1, 0.06, 0.5, 0.2 } })
	valve("bath_valve_open", { post, { -0.4, 0.1, -0.4, 0.4, 0.2, -0.28 }, { -0.4, 0.1, 0.28, 0.4, 0.2, 0.4 },
		{ -0.4, 0.1, -0.28, -0.28, 0.2, 0.28 }, { 0.28, 0.1, -0.28, 0.4, 0.2, 0.28 },
		{ -0.06, 0.1, -0.28, 0.06, 0.2, 0.28 } }, 1)

	-- Dalle scellée : ne se casse pas, s'efface quand le lieu le décide
	register("travertine_seal", { description = S("Dalle scellée"), tiles = { { name = tex("travertine_seal") } },
		groups = { unbreakable = 1, not_in_creative_inventory = 1 }, diggable = false, drop = "", sounds = base.snd.stone,
		on_blast = function() end })

	-- Stalactites : le corps, la pointe, et la pointe chantante (éclairée pendant qu'elle souffle)
	local thin = { { -0.3, -0.5, -0.3, 0.3, 0.5, 0.3 } }
	local tip = { { -0.3, 0.1, -0.3, 0.3, 0.5, 0.3 }, { -0.19, -0.25, -0.19, 0.19, 0.1, 0.19 },
		{ -0.08, -0.5, -0.08, 0.08, -0.25, 0.08 } }
	local tooth = { { -0.32, -0.5, -0.32, 0.32, -0.1, 0.32 }, { -0.2, -0.1, -0.2, 0.2, 0.25, 0.2 },
		{ -0.08, 0.25, -0.08, 0.08, 0.5, 0.08 } }
	local function spike(name, title, boxes, light, groups)
		register(name, { description = title, drawtype = "nodebox",
			tiles = { { name = tex(light and "singing_stalactite" or "travertine") } },
			node_box = { type = "fixed", fixed = boxes }, paramtype = "light", light_source = light,
			sunlight_propagates = true, groups = groups or { cracky = 3 }, sounds = base.snd.stone,
			drop = light and "" or nil, diggable = not light })
	end
	spike("stalactite", S("Stalactite"), thin)
	spike("stalactite_tip", S("Pointe de stalactite"), tip)
	spike("stalagmite", S("Stalagmite"), tooth)
	local hidden = { not_in_creative_inventory = 1 }
	spike("singing_stalactite", S("Stalactite chantante"), tip, 8, hidden)
	spike("singing_stalactite_lit", S("Stalactite chantante"), tip, 14, hidden)

	-- Roulotte : toile, roue, planche du carnet
	register("canvas", { description = S("Toile à rayures"), tiles = { { name = tex("canvas") } },
		groups = { snappy = 2, choppy = 2, oddly_breakable_by_hand = 2 }, sounds = base.snd.leaves })
	stairs.register_slab("netheraddons_canvas", "netheraddons:canvas",
		{ snappy = 2, choppy = 2, oddly_breakable_by_hand = 2 },
		{ tex("canvas") }, S("Dalle de toile à rayures"), base.snd.leaves, true)
	local wheel = {}
	for i = 0, 11 do
		local a = i * math.pi / 6
		local x, y = 1.05 * math.cos(a), 1.05 * math.sin(a)
		wheel[#wheel + 1] = { x - 0.29, y - 0.29, -0.1, x + 0.29, y + 0.29, 0.1 }
		if i % 3 == 0 then
			local u, v = math.cos(a), math.sin(a)
			wheel[#wheel + 1] = { math.min(0, u) - 0.07, math.min(0, v) - 0.07, -0.06, math.max(0, u) + 0.07,
				math.max(0, v) + 0.07, 0.06 }
		end
	end
	wheel[#wheel + 1] = { -0.2, -0.2, -0.18, 0.2, 0.2, 0.18 }
	register("cart_wheel", { description = S("Roue de roulotte"), drawtype = "nodebox",
		tiles = { { name = tex("petrified_log") } }, node_box = { type = "fixed", fixed = wheel },
		selection_box = { type = "fixed", fixed = { -1.3, -1.3, -0.2, 1.3, 1.3, 0.2 } },
		collision_box = { type = "fixed", fixed = { -0.5, -0.5, -0.2, 0.5, 0.5, 0.2 } },
		paramtype = "light", paramtype2 = "facedir", groups = { choppy = 2 }, sounds = base.snd.wood })
	register("herbalist_notebook", { description = S("Carnet de l'herboriste"), drawtype = "nodebox",
		tiles = { { name = tex("notebook") }, { name = tex("petrified_planks") }, { name = tex("notebook_side") } },
		node_box = { type = "fixed", fixed = { { -0.4, -0.5, -0.28, 0.4, -0.42, 0.28 } } },
		paramtype = "light", paramtype2 = "facedir", sunlight_propagates = true, walkable = false,
		groups = { snappy = 3, oddly_breakable_by_hand = 3 }, sounds = base.snd.leaves })
end
