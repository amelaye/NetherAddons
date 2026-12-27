-- Garde-fou : si un réglage de la carte des biomes change sur un monde déjà commencé, les nouvelles zones ne se
-- raccordent plus aux anciennes. On ne bloque rien, mais on le dit clairement dans le journal.
local KEY = "worldgen_signature"

return function(storage, regions)
	local now, before = regions:signature(), storage:get_string(KEY)
	if before == now then return true end
	storage:set_string(KEY, now)
	if before == "" then return true end
	core.log("warning", "[netheraddons] la carte des biomes a changé sur ce monde : coutures possibles avec les zones "
		.. "déjà explorées. Avant : " .. before .. " | Maintenant : " .. now)
	return false
end
