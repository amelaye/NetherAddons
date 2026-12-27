-- Nether Addons : chargement ordonné, rien d'autre.
-- Specs : .claude/specs/README.md

netheraddons = { version = "0.2.0" }

local src = core.get_modpath("netheraddons") .. "/src/"

netheraddons.biomes = dofile(src .. "biomes.lua")
netheraddons.config = dofile(src .. "config.lua")(netheraddons.biomes)

local Regions = dofile(src .. "regions.lua")
local nodes = dofile(src .. "nodes.lua")

-- Le mod nether peut être présent mais son royaume désactivé (réglage nether_realm_enabled, ou monde en v6).
-- On garde alors les objets du mod, sans génération ni commandes de carte.
netheraddons.realm_enabled = nether.NETHER_REALM_ENABLED and nether.useBiomes and true or false

if netheraddons.realm_enabled then
	netheraddons.regions = Regions.new({
		seed = core.get_mapgen_setting("seed"),
		ceiling = nether.DEPTH_CEILING,
		floor = nether.DEPTH_FLOOR,
		size = netheraddons.config.region_size,
		weights = netheraddons.config.weights,
		biomes = netheraddons.biomes.order,
	})
	dofile(src .. "worldgen_guard.lua")(core.get_mod_storage(), netheraddons.regions)
	netheraddons.lakes = dofile(src .. "lakes.lua")(netheraddons.regions, nodes.palette)
	netheraddons.mapgen_stats = dofile(src .. "mapgen.lua")(netheraddons.regions, nodes.palette, netheraddons.lakes)
	dofile(src .. "commands.lua")(netheraddons.regions, netheraddons.biomes)
	core.log("action", ("[netheraddons] %s chargé : Nether de %d à %d, Technic %s"):format(
		netheraddons.version, nether.DEPTH_CEILING, nether.DEPTH_FLOOR,
		core.get_modpath("technic") and "présent" or "absent"))
else
	core.log("warning", "[netheraddons] royaume du Nether désactivé : aucune génération")
end
