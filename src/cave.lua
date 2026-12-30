-- Lire les cavernes de nether par le calcul, sans regarder la carte : le bruit dit où est le vide.
-- Sert à placer lacs, terrasses et structures, qui couvrent souvent plusieurs chunks.
local M = {}
local cave = nether.mapgen

-- Toujours la même table : ces lectures se comptent par milliers, en créer une à chaque fois coûte autant que le bruit
local spot = { x = 0, y = 0, z = 0 }
function M.noise(x, y, z)
	spot.x, spot.y, spot.z = x, y, z
	return cave.get_cave_perlin_at(spot)
end

function M.is_air(x, y, z) return M.noise(x, y, z) > cave.TCAVE + cave.get_mapgenblend_adjustments(y) end

local is_air = M.is_air

-- Premier sol sous y, en au plus `reach` blocs ; nil s'il n'y en a pas
function M.floor_below(x, y, z, reach)
	local bottom = y - reach
	while not is_air(x, y, z) do
		y = y - 3
		if y < bottom then return nil end
	end
	while is_air(x, y, z) do
		y = y - 3
		if y < bottom then return nil end
	end
	while not is_air(x, y + 1, z) do y = y + 1 end
	return y
end

-- Hauteur du sol près d'une altitude connue : un mur compte comme haut, un gouffre comme nil
function M.height_near(x, y, z)
	if not is_air(x, y + 6, z) then return y + 6 end
	return M.floor_below(x, y + 6, z, 20)
end

-- Le manteau et son océan de lave commencent sous 0,4 : on garde une marge.
function M.is_safe(x, y, z) return M.noise(x, y, z) >= 0.45 end
-- Limite absolue pour un grand site, qui remplace la roche profonde de son emprise
function M.is_clear_of_mantle(x, y, z) return M.noise(x, y, z) >= 0.42 end

-- Sous 0,5, la roche profonde cache des sources de lave. On ne doit pas l'ouvrir : elles couleraient chez nous.
function M.can_carve(x, y, z) return M.noise(x, y, z) >= 0.505 end

return M
