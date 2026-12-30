-- MARCHAND SANS VISAGE. Une cape, une lanterne, personne dedans. Il ne vient que dans les tempêtes, et s'en va avec
-- elles. Trois échanges à chaque fois, jamais ceux de la fois d'avant.
local OFFERS = {
	-- { ce qu'il veut, combien, ce qu'il donne, combien }
	{ "netheraddons:glass_rose", 5, "netheraddons:pure_obsidian", 3 }, { "netheraddons:glass_sting", 3, "default:diamond",
		1 },
	{ "netheraddons:petrified_bone", 12, "netheraddons:ember_glass", 16 }, { "default:gold_ingot", 6,
		"netheraddons:ash_cloak", 1 },
	{ "netheraddons:sulfur_crystal", 10, "netheraddons:live_ash", 5 }, { "netheraddons:fulgurite", 12,
		"default:mese_crystal", 3 },
	{ "default:apple", 10, "netheraddons:violet_glass", 20 }, { "netheraddons:skull_shell", 2, "netheraddons:glass_blade",
		1 },
	{ "netheraddons:marrow_lamp", 4, "netheraddons:candelabrum", 2 }, { "default:book", 2, "netheraddons:glass_globe", 1 },
	{ "netheraddons:live_ash", 6, "netheraddons:mirror_obsidian", 24 }, { "farming:bread", 6, "netheraddons:glass_statue",
		1 },
	{ "netheraddons:night_quartz", 20, "netheraddons:glass_harp", 1 }, { "netheraddons:mandible", 3,
		"netheraddons:glass_chain", 16 },
	{ "default:steel_ingot", 8, "netheraddons:quartz_rib", 12 },
}
local FORM = "netheraddons:merchant"

