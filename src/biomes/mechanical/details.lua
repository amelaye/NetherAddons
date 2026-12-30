-- Petits décors : câbles qui pendent, ampoules sauvages, champignons de cuivre, bouches de vapeur.
-- Voir src/biomes/sulfur/details.lua pour la méthode.
return function(regions, palette)
	local function id(name) return core.get_content_id("netheraddons:" .. name) end
	local c_air = core.get_content_id("air")
	local gravel, oil, slag = core.get_content_id(palette.floor), core.get_content_id(palette.floor2),
		core.get_content_id(palette.rock)
	local grate = core.get_content_id(palette.roof)
	local mushroom, moss, vine, bulb, vent = id("copper_mushroom"), id("oil_moss"), id("cable_vine"), id("cable_bulb"),
		id("steam_grille")
	return function(data, area, dice, floors, floor_count, roofs, roof_count, minp, maxp)
		local ystride = area.ystride
		for i = 1, floor_count, 3 do
			local x, y, z = floors[i], floors[i + 1], floors[i + 2]
			if y < maxp.y then
				local vi = area:index(x, y, z)
				local ground = data[vi]
				if (ground == gravel or ground == oil) and data[vi + ystride] == c_air then
					local d = dice(x, y, z, 71)
					if d < 0.0022 then
						data[vi] = vent
					elseif ground == oil then
						if d < 0.2 then data[vi + ystride] = moss end
					elseif d < 0.3 and regions:noise(231, x / 9, z / 9) > 0.48 then
						data[vi + ystride] = mushroom
					elseif d > 0.994 then
						data[vi + ystride] = mushroom
					end
				end
			end
		end
		-- Câbles : par touffes, de 2 à 11 blocs ; un sur trois porte une ampoule encore allumée
		for i = 1, roof_count, 3 do
			local x, y, z = roofs[i], roofs[i + 1], roofs[i + 2]
			local vi = area:index(x, y, z)
			if y > minp.y and (data[vi] == grate or data[vi] == slag) then
				local d = dice(x, y, z, 72)
				if d < 0.09 and regions:noise(232, x / 12, z / 12) > 0.12 then
					local long = 2 + math.floor(dice(x, y, z, 73) * 10)
					local last
					for k = 1, long do
						local at = vi - k * ystride
						if y - k < minp.y or data[at] ~= c_air then break end
						data[at], last = vine, at
					end
					if last and dice(x, y, z, 74) < 0.34 then data[last] = bulb end
				end
			end
		end
	end
end
