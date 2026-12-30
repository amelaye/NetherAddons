-- Blocs du cimetière autres que le terrain : flore, os sculptés, nid, tas du Fossoyeur, sceau.
return function(S, base)
	local snd = base.snd
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.groups = def.groups or {}
		core.register_node("netheraddons:" .. name, def)
	end
	local function plant(name, title, light, height)
		register(name, { description = title, drawtype = "plantlike", tiles = { { name = tex(name) } },
			inventory_image = tex(name), wield_image = tex(name), paramtype = "light", light_source = light,
			sunlight_propagates = true, walkable = false, buildable_to = light == nil, is_ground_content = true,
			selection_box = { type = "fixed", fixed = { -0.3, -0.5, -0.3, 0.3, height, 0.3 } },
			groups = { snappy = 3, flora = 1, attached_node = 1 }, sounds = snd.leaves })
	end
	plant("bone_lichen", S("Lichen d'os"), nil, -0.1)
	plant("ossicle_flower", S("Fleur-osselet"), 6, 0.2)
	plant("grave_grass", S("Herbe funéraire"), nil, 0)

	base.family(S, "bone_polished", "netheraddons:petrified_bone", { S("Os poli"), S("Escalier d'os poli"),
		S("Dalle d'os poli"),
		S("Angle rentrant d'os poli"), S("Angle sortant d'os poli") }, "stone", { cracky = 2 })
	base.family(S, "bone_brick", "netheraddons:bone_polished", { S("Brique d'os"), S("Escalier de brique d'os"),
		S("Dalle de brique d'os"), S("Angle rentrant de brique d'os"), S("Angle sortant de brique d'os") }, "stone",
			{ cracky = 2 })
	base.family(S, "slate_brick", "netheraddons:grave_slate", { S("Brique d'ardoise funéraire"),
		S("Escalier de brique d'ardoise funéraire"), S("Dalle de brique d'ardoise funéraire"),
		S("Angle rentrant de brique d'ardoise funéraire"), S("Angle sortant de brique d'ardoise funéraire") }, "stone",
		{ cracky = 3 })
	register("marrow_lamp", { description = S("Lanterne de moelle"), tiles = { { name = tex("marrow_lamp") } },
		paramtype = "light",
		light_source = 14, is_ground_content = false, groups = { cracky = 3, oddly_breakable_by_hand = 2 },
			sounds = snd.glass })
	core.register_craft({ output = "netheraddons:marrow_lamp", recipe = { { "netheraddons:marrow_glow",
		"netheraddons:marrow_glow" },
		{ "netheraddons:petrified_bone", "netheraddons:petrified_bone" } } })

	-- Os sonore : une côte que l'on frappe. Le comportement est branché par l'Orchestre des côtes.
	register("singing_bone", { description = S("Os sonore"), tiles = { { name = tex("singing_bone") } },
		paramtype = "light",
		light_source = 3, is_ground_content = false, diggable = false, groups = { not_in_creative_inventory = 1 }, drop = "",
		sounds = snd.stone })
	register("bone_seal", { description = S("Dalle d'os scellée"), tiles = { { name = tex("bone_seal") } },
		is_ground_content = false,
		diggable = false, groups = { unbreakable = 1, not_in_creative_inventory = 1 }, drop = "", on_blast = function() end,
		sounds = snd.stone })
	base.nest(S, "bone_nest", { S("Nid d'ossements"), S("Nid d'ossements éteint") },
		{ "netheraddons:marrow_cruncher", "netheraddons:marrow_cruncher", "netheraddons:marrow_cruncher" },
		"netheraddons:petrified_bone 2")

	-- Tas du Fossoyeur doux : tout ce qu'il a enterré. Le creuser rend tout.
	register("burial_mound", { description = S("Tas fraîchement retourné"), drawtype = "nodebox",
		tiles = { { name = tex("burial_mound") } },
		node_box = { type = "fixed", fixed = { { -0.5, -0.5, -0.5, 0.5, -0.2, 0.5 }, { -0.35, -0.2, -0.35, 0.35, 0.05,
			0.35 } } },
		paramtype = "light", is_ground_content = false, groups = { crumbly = 3, not_in_creative_inventory = 1 }, drop = "",
		sounds = snd.sand,
		on_construct = function(pos) core.get_meta(pos):get_inventory():set_size("main", 32) end,
		on_destruct = function(pos)
			local inv = core.get_meta(pos):get_inventory()
			for _, stack in ipairs(inv:get_list("main") or {}) do if not stack:is_empty() then core.add_item(pos, stack) end end
		end })
end
