-- Blocs des petits lieux du cimetière.
return function(kit)
	local S, base = kit.S, kit.base
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.is_ground_content = false
		core.register_node("netheraddons:" .. name, def)
	end
	-- Un feu qui ne brûle rien, ne s'étend pas, et n'a besoin de personne
	register("cosy_fire", { description = S("Feu tranquille"), drawtype = "firelike", tiles = { { name = tex("cosy_fire"),
		animation = { type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = 1.2 } } },
			inventory_image = tex("cosy_fire_item"),
		paramtype = "light", light_source = 13, walkable = false, sunlight_propagates = true,
		groups = { dig_immediate = 3, not_in_creative_inventory = 1 }, drop = "", sounds = base.snd.leaves })
	register("bone_rug", { description = S("Tapis de mousse tressée"), drawtype = "nodebox",
		tiles = { { name = tex("bone_rug") } },
		node_box = { type = "fixed", fixed = { -0.5, -0.5, -0.5, 0.5, -0.45, 0.5 } }, paramtype = "light", walkable = false,
		groups = { snappy = 3, oddly_breakable_by_hand = 3 }, sounds = base.snd.leaves })

	-- Osselet géant : trois faces possibles, la moelle vers le haut est la bonne
	for face = 0, 2 do
		register("knuckle_face_" .. face, { description = S("Osselet géant"), tiles = { { name = tex("knuckle_face_"
			.. face) },
			{ name = tex("bone_polished") } }, paramtype = "light", light_source = face == 0 and 9 or 2, diggable = false,
			groups = { unbreakable = 1, not_in_creative_inventory = 1 }, drop = "", on_blast = function() end,
			sounds = base.snd.stone })
	end

	-- Nef des Côtes ------------------------------------------------------------------------------------------------
	local hidden = { unbreakable = 1, not_in_creative_inventory = 1 }
	local function fixed(name, title, def)
		def.description, def.diggable, def.drop, def.groups = title, false, "", table.copy(hidden)
		def.on_blast, def.sounds = function() end, def.sounds or base.snd.stone
		def.tiles = def.tiles or { { name = tex(name) } }
		register(name, def)
	end
	register("blue_glass", { description = S("Verre bleu moelle"), drawtype = "glasslike",
		tiles = { { name = tex("blue_glass") } },
		use_texture_alpha = "blend", paramtype = "light", light_source = 11, sunlight_propagates = true,
		groups = { cracky = 3, oddly_breakable_by_hand = 2 }, sounds = base.snd.glass })
	core.register_craft({ output = "netheraddons:blue_glass 4", type = "shapeless", recipe = { "default:glass",
		"default:glass",
		"default:glass", "default:glass", "netheraddons:marrow_glow" } })
	fixed("bell_bone", S("Cloche d'os"), { paramtype = "light", light_source = 6 })
	fixed("bone_gate", S("Grille d'os"), { drawtype = "nodebox", paramtype = "light", sunlight_propagates = true,
		tiles = { { name = tex("petrified_bone") } }, node_box = { type = "fixed", fixed = { { -0.4, -0.5, -0.12, -0.15, 0.5,
			0.12 },
			{ 0.15, -0.5, -0.12, 0.4, 0.5, 0.12 }, { -0.5, -0.1, -0.08, 0.5, 0.1, 0.08 } } }, paramtype2 = "facedir" })
	fixed("clapper_socket", S("Lutrin vide"), { paramtype = "light", light_source = 5,
		tiles = { { name = tex("clapper_socket") }, { name = tex("bone_polished") } } })
	fixed("clapper_socket_full", S("Lutrin garni"), { paramtype = "light", light_source = 12,
		tiles = { { name = tex("clapper_socket_full") }, { name = tex("bone_polished") } } })
	fixed("pillar_bone", S("Pilier d'os"), { tiles = { { name = tex("bone_polished") }, { name = tex("bone_polished") },
		{ name = tex("petrified_bone") } } })
	fixed("last_chisel", S("Ciseau du dernier sculpteur"), { drawtype = "nodebox", paramtype = "light", light_source = 9,
		tiles = { { name = tex("bone_polished") } }, sunlight_propagates = true, node_box = { type = "fixed", fixed = {
			{ -0.4, -0.5, -0.4, 0.4, 0.1, 0.4 }, { -0.06, 0.1, -0.06, 0.06, 0.75, 0.06 }, { -0.12, 0.6, -0.12, 0.12, 0.95,
				0.12 } } } })

	-- Battant d'os : se ramasse, se pose dans un lutrin, et peut-être dans une main
	register("bone_clapper", { description = S("Battant d'os") .. "\n"
		.. S("Il manque à une cloche. Peut-être à quelqu'un aussi"),
		drawtype = "nodebox", tiles = { { name = tex("bone_clapper") } }, paramtype = "light", light_source = 8,
		node_box = { type = "fixed", fixed = { { -0.1, -0.2, -0.1, 0.1, 0.5, 0.1 }, { -0.25, -0.5, -0.25, 0.25, -0.1,
			0.25 } } },
		groups = { cracky = 3, oddly_breakable_by_hand = 3 }, sounds = base.snd.stone })
end
