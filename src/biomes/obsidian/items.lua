-- Objets du désert : dard, cendre vive, lame et cape. La canne du verrier est un trophée (src/bosses/trophies.lua).
return function(S)
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	core.register_craftitem("netheraddons:glass_sting", { description = S("Dard de verre"),
		inventory_image = tex("glass_sting") })
	core.register_craftitem("netheraddons:live_ash", { description = S("Cendre vive") .. "\n" .. S("Elle brûle encore"),
		inventory_image = tex("live_ash"), groups = { flammable = 1 } })
	core.register_craft({ type = "fuel", recipe = "netheraddons:live_ash", burntime = 60 })

	-- Lame : le meilleur tranchant du Nether, et le plus cassant
	core.register_tool("netheraddons:glass_blade", { description = S("Lame d'obsidienne pure") .. "\n"
			.. S("Très tranchante, très cassante"), inventory_image = tex("glass_blade"),
		tool_capabilities = { full_punch_interval = 0.65, max_drop_level = 1, damage_groups = { fleshy = 10 }, groupcaps = {
			snappy = { times = { [1] = 1.4, [2] = 0.7, [3] = 0.22 }, uses = 24, maxlevel = 3 } } },
		sound = { breaks = "default_break_glass" }, groups = { sword = 1 } })
	core.register_craft({ output = "netheraddons:glass_blade", recipe = { { "netheraddons:glass_sting" },
		{ "netheraddons:pure_obsidian" }, { "group:stick" } } })

	-- Cape de cendre, la fabrication clé du biome : la tempête ne la voit pas, les créatures non plus, ou presque
	local CLOAK = "netheraddons:ash_cloak"
	local title = S("Cape de cendre") .. "\n" .. S("Les tempêtes la traversent. Les créatures vous voient de moins loin")
	if core.get_modpath("3d_armor") and core.global_exists("armor") then
		armor:register_armor(CLOAK, { description = title, inventory_image = tex("ash_cloak"),
			texture = "netheraddons_ash_cloak_worn.png", preview = "netheraddons_ash_cloak_worn_preview.png",
			groups = { armor_torso = 1, armor_heal = 0, armor_use = 400 }, armor_groups = { fleshy = 9 },
			damage_groups = { cracky = 3, snappy = 3, level = 1 } })
	else
		core.register_tool(CLOAK, { description = title .. "\n" .. S("Il suffit de l'avoir sur soi"),
			inventory_image = tex("ash_cloak") })
	end
	local ASH = "netheraddons:live_ash"
	core.register_craft({ output = CLOAK, recipe = { { ASH, "", ASH }, { "group:wool", ASH, "group:wool" },
		{ "group:wool", "netheraddons:glass_rose", "group:wool" } } })
	core.register_craft({ output = "netheraddons:fulgurite 2", type = "cooking", recipe = "netheraddons:black_sandstone",
		cooktime = 12 })
end
