-- Blocs de terrain des six biomes, et palette utilisée par la génération (src/mapgen.lua, src/lakes.lua).
local S = core.get_translator("netheraddons")
local M = {}

local snd = {
	stone = default.node_sound_stone_defaults(), sand = default.node_sound_sand_defaults(),
	dirt = default.node_sound_dirt_defaults(), glass = default.node_sound_glass_defaults(),
	gravel = default.node_sound_gravel_defaults(), metal = default.node_sound_metal_defaults(),
	leaves = default.node_sound_leaves_defaults(), wood = default.node_sound_wood_defaults(),
	water = default.node_sound_water_defaults(),
}
local groups = {
	rock = { cracky = 3, workable_with_nether_tools = 3 },
	hard = { cracky = 2 },
	soil = { crumbly = 3 },
	sand = { crumbly = 3, falling_node = 1, sand = 1 },
	flesh = { choppy = 3, oddly_breakable_by_hand = 1 },
	lamp = { cracky = 3, oddly_breakable_by_hand = 3 },
}

-- is_ground_content = true partout : sinon les portails du mod nether refusent de se poser dessus.
-- Aucun bloc dans le groupe « radioactive » de Technic (specs : commun/passerelle-technic.md).
local function terrain(name, description, sound, group, light)
	core.register_node("netheraddons:" .. name, {
		description = description,
		tiles = { { name = "netheraddons_" .. name .. ".png" } },
		is_ground_content = true,
		groups = table.copy(groups[group]),
		sounds = snd[sound],
		light_source = light,
		-- sans cela, le calcul de lumière du mapgen ignore la source : la lampe resterait éteinte
		paramtype = light and "light" or nil,
	})
	return "netheraddons:" .. name
end

-- Liquides : ils ne se propagent guère, ne se multiplient pas et ne se prennent pas au seau.
local function liquid(name, description, flowing_description, def)
	local tile = { name = "netheraddons_" .. name .. ".png", backface_culling = false,
		animation = { type = "vertical_frames", aspect_w = 16, aspect_h = 16, length = def.length } }
	local source, flowing = "netheraddons:" .. name .. "_source", "netheraddons:" .. name .. "_flowing"
	for _, kind in ipairs({ "source", "flowing" }) do
		core.register_node("netheraddons:" .. name .. "_" .. kind, {
			description = kind == "source" and description or flowing_description,
			drawtype = kind == "source" and "liquid" or "flowingliquid",
			tiles = { tile }, special_tiles = { tile, tile },
			paramtype = "light", paramtype2 = kind == "flowing" and "flowingliquid" or nil,
			light_source = def.light,
			walkable = false, pointable = false, diggable = false, buildable_to = true,
			is_ground_content = true,
			drop = "", drowning = 1,
			liquidtype = kind, liquid_alternative_source = source, liquid_alternative_flowing = flowing,
			liquid_viscosity = def.viscosity, liquid_range = 2, liquid_renewable = false,
			move_resistance = def.viscosity,
			damage_per_second = def.damage,
			post_effect_color = def.color,
			groups = { liquid = 3, not_in_creative_inventory = kind == "flowing" and 1 or nil },
			sounds = snd.water,
		})
	end
	return source
end

M.snd, M.groups, M.terrain, M.liquid = snd, groups, terrain, liquid

-- Bloc taillé, avec dalle, escalier et angles. titles : bloc, escalier, dalle, angle rentrant, angle sortant (traduits)
function M.family(_, name, recipe_from, titles, sound, group)
	local full, tile = "netheraddons:" .. name, "netheraddons_" .. name .. ".png"
	core.register_node(full, { description = titles[1], tiles = { { name = tile } }, is_ground_content = false,
		groups = table.copy(group), sounds = snd[sound] })
	stairs.register_stair_and_slab("netheraddons_" .. name, full, group, { tile }, titles[2], titles[3], snd[sound], true,
		titles[4], titles[5])
	core.register_craft({ output = full .. " 4",
		recipe = { { recipe_from, recipe_from }, { recipe_from, recipe_from } } })
end

