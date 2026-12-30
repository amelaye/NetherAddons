-- Blocs du marais autres que le terrain : flore, cristaux, geysers, gaz, blocs taillés.
-- Le comportement est ailleurs : geysers.lua, gas.lua, hazards.lua.
return function(S, base)
	local snd = base.snd
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function register(name, def)
		def.groups = def.groups or {}
		core.register_node("netheraddons:" .. name, def)
	end

	-- Une tige cassée entraîne le reste : vers le haut pour un roseau, vers le bas pour une barbe
	local function chain(step)
		return function(pos, _, _, digger)
			local next_pos = vector.offset(pos, 0, step, 0)
			local node = core.get_node(next_pos)
			if core.get_item_group(node.name, step > 0 and "na_reed" or "na_beard") > 0 then
				core.node_dig(next_pos, node, digger)
			end
		end
	end

	-- Plantes : deux dessins croisés, cassables à la main
	local function plant(name, description, def)
		local h = def.height or 0.3
		register(name, {
			description = description, drawtype = "plantlike", tiles = { { name = tex(name) } },
			inventory_image = tex(def.icon or name), wield_image = tex(def.icon or name),
			paramtype = "light", light_source = def.light, sunlight_propagates = true,
			walkable = false, climbable = def.climbable, buildable_to = def.buildable_to, waving = def.waving,
			is_ground_content = true, visual_scale = def.scale,
			selection_box = { type = "fixed", fixed = def.box or { -0.3, -0.5, -0.3, 0.3, h, 0.3 } },
			groups = { snappy = 3, flora = def.flora, attached_node = def.attached, na_reed = def.reed, na_beard = def.beard,
				not_in_creative_inventory = def.hidden },
			drop = def.drop, sounds = snd.leaves,
			after_dig_node = def.reed and chain(1) or def.beard and chain(-1) or nil,
		})
	end
	plant("amber_grass", S("Herbe ambrée"), { buildable_to = true, waving = 1, attached = 1, height = 0.1, flora = 1 })
	plant("lampion_mushroom", S("Champignon-lampion"), { light = 9, attached = 1, height = 0.1 })
	plant("hollow_reed", S("Roseau creux"), { height = 0.5, reed = 1, waving = 0 })
	plant("hollow_reed_tip", S("Pointe de roseau creux"), { height = 0.4, reed = 1, hidden = 1, waving = 1,
		drop = "netheraddons:hollow_reed" })
	plant("sulfur_beard", S("Barbe de soufre"), { height = 0.5, climbable = true, beard = 1 })
	plant("sulfur_beard_tip", S("Pointe de barbe de soufre"), { height = 0.5, hidden = 1, climbable = true, beard = 1,
		drop = "netheraddons:sulfur_beard" })

	-- Champignon-lampion géant et arbre pétrifié
	register("lampion_stem", { description = S("Pied de champignon-lampion"), tiles = { { name = tex("lampion_stem") } },
		is_ground_content = true, groups = { choppy = 3, oddly_breakable_by_hand = 1 }, sounds = snd.leaves })
	register("lampion_cap", { description = S("Chapeau de champignon-lampion"), tiles = { { name = tex("lampion_cap") } },
		is_ground_content = true, paramtype = "light", light_source = 12,
		groups = { choppy = 3, oddly_breakable_by_hand = 2 }, sounds = snd.leaves })
	register("petrified_log", { description = S("Bois pétrifié"), tiles = { { name = tex("petrified_log_top") },
		{ name = tex("petrified_log_top") }, { name = tex("petrified_log") } }, paramtype2 = "facedir",
		on_place = core.rotate_node, is_ground_content = true, groups = { cracky = 3, choppy = 2 }, sounds = snd.stone })

	-- Soufre cristallisé : la ressource du biome. Une grappe au sol ou au plafond, à pointes inégales
	local shards = {
		{ -0.12, -0.5, -0.12, 0.12, 0.38, 0.12 }, { 0.06, -0.5, 0.06, 0.28, 0.08, 0.28 },
		{ -0.34, -0.5, 0.02, -0.12, -0.04, 0.24 }, { 0.12, -0.5, -0.34, 0.31, -0.16, -0.15 },
		{ -0.31, -0.5, -0.31, -0.15, -0.25, -0.12 },
	}
	local hanging = {}
	for i, b in ipairs(shards) do hanging[i] = { b[1], -b[5], b[3], b[4], 0.5, b[6] } end
	for name, boxes in pairs({ sulfur_cluster = shards, sulfur_cluster_down = hanging }) do
		register(name, {
			description = S("Grappe de soufre"), drawtype = "nodebox", tiles = { { name = tex("sulfur_shard") } },
			node_box = { type = "fixed", fixed = boxes },
			selection_box = { type = "fixed", fixed = { -0.35, name == "sulfur_cluster" and -0.5 or -0.38, -0.35, 0.35,
				name == "sulfur_cluster" and 0.38 or 0.5, 0.35 } },
			paramtype = "light", light_source = 5, sunlight_propagates = true, walkable = false, is_ground_content = true,
			groups = { cracky = 3, oddly_breakable_by_hand = 1,
				not_in_creative_inventory = name ~= "sulfur_cluster" and 1 or nil },
			drop = { max_items = 2, items = { { items = { "netheraddons:sulfur_crystal" } },
				{ items = { "netheraddons:sulfur_crystal" }, rarity = 2 } } },
			sounds = snd.glass,
		})
	end

	-- Nénuphar de soufre : porte trois secondes, coule, puis remonte (hazards.lua)
	for name, y in pairs({ sulfur_lily = -0.5, sulfur_lily_sunk = -0.5 }) do
		local up = name == "sulfur_lily"
		register(name, {
			description = S("Nénuphar de soufre"), drawtype = "nodebox",
			tiles = { { name = tex(name) } }, use_texture_alpha = "clip",
			node_box = { type = "fixed", fixed = { -0.5, y, -0.5, 0.5, y + 0.0625, 0.5 } },
			inventory_image = up and tex("sulfur_lily") or nil, wield_image = up and tex("sulfur_lily") or nil,
			paramtype = "light", sunlight_propagates = true, walkable = up, pointable = up, liquids_pointable = up,
			buildable_to = not up, is_ground_content = true,
			groups = { snappy = 3, not_in_creative_inventory = not up and 1 or nil },
			drop = up and "netheraddons:sulfur_lily" or "", sounds = snd.leaves,
		})
	end

	-- Croûte solide laissée par une Bavombre nourrie de glace : redevient de l'acide après dix secondes
	register("cured_acid", { description = S("Acide figé"), tiles = { { name = tex("cured_acid") } },
		paramtype = "light", light_source = 6, is_ground_content = false, drop = "", diggable = false,
		groups = { not_in_creative_inventory = 1 }, sounds = snd.glass,
		on_construct = function(pos) core.get_node_timer(pos):start(10) end,
		on_timer = function(pos) core.set_node(pos, { name = "netheraddons:acid_source" }) end })

	-- Lueur qui accompagne une Bavombre nourrie de pierre lumineuse. S'éteint seule si la créature disparaît.
	register("slug_light", { description = S("Lueur de Bavombre"), drawtype = "airlike", tiles = {}, paramtype = "light",
		light_source = 12, sunlight_propagates = true, walkable = false, pointable = false, buildable_to = true,
		is_ground_content = true, drop = "", groups = { not_in_creative_inventory = 1 },
		on_construct = function(pos) core.get_node_timer(pos):start(2) end,
		on_timer = function(pos) core.remove_node(pos) end })
	-- Un chunk voisin qui finit d'être généré réécrit sa bordure : il peut ressusciter une lueur ou un acide figé, sans
	-- leur minuteur. On les rattrape au chargement suivant.
	core.register_lbm({ name = "netheraddons:lost_timers", label = "Lueurs et acides figés oubliés",
		run_at_every_load = true,
		nodenames = { "netheraddons:slug_light", "netheraddons:cured_acid" },
		action = function(pos)
			local timer = core.get_node_timer(pos)
			if not timer:is_started() then timer:start(1) end
		end })

	-- Blocs taillés, avec dalles et escaliers
	local function family(name, recipe_from, titles, sound, group)
		local full = "netheraddons:" .. name
		register(name, { description = titles[1], tiles = { { name = tex(name) } }, is_ground_content = false,
			groups = table.copy(group), sounds = snd[sound] })
		stairs.register_stair_and_slab("netheraddons_" .. name, full, group, { tex(name) }, titles[2], titles[3],
			snd[sound], true, titles[4], titles[5])
		core.register_craft({ output = full .. " 4",
			recipe = { { recipe_from, recipe_from }, { recipe_from, recipe_from } } })
	end
	local stone = { cracky = 3 }
	family("sulfur_rock_polished", "netheraddons:sulfur_rock", { S("Roche soufrée polie"),
		S("Escalier de roche soufrée polie"),
		S("Dalle de roche soufrée polie"), S("Angle rentrant de roche soufrée polie"),
		S("Angle sortant de roche soufrée polie") }, "stone", stone)
	family("sulfur_brick", "netheraddons:sulfur_rock_polished", { S("Brique de soufre"), S("Escalier de brique de soufre"),
		S("Dalle de brique de soufre"), S("Angle rentrant de brique de soufre"), S("Angle sortant de brique de soufre") },
		"stone", stone)
	family("travertine_polished", "netheraddons:travertine", { S("Travertin poli"), S("Escalier de travertin poli"),
		S("Dalle de travertin poli"), S("Angle rentrant de travertin poli"), S("Angle sortant de travertin poli") },
		"stone", stone)
	family("travertine_brick", "netheraddons:travertine_polished", { S("Brique de travertin"),
		S("Escalier de brique de travertin"), S("Dalle de brique de travertin"),
		S("Angle rentrant de brique de travertin"), S("Angle sortant de brique de travertin") }, "stone", stone)
	family("vermilion_brick", "netheraddons:vermilion_rock", { S("Brique vermillon"), S("Escalier de brique vermillon"),
		S("Dalle de brique vermillon"), S("Angle rentrant de brique vermillon"), S("Angle sortant de brique vermillon") },
		"stone", stone)
	family("petrified_planks", "netheraddons:petrified_log", { S("Planches pétrifiées"),
		S("Escalier de planches pétrifiées"),
		S("Dalle de planches pétrifiées"), S("Angle rentrant de planches pétrifiées"),
		S("Angle sortant de planches pétrifiées") }, "wood", { choppy = 2, cracky = 3 })
end
