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
	T.it("textures présentes, portails possibles, jamais dans le groupe radioactive", function()
		local count = 0
		for name, def in pairs(T.env().nodes) do
			count = count + 1
			T.eq(def.is_ground_content, true, name)
			T.eq(def.groups.radioactive, nil, name)
			local f = io.open(T.root .. "/textures/" .. def.tiles[1].name)
			T.ok(f, "texture absente : " .. def.tiles[1].name)
			f:close()
			if def.light_source then T.eq(def.paramtype, "light", name) end
		end
		T.eq(count, 47 + 8)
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
