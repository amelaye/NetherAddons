-- Exécuté dans un VRAI serveur, monde jetable (tests/integration/run.sh). Dernière ligne : « FIN : <n> échec(s) ».
local failures = 0
local function check(ok, label)
	if not ok then failures = failures + 1 end
	core.log(ok and "action" or "error", "[itest] " .. (ok and "OK " or "ÉCHEC ") .. label)
end
local function finish()
	core.log("action", "[itest] FIN : " .. failures .. " échec(s)")
	core.request_shutdown()
end

core.after(0, function()
	local na = netheraddons
	check(na.realm_enabled, "royaume du Nether actif")
	check(nether.DEPTH_CEILING == -5000 and nether.DEPTH_FLOOR == -10000, "Nether de -5000 à -10000")
	check(core.registered_chatcommands.na_ou and core.registered_chatcommands.na_cherche, "commandes enregistrées")
	local want = core.settings:get("na_itest_technic") == "true"
	check((core.get_modpath("technic") ~= nil) == want, want and "Technic chargé" or "Technic absent")

	-- Le calcul doit donner la même chose dans le moteur et avec luajit : comparé par run.sh
	local seed = core.get_mapgen_setting("seed")
	local out = {}
	for i = 1, 200 do
		local x, y, z = (i * 7919) % 60000 - 30000, -5128 - (i * 613) % 4745, (i * 104729) % 60000 - 30000
		local r = na.regions:locate(x, y, z)
		out[i] = ("%d%s%d,%d"):format(r.stage, r.biome, r.cell.x, r.cell.z)
	end
	core.log("action", "[itest] CARTE " .. seed .. " " .. core.sha1(table.concat(out, " ")))

	-- Un mapchunk de Nether par étage, au centre d'une région
	local stage = 0
	local function next_stage()
		stage = stage + 1
		if stage > 3 then return finish() end
		local low, high = na.regions:stage_bounds(stage)
		local c = na.regions:cell(stage, 0, 0)
		local p = vector.new(c.x, math.floor((low + high) / 2), c.z)
		local t0, done, errors = core.get_us_time(), 0, 0
		core.emerge_area(vector.subtract(p, 40), vector.add(p, 40), function(_, action, remaining)
			done = done + 1
			if action == core.EMERGE_ERRORED or action == core.EMERGE_CANCELLED then errors = errors + 1 end
			if remaining > 0 then return end
			check(errors == 0, ("étage %d généré : %d blocs en %d ms"):format(stage, done,
				(core.get_us_time() - t0) / 1000))
			local name = core.get_node(p).name
			check(name ~= "ignore" and name ~= "nether:native_mapgen", "nœud au centre : " .. name)
			next_stage()
		end)
	end
	next_stage()
end)