-- Nid : quelques vagues quand un joueur approche, puis il s'éteint. On peut le détruire.
function M.nest(_, name, titles, waves, drop)
	local alive, spent = "netheraddons:" .. name, "netheraddons:" .. name .. "_spent"
	local group = { choppy = 2, crumbly = 2, not_in_creative_inventory = 1 }
	core.register_node(alive, { description = titles[1], tiles = { { name = "netheraddons_" .. name .. ".png" } },
		paramtype = "light", light_source = 4, groups = table.copy(group), drop = drop, sounds = snd.dirt,
			is_ground_content = false,
		on_construct = function(pos) core.get_node_timer(pos):start(3) end,
		on_timer = function(pos)
			local near = false
			for _, obj in ipairs(core.get_objects_inside_radius(pos, 7)) do near = near or obj:is_player() end
			if not near then return true end
			local meta = core.get_meta(pos)
			local wave = meta:get_int("wave") + 1
			meta:set_int("wave", wave)
			local spot = core.find_node_near(pos, 2, { "air" })
			-- follower : une créature de nid n'en amène pas d'autres
			if spot and waves[wave] then core.add_entity(spot, waves[wave], core.serialize({ follower = true })) end
			core.sound_play("netheraddons_squish", { pos = pos, gain = 1, max_hear_distance = 16 }, true)
			if wave >= #waves then core.set_node(pos, { name = spent }) return false end
			core.get_node_timer(pos):start(20)
			return false
		end })
	core.register_node(spent, { description = titles[2], tiles = { { name = "netheraddons_" .. name .. "_spent.png" } },
		groups = table.copy(group), drop = drop, sounds = snd.dirt, is_ground_content = false })
	core.register_lbm({ name = alive .. "s", label = name, nodenames = { alive }, run_at_every_load = true,
		action = function(pos)
			if not core.get_node_timer(pos):is_started() then core.get_node_timer(pos):start(3) end
		end })
end

local sludge = liquid("radioactive_sludge", S("Boue radioactive"), S("Boue radioactive qui coule"),
	{ light = 11, viscosity = 5, damage = 1, length = 4.8, color = { a = 210, r = 90, g = 140, b = 10 } })
local toxic = liquid("toxic_pool", S("Eau toxique"), S("Eau toxique qui coule"),
	{ light = 6, viscosity = 1, damage = 2, length = 3.6, color = { a = 190, r = 8, g = 60, b = 40 } })
local acid = liquid("acid", S("Acide sulfurique"), S("Acide sulfurique qui coule"),
	{ light = 7, viscosity = 1, damage = 2, length = 3.2, color = { a = 180, r = 170, g = 130, b = 20 } })
local ichor = liquid("ichor", S("Ichor"), S("Ichor qui coule"),
	{ light = 6, viscosity = 6, damage = 0, length = 5.6, color = { a = 210, r = 110, g = 24, b = 48 } })

-- Eau des vasques : tiède, laiteuse, sans danger. Elle rince l'acide et soulage un peu (src/biomes/sulfur/hazards.lua).
local spring = liquid("mineral_water", S("Eau minérale"), S("Eau minérale qui coule"),
	{ light = 5, viscosity = 1, damage = 0, length = 4.4, color = { a = 120, r = 110, g = 190, b = 180 } })

