-- Objets du cimetière : butin, outils d'os, engrais, appât sonore.
return function(S)
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function item(name, title, def)
		def = def or {}
		def.description, def.inventory_image = title, tex(name)
		core.register_craftitem("netheraddons:" .. name, def)
	end
	local function use_one(stack, player)
		if not core.is_creative_enabled(player:get_player_name()) then stack:take_item() end
		return stack
	end
	local BONE = "netheraddons:petrified_bone"

	item("skull_shell", S("Carapace-crâne"))
	item("mandible", S("Mandibule"))

	-- Vertèbre sonore : lancée, elle attire les créatures là où elle tombe
	item("ringing_vertebra", S("Vertèbre sonore") .. "\n"
		.. S("À poser d'un clic au sol : elle sonne et attire les créatures"), {
		on_place = function(stack, player, pointed)
			local pos = pointed.above
			if not pos or not player then return stack end
			core.sound_play("netheraddons_small_bell", { pos = pos, gain = 1, max_hear_distance = 32 }, true)
			for i = 0, 5 do core.after(i, function()
				for _, obj in ipairs(core.get_objects_inside_radius(pos, 20)) do
					local entity = obj:get_luaentity()
					if entity and entity._cmi_is_mob and entity.type == "monster" and not entity.fight_key and not entity.asleep then
						if entity.stop_attack and entity.state == "attack" then entity:stop_attack() end
						if entity.yaw_to_pos and vector.distance(obj:get_pos(), pos) > 2 then
							entity:yaw_to_pos(pos)
							entity:set_velocity(entity.run_velocity or 2)
						end
					end
				end
			end) end
			return use_one(stack, player)
		end })

	-- Poudre d'os : fait pousser jeunes arbres, cultures, et la flore du cimetière sur sa mousse
	item("bone_meal", S("Poudre d'os") .. "\n" .. S("Engrais : pousses, cultures, mousse funéraire"), {
		on_place = function(stack, player, pointed)
			local pos = pointed.under
			local node = core.get_node(pos)
			local def, name = core.registered_nodes[node.name], player and player:get_player_name() or ""
			if not def or core.is_protected(pos, name) then return stack end
			local done = false
			if core.get_item_group(node.name, "sapling") > 0 and def.on_timer then
				def.on_timer(pos, 0)
				done = true
			elseif def.next_plant and core.registered_nodes[def.next_plant] then
				core.set_node(pos, { name = def.next_plant, param2 = node.param2 })
				local after = core.registered_nodes[def.next_plant]
				if after.on_timer then core.get_node_timer(pos):start(math.random(166, 286)) end
				done = true
			elseif node.name == "netheraddons:funeral_moss" then
				for _ = 1, 6 do
					local p = vector.offset(pos, math.random(-2, 2), 1, math.random(-2, 2))
					if core.get_node(p).name == "air" and core.get_node(vector.offset(p, 0, -1, 0)).name == node.name
						and not core.is_protected(p, name) then
						core.set_node(p, { name = math.random(4) == 1 and "netheraddons:ossicle_flower" or "netheraddons:grave_grass" })
						done = true
					end
				end
			end
			if not done then return stack end
			core.add_particlespawner({ amount = 12, time = 0.3, minpos = vector.offset(pos, -0.4, 0, -0.4),
				maxpos = vector.offset(pos, 0.4, 0.8, 0.4), minvel = { x = 0, y = 0.5, z = 0 }, maxvel = { x = 0, y = 1, z = 0 },
				minexptime = 0.4, maxexptime = 0.8, minsize = 1, maxsize = 2, texture = "netheraddons_steam.png" })
			return use_one(stack, player)
		end })
	core.register_craft({ output = "netheraddons:bone_meal 6", recipe = { { BONE } } })

	-- Outils d'os. La pioche est la fabrication clé : le verre volcanique du désert cède trois fois plus vite.
	core.override_item("netheraddons:volcanic_glass", { groups = { cracky = 2, bone_brittle = 1 } })
	core.register_tool("netheraddons:bone_pick", { description = S("Pioche d'os pétrifié") .. "\n"
			.. S("Rapide sur le verre volcanique et l'obsidienne"), inventory_image = tex("bone_pick"),
		tool_capabilities = { full_punch_interval = 1, max_drop_level = 3, damage_groups = { fleshy = 4 }, groupcaps = {
			cracky = { times = { [1] = 3.2, [2] = 1.3, [3] = 0.7 }, uses = 30, maxlevel = 2 },
			bone_brittle = { times = { [1] = 0.4 }, uses = 60, maxlevel = 3 } } }, sound = { breaks = "default_tool_breaks" },
		groups = { pickaxe = 1 } })
	core.register_tool("netheraddons:bone_shovel", { description = S("Pelle d'os") .. "\n"
		.. S("Usée par des siècles de bonnes intentions"),
		inventory_image = tex("bone_shovel"), wield_image = tex("bone_shovel") .. "^[transformR90",
		tool_capabilities = { full_punch_interval = 1.1, max_drop_level = 2, damage_groups = { fleshy = 5 }, groupcaps = {
			crumbly = { times = { [1] = 0.8, [2] = 0.35, [3] = 0.2 }, uses = 60, maxlevel = 3 } } },
		sound = { breaks = "default_tool_breaks" }, groups = { shovel = 1 } })
	core.register_craft({ output = "netheraddons:bone_pick", recipe = { { BONE, "netheraddons:mandible", BONE },
		{ "", "group:stick", "" }, { "", "group:stick", "" } } })

	-- Le crâne sert de casque avec 3d_armor, de décor sinon
	if core.get_modpath("3d_armor") and core.global_exists("armor") then
		armor:register_armor("netheraddons:helmet_skull", { description = S("Casque-crâne"),
			inventory_image = tex("helmet_skull"),
			texture = "netheraddons_helmet_skull_worn.png", preview = "netheraddons_helmet_skull_worn_preview.png",
			groups = { armor_head = 1, armor_heal = 0, armor_use = 300 }, armor_groups = { fleshy = 11 },
			damage_groups = { cracky = 2, snappy = 1, level = 2 } })
		core.register_craft({ output = "netheraddons:helmet_skull", recipe = { { "netheraddons:skull_shell",
			"netheraddons:skull_shell",
			"netheraddons:skull_shell" }, { "netheraddons:skull_shell", "", "netheraddons:skull_shell" } } })
	end
	core.register_craft({ output = "netheraddons:marrow_lamp 2", recipe = { { "netheraddons:skull_shell" },
		{ "netheraddons:marrow_glow" } } })
end
