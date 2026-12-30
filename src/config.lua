-- Réglages (minetest.conf, settingtypes.txt). Une valeur invalide est signalée puis remplacée par le défaut.
return function(biomes)
	local M = {}

	local known = {}
	for _, id in ipairs(biomes.order) do known[id] = true end

	local function warn(text) core.log("warning", "[netheraddons] " .. text) end

	-- « classic=40, sulfur=35 » -> { classic = 40, sulfur = 35 }, ou nil et la raison
	function M.parse_weights(text)
		local weights, total = {}, 0
		for part in text:gmatch("[^,]+") do
			local id, value = part:match("^%s*([%w_]+)%s*=%s*(%d+)%s*$")
			if not id then return nil, "« " .. part .. " » illisible" end
			if not known[id] then return nil, "biome inconnu « " .. id .. " »" end
			if weights[id] then return nil, "biome en double « " .. id .. " »" end
			weights[id] = tonumber(value)
			total = total + weights[id]
		end
		if total <= 0 then return nil, "somme des poids nulle" end
		return weights
	end

	local size = tonumber(core.settings:get("netheraddons_region_size") or 700)
	if not size or size < 400 or size > 2000 then
		warn("netheraddons_region_size doit être entre 400 et 2000 : 700 utilisé")
		size = 700
	end
	M.region_size = math.floor(size)

	M.weights = {}
	for stage, default in ipairs(biomes.default_weights) do
		local key = "netheraddons_weights_" .. stage
		local text = core.settings:get(key)
		local weights
		if text and text:trim() ~= "" then
			local reason
			weights, reason = M.parse_weights(text)
			if not weights then warn(key .. " ignoré : " .. reason) end
		end
		M.weights[stage] = weights or default
	end

	-- Un nombre dans ses bornes, ou la valeur par défaut et un avertissement
	local function number(key, default, low, high)
		local text = core.settings:get(key)
		if not text or text:trim() == "" then return default end
		local value = tonumber(text)
		if not value or value < low or value > high then
			warn(("%s doit être entre %s et %s : %s utilisé"):format(key, low, high, default))
			return default
		end
		return value
	end
	M.boss_rebirth_days = number("netheraddons_boss_rebirth_days", 7, 0.01, 365)
	M.boss_hp = number("netheraddons_boss_hp", 1, 0.1, 10)

	return M
end
