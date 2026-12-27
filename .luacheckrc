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
	"nether", "mobs", "technic", "default", "stairs", "armor",
}
files["tests/"] = { globals = { "core", "nether", "netheraddons" } }
files["tests/integration/"] = { globals = { "core" } }
exclude_files = { ".deps/", ".run/", "tests/_tmp/", "dist/" }
