-- Compare les terrains de deux mondes de même graine explorés en sens inverse. Usage : compare.lua <monde A> <monde B>
-- Nous ne remplaçons que nether:rack : là où nos deux blocs existent, ils doivent être identiques, sans exception.
-- Le mod nether, lui, varie de quelques blocs selon l'ordre (donjons et tunnels au bord des chunks) : toléré si infime.
local TOLERANCE = 0.001
local function read(path)
	local f = assert(io.open(path, "rb"), "absent : " .. path)
	local text = f:read("*a")
	f:close()
	return text
end
local bad = 0
for _, biome in ipairs({ "classic", "sulfur", "titans", "obsidian", "mechanical", "entrails", "abyss",
	"lac_sulfur", "lac_entrails", "lac_abyss", "lieu_terraces", "lieu_baths", "lieu_caravan", "lieu_maw",
		"lieu_alembic", "lieu_orchestra", "lieu_chalet",
		"lieu_knucklebones", "lieu_nave", "lieu_relic", "lieu_glass", "lieu_black_lighthouse", "lieu_glass_caravan",
		"lieu_fulgurite_garden", "lieu_works", "lieu_railless", "lieu_greenhouse", "lieu_hospital", "lieu_carousel" }) do
	local a, b = read(arg[1] .. "/zone_" .. biome), read(arg[2] .. "/zone_" .. biome)
	local ours, base = 0, 0
	for i = 1, math.max(#a, #b) do
		local p, q = a:byte(i), b:byte(i)
		if p ~= q then
			if p and q and p > 32 and q > 32 then ours = ours + 1 else base = base + 1 end -- 32 : pas un bloc à nous
		end
	end
	local ok = #a == #b and #a > 0 and ours == 0 and base <= #a * TOLERANCE
	if not ok then bad = 1 end
	print(("  %s %s : %d de nos blocs différents, %d blocs du mod nether, sur %d"):format(ok and "OK" or "ÉCHEC", biome,
		ours, base, #a))
end
os.exit(bad)
