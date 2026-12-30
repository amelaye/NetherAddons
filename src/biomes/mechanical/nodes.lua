-- Flore de fer et bouches de vapeur. Les câbles poussent, les champignons s'oxydent, la mousse est de l'huile.
return function(S, base)
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function plant(name, title, light, def)
		def.description, def.drawtype, def.tiles = title, "plantlike", { { name = tex(name) } }
		def.inventory_image, def.wield_image = tex(name), tex(name)
		def.paramtype, def.light_source, def.sunlight_propagates = "light", light, true
		def.walkable, def.is_ground_content = false, true
		def.selection_box = def.selection_box or { type = "fixed", fixed = { -0.35, -0.5, -0.35, 0.35, 0.3, 0.35 } }
		core.register_node("netheraddons:" .. name, def)
	end
	plant("copper_mushroom", S("Champignon de cuivre"), 5, { visual_scale = 1.2, sounds = base.snd.metal,
		groups = { snappy = 3, flora = 1, attached_node = 1 } })
	plant("oil_moss", S("Mousse d'huile"), 3, { buildable_to = true, sounds = base.snd.leaves,
		groups = { snappy = 3, flora = 1, attached_node = 1 } })
	-- les câbles pendent des plafonds, et l'on y grimpe
	local rope = { type = "fixed", fixed = { -0.25, -0.5, -0.25, 0.25, 0.5, 0.25 } }
	plant("cable_vine", S("Câble-liane") .. "\n" .. S("On peut y grimper"), nil, {
		climbable = true, sounds = base.snd.leaves,
		selection_box = rope, groups = { snappy = 2, choppy = 3, oddly_breakable_by_hand = 1 } })
	plant("cable_bulb", S("Ampoule sauvage"), 12, { climbable = true, sounds = base.snd.glass, selection_box = rope,
		groups = { snappy = 2, cracky = 3, oddly_breakable_by_hand = 2 } })

	core.register_node("netheraddons:alloy_vein", { description = S("Filon d'alliage ancien"),
		tiles = { { name = tex("alloy_vein") } }, paramtype = "light", light_source = 5, is_ground_content = true,
		groups = { cracky = 2 }, sounds = base.snd.metal, drop = { max_items = 2, items = {
			{ items = { "netheraddons:ancient_component" }, rarity = 9 }, { items = { "netheraddons:ancient_alloy" } } } } })
	core.register_node("netheraddons:steam_grille", { description = S("Bouche de vapeur"),
		tiles = { { name = tex("steam_grille") }, { name = tex("iron_grate") } }, is_ground_content = true,
		groups = { cracky = 2 }, sounds = base.snd.metal })
end
