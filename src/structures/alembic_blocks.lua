-- Blocs de l'Alambic Noyé : cuivre, verre, sirops, chaînes. Trois matières : travertin, cuivre, verre ambré.
return function(kit)
	local S, base = kit.S, kit.base
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.is_ground_content = false
		core.register_node("netheraddons:" .. name, def)
	end
	local hidden = 1

	for name, title in pairs({ copper_plate = S("Plaque de cuivre"), copper_patina = S("Cuivre patiné") }) do
		register(name, { description = title, tiles = { { name = tex(name) } }, groups = { cracky = 2 },
			sounds = base.snd.metal })
	end
	core.register_craft({ output = "netheraddons:copper_plate 4", recipe = { { "default:copper_ingot",
		"default:copper_ingot" },
		{ "default:copper_ingot", "default:copper_ingot" } } })
	core.register_craft({ output = "netheraddons:copper_patina", type = "shapeless",
		recipe = { "netheraddons:copper_plate", "netheraddons:sulfur_crystal" } })

	-- Verres : fumé avant la troisième vanne, ambré ensuite, blanc après la victoire
	for name, def in pairs({ amber_glass = { S("Verre ambré"), 4 }, smoked_glass = { S("Verre fumé"), 3 },
		white_glass = { S("Verre blanc"), 9 } }) do
		register(name, { description = def[1], drawtype = "glasslike", tiles = { { name = tex(name) } },
			use_texture_alpha = "blend", paramtype = "light", light_source = def[2], sunlight_propagates = true,
			groups = { cracky = 3, oddly_breakable_by_hand = 2 }, sounds = base.snd.glass })
	end
	core.register_craft({ output = "netheraddons:amber_glass 4", type = "shapeless", recipe = { "default:glass",
		"default:glass",
		"default:glass", "default:glass", "netheraddons:sulfur_crystal" } })

	-- Sirops figés dans les serpentins : pleins, donc rien ne coule. Une vanne les fait fondre.
	for color, title in pairs({ red = S("Sirop rouge"), yellow = S("Sirop jaune"), green = S("Sirop vert") }) do
		register("syrup_" .. color, { description = title, drawtype = "glasslike", tiles = { { name = tex("syrup_"
			.. color) } },
			use_texture_alpha = "blend", paramtype = "light", light_source = 8, sunlight_propagates = true, diggable = false,
			groups = { unbreakable = 1, not_in_creative_inventory = hidden }, drop = "", on_blast = function() end,
			sounds = base.snd.glass })
		for state, name in pairs({ closed = "brew_valve_" .. color, open = "brew_valve_" .. color .. "_open" }) do
			local like = core.registered_nodes["netheraddons:bath_valve" .. (state == "open" and "_open" or "")]
			register(name, { description = S("Vanne de l'Alambic"), drawtype = "nodebox", tiles = { { name = tex("valve_"
				.. color) } },
				node_box = table.copy(like.node_box), paramtype = "light", light_source = 6, paramtype2 = "facedir",
				diggable = false, groups = { unbreakable = 1, not_in_creative_inventory = hidden }, drop = "",
				on_blast = function() end, sounds = base.snd.metal })
		end
	end

	-- Le fond des serpentins glisse et ne blesse pas
	register("copper_slide", { description = S("Cuivre lustré"), tiles = { { name = tex("copper_plate") } },
		groups = { cracky = 2, slippery = 5, fall_damage_add_percent = -100, not_in_creative_inventory = hidden },
		drop = "netheraddons:copper_plate", sounds = base.snd.metal })
	register("copper_grate", { description = S("Caillebotis de cuivre"), drawtype = "glasslike",
		tiles = { { name = tex("copper_grate") } }, use_texture_alpha = "clip", paramtype = "light",
			sunlight_propagates = true,
		groups = { cracky = 2 }, sounds = base.snd.metal })
	core.register_craft({ output = "netheraddons:copper_grate 8", recipe = {
		{ "netheraddons:copper_plate", "", "netheraddons:copper_plate" }, { "", "netheraddons:copper_plate", "" },
		{ "netheraddons:copper_plate", "", "netheraddons:copper_plate" } } })

	register("copper_chain", { description = S("Chaîne de cuivre") .. "\n" .. S("On peut y grimper"),
		drawtype = "plantlike",
		tiles = { { name = tex("copper_chain") } }, inventory_image = tex("copper_chain"), wield_image = tex("copper_chain"),
		paramtype = "light", sunlight_propagates = true, walkable = false, climbable = true,
		selection_box = { type = "fixed", fixed = { -0.2, -0.5, -0.2, 0.2, 0.5, 0.2 } },
		groups = { cracky = 3, oddly_breakable_by_hand = 1 }, sounds = base.snd.metal })
	core.register_craft({ output = "netheraddons:copper_chain 4", recipe = { { "default:copper_ingot" },
		{ "default:copper_ingot" }, { "default:copper_ingot" } } })

	-- Écoutille de la Grande Fiole : s'ouvre d'une main, se referme seule. On n'est jamais enfermé avec la Dame.
	register("brass_hatch", { description = S("Écoutille de laiton"), tiles = { { name = tex("brass_hatch") } },
		paramtype = "light", light_source = 5, diggable = false, groups = { unbreakable = 1,
			not_in_creative_inventory = hidden },
		drop = "", on_blast = function() end, sounds = base.snd.metal })
	register("brass_hatch_open", { description = S("Écoutille ouverte"), drawtype = "airlike", tiles = {},
		paramtype = "light",
		light_source = 5, sunlight_propagates = true, walkable = false, pointable = false, diggable = false, drop = "",
		groups = { not_in_creative_inventory = hidden },
		on_construct = function(pos) core.get_node_timer(pos):start(4) end,
		on_timer = function(pos)
			-- jamais sur un joueur : on attend qu'il soit passé
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 1.6)) do if obj:is_player() then return true end end
			core.set_node(pos, { name = "netheraddons:brass_hatch" })
		end })

	-- La coupe : le seul geste qui réveille la Dame
	register("tasting_cup", { description = S("Coupe de dégustation"), drawtype = "nodebox",
		tiles = { { name = tex("tasting_cup") } },
		node_box = { type = "fixed", fixed = { { -0.25, -0.5, -0.25, 0.25, -0.42, 0.25 }, { -0.06, -0.42, -0.06, 0.06, -0.05,
			0.06 },
			{ -0.3, -0.05, -0.3, 0.3, 0.05, 0.3 }, { -0.3, 0.05, -0.3, -0.22, 0.4, 0.3 }, { 0.22, 0.05, -0.3, 0.3, 0.4, 0.3 },
			{ -0.22, 0.05, -0.3, 0.22, 0.4, -0.22 }, { -0.22, 0.05, 0.22, 0.22, 0.4, 0.3 }, { -0.22, 0.05, -0.22, 0.22, 0.25,
				0.22 } } },
		paramtype = "light", light_source = 9, diggable = false, groups = { unbreakable = 1,
			not_in_creative_inventory = hidden },
		drop = "", on_blast = function() end, sounds = base.snd.metal })

	-- Meubles de distillateur
	register("copper_vat", { description = S("Cuve de cuivre"), tiles = { { name = tex("copper_vat_top") },
		{ name = tex("copper_plate") },
		{ name = tex("copper_vat") } }, groups = { cracky = 2 }, sounds = base.snd.metal })
	register("retort", { description = S("Cornue"), drawtype = "nodebox", tiles = { { name = tex("amber_glass") } },
		use_texture_alpha = "blend", node_box = { type = "fixed", fixed = { { -0.25, -0.5, -0.25, 0.25, 0, 0.25 },
			{ -0.08, 0, -0.08, 0.08, 0.3, 0.08 }, { 0.08, 0.18, -0.06, 0.48, 0.3, 0.06 } } },
		paramtype = "light", light_source = 7, paramtype2 = "facedir", groups = { cracky = 3, oddly_breakable_by_hand = 3 },
		sounds = base.snd.glass })

	-- Nid : trois vagues au plus, puis il s'éteint. On peut le détruire.
	register("marsh_nest", { description = S("Nid du marais"), tiles = { { name = tex("marsh_nest") } },
		paramtype = "light",
		light_source = 4, groups = { choppy = 2, crumbly = 2, not_in_creative_inventory = hidden },
		drop = "netheraddons:sulfur_crystal 2", sounds = base.snd.dirt })
	register("marsh_nest_spent", { description = S("Nid éteint"), tiles = { { name = tex("marsh_nest_spent") } },
		groups = { choppy = 2, crumbly = 2, not_in_creative_inventory = hidden }, drop = "netheraddons:sulfur_crystal",
		sounds = base.snd.dirt })
	local WAVES = { "netheraddons:steam_toad", "netheraddons:gall_wraith", "netheraddons:steam_toad" }
	core.override_item("netheraddons:marsh_nest", {
		on_construct = function(pos) core.get_node_timer(pos):start(3) end,
		on_timer = function(pos)
			local near = false
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 7)) do near = near or obj:is_player() end
			if not near then return true end
			local meta = core.get_meta(pos)
			local wave = meta:get_int("wave") + 1
			meta:set_int("wave", wave)
			local spot = core.find_node_near(pos, 2, { "air" })
			if spot then core.add_entity(spot, WAVES[wave]) end
			core.sound_play("netheraddons_squish", { pos = pos, gain = 1, max_hear_distance = 16 }, true)
			if wave >= #WAVES then core.set_node(pos, { name = "netheraddons:marsh_nest_spent" }) return false end
			core.get_node_timer(pos):start(20)
			return false
		end })
	core.register_lbm({ name = "netheraddons:nests", label = "Nids du marais", nodenames = { "netheraddons:marsh_nest" },
		run_at_every_load = true, action = function(pos)
			if not core.get_node_timer(pos):is_started() then core.get_node_timer(pos):start(3) end
		end })
end
