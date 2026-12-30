-- Flore du désert : rare et claire sur le sable noir. Voir src/biomes/sulfur/details.lua pour la méthode.
return function(regions, palette)
	local function id(name) return core.get_content_id("netheraddons:" .. name) end
	local c_air = core.get_content_id("air")
	local ash, sand = core.get_content_id(palette.floor2), core.get_content_id(palette.floor)
	local rose, thorn, bush = id("glass_rose"), id("glass_thorn"), id("ash_bush")
	return function(data, area, dice, floors, floor_count, _, _, _, maxp)
		local ystride = area.ystride
		for i = 1, floor_count, 3 do
			local x, y, z = floors[i], floors[i + 1], floors[i + 2]
			if y < maxp.y then
				local vi = area:index(x, y, z)
				local ground = data[vi]
				if (ground == ash or ground == sand) and data[vi + ystride] == c_air then
					local d = dice(x, y, z, 61)
					if ground == ash then
						if d < 0.05 then data[vi + ystride] = bush end
					elseif d < 0.22 then
						-- des massifs : épines au bord, roses au cœur
						local n = regions:noise(226, x / 10, z / 10)
						if n > 0.52 then
							if d < 0.1 then data[vi + ystride] = rose end
						elseif n > 0.42 then
							data[vi + ystride] = thorn
						elseif d < 0.004 then
							data[vi + ystride] = bush
						end
					end
				end
			end
		end
	end
end
