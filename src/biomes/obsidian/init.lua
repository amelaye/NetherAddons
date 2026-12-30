-- Le désert d'obsidienne (.claude/specs/biomes/3-desert-obsidienne.md) : tout ce qui n'est pas le terrain de base.
local S = core.get_translator("netheraddons")

return function(dir, base)
	local M = {}
	dofile(dir .. "nodes.lua")(S, base)
	base.palette.obsidian.relics = dofile(dir .. "glass.lua")()
	function M.details(regions) return dofile(dir .. "details.lua")(regions, base.palette.obsidian) end
	function M.items() dofile(dir .. "items.lua")(S) end
	return M
end
