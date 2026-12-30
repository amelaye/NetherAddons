-- Les Terres mécaniques (.claude/specs/biomes/4-terres-mecaniques.md) : tout ce qui n'est pas le terrain de base.
local S = core.get_translator("netheraddons")

return function(dir, base)
	local M = {}
	dofile(dir .. "nodes.lua")(S, base)
	base.palette.mechanical.relics = dofile(dir .. "works.lua")()
	function M.details(regions) return dofile(dir .. "details.lua")(regions, base.palette.mechanical) end
	function M.items() dofile(dir .. "items.lua")(S) end
	function M.live(players) dofile(dir .. "steam.lua")(S, players) end
	return M
end
