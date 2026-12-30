-- Les marais sulfuriques (.claude/specs/biomes/1-marais-sulfuriques.md) : tout ce qui n'est pas le terrain de base.
--   blocks(...)  toujours : blocs et objets existent même si le royaume du Nether est coupé
--   details(...) pour la génération ; live(...) ce qui agit en jeu
local S = core.get_translator("netheraddons")

return function(dir, base)
	local M = {}
	local basin = dofile(dir .. "basin.lua")
	dofile(dir .. "nodes.lua")(S, base)
	M.geysers = dofile(dir .. "geysers.lua")(S, base)
	M.gas = dofile(dir .. "gas.lua")(S, base, basin, nether.DEPTH_FLOOR, nether.DEPTH_CEILING)

	function M.details(regions, lakes) return dofile(dir .. "details.lua")(regions, lakes, basin, base.palette.sulfur) end

	function M.live(players, ambiance)
		M.hazards = dofile(dir .. "hazards.lua")(S, players, ambiance, M.gas)
	end

	function M.items() dofile(dir .. "items.lua")(S, base, M.gas, M.hazards, M.geysers) end

	return M
end
