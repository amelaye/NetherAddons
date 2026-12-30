-- Commandes d'administration (privilège server)
local S = core.get_translator("netheraddons")
local ROMAN = { "I", "II", "III" }
local SEARCH_RINGS = 8

return function(regions, biomes, structures, bosses)
	local function round(v) return math.floor(v + 0.5) end

	core.register_chatcommand("na_ou", {
		description = S("Indique l'étage, la région et le biome où tu te trouves"),
		privs = { server = true },
		func = function(name)
			local player = core.get_player_by_name(name)
			if not player then return false, S("Tu dois être en jeu.") end
			local pos = player:get_pos()
			local here = regions:locate(round(pos.x), round(pos.y), round(pos.z))
			if not here then
				return true, S("Tu es hors des étages du Nether (de @1 à @2).", regions.top, regions.bottom)
			end
			return true, S("Étage @1, @2. Centre de la région : @3, @4. Frontière à @5 nœuds environ.",
				ROMAN[here.stage], biomes.title[here.biome], here.cell.x, here.cell.z, round(here.edge))
		end,
	})

	core.register_chatcommand("na_cherche", {
		params = "<" .. table.concat(biomes.order, "|") .. ">",
		description = S("Trouve la région la plus proche d'un biome"),
		privs = { server = true },
		func = function(name, param)
			local biome = param:trim()
			if not biomes.title[biome] then
				return false, S("Biomes possibles : @1", table.concat(biomes.order, ", "))
			end
			local player = core.get_player_by_name(name)
			if not player then return false, S("Tu dois être en jeu.") end
			local pos = player:get_pos()
			local cell, distance = regions:find_nearest(biome, pos.x, pos.z, SEARCH_RINGS)
			if not cell then return true, S("Aucune région de ce biome à proximité.") end
			local low, high = regions:stage_bounds(cell.stage)
			return true, S("@1 : étage @2, centre en @3, @4, altitudes @5 à @6, à @7 nœuds.", biomes.title[biome],
				ROMAN[cell.stage], cell.x, cell.z, high, low, round(distance))
		end,
	})

	-- Grand site le plus proche, dans les régions voisines ; kind : seulement cette sorte
	local VISITS = { alambic = "alembic", nef = "nave", palais = "palace", horloge = "clockzero" }
	local function nearest_big(pos, kind)
		local best, best_d
		local cx, cz = math.floor(pos.x / regions.size), math.floor(pos.z / regions.size)
		for stage = 1, 3 do for i = cx - 3, cx + 3 do for j = cz - 3, cz + 3 do
			local cell = regions:cell(stage, i, j)
			local wanted = not kind or cell.biome == structures.kinds[kind].biome
			for _, s in ipairs(wanted and structures.sites(cell) or {}) do
				local d = (s.x - pos.x) ^ 2 + (s.z - pos.z) ^ 2
				if structures.kinds[s.kind].big and (not kind or s.kind == kind) and (not best or d < best_d) then best,
					best_d = s, d end
			end
		end end end
		return best
	end

	core.register_chatcommand("na_visite", {
		params = "[alambic|nef|palais|horloge]",
		description = S("Téléporte au grand site le plus proche"),
		privs = { server = true },
		func = function(name, param)
			local player, kind = core.get_player_by_name(name), VISITS[param:trim()]
			if not player then return false, S("Tu dois être en jeu.") end
			if param:trim() ~= "" and not kind then return false, S("Lieux possibles : alambic, nef, palais, horloge.") end
			local site = nearest_big(player:get_pos(), kind)
			if not site then return true, S("Aucun grand site à proximité.") end
			-- devant le cadran, la seule façade qui se regarde d'en bas ; les autres se découvrent de l'intérieur
			player:set_pos(structures.world(site, 0, site.kind == "clockzero" and 1 or 3, site.kind == "clockzero" and 50 or 28))
			return true, S("@1, en @2.", bosses.defs[site.kind].title, core.pos_to_string(vector.new(site.x, site.y, site.z)))
		end,
	})

	core.register_chatcommand("na_boss", {
		params = "<etat|reset|renaissance>",
		description = S("Boss du grand site le plus proche : son état, repartir de zéro, ou le faire revenir"),
		privs = { server = true },
		func = function(name, param)
			local player = core.get_player_by_name(name)
			if not player then return false, S("Tu dois être en jeu.") end
			local site = bosses.site_at(player:get_pos())
			if not site then return false, S("Aucun grand site ici.") end
			param = param:trim()
			if param == "reset" then bosses.reset(site)
			elseif param == "renaissance" then bosses.rebirth(site)
			elseif param ~= "" and param ~= "etat" then return false, S("Choix possibles : etat, reset, renaissance.") end
			local state = bosses.state(site)
			return true, S("@1 : @2, vaincu @3 fois.", bosses.defs[site.kind].title, ({ sleep = S("endormi"),
				fight = S("en combat"),
				defeated = S("vaincu") })[state.status], state.count)
		end,
	})
end
