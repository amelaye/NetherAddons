-- Nether Addons : chargement ordonné, rien d'autre.
-- Specs : .claude/specs/README.md

netheraddons = { version = "0.7.0" }

local src = core.get_modpath("netheraddons") .. "/src/"

netheraddons.biomes = dofile(src .. "biomes.lua")
netheraddons.config = dofile(src .. "config.lua")(netheraddons.biomes)

local Regions = dofile(src .. "regions.lua")
local nodes = dofile(src .. "nodes.lua")
local sulfur = dofile(src .. "biomes/sulfur/init.lua")(src .. "biomes/sulfur/", nodes)
local craft = dofile(src .. "bonecraft.lua")
local titans = dofile(src .. "biomes/titans/init.lua")(src .. "biomes/titans/", nodes, craft)
local obsidian = dofile(src .. "biomes/obsidian/init.lua")(src .. "biomes/obsidian/", nodes)
local mechanical = dofile(src .. "biomes/mechanical/init.lua")(src .. "biomes/mechanical/", nodes)
netheraddons.geysers, netheraddons.gas = sulfur.geysers, sulfur.gas

-- Le mod nether peut être présent mais son royaume désactivé (réglage nether_realm_enabled, ou monde en v6).
-- On garde alors les blocs du mod, sans génération, créatures ni commandes de carte.
netheraddons.realm_enabled = nether.NETHER_REALM_ENABLED and nether.useBiomes and true or false

if netheraddons.realm_enabled then
	local regions = Regions.new({
		seed = core.get_mapgen_setting("seed"),
		ceiling = nether.DEPTH_CEILING,
		floor = nether.DEPTH_FLOOR,
		size = netheraddons.config.region_size,
		weights = netheraddons.config.weights,
		biomes = netheraddons.biomes.order,
	})
	netheraddons.regions = regions
	dofile(src .. "worldgen_guard.lua")(core.get_mod_storage(), regions)

	-- Génération
	local cave = dofile(src .. "cave.lua")
	local lakes = dofile(src .. "lakes.lua")(regions, nodes.palette, cave)
	local terraces = dofile(src .. "terraces.lua")(regions, nodes.palette, cave, lakes)
	local structures = dofile(src .. "structures/init.lua")(src .. "structures/", regions, cave, lakes, terraces, nodes,
		craft)
	local relics = dofile(src .. "relics.lua")(src, regions, nodes.palette, cave)
	relics.structures = structures
	netheraddons.relics = relics
	netheraddons.lakes, netheraddons.terraces, netheraddons.structures = lakes, terraces, structures
	netheraddons.mapgen_stats = dofile(src .. "mapgen.lua")(regions, nodes.palette, lakes, {
		terraces = terraces, structures = structures, relics = relics,
		details = { sulfur = sulfur.details(regions, lakes), titans = titans.details(regions),
			obsidian = obsidian.details(regions), mechanical = mechanical.details(regions) },
	})

	-- En jeu
	netheraddons.players = dofile(src .. "players.lua")(regions)
	netheraddons.ambiance = dofile(src .. "ambiance.lua")(netheraddons.players)
	netheraddons.storms = dofile(src .. "storms.lua")(core.get_translator("netheraddons"), netheraddons.players)
	sulfur.live(netheraddons.players, netheraddons.ambiance)
	netheraddons.hazards = sulfur.hazards
	sulfur.items()
	titans.items()
	obsidian.items()
	mechanical.items()
	mechanical.live(netheraddons.players)
	structures.live(netheraddons.players)
	dofile(src .. "mobs/init.lua")(src .. "mobs/", sulfur)
	local S = core.get_translator("netheraddons")
	local bosses = dofile(src .. "bosses/engine.lua")(S, core.get_mod_storage(), structures, netheraddons.players,
		netheraddons.config)
	netheraddons.bosses = bosses
	dofile(src .. "bosses/trophies.lua")(S)
	dofile(src .. "bosses/lady_vitriol.lua")(S, bosses, structures, sulfur.gas)
	dofile(src .. "bosses/unfinished.lua")(S, bosses, structures)
	dofile(src .. "bosses/glassblower.lua")(S, bosses, structures)
	dofile(src .. "bosses/foreman.lua")(S, bosses, structures)

	dofile(src .. "commands.lua")(regions, netheraddons.biomes, structures, bosses)
	core.log("action", ("[netheraddons] %s chargé : Nether de %d à %d, Technic %s"):format(
		netheraddons.version, nether.DEPTH_CEILING, nether.DEPTH_FLOOR,
		core.get_modpath("technic") and "présent" or "absent"))
else
	core.log("warning", "[netheraddons] royaume du Nether désactivé : aucune génération")
end
