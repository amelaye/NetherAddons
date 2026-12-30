-- Objets des Terres mécaniques. Le sifflet et la montre sont des trophées (src/bosses/trophies.lua).
return function(S)
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function item(name, title, hint)
		core.register_craftitem("netheraddons:" .. name, { description = title .. (hint and "\n" .. hint or ""),
			inventory_image = tex(name) })
	end
	item("ancient_alloy", S("Alliage ancien"))
	item("ancient_component", S("Composant ancien"), S("Deux suffisent à réparer un Numéro 7"))
	item("iron_filings", S("Limaille"))
	item("rivets", S("Rivets"))
	local ALLOY, PART = "netheraddons:ancient_alloy", "netheraddons:ancient_component"
	core.register_craft({ output = "default:steel_ingot", type = "shapeless", recipe = { "netheraddons:iron_filings",
		"netheraddons:iron_filings", "netheraddons:iron_filings", "netheraddons:iron_filings" } })
	core.register_craft({ output = PART, recipe = { { "netheraddons:rivets", ALLOY, "netheraddons:rivets" }, { ALLOY,
		"default:mese_crystal", ALLOY }, { "netheraddons:rivets", ALLOY, "netheraddons:rivets" } } })

	-- Noyau aimanté : tenu en main, un clic rappelle à soi ce qui traîne
	local ready = {}
	core.register_craftitem("netheraddons:magnet_core", { description = S("Noyau aimanté") .. "\n"
			.. S("Un clic attire les objets tombés à huit blocs"), inventory_image = tex("magnet_core"), stack_max = 1,
		on_use = function(stack, player)
			local name, now = player:get_player_name(), core.get_us_time() / 1000000
			if (ready[name] or 0) > now then return stack end
			ready[name] = now + 1.5
			local goal = vector.offset(player:get_pos(), 0, 0.8, 0)
			for _, obj in ipairs(core.get_objects_inside_radius(goal, 8)) do
				local entity = obj:get_luaentity()
				if entity and entity.name == "__builtin:item" then
					local p = obj:get_pos()
					obj:set_velocity(vector.add(vector.multiply(vector.direction(p, goal), 7), vector.new(0, 2.5, 0)))
				end
			end
			core.sound_play("netheraddons_magnet", { pos = goal, gain = 0.6, max_hear_distance = 16 }, true)
			return stack
		end })
	core.register_on_leaveplayer(function(player) ready[player:get_player_name()] = nil end)

	-- Cisailles à ressort, la fabrication clé du biome : tout ce qui se coupe se coupe d'un geste, câbles et fibres
	core.register_tool("netheraddons:spring_shears", { description = S("Cisailles à ressort") .. "\n"
			.. S("Coupent fibres, câbles et feuillages d'un seul geste, sans bruit"),
		inventory_image = tex("spring_shears"), tool_capabilities = { full_punch_interval = 0.8, max_drop_level = 1,
			damage_groups = { fleshy = 3 }, groupcaps = {
				snappy = { times = { [1] = 0.7, [2] = 0.3, [3] = 0.1 }, uses = 90, maxlevel = 3 },
				choppy = { times = { [3] = 0.3 }, uses = 90, maxlevel = 1 } } }, groups = { shears = 1 } })
	core.register_craft({ output = "netheraddons:spring_shears", recipe = { { ALLOY, "", ALLOY }, { "",
		"netheraddons:spring_steel", "" }, { ALLOY, "", ALLOY } } })
	core.register_craft({ output = "netheraddons:spring_steel 2", recipe = { { "default:steel_ingot", ALLOY,
		"default:steel_ingot" } } })

	-- Technic : des raccourcis, jamais une boucle. Chaque objet cité est vérifié une fois tous les mods chargés.
	core.register_on_mods_loaded(function()
		if not core.get_modpath("technic") then return end
		for _, c in ipairs({ { "technic:machine_casing", 1, ALLOY, 4 }, { "technic:copper_coil", 2, PART, 1 } }) do
			if core.registered_items[c[1]] then
				local recipe = {}
				for i = 1, c[4] do recipe[i] = c[3] end
				core.register_craft({ output = c[1] .. " " .. c[2], type = "shapeless", recipe = recipe })
			else
				core.log("warning", "[netheraddons] Technic sans " .. c[1] .. " : recette ignorée")
			end
		end
	end)
end