-- rock   : la roche de fond
-- layers : autres matières, dans l'ordre de priorité. Répartition `by` (voir mapgen.lua) :
--            strata  lits horizontaux ondulés (period, thickness)
--            veins   nappes minces et sinueuses (at, thickness)
--            zone    grandes étendues (above : plus la valeur est haute, plus elles sont rares)
--            panels  plaques de 5 blocs, nettes (chance)
-- floor  : le sol, sur `depth` blocs sous une caverne ; floor2 par grandes plaques
-- roof   : la peau des plafonds, par plaques
-- shore  : fond et rives des lacs
-- terraces : cascades de vasques (src/terraces.lua), taillées dans la matière `shore`
-- light  : lampes naturelles, en petits amas ; `lamps` est la part des emplacements possibles qui en reçoit
M.palette = {
	sulfur = {
		rock = terrain("sulfur_rock", S("Roche soufrée"), "stone", "rock"),
		layers = {
			{ node = terrain("sulfur_geode", S("Géode de soufre"), "glass", "rock"), by = "veins", at = 0.42,
				thickness = 0.03 },
			{ node = terrain("vermilion_rock", S("Roche vermillon"), "stone", "rock"), by = "strata", period = 23,
				thickness = 3 },
			{ node = terrain("travertine", S("Travertin"), "stone", "rock"), by = "strata", period = 37, thickness = 6 },
			{ node = terrain("pumice", S("Pierre ponce"), "gravel", "rock"), by = "zone", above = 0.32 },
		},
		floor = terrain("sulfur_mud", S("Boue soufrée"), "dirt", "soil"), depth = 2,
		floor2 = terrain("sulfur_crust", S("Croûte de soufre"), "gravel", "soil"),
		roof = "netheraddons:sulfur_crust", shore = "netheraddons:travertine",
		light = terrain("bile_lantern", S("Lanterne de bile"), "glass", "lamp", 13), lamps = 0.8,
		lakes = { liquids = { acid }, chance = 1, min = 6, max = 15, depth = 3 },
		terraces = { liquid = spring, chance = 0.25 },
	},
	titans = {
		rock = terrain("ossuary_rock", S("Roche d'ossuaire"), "stone", "rock"),
		layers = {
			{ node = terrain("petrified_bone", S("Os pétrifié"), "stone", "hard"), by = "veins", at = 0, thickness = 0.07 },
			{ node = terrain("fossil_marl", S("Marne fossile"), "stone", "rock"), by = "strata", period = 26, thickness = 6 },
			{ node = terrain("grave_slate", S("Ardoise funéraire"), "stone", "rock"), by = "zone", above = 0.22 },
		},
		floor = terrain("bone_dust", S("Poussière d'os"), "sand", "soil"), depth = 3,
		floor2 = terrain("funeral_moss", S("Mousse funéraire"), "leaves", "soil"),
		roof = "netheraddons:petrified_bone",
		light = terrain("marrow_glow", S("Moelle luisante"), "stone", "lamp", 13), lamps = 0.75,
	},
	obsidian = {
		rock = terrain("black_sandstone", S("Grès noir"), "stone", "rock"),
		layers = {
			{ node = terrain("night_quartz", S("Quartz nocturne"), "glass", "hard"), by = "veins", at = 0.45, thickness = 0.03 },
			{ node = terrain("volcanic_glass", S("Verre volcanique"), "glass", "hard"), by = "veins", at = 0, thickness = 0.10 },
			{ node = terrain("cooling_basalt", S("Basalte tiède"), "stone", "hard"), by = "zone", above = 0.22 },
		},
		floor = terrain("black_sand", S("Sable noir"), "sand", "sand"), depth = 3,
		floor2 = terrain("grey_ash", S("Cendre grise"), "sand", "soil"),
		roof = "netheraddons:volcanic_glass",
		light = terrain("ember_vein", S("Veine de braise"), "stone", "lamp", 12), lamps = 0.7,
	},
	mechanical = {
		rock = terrain("slag_rock", S("Roche de scories"), "stone", "rock"),
		layers = {
			{ node = terrain("pipe_bundle", S("Faisceau de tuyaux"), "metal", "hard"), by = "veins", at = 0, thickness = 0.05 },
			{ node = terrain("rusted_plate", S("Plaque rouillée"), "metal", "hard"), by = "panels", chance = 0.13 },
			{ node = terrain("verdigris_plate", S("Plaque vert-de-gris"), "metal", "hard"), by = "panels", chance = 0.07 },
			{ node = terrain("scrap_block", S("Ferraille compactée"), "metal", "rock"), by = "zone", above = 0.25 },
		},
		floor = terrain("cog_gravel", S("Gravier de limaille"), "gravel", "soil"), depth = 2,
		floor2 = terrain("oil_gravel", S("Gravier huileux"), "gravel", "soil"),
		roof = terrain("iron_grate", S("Caillebotis de fer"), "metal", "hard"),
		light = terrain("amber_lamp", S("Lampe ambrée"), "glass", "lamp", 13), lamps = 0.7,
	},
	entrails = {
		rock = terrain("living_flesh", S("Chair vivante"), "leaves", "flesh"),
		layers = {
			{ node = terrain("nacre", S("Nacre"), "glass", "hard"), by = "veins", at = 0.42, thickness = 0.035 },
			{ node = terrain("sinew_wall", S("Paroi de tendons"), "leaves", "flesh"), by = "veins", at = 0, thickness = 0.09 },
			{ node = terrain("dark_flesh", S("Chair sombre"), "leaves", "flesh"), by = "zone", above = 0.2 },
		},
		floor = terrain("villi", S("Villosités"), "leaves", "flesh"), depth = 1,
		floor2 = terrain("pale_flesh", S("Chair pâle"), "leaves", "flesh"),
		roof = "netheraddons:pale_flesh", shore = "netheraddons:nacre",
		light = terrain("biolume_node", S("Bulbe bioluminescent"), "leaves", "lamp", 12), lamps = 0.75,
		lakes = { liquids = { ichor }, chance = 0.8, min = 6, max = 14, depth = 3 },
	},
	abyss = {
		rock = terrain("abyss_rock", S("Roche des abysses"), "stone", "rock"),
		layers = {
			{ node = terrain("abyss_rock_veined", S("Roche veinée des abysses"), "stone", "rock", 5), by = "veins", at = 0,
				thickness = 0.05 },
			{ node = terrain("cracked_concrete", S("Béton fissuré"), "stone", "hard"), by = "panels", chance = 0.06 },
			{ node = terrain("mutant_rock", S("Roche mutante"), "stone", "rock"), by = "zone", above = 0.18 },
		},
		floor = terrain("abyss_moss", S("Mousse des abysses"), "leaves", "soil"), depth = 1,
		floor2 = terrain("blood_lichen", S("Lichen sanguin"), "leaves", "soil"),
		roof = terrain("root_mat", S("Tapis de racines"), "leaves", "flesh"),
		shore = terrain("radioactive_crust", S("Croûte radioactive"), "gravel", "soil", 5),
		light = terrain("neon_root", S("Racine-néon"), "leaves", "lamp", 12), lamps = 0.7,
		lakes = { liquids = { sludge, sludge, toxic }, chance = 1, min = 11, max = 26, depth = 5 },
	},
}

return M
