-- Commandes d'administration (privilège server)
local S = core.get_translator("netheraddons")
local ROMAN = { "I", "II", "III" }
local SEARCH_RINGS = 8

return function(regions, biomes)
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
end
