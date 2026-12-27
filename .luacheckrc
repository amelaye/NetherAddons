-- Configuration luacheck (https://github.com/lunarmodules/luacheck)
std = "luajit"
max_line_length = 120
max_string_line_length = false
unused_args = false
allow_defined_top = false

-- seule globale du mod (CLAUDE.md)
globals = { "netheraddons" }
read_globals = {
	"core", "vector", "dump", "ItemStack", "VoxelArea",
	string = { fields = { "split", "trim" } },
	table = { fields = { "copy", "indexof" } },
	-- mods tiers (lecture seule)
	"mobs", "technic", "default", "stairs", "armor",
	nether = { other_fields = true, fields = {
		find_nether_ground_y = { read_only = false },
		-- branchements voulus, expliqués dans src/mapgen.lua
		mapgen = { other_fields = true, fields = { decorate_dungeons = { read_only = false } } },
	} },
}
files["tests/"] = { globals = { "core", "nether", "netheraddons", "default" } }
files["tools/netheraddons_apercu/"] = { globals = { "core" } }
files["tests/integration/"] = { globals = { "core" } }
exclude_files = { ".deps/", ".run/", "tests/_tmp/", "dist/" }
