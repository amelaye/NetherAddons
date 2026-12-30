-- Flore du cimetière : rare, basse, posée sur la poussière et la mousse.
-- Voir src/biomes/sulfur/details.lua pour la méthode.
return function(regions, palette)
	local function id(name) return core.get_content_id("netheraddons:" .. name) end
	local c_air = core.get_content_id("air")
	local moss, dust = core.get_content_id(palette.floor2), core.get_content_id(palette.floor)
	local grass, lichen, flower = id("grave_grass"), id("bone_lichen"), id("ossicle_flower")
	return function(data, area, dice, floors, floor_count, _, _, _, maxp)
		local ystride = area.ystride
		for i = 1, floor_count, 3 do
			local x, y, z = floors[i], floors[i + 1], floors[i + 2]
			if y < maxp.y then
				local vi = area:index(x, y, z)
				local ground = data[vi]
				if (ground == moss or ground == dust) and data[vi + ystride] == c_air then
					local d = dice(x, y, z, 51)
					if ground == moss then
						if d < 0.16 then data[vi + ystride] = grass
						elseif d > 0.985 or d > 0.93 and regions:noise(216, x / 11, z / 11) > 0.4 then data[vi + ystride] = flower end
					elseif d < 0.14 and regions:noise(217, x / 9, z / 9) > 0.35 then
						data[vi + ystride] = lichen
					end
				end
			end
		end
	end
end