return function(kit)
	local S = kit.S
	local NAME = "netheraddons:faceless_merchant"
	local M = { OFFERS = OFFERS }
	local dealing = {} -- joueur -> marchand

	-- Trois cartes du paquet, à la suite : il faut cinq tempêtes pour revoir les mêmes
	function M.offers(storm)
		local list = {}
		for i = 0, 2 do
			local offer = OFFERS[(storm * 3 + i) % #OFFERS + 1]
			if core.registered_items[offer[1]] and core.registered_items[offer[3]] then list[#list + 1] = offer end
		end
		return list
	end
	local function show(player, offers)
		local inv = player:get_inventory()
		local form = { "formspec_version[4]size[9,", 2.1 + 1.5 * #offers, "]label[0.5,0.7;",
			core.formspec_escape(S("La cape s'incline. Une manche vide désigne trois choses.")), "]" }
		for i, o in ipairs(offers) do
			local y = 1.2 + (i - 1) * 1.5
			local able = inv:contains_item("main", o[1] .. " " .. o[2])
			form[#form + 1] = ("item_image[0.6,%f;1.1,1.1;%s %d]label[2.1,%f;→]item_image[2.8,%f;1.1,1.1;%s %d]"):format(y,
				o[1], o[2],
				y + 0.55, y, o[3], o[4])
			form[#form + 1] = able and ("button[4.6,%f;3.8,0.9;deal%d;%s]"):format(y + 0.1, i,
				core.formspec_escape(S("Échanger")))
				or ("label[4.7,%f;%s]"):format(y + 0.55, core.formspec_escape(S("Il en faut @1", o[2])))
			form[#form + 1] = ("tooltip[0.6,%f;1.1,1.1;%s]tooltip[2.8,%f;1.1,1.1;%s]"):format(y,
				core.formspec_escape(core.registered_items[o[1]].description), y,
				core.formspec_escape(core.registered_items[o[3]].description))
		end
		core.show_formspec(player:get_player_name(), FORM, table.concat(form))
	end
	function M.deal(player, offers, index)
		local o, inv = offers[index], player:get_inventory()
		if not o or not inv:contains_item("main", o[1] .. " " .. o[2]) then return false end
		inv:remove_item("main", o[1] .. " " .. o[2])
		local rest = inv:add_item("main", o[3] .. " " .. o[4])
		if not rest:is_empty() then core.add_item(player:get_pos(), rest) end
		core.sound_play("netheraddons_small_bell", { to_player = player:get_player_name(), gain = 0.6 }, true)
		return true
	end
	core.register_on_player_receive_fields(function(player, form, fields)
		if form ~= FORM then return end
		local name = player:get_player_name()
		local obj = dealing[name]
		local pos = obj and obj:get_pos()
		if fields.quit then dealing[name] = nil return true end
		-- parti avec la tempête, ou trop loin : plus de marché
		if not pos or vector.distance(pos, player:get_pos()) > 6 then
			dealing[name] = nil
			core.close_formspec(name, FORM)
			return true
		end
		local offers = M.offers(netheraddons.storms.count)
		for i = 1, #offers do
			if fields["deal" .. i] then
				if M.deal(player, offers, i) then obj:set_animation({ x = 62, y = 98 }, 30, 0.1, false) end
				show(player, offers)
			end
		end
		return true
	end)
	core.register_on_leaveplayer(function(player) dealing[player:get_player_name()] = nil end)

	local function vanish(obj)
		local pos = obj:get_pos()
		if not pos then return end
		core.add_particlespawner({ amount = 50, time = 0.3, minpos = vector.offset(pos, -0.4, 0, -0.4),
			maxpos = vector.offset(pos, 0.4, 2.2, 0.4), minvel = { x = -2, y = 0, z = -2 }, maxvel = { x = 2, y = 2, z = 2 },
			minexptime = 0.6, maxexptime = 1.4, minsize = 2, maxsize = 5, texture = "netheraddons_ash.png" })
		obj:remove()
	end
	-- Pas un mob : il ne se blesse pas, ne se capture pas, ne se sauvegarde pas
	core.register_entity(NAME, {
		initial_properties = { visual = "mesh", mesh = "netheraddons_faceless_merchant.b3d",
			textures = { "netheraddons_faceless_merchant.png" },
			physical = false, collisionbox = { -0.45, 0, -0.45, 0.45, 2.4, 0.45 }, static_save = false, backface_culling = false,
			glow = 5, infotext = S("Marchand sans visage") },
		on_activate = function(self)
			self.object:set_armor_groups({ immortal = 1 })
			self.object:set_animation({ x = 1, y = 61 }, 20, 0, true)
		end,
		on_step = function(self, dtime)
			self.think = (self.think or 0) + dtime
			if self.think < 0.5 then return end
			self.think = 0
			if not netheraddons.storms.is_raging() then return vanish(self.object) end
			local pos, best, best_d = self.object:get_pos(), nil, 16
			for _, player in ipairs(core.get_connected_players()) do
				local d = vector.distance(pos, player:get_pos())
				if d < best_d then best, best_d = player:get_pos(), d end
			end
			if best then self.object:set_yaw(math.atan2(-(best.x - pos.x), best.z - pos.z)) end
		end,
		on_punch = function(self) vanish(self.object) return true end, -- on ne frappe pas le vide
		on_rightclick = function(self, player)
			dealing[player:get_player_name()] = self.object
			show(player, M.offers(netheraddons.storms.count))
		end,
	})

	-- Un seul par groupe de joueurs, à l'abri du regard, sur un sol franc
	function M.appear(player)
		local from = player:get_pos()
		for _, obj in ipairs(core.get_objects_inside_radius(from, 40)) do
			local entity = obj:get_luaentity()
			if entity and entity.name == NAME then return obj end
		end
		local turn = math.random() * 6.28
		for i = 0, 15 do
			local a, d = turn + i * 0.8, 7 + i % 5
			local at = vector.round(vector.offset(from, d * math.cos(a), 5, d * math.sin(a)))
			for _ = 1, 12 do
				local below = core.registered_nodes[core.get_node(vector.offset(at, 0, -1, 0)).name]
				if below and below.walkable then break end
				at.y = at.y - 1
			end
			local ground = core.registered_nodes[core.get_node(vector.offset(at, 0, -1, 0)).name]
			if ground and ground.walkable and core.get_node(at).name == "air" and core.get_node(vector.offset(at, 0, 1,
				0)).name == "air"
				and core.get_node(vector.offset(at, 0, 2, 0)).name == "air" then
				core.sound_play("netheraddons_small_bell", { pos = at, gain = 0.8, max_hear_distance = 24 }, true)
				return core.add_entity(vector.offset(at, 0, -0.5, 0), NAME)
			end
		end
	end
	netheraddons.storms.register_on_start(function()
		for name, state in pairs(netheraddons.players.state) do
			local player = state.biome == "obsidian" and core.get_player_by_name(name)
			if player and math.random() < 0.6 then core.after(8 + math.random() * 20, function()
				if player:get_pos() and netheraddons.storms.is_raging() then M.appear(player) end
			end) end
		end
	end)
	kit.merchant = M
	netheraddons.merchant = M
end
