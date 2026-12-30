local T = ...

T.describe("chargement", function()
	T.it("avec et sans Technic", function()
		T.contains(T.env({ mods = { technic = true } }).log, "Technic présent")
		T.contains(T.env().log, "Nether de -5000 à -10000, Technic absent")
	end)
	T.it("royaume du Nether désactivé : le mod se charge sans carte ni commande", function()
		local env = T.env({ realm = false })
		T.eq(netheraddons.regions, nil)
		T.eq(next(env.commands), nil)
		T.contains(env.log, "aucune génération")
	end)
end)

T.describe("blocs", function()
	-- Blocs bâtis : un portail ne doit pas s'ouvrir dans une structure
	local BUILT = { "mosaic_", "bath_valve", "travertine_seal", "stalactite", "stalagmite", "singing_", "canvas",
		"cart_wheel", "notebook", "limescale", "copper_", "amber_glass", "blue_glass", "smoked_glass", "white_glass",
			"syrup_",
			"brew_valve", "brass_hatch", "tasting_cup",
			"retort",
		"marsh_nest", "_puddle", "boss_chest", "_brick", "_polished", "_planks", "blue_torch", "cured_acid", "sulfur_gas$",
		"marrow_lamp", "singing_bone", "bone_seal", "bone_nest", "burial_mound", "cosy_fire", "bone_rug", "knuckle_face",
		"bell_bone", "bone_gate", "clapper", "pillar_bone", "last_chisel", "ghost_bone",
		"mirror_obsidian", "pure_obsidian", "quartz_rib", "ember_rib", "spire_tip", "fulgurite", "ember_crack", "night_glass",
		"violet_glass", "ember_glass", "dark_window", "glass_chain", "rosette", "soft_vault", "furnace_door", "glass_chair",
		"glass_table", "candelabrum", "goblet", "glass_statue", "glass_harp", "lectern", "glass_globe", "glass_rose_bed",
		"_brazier", "turning_mirror", "lustre", "blowpipe_stand", "molten_glass", "beacon_", "storm_glass", "glass_beast",
		"vitrified_plank", "brass_", "iron_frame", "copper_scales", "night_enamel", "star_", "clock_floor", "hour_plate",
		"blue_plate", "red_plate", "spring_steel", "punch_", "old_wood", "desk", "molten_brass", "furnace_eye", "garden_soil",
		"bulb_", "fair_", "opal_", "tube_glass", "catwalk", "iron_track", "work_", "cold_cup", "coat_hook", "cog_wheel",
		"chain_link", "flower_pot", "signed_order", "card_drawer", "locker", "service_door", "iris_leaf", "sun_core",
		"sun_noon", "cradle", "mainspring", "wake_clock", "rail_bogie", "timetable", "iron_flower", "last_flower",
		"repair_bench", "ticket_booth", "toy_mount" }
	local function is_built(name)
		if name:find("copper_mushroom") then return false end -- une plante, pas une tôle
		for _, part in ipairs(BUILT) do if name:find(part) then return true end end
		return false
	end
	local function exists(file)
		if file:find("^default_") then return end -- fournie par minetest_game, notre dépendance
		local f = io.open(T.root .. "/textures/" .. file)
		T.ok(f, "texture absente : " .. file)
		f:close()
	end
	T.it("textures présentes, portails possibles sur le terrain et refusés dans le bâti, jamais radioactifs", function()
		local count = 0
		for name, def in pairs(T.env().nodes) do
			count = count + 1
			T.eq(def.is_ground_content, not is_built(name), name)
			T.eq(def.groups.radioactive, nil, name)
			for _, tile in ipairs(def.tiles) do exists(tile.name) end
			if def.light_source then T.eq(def.paramtype, "light", name) end
		end
		T.ok(count > 100, count .. " blocs")
	end)
	T.it("objets : images présentes, et chaque recette ne cite que des objets connus", function()
		local env = T.env()
		for _, def in pairs(env.items) do exists(def.inventory_image) end
		local function known(item)
			item = item:match("^%S*")
			if item:sub(1, 13) ~= "netheraddons:" then return true end
			return env.items[item] or env.nodes[item]
		end
		for _, craft in ipairs(env.crafts) do
			T.ok(craft.type == "fuel" or known(craft.output), craft.output)
			for _, row in ipairs(type(craft.recipe) == "table" and craft.recipe or { craft.recipe }) do
				for _, item in ipairs(type(row) == "table" and row or { row }) do
					T.ok(known(item), "ingrédient inconnu : " .. item)
				end
			end
		end
	end)
end)

