-- Blocs du Palais Renversé et des petits lieux du désert. Verre noir, quartz lavande, braise : trois matières.
return function(kit)
	local S, base = kit.S, kit.base
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.is_ground_content = false
		def.groups = def.groups or { cracky = 2 }
		def.sounds = def.sounds or base.snd.glass
		def.tiles = def.tiles or { { name = tex(name) } }
		core.register_node("netheraddons:" .. name, def)
	end
	local fixed = { unbreakable = 1, not_in_creative_inventory = 1 }
	local function solid(name, title, light, groups)
		register(name, { description = title, paramtype = light and "light" or nil, light_source = light, groups = groups })
	end
	local function clear(name, title, light, groups)
		register(name, { description = title, drawtype = "glasslike", use_texture_alpha = "blend", paramtype = "light",
			light_source = light, sunlight_propagates = true, groups = groups })
	end

	solid("mirror_obsidian", S("Obsidienne miroir"))
	solid("pure_obsidian", S("Obsidienne pure"), nil, { cracky = 1, level = 2 })
	-- la voûte étoilée du dessus est le sol du dessous : on y tombe sans se blesser
	solid("quartz_rib", S("Nervure de quartz"), 9, { cracky = 2, fall_damage_add_percent = -100 })
	solid("ember_rib", S("Nervure de braise"), 12)
	solid("spire_tip", S("Pointe de flèche"), 11)
	solid("fulgurite", S("Fulgurite"), 3)
	solid("ember_crack", S("Verre fendu de braise"), 11)
	solid("glass_beast", S("Bête de verre"), 5)
	solid("vitrified_plank", S("Planche vitrifiée"))
	clear("night_glass", S("Verre de nuit"), 3)
	clear("violet_glass", S("Verre violet"), 6)
	clear("ember_glass", S("Verre de braise"), 12)
	clear("dark_window", S("Fenêtre éteinte"))
	core.register_craft({ output = "netheraddons:mirror_obsidian 4", recipe = {
		{ "netheraddons:pure_obsidian", "netheraddons:volcanic_glass" }, { "netheraddons:volcanic_glass",
			"netheraddons:pure_obsidian" } } })
	core.register_craft({ output = "netheraddons:quartz_rib 4", recipe = { { "netheraddons:night_quartz",
		"netheraddons:night_quartz" },
		{ "netheraddons:night_quartz", "netheraddons:night_quartz" } } })
	core.register_craft({ output = "netheraddons:night_glass 4", type = "shapeless", recipe = { "default:glass",
		"default:glass",
		"default:glass", "default:glass", "netheraddons:volcanic_glass" } })
	core.register_craft({ output = "netheraddons:violet_glass 4", type = "shapeless", recipe = { "default:glass",
		"default:glass",
		"default:glass", "default:glass", "netheraddons:night_quartz" } })
	core.register_craft({ output = "netheraddons:ember_glass 4", type = "shapeless", recipe = { "default:glass",
		"default:glass",
		"default:glass", "default:glass", "netheraddons:ember_vein" } })

	register("glass_chain", { description = S("Chaîne de verre") .. "\n" .. S("On peut y grimper"), drawtype = "plantlike",
		inventory_image = tex("glass_chain"), wield_image = tex("glass_chain"), paramtype = "light", light_source = 6,
		sunlight_propagates = true, walkable = false, climbable = true,
		selection_box = { type = "fixed", fixed = { -0.2, -0.5, -0.2, 0.2, 0.5, 0.2 } },
		groups = { cracky = 3, oddly_breakable_by_hand = 1 } })
	core.register_craft({ output = "netheraddons:glass_chain 6", recipe = { { "netheraddons:night_glass" },
		{ "netheraddons:night_glass" } } })

	-- Rosace du sol : le passage. Et le plafond du dessous, sur lequel on tombe sans se blesser
	register("rosette", { description = S("Rosace de verre"), drawtype = "glasslike", use_texture_alpha = "blend",
		paramtype = "light",
		light_source = 7, sunlight_propagates = true, groups = table.copy(fixed), diggable = false, drop = "" })
	register("soft_vault", { description = S("Voûte de verre souple"), drawtype = "glasslike", use_texture_alpha = "blend",
		tiles = { { name = tex("night_glass") } }, paramtype = "light", light_source = 4, sunlight_propagates = true,
		groups = { cracky = 2, fall_damage_add_percent = -100, not_in_creative_inventory = 1 },
			drop = "netheraddons:night_glass" })
	register("furnace_door", { description = S("Porte de la Fournaise"), paramtype = "light", light_source = 5,
		diggable = false,
		groups = table.copy(fixed), drop = "" })

	-- Mobilier de verre. Il vit aussi bien au plafond qu'au sol : tout est en facedir. Dans un palais habité par son
	-- énigme, rien ne se casse.
	local function can_dig(pos)
		local site = kit.site_at(pos, "palace")
		-- seuls les meubles d'origine sont scellés ; ce qu'un joueur a posé là se reprend
		return not site or kit.structures.planned(site, pos) ~= core.get_node(pos).name
	end
	local function furniture(name, title, tile, light, boxes, drop)
		register(name, { description = title, drawtype = "nodebox", tiles = { { name = tex(tile) } }, paramtype = "light",
			paramtype2 = "facedir", light_source = light, sunlight_propagates = true, can_dig = can_dig,
			node_box = { type = "fixed", fixed = boxes }, groups = { cracky = 3, oddly_breakable_by_hand = 2 }, drop = drop })
	end
	local function leg(x, z, h, w) return { x - w, -0.5, z - w, x + w, h, z + w } end
	furniture("glass_chair", S("Chaise de verre"), "quartz_rib", 5, { leg(-0.3, -0.3, 0, 0.05), leg(0.3, -0.3, 0, 0.05),
		leg(-0.3, 0.3, 0.75, 0.05), leg(0.3, 0.3, 0.75, 0.05), { -0.35, -0.05, -0.35, 0.35, 0.05, 0.35 }, { -0.3, 0.4, 0.27,
			0.3, 0.7, 0.33 } })
	furniture("glass_table", S("Table de verre"), "mirror_obsidian", nil, { { -0.5, 0.35, -0.5, 0.5, 0.5, 0.5 }, { -0.1,
		-0.5, -0.1, 0.1, 0.35, 0.1 },
		{ -0.25, -0.5, -0.25, 0.25, -0.42, 0.25 } })
	local branches = { { -0.06, -0.5, -0.06, 0.06, 0.3, 0.06 }, { -0.2, -0.5, -0.2, 0.2, -0.42, 0.2 }, { -0.36, 0.05,
		-0.04, 0.36, 0.13, 0.04 },
		{ -0.38, 0.13, -0.06, -0.26, 0.5, 0.06 }, { 0.26, 0.13, -0.06, 0.38, 0.5, 0.06 }, { -0.07, 0.3, -0.07, 0.07, 0.5,
			0.07 } }
	furniture("candelabrum", S("Candélabre de braise"), "ember_rib", 11, branches)
	furniture("candelabrum_blue", S("Candélabre à flamme froide"), "cold_flame", 11, branches)
	local goblet = { { -0.12, -0.5, -0.12, 0.12, -0.46, 0.12 }, { -0.03, -0.46, -0.03, 0.03, -0.25, 0.03 }, { -0.13,
		-0.25, -0.13, 0.13, 0.05, 0.13 } }
	furniture("goblet", S("Coupe de verre"), "ember_glass", 5, goblet)
	furniture("goblet_spilled", S("Coupe renversée"), "ember_glass", 5, { { -0.2, -0.5, -0.12, 0.1, -0.26, 0.12 }, { 0.1,
		-0.4, -0.03, 0.32, -0.36, 0.03 },
		{ 0.32, -0.5, -0.12, 0.36, -0.26, 0.12 } })
	-- Statues de deux blocs de haut, d'une seule pièce
	local body = { { -0.3, -0.5, -0.3, 0.3, -0.3, 0.3 }, { -0.22, -0.3, -0.16, 0.22, 0.7, 0.16 }, { -0.28, 0.6, -0.18,
		0.28, 0.95, 0.18 } }
	local function with(extra) local t = table.copy(body) for _, b in ipairs(extra) do t[#t + 1] = b end return t end
	furniture("glass_statue", S("Statue de verre"), "quartz_rib", 6, with({ { -0.14, 1, -0.14, 0.14, 1.32, 0.14 },
		{ -0.42, 0.1, -0.08, -0.28, 0.9, 0.08 },
		{ 0.28, 0.1, -0.08, 0.42, 0.9, 0.08 } }))
	furniture("glass_statue_bowed", S("Statue inclinée"), "quartz_rib", 6, with({ { -0.14, 0.85, -0.42, 0.14, 1.12,
		-0.12 },
		{ -0.42, 0.3, -0.5, -0.28, 0.75, 0 }, { 0.28, 0.3, -0.5, 0.42, 0.75, 0 } }))
	local frame = { { -0.35, -0.5, -0.12, 0.35, -0.38, 0.12 }, { -0.35, -0.38, -0.06, -0.24, 1.2, 0.06 }, { -0.24, 1.05,
		-0.06, 0.3, 1.2, 0.06 },
		{ 0.18, 0.6, -0.06, 0.34, 1.1, 0.06 }, { 0.05, -0.38, -0.06, 0.2, 0.65, 0.06 } }
	local strings = table.copy(frame)
	for i = 0, 3 do strings[#strings + 1] = { -0.18 + i * 0.08, -0.38, -0.012, -0.16 + i * 0.08, 1.05, 0.012 } end
	furniture("glass_harp", S("Harpe de verre"), "quartz_rib", 6, strings)
	furniture("glass_harp_mute", S("Harpe sans cordes"), "quartz_rib", 6, frame)
	local desk = { { -0.2, -0.5, -0.2, 0.2, -0.4, 0.2 }, { -0.06, -0.4, -0.06, 0.06, 0.2, 0.06 }, { -0.38, 0.2, -0.28,
		0.38, 0.28, 0.28 } }
	local open, shut = table.copy(desk), table.copy(desk)
	open[#open + 1] = { -0.34, 0.28, -0.22, 0.34, 0.33, 0.22 }
	shut[#shut + 1] = { -0.17, 0.28, -0.22, 0.17, 0.42, 0.22 }
	furniture("lectern_open", S("Livre de verre ouvert"), "quartz_rib", 7, open)
	furniture("lectern_shut", S("Livre de verre fermé"), "quartz_rib", 7, shut)
	local ball = { { -0.2, -0.5, -0.2, 0.2, -0.4, 0.2 }, { -0.05, -0.4, -0.05, 0.05, -0.2, 0.05 }, { -0.3, -0.05, -0.3,
		0.3, 0.35, 0.3 },
		{ -0.2, -0.2, -0.2, 0.2, 0.5, 0.2 }, { -0.36, 0.02, -0.2, 0.36, 0.28, 0.2 }, { -0.2, 0.02, -0.36, 0.2, 0.28, 0.36 } }
	furniture("glass_globe", S("Globe de braise"), "ember_glass", 9, ball)
	furniture("glass_globe_dark", S("Globe éteint"), "mirror_obsidian", nil, ball)
	furniture("glass_rose_bed", S("Rose de verre"), "ember_rib", 6, { { -0.03, -0.5, -0.03, 0.03, 0.1, 0.03 }, { -0.2,
		0.1, -0.2, 0.2, 0.16, 0.2 },
		{ -0.14, 0.16, -0.14, 0.14, 0.3, 0.14 }, { -0.06, 0.3, -0.06, 0.06, 0.38, 0.06 }, { 0.03, -0.2, -0.03, 0.2, -0.16,
			0.03 } })

	-- Braseros du dessous : froids, puis allumés
	local bowl = { { -0.3, -0.5, -0.3, 0.3, -0.4, 0.3 }, { -0.08, -0.4, -0.08, 0.08, 0, 0.08 }, { -0.42, 0, -0.42, 0.42,
		0.2, 0.42 } }
	local lit = table.copy(bowl)
	lit[#lit + 1] = { -0.28, 0.2, -0.28, 0.28, 0.5, 0.28 }
	register("cold_brazier", { description = S("Brasero froid"), drawtype = "nodebox",
		tiles = { { name = tex("mirror_obsidian") } },
		node_box = { type = "fixed", fixed = bowl }, paramtype = "light", light_source = 3, diggable = false, drop = "",
		groups = table.copy(fixed) })
	register("lit_brazier", { description = S("Brasero de braise"), drawtype = "nodebox",
		tiles = { { name = tex("ember_rib") } },
		node_box = { type = "fixed", fixed = lit }, paramtype = "light", light_source = 13, diggable = false, drop = "",
		groups = table.copy(fixed) })

	-- Arène : miroirs orientables, chaîne et lustre
	for state, z in pairs({ a = 1, b = -1 }) do
		local plane = { { -0.3, -0.5, -0.3, 0.3, -0.35, 0.3 } }
		for i = -3, 3 do plane[#plane + 1] = { i * 0.14 - 0.08, -0.35, z * i * 0.14 - 0.08, i * 0.14 + 0.08, 1.4,
			z * i * 0.14 + 0.08 } end
		register("turning_mirror_" .. state, { description = S("Miroir du Souffleur"), drawtype = "nodebox",
			tiles = { { name = tex("turning_mirror") } }, node_box = { type = "fixed", fixed = plane }, paramtype = "light",
			light_source = 7, diggable = false, drop = "", groups = table.copy(fixed) })
	end
	register("lustre_anchor", { description = S("Attache de lustre"), drawtype = "nodebox",
		tiles = { { name = tex("quartz_rib") } },
		node_box = { type = "fixed", fixed = { { -0.35, -0.5, -0.35, 0.35, -0.3, 0.35 }, { -0.1, -0.3, -0.1, 0.1, 0.5,
			0.1 } } },
		paramtype = "light", paramtype2 = "facedir", light_source = 8, diggable = false, drop = "",
			groups = table.copy(fixed) })
	register("lustre_chain", { description = S("Chaîne de lustre"), drawtype = "plantlike",
		tiles = { { name = tex("glass_chain") } },
		paramtype = "light", light_source = 6, sunlight_propagates = true, walkable = false, diggable = false, drop = "",
		groups = table.copy(fixed) })
	register("lustre", { description = S("Lustre de braise"), tiles = { { name = tex("ember_glass") } },
		drawtype = "glasslike",
		use_texture_alpha = "blend", paramtype = "light", light_source = 13, diggable = false, drop = "",
			groups = table.copy(fixed) })
	register("blowpipe_stand", { description = S("Canne du maître-verrier"), drawtype = "nodebox",
		tiles = { { name = tex("ember_rib") } },
		node_box = { type = "fixed", fixed = { { -0.4, -0.5, -0.4, 0.4, -0.2, 0.4 }, { -0.05, -0.2, -0.05, 0.05, 1.3, 0.05 },
			{ -0.18, 1.1, -0.18, 0.18, 1.45, 0.18 } } }, paramtype = "light", light_source = 12, diggable = false, drop = "",
		groups = table.copy(fixed) })
end
