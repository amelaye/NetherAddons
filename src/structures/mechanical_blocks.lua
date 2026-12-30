-- Blocs de l'Horloge Zéro et des petits lieux des Terres mécaniques. Fer noir, laiton, cuivre vert : trois matières, et
-- l'ambre des lampes.
return function(kit)
	local S, base = kit.S, kit.base
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.is_ground_content = false
		def.groups = def.groups or { cracky = 2 }
		def.sounds = def.sounds or base.snd.metal
		def.tiles = def.tiles or { { name = tex(name) } }
		def.paramtype = def.light_source and "light" or def.paramtype
		core.register_node("netheraddons:" .. name, def)
	end
	local fixed = { unbreakable = 1, not_in_creative_inventory = 1 }
	local function solid(name, title, light, groups)
		register(name, { description = title, light_source = light, groups = groups })
	end
	local function clear(name, title, light, groups)
		register(name, { description = title, drawtype = "glasslike", use_texture_alpha = "blend", paramtype = "light",
			light_source = light, sunlight_propagates = true, groups = groups, sounds = base.snd.glass })
	end
	local function mechanism(name, title, light, more)
		local def = { description = title, light_source = light, paramtype = "light", diggable = false, drop = "",
			groups = table.copy(fixed) }
		for k, v in pairs(more or {}) do def[k] = v end
		register(name, def)
	end

	solid("brass_plate", S("Plaque de laiton"), 3)
	solid("brass_trim", S("Moulure de laiton"), 8)
	solid("iron_frame", S("Charpente de fer noir"))
	solid("copper_scales", S("Tuiles de cuivre"), 3)
	solid("night_enamel", S("Émail de nuit"))
	solid("star_dim", S("Étoile éteinte"), 2)
	solid("star_lit", S("Étoile d'émail"), 11)
	solid("clock_floor", S("Dalle d'horloger"))
	solid("hour_plate", S("Plaque d'heure"), 7)
	solid("blue_plate", S("Plaque bleue"), 6)
	solid("red_plate", S("Plaque rouge"), 6)
	solid("spring_steel", S("Acier à ressort"), 4)
	solid("punch_cards", S("Pile de cartes perforées"), nil, { choppy = 3, oddly_breakable_by_hand = 2, flammable = 2 })
	solid("old_wood", S("Vieux plancher d'atelier"), nil, { choppy = 2, oddly_breakable_by_hand = 2 })
	solid("desk_leather", S("Cuir de bureau"), nil, { choppy = 3, oddly_breakable_by_hand = 2 })
	solid("molten_brass", S("Laiton en fusion"), 14)
	solid("furnace_eye", S("Œil de fourneau"), 12)
	solid("garden_soil", S("Terreau de serre"), nil, { crumbly = 3 })
	solid("bulb_off", S("Ampoule éteinte"), nil, { cracky = 3, oddly_breakable_by_hand = 3 })
	solid("bulb_on", S("Ampoule de fête"), 13, { cracky = 3, oddly_breakable_by_hand = 3 })
	solid("fair_canvas_red", S("Toile rouge de fête"), 4, { snappy = 2, choppy = 2, oddly_breakable_by_hand = 2 })
	solid("fair_canvas_cream", S("Toile crème de fête"), 5, { snappy = 2, choppy = 2, oddly_breakable_by_hand = 2 })
	solid("fair_mirror", S("Miroir de fête"), 7, { cracky = 3 })
	clear("opal_glass", S("Verre d'opale"), 12)
	clear("opal_dead", S("Verre d'opale éteint"))
	clear("tube_glass", S("Verre de tube"), 4)

	local PLATE, ALLOY = "netheraddons:brass_plate", "netheraddons:ancient_alloy"
	core.register_craft({ output = PLATE .. " 4", recipe = { { ALLOY, "default:steel_ingot" }, { "default:steel_ingot",
		ALLOY } } })
	core.register_craft({ output = "netheraddons:brass_trim 4", recipe = { { PLATE, PLATE }, { PLATE, PLATE } } })
	core.register_craft({ output = "netheraddons:iron_frame 4", recipe = { { "netheraddons:slag_rock",
		"netheraddons:rusted_plate" }, { "netheraddons:rusted_plate", "netheraddons:slag_rock" } } })
	core.register_craft({ output = "netheraddons:copper_scales 6", recipe = { { "netheraddons:verdigris_plate",
		"netheraddons:verdigris_plate" }, { "netheraddons:verdigris_plate", "netheraddons:verdigris_plate" } } })
	core.register_craft({ output = "netheraddons:opal_glass 4", type = "shapeless", recipe = { "default:glass",
		"default:glass", "default:glass", "default:glass", "netheraddons:amber_lamp" } })
	core.register_craft({ output = "netheraddons:tube_glass 8", type = "shapeless", recipe = { "default:glass",
		"default:glass", "default:glass", "default:glass", "netheraddons:verdigris_plate" } })
	core.register_craft({ output = "netheraddons:clock_floor 4", recipe = { { "netheraddons:slag_rock",
		"netheraddons:iron_grate" }, { "netheraddons:iron_grate", "netheraddons:slag_rock" } } })
	core.register_craft({ output = "netheraddons:hour_plate 2", recipe = { { PLATE, "netheraddons:clock_floor" } } })
	core.register_craft({ output = "netheraddons:night_enamel 4", type = "shapeless", recipe = {
		"netheraddons:iron_frame", "netheraddons:iron_frame", "netheraddons:iron_frame", "netheraddons:iron_frame",
		"dye:blue" } })
	core.register_craft({ output = "netheraddons:star_lit 2", type = "shapeless", recipe = {
		"netheraddons:night_enamel", "netheraddons:night_enamel", "netheraddons:amber_lamp" } })
	core.register_craft({ output = "netheraddons:bulb_on 4", type = "shapeless", recipe = { "default:glass",
		"default:glass", "netheraddons:amber_lamp" } })

	-- Échelle et passerelle
	register("brass_ladder", { description = S("Échelle de laiton"), drawtype = "signlike", tiles = {
			{ name = tex("brass_ladder") } }, inventory_image = tex("brass_ladder"), wield_image = tex("brass_ladder"),
		paramtype = "light", paramtype2 = "wallmounted", light_source = 4, sunlight_propagates = true, walkable = false,
		climbable = true, selection_box = { type = "wallmounted" }, groups = { cracky = 3, oddly_breakable_by_hand = 2 } })
	core.register_craft({ output = "netheraddons:brass_ladder 6", recipe = { { ALLOY, "", ALLOY }, { ALLOY,
		"default:steel_ingot", ALLOY }, { ALLOY, "", ALLOY } } })
	register("catwalk", { description = S("Passerelle"), drawtype = "nodebox", tiles = { { name = tex("catwalk") } },
		use_texture_alpha = "clip", paramtype = "light", light_source = 3, sunlight_propagates = true,
		node_box = { type = "fixed", fixed = { -0.5, 0.375, -0.5, 0.5, 0.5, 0.5 } }, groups = { cracky = 3 } })
	core.register_craft({ output = "netheraddons:catwalk 6", recipe = { { "netheraddons:iron_grate",
		"netheraddons:iron_grate", "netheraddons:iron_grate" } } })

	-- Meubles et machines
	local function box(name, title, tile, light, boxes, more)
		local def = { description = title, drawtype = "nodebox", tiles = { { name = tex(tile) } }, paramtype = "light",
			paramtype2 = "facedir", light_source = light, sunlight_propagates = true,
			node_box = { type = "fixed", fixed = boxes }, groups = { cracky = 3, oddly_breakable_by_hand = 2 } }
		for k, v in pairs(more or {}) do def[k] = v end
		register(name, def)
	end
	box("brass_rail", S("Garde-corps de laiton"), "brass_trim", 6, { { -0.5, 0.3, -0.06, 0.5, 0.42, 0.06 },
		{ -0.06, -0.5, -0.06, 0.06, 0.3, 0.06 }, { -0.5, -0.1, -0.03, 0.5, -0.04, 0.03 } })
	box("iron_track", S("Voie de fer"), "spring_steel", nil, { { -0.4, -0.5, -0.5, -0.28, -0.36, 0.5 },
		{ 0.28, -0.5, -0.5, 0.4, -0.36, 0.5 }, { -0.5, -0.5, -0.3, 0.5, -0.44, -0.1 }, { -0.5, -0.5, 0.2, 0.5, -0.44, 0.4 } })
	box("work_stool", S("Tabouret d'atelier"), "brass_trim", 5, { { -0.28, 0, -0.28, 0.28, 0.1, 0.28 },
		{ -0.05, -0.42, -0.05, 0.05, 0, 0.05 }, { -0.25, -0.5, -0.25, 0.25, -0.42, 0.25 } })
	box("work_bench", S("Établi de fer"), "iron_frame", nil, { { -0.5, 0.3, -0.5, 0.5, 0.5, 0.5 },
		{ -0.45, -0.5, -0.45, -0.3, 0.3, -0.3 }, { 0.3, -0.5, -0.45, 0.45, 0.3, -0.3 }, { -0.45, -0.5, 0.3, -0.3, 0.3, 0.45 },
		{ 0.3, -0.5, 0.3, 0.45, 0.3, 0.45 } })
	box("desk", S("Bureau du directeur"), "desk_leather", nil, { { -0.5, 0.25, -0.5, 0.5, 0.4, 0.5 }, { -0.45, -0.5, -0.4,
		0.45, 0.25, 0.4 } }, { groups = { choppy = 2, oddly_breakable_by_hand = 2 } })
	box("desk_lamp", S("Lampe de bureau"), "opal_glass", 13, { { -0.16, -0.5, -0.16, 0.16, -0.42, 0.16 },
		{ -0.03, -0.42, -0.03, 0.03, 0, 0.03 }, { -0.22, 0, -0.22, 0.22, 0.22, 0.22 },
		{ -0.13, 0.22, -0.13, 0.13, 0.3, 0.13 } })
	box("cold_cup", S("Tasse, encore pleine"), "fair_canvas_cream", 3, { { -0.12, -0.5, -0.12, 0.12, -0.24, 0.12 },
		{ 0.12, -0.44, -0.03, 0.2, -0.3, 0.03 } })
	box("coat_hook", S("Patère et manteau"), "desk_leather", nil, { { -0.04, 0.1, 0.4, 0.04, 0.3, 0.5 },
		{ -0.26, -1.1, 0.24, 0.26, 0.2, 0.48 }, { -0.4, -0.7, 0.28, 0.4, 0.05, 0.46 } }, { walkable = false })
	box("brass_gauge", S("Manomètre"), "gauge", 6, { { -0.3, -0.3, 0.3, 0.3, 0.3, 0.5 } })
	box("cog_wheel", S("Roue dentée"), "brass_trim", 7, { { -0.32, -0.32, 0.3, 0.32, 0.32, 0.48 },
		{ -0.48, -0.1, 0.32, 0.48, 0.1, 0.46 }, { -0.1, -0.48, 0.32, 0.1, 0.48, 0.46 },
		{ -0.08, -0.08, 0.2, 0.08, 0.08, 0.5 } })
	box("chain_link", S("Chaîne de levage"), "spring_steel", 3, { { -0.12, -0.5, -0.04, -0.04, 0, 0.04 },
		{ 0.04, -0.5, -0.04, 0.12, 0, 0.04 }, { -0.12, -0.06, -0.04, 0.12, 0.02, 0.04 },
		{ -0.04, 0, -0.12, 0.04, 0.5, -0.04 },
		{ -0.04, 0, 0.04, 0.04, 0.5, 0.12 } }, { walkable = false, climbable = true })
	box("flower_pot", S("Pot de terre cuite"), "flower_pot", nil, { { -0.25, -0.5, -0.25, 0.25, -0.1, 0.25 },
		{ -0.3, -0.1, -0.3, 0.3, 0.05, 0.3 } })
	box("bulb_string", S("Guirlande d'ampoules"), "bulb_on", 11, { { -0.5, 0.32, -0.02, 0.5, 0.36, 0.02 },
		{ -0.34, 0.08, -0.1, -0.14, 0.32, 0.1 }, { 0.14, 0.08, -0.1, 0.34, 0.32, 0.1 } }, { walkable = false })
	box("bulb_string_off", S("Guirlande éteinte"), "bulb_off", nil, { { -0.5, 0.32, -0.02, 0.5, 0.36, 0.02 },
		{ -0.34, 0.08, -0.1, -0.14, 0.32, 0.1 }, { 0.14, 0.08, -0.1, 0.34, 0.32, 0.1 } }, { walkable = false })
	box("signed_order", S("Ordre oublié sur le bureau"), "punch_cards", 5, { { -0.24, -0.5, -0.32, 0.24, -0.46, 0.32 } },
		{ diggable = false, drop = "", groups = table.copy(fixed) })
	core.register_craft({ output = "netheraddons:bulb_string 4", recipe = { { "netheraddons:bulb_on",
		"netheraddons:cable_vine", "netheraddons:bulb_on" } } })
	core.register_craft({ output = "netheraddons:brass_rail 4", recipe = { { ALLOY, ALLOY, ALLOY }, { "", ALLOY, "" } } })
	core.register_craft({ output = "netheraddons:cog_wheel 4", recipe = { { "", ALLOY, "" }, { ALLOY, "", ALLOY }, { "",
		ALLOY, "" } } })
	core.register_craft({ output = "netheraddons:chain_link 6", recipe = { { "netheraddons:rivets" }, { ALLOY },
		{ "netheraddons:rivets" } } })
	local function faced(name, title, side, light, def)
		def.description, def.paramtype2, def.light_source = title, "facedir", light
		def.tiles = { { name = tex(side) }, { name = tex(side) }, { name = tex(side) }, { name = tex(side) },
			{ name = tex(side) }, { name = tex(def.face or name) } }
		def.face = nil
		register(name, def)
	end
	faced("card_drawer", S("Tiroir à cartes"), "card_drawer", nil, { groups = { cracky = 3 } })
	faced("locker", S("Vestiaire de fer"), "iron_frame", nil, { groups = { cracky = 3 } })

	-- Mécanismes de l'Horloge. Un site ne les donne pas : ils appartiennent au lieu.
	mechanism("service_door", S("Porte de service"), 4)
	mechanism("iris_leaf", S("Lame d'iris"), 5)
	mechanism("sun_core", S("Soleil de cuivre"), 9)
	mechanism("sun_noon", S("Soleil de midi"), 14)
	mechanism("cradle", S("Berceau de charge"), 6, { tiles = { { name = tex("iron_frame") } },
		groups = { unbreakable = 1, not_in_creative_inventory = 1, fall_damage_add_percent = -100 } })
	faced("mainspring", S("Ressort-moteur détendu"), "iron_frame", 5, { diggable = false, drop = "",
		groups = table.copy(fixed) })
	faced("mainspring_wound", S("Ressort-moteur remonté"), "iron_frame", 12, { diggable = false, drop = "",
		groups = table.copy(fixed) })
	faced("punch_clock", S("Pointeuse"), "brass_plate", 10, { diggable = false, drop = "", groups = table.copy(fixed) })
	faced("wake_clock", S("Pointeuse de Zéro"), "brass_plate", 12, { diggable = false, drop = "", face = "punch_clock",
		groups = table.copy(fixed) })
end