T.describe("créatures", function()
	T.it("modèle, peau, sons et butin existent ; elles n'apparaissent que sur le sol de leur biome, au Nether", function()
		local env, count = T.env(), 0
		local function has(path) local f = io.open(T.root .. path) if f then f:close() end return f end
		for name, def in pairs(env.mobs) do
			count = count + 1
			local boss = name:find("lady_vitriol") ~= nil or name:find("unfinished") ~= nil or name:find("glassblower") ~= nil
				or name:find("foreman") ~= nil
			T.ok(has("/models/" .. def.mesh), def.mesh)
			T.ok(has("/textures/" .. def.textures[1][1]), def.textures[1][1])
			for key, sound in pairs(def.sounds) do
				if key ~= "distance" then T.ok(has("/sounds/" .. sound .. ".ogg"), sound) end
			end
			for _, drop in ipairs(def.drops or {}) do T.ok(env.items[drop.name] or env.nodes[drop.name], drop.name) end
			-- un boss n'apparaît jamais de lui-même
			local spawn = env.spawns[name]
			T.eq(spawn == nil, boss, name)
			if spawn then
				for _, node in ipairs(spawn.nodes) do T.ok(env.nodes[node], node) end
				T.eq(spawn.min_height, -10000)
				T.eq(spawn.max_height, -5000)
			end
		end
		T.eq(count, 20)
	end)
	T.it("chaque son joué par le code existe", function()
		local p = io.popen([[grep -rhoE 'sound_play."netheraddons_[a-z_]+"' "]] .. T.root .. [[/src"]])
		local count = 0
		for line in p:lines() do
			local name = line:match('"(.-)"')
			local f = io.open(T.root .. "/sounds/" .. name .. ".ogg")
			T.ok(f, "son absent : " .. name)
			f:close()
			count = count + 1
		end
		p:close()
		T.ok(count > 15, count .. " sons seulement")
	end)
end)

T.describe("réglages", function()
	T.it("poids personnalisés", function()
		T.env({ settings = { netheraddons_weights_1 = " sulfur = 3 , classic=1" } })
		T.eq(netheraddons.config.weights[1].sulfur, 3)
		T.eq(netheraddons.config.weights[2].obsidian, 25)
	end)
	T.it("valeurs invalides : avertissement et valeurs par défaut", function()
		for _, bad in ipairs({ "lave=3", "classic", "classic=-2", "classic=0", "classic=1,classic=2" }) do
			local env = T.env({ settings = { netheraddons_weights_1 = bad } })
			T.eq(netheraddons.config.weights[1].classic, 40, bad)
			T.contains(env.log, "netheraddons_weights_1 ignoré")
		end
		for _, bad in ipairs({ "abc", "10", "99999" }) do
			local env = T.env({ settings = { netheraddons_region_size = bad } })
			T.eq(netheraddons.config.region_size, 700, bad)
			T.contains(env.log, "netheraddons_region_size doit être")
		end
	end)
	T.it("boss : délai et vie réglables, bornés", function()
		local env = T.env({ settings = { netheraddons_boss_rebirth_days = "0", netheraddons_boss_hp = "2.5" } })
		T.eq(netheraddons.config.boss_rebirth_days, 7)
		T.eq(netheraddons.config.boss_hp, 2.5)
		T.contains(env.log, "netheraddons_boss_rebirth_days doit être")
	end)
	T.it("changer la carte d'un monde commencé est signalé, une seule fois", function()
		local storage = {}
		T.ok(not T.env({ storage = storage }).log:find("coutures", 1, true))
		T.ok(not T.env({ storage = storage }).log:find("coutures", 1, true))
		local changed = { netheraddons_region_size = "900" }
		T.contains(T.env({ storage = storage, settings = changed }).log, "coutures possibles")
		T.ok(not T.env({ storage = storage, settings = changed }).log:find("coutures", 1, true))
	end)
end)

T.describe("commandes", function()
	T.it("na_ou : hors du Nether, dedans, et joueur absent", function()
		local env = T.env()
		local ou = env.commands.na_ou
		T.eq(ou.privs.server, true)
		T.eq((ou.func("absent", "")), false)
		env.players.dev = { x = 0, y = 10, z = 0 }
		T.contains(select(2, ou.func("dev", "")), "hors des étages")
		env.players.dev = { x = 12.4, y = -6000, z = -33.8 }
		T.contains(select(2, ou.func("dev", "")), "Étage I,")
	end)
	T.it("na_cherche : la région annoncée contient bien le biome", function()
		local env = T.env()
		env.players.dev = { x = 0, y = 0, z = 0 }
		T.eq((env.commands.na_cherche.func("dev", "nimporte")), false)
		for _, id in ipairs(netheraddons.biomes.order) do
			local ok, text = env.commands.na_cherche.func("dev", " " .. id .. " ")
			T.ok(ok, text)
			local cell = netheraddons.regions:find_nearest(id, 0, 0, 8)
			local low = netheraddons.regions:stage_bounds(cell.stage)
			T.eq(netheraddons.regions:locate(cell.x, low, cell.z).biome, id)
		end
	end)
end)

T.describe("traductions", function()
	T.it("chaque texte S(\"…\") a sa traduction anglaise, avec les mêmes paramètres", function()
		local tr = {}
		for line in io.lines(T.root .. "/locale/netheraddons.en.tr") do
			local k, v = line:match("^([^#=][^=]*)=(.+)$")
			if k then tr[k] = v end
		end
		local count = 0
		local p = io.popen('find "' .. T.root .. '/src" -name "*.lua"')
		for file in p:lines() do
			local f = io.open(file)
			local text = f:read("*a")
			f:close()
			for s in text:gmatch('%f[%w_]S%("([^"]+)"') do
				count = count + 1
				T.ok(tr[s], "traduction absente : " .. s)
				for param in s:gmatch("@%d") do T.contains(tr[s], param) end
			end
		end
		p:close()
		T.ok(count >= 14, count .. " textes seulement")
	end)
end)
