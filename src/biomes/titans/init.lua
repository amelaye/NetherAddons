-- Le cimetière des Titans (.claude/specs/biomes/2-cimetiere-des-titans.md) : tout ce qui n'est pas le terrain de base.
local S = core.get_translator("netheraddons")

return function(dir, base, craft)
	local M = {}
	dofile(dir .. "nodes.lua")(S, base)
	base.palette.titans.relics = dofile(dir .. "bones.lua")(craft)
	function M.details(regions) return dofile(dir .. "details.lua")(regions, base.palette.titans) end
	function M.items() dofile(dir .. "items.lua")(S) end
	return M
end
