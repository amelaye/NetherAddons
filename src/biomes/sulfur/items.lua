-- Objets du marais : ressource, butin des créatures, fabrications.
return function(S, base, gas, hazards, geysers)
	local function tex(name) return "netheraddons_" .. name .. ".png" end
	local function item(name, description, def)
		def = def or {}
		def.description, def.inventory_image = description, tex(name)
		core.register_craftitem("netheraddons:" .. name, def)
	end
	local function use_one(itemstack, player)
		if not core.is_creative_enabled(player:get_player_name()) then itemstack:take_item() end
		return itemstack
	end

	item("sulfur_crystal", S("Soufre cristallisé"))
	core.register_craft({ output = "netheraddons:sulfur_geode", recipe = {
		{ "netheraddons:sulfur_crystal", "netheraddons:sulfur_crystal" },
		{ "netheraddons:sulfur_crystal", "netheraddons:sulfur_crystal" } } })
	core.register_craft({ type = "fuel", recipe = "netheraddons:sulfur_crystal", burntime = 20 })

	item("antiacid_mucus", S("Mucus antiacide") .. "\n" .. S("À étaler sur soi : 30 s sans craindre l'acide"), {
		on_use = function(itemstack, player)
			if not hazards.add_mucus(player, 30) then return itemstack end
			core.sound_play("netheraddons_squish", { pos = player:get_pos(), gain = 0.6, max_hear_distance = 8 }, true)
			return use_one(itemstack, player)
		end })

	item("steam_bladder", S("Vessie à vapeur") .. "\n" .. S("À presser sous ses pieds : un bond de huit blocs"), {
		on_use = function(itemstack, player)
			geysers.toss(player, 8)
			local pos = player:get_pos()
			core.sound_play("netheraddons_geyser_jet", { pos = pos, gain = 0.5, pitch = 1.5, max_hear_distance = 20 }, true)
			core.add_particlespawner({ amount = 40, time = 0.3, minpos = vector.offset(pos, -0.4, 0, -0.4),
				maxpos = vector.offset(pos, 0.4, 0.3, 0.4), minvel = { x = -2, y = -1, z = -2 },
				maxvel = { x = 2, y = 1, z = 2 }, minexptime = 0.4, maxexptime = 0.9, minsize = 3, maxsize = 6,
				texture = "netheraddons_steam.png" })
			return use_one(itemstack, player)
		end })

	-- Lancers : une petite entité commune, dont l'effet dépend de l'objet
	local effects = {}
	core.register_entity("netheraddons:thrown", {
		initial_properties = { visual = "sprite", visual_size = { x = 0.5, y = 0.5 }, textures = { "blank.png" },
			physical = true, collide_with_objects = false, collisionbox = { -0.15, -0.15, -0.15, 0.15, 0.15, 0.15 },
			pointable = false, static_save = false },
		on_step = function(self, dtime, moveresult)
			self.life = (self.life or 0) + dtime
			if moveresult and moveresult.collides or self.life > 6 then
				local pos, effect = self.object:get_pos(), effects[self.kind or ""]
				self.object:remove()
				if effect then effect(pos, self.thrower) end
			end
		end,
	})
	local function throw(kind, effect)
		effects[kind] = effect
		return function(itemstack, player)
			local pos, dir = player:get_pos(), player:get_look_dir()
			pos.y = pos.y + (player:get_properties().eye_height or 1.5)
			local obj = core.add_entity(vector.add(pos, dir), "netheraddons:thrown")
			if not obj then return itemstack end
			local entity = obj:get_luaentity()
			entity.kind, entity.thrower = kind, player:get_player_name()
			obj:set_properties({ textures = { tex(kind) } })
			obj:set_velocity(vector.add(vector.multiply(dir, 14), { x = 0, y = 2, z = 0 }))
			obj:set_acceleration({ x = 0, y = -9.81, z = 0 })
			return use_one(itemstack, player)
		end
	end

	-- Les créatures de mobs_redo perdent leur cible dans la fumée, quinze secondes
	item("smoke_charge", S("Charge fumigène") .. "\n" .. S("À lancer : les créatures perdent votre trace"), {
		on_use = throw("smoke_charge", function(pos)
			core.sound_play("netheraddons_hiss", { pos = pos, gain = 1, max_hear_distance = 24 }, true)
			core.add_particlespawner({ amount = 420, time = 14, minpos = vector.offset(pos, -3, 0, -3),
				maxpos = vector.offset(pos, 3, 2.5, 3), minvel = { x = -0.3, y = 0.05, z = -0.3 },
				maxvel = { x = 0.3, y = 0.5, z = 0.3 }, minexptime = 2, maxexptime = 4, minsize = 10, maxsize = 18,
				texture = "netheraddons_smoke.png" })
			for i = 0, 14 do
				core.after(i, function()
					for _, obj in ipairs(core.get_objects_inside_radius(pos, 7)) do
						local entity = obj:get_luaentity()
						if entity and entity._cmi_is_mob and entity.state == "attack" and entity.stop_attack then
							entity:stop_attack()
						end
					end
				end)
			end
		end) })
	core.register_craft({ output = "netheraddons:smoke_charge 3", recipe = {
		{ "netheraddons:sulfur_crystal", "default:paper", "netheraddons:sulfur_crystal" },
		{ "", "default:coal_lump", "" } } })

	-- Le gaz en bouteille : une bouffée qui n'attend qu'une flamme. Ne remplace que de l'air, jamais en zone protégée.
	item("gas_vial", S("Fiole de gaz") .. "\n" .. S("À lancer : libère une bouffée de gaz inflammable"), {
		on_use = throw("gas_vial", function(pos, thrower)
			core.sound_play("default_break_glass", { pos = pos, gain = 0.6, max_hear_distance = 16 }, true)
			local center, cells = vector.round(pos), {}
			for x = -1, 1 do for y = -1, 1 do for z = -1, 1 do
				local p = vector.offset(center, x, y, z)
				if core.get_node(p).name == "air" and not core.is_protected(p, thrower or "") then cells[#cells + 1] = p end
			end end end
			core.bulk_set_node(cells, { name = "netheraddons:sulfur_gas" })
			core.after(20, function()
				for _, p in ipairs(cells) do
					if core.get_node(p).name == "netheraddons:sulfur_gas" then core.remove_node(p) end
				end
			end)
		end) })

	-- Torche à flamme bleue : plus claire que l'ordinaire, et la seule qui brûle sans rien allumer autour d'elle
	local animation = { type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = 3.3 }
	for suffix, part in pairs({ [""] = "floor", _wall = "wall", _ceiling = "ceiling" }) do
		local original = core.registered_nodes["default:torch" .. suffix]
		core.register_node("netheraddons:blue_torch" .. suffix, {
			description = S("Torche à flamme bleue") .. "\n" .. S("Froide : n'enflamme pas le gaz des marais"),
			drawtype = "mesh", mesh = "torch_" .. part .. ".obj", inventory_image = tex("blue_torch_item"),
			wield_image = tex("blue_torch_item"), tiles = { { name = tex("blue_torch"), animation = animation } },
			use_texture_alpha = "clip", paramtype = "light", paramtype2 = "wallmounted", sunlight_propagates = true,
			walkable = false, light_source = 13, is_ground_content = false,
			groups = { choppy = 2, dig_immediate = 3, attached_node = 1,
				not_in_creative_inventory = suffix ~= "" and 1 or nil },
			drop = "netheraddons:blue_torch", selection_box = original and original.selection_box,
			sounds = base.snd.wood,
			on_place = suffix == "" and function(itemstack, placer, pointed)
				local def = core.registered_nodes[core.get_node(pointed.under).name]
				if def and def.on_rightclick and not (placer and placer:get_player_control().sneak) then
					return def.on_rightclick(pointed.under, core.get_node(pointed.under), placer, itemstack, pointed) or itemstack
				end
				local wall = core.dir_to_wallmounted(vector.subtract(pointed.under, pointed.above))
				local name = "netheraddons:blue_torch" .. (wall == 0 and "_ceiling" or wall == 1 and "" or "_wall")
				local fake = ItemStack(itemstack)
				fake:set_name(name)
				itemstack = core.item_place(fake, placer, pointed, wall)
				itemstack:set_name("netheraddons:blue_torch")
				return itemstack
			end or nil,
		})
	end
	core.register_craft({ output = "netheraddons:blue_torch 4",
		recipe = { { "netheraddons:sulfur_crystal" }, { "group:stick" } } })
	core.register_craft({ output = "netheraddons:blue_torch 4",
		recipe = { { "netheraddons:sulfur_crystal" }, { "netheraddons:hollow_reed" } } })

	-- Bottes cirées : fabrication clé du biome
	local boots = S("Bottes cirées au mucus") .. "\n" .. S("60 s dans l'acide sans dommage ; la cire se refait au sec")
	if core.get_modpath("3d_armor") and core.global_exists("armor") then
		armor:register_armor("netheraddons:boots_waxed", {
			description = boots, inventory_image = tex("boots_waxed"),
			texture = "netheraddons_boots_waxed_worn.png", preview = "netheraddons_boots_waxed.png",
			groups = { armor_feet = 1, armor_heal = 0, armor_use = 400 },
			armor_groups = { fleshy = 6 }, damage_groups = { cracky = 3, snappy = 2, choppy = 2, crumbly = 1, level = 1 },
		})
	else
		core.register_tool("netheraddons:boots_waxed", { description = boots .. "\n" .. S("À garder sur soi"),
			inventory_image = tex("boots_waxed") })
	end
	local mucus, hide = "netheraddons:antiacid_mucus", "mobs:leather"
	core.register_craft({ output = "netheraddons:boots_waxed", recipe = {
		{ hide, "", hide }, { hide, "", hide }, { mucus, mucus, mucus } } })

	-- Un tapis de roseaux tressés donne de quoi faire du papier : la plante a un usage courant
	core.register_craft({ output = "default:paper 2", recipe = { { "netheraddons:hollow_reed", "netheraddons:hollow_reed",
		"netheraddons:hollow_reed" } } })
	core.register_craft({ output = "netheraddons:petrified_log 2", type = "shapeless",
		recipe = { "netheraddons:petrified_planks", "netheraddons:petrified_planks", "netheraddons:petrified_planks" } })

	if core.get_modpath("technic") and core.global_exists("technic") and technic.register_grinder_recipe then
		technic.register_grinder_recipe({ input = { "netheraddons:sulfur_crystal" }, output = "technic:sulfur_dust 3" })
	end
end
