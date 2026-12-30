-- Flore du désert : du verre qui pousse, de la cendre qui roule.
return function(S, base)
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function plant(name, title, light, height, def)
		def = def or {}
		def.description, def.drawtype, def.tiles = title, "plantlike", { { name = tex(name) } }
		def.inventory_image, def.wield_image = tex(name), tex(name)
		def.paramtype, def.light_source, def.sunlight_propagates = "light", light, true
		def.walkable, def.is_ground_content = false, true
		def.selection_box = { type = "fixed", fixed = { -0.35, -0.5, -0.35, 0.35, height, 0.35 } }
		def.groups = def.groups or { snappy = 3, flora = 1, attached_node = 1 }
		core.register_node("netheraddons:" .. name, def)
	end
	-- on se coupe à la traverser, pas à la cueillir
	plant("glass_rose", S("Rose de verre"), 6, 0.35, { damage_per_second = 1, sounds = base.snd.glass })
	plant("glass_thorn", S("Épines de verre"), 4, 0.45, { damage_per_second = 1, sounds = base.snd.glass,
		visual_scale = 1.3,
		groups = { cracky = 3, oddly_breakable_by_hand = 2, attached_node = 1 } })
	plant("ash_bush", S("Buisson de cendre"), nil, 0.4, { buildable_to = true, sounds = base.snd.leaves,
		drop = { max_items = 1, items = { { items = { "netheraddons:live_ash" }, rarity = 6 },
			{ items = { "default:stick" } } } } })
end
