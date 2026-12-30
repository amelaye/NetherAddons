-- Configuration luacheck (https://github.com/lunarmodules/luacheck)
std = "luajit"
max_line_length = 120
max_string_line_length = false
unused_args = false
allow_defined_top = false

-- seule globale du mod (CLAUDE.md)
globals = { "netheraddons" }
read_globals = {
	"core", "vector", "dump", "ItemStack", "VoxelArea", "PcgRandom",
	string = { fields = { "split", "trim" } },
	table = { fields = { "copy", "indexof" } },
	-- mods tiers (lecture seule)
	"mobs", "technic", "default", "stairs", "armor", "fire",
	player_api = { other_fields = true, fields = { player_attached = { other_fields = true, read_only = false } } },
	nether = { other_fields = true, fields = {
		find_nether_ground_y = { read_only = false },
		-- branchements voulus, expliqués dans src/mapgen.lua
		mapgen = { other_fields = true, fields = { decorate_dungeons = { read_only = false } } },
	} },
}
files["src/bosses/engine.lua"] = { globals = { "core" } } -- surcharge voulue de core.is_protected
files["tests/"] = { globals = { "core", "nether", "netheraddons", "default", "mobs", "stairs", "vector" } }
files["tools/netheraddons_apercu/"] = { globals = { "core" } }
files["tests/integration/"] = { globals = { "core" } }
-- les longs textes traduits restent d'un seul tenant : le test des traductions les lit dans le code
files["src/structures/caravan.lua"] = { max_line_length = false }
exclude_files = { ".deps/", ".run/", "tests/_tmp/", "dist/" }
