-- Plan d'un lieu : on dessine en coordonnées locales, le plan tourne et se traduit en numéros de blocs.
-- Repère local : origine au point d'ancrage du lieu, y vers le haut, +z vers l'entrée. site.turn : quarts de tour.
local floor = math.floor

return function(regions)
	local Plan = {}
	Plan.__index = Plan

	local function turned(turn, x, z)
		if turn == 1 then return z, -x elseif turn == 2 then return -x, -z elseif turn == 3 then return -z, x end
		return x, z
	end

	function Plan.world(site, x, y, z)
		local wx, wz = turned(site.turn, x, z)
		return vector.new(site.x + wx, site.y + y, site.z + wz)
	end

	-- Inverse de Plan.world
	function Plan.unworld(site, pos)
		local dx, dz = pos.x - site.x, pos.z - site.z
		if site.turn == 1 then dx, dz = -dz, dx elseif site.turn == 2 then dx, dz = -dx, -dz
		elseif site.turn == 3 then dx, dz = dz, -dx end
		return dx, pos.y - site.y, dz
	end

	function Plan.new(site)
		return setmetatable({ site = site, blocks = {}, chests = {}, cells = {}, constructs = {} }, Plan)
	end

	local function key(x, y, z) return (x + 64) * 65536 + (y + 64) * 256 + z + 64 end

	-- Hasard propre au lieu, stable d'un chunk à l'autre
	function Plan:dice(x, y, z)
		return regions:hash(900000 + self.site.seed % 100000 + y * 131, x, z)
	end

	-- param2 : orientation facedir en local (0 = vers +z, 1 = +x, 2 = -z, 3 = -x ; 20 à 23 la tête en bas)
	-- what : étiquette du bloc (« acid », « glass »...), pour changer plus tard toute une famille d'un coup
	local SLICE = 1500 -- blocs dessinés entre deux pauses, pour un plan bâti par tranches
	local function rest(plan)
		plan.work = (plan.work or 0) + 1
		if plan.sliced and plan.work % SLICE == 0 then coroutine.yield() end
	end
	function Plan:set(x, y, z, name, param2, what)
		rest(self)
		if not name:find(":", 1, true) and name ~= "air" then name = "netheraddons:" .. name end
		self.blocks[key(x, y, z)] = { x, y, z, name, param2 or 0, what or self.tag }
	end
	function Plan:get(x, y, z)
		local b = self.blocks[key(x, y, z)]
		return b and b[4]:gsub("^netheraddons:", "")
	end
	function Plan:box(x0, y0, z0, x1, y1, z1, name, param2)
		for x = x0, x1 do for y = y0, y1 do for z = z0, z1 do self:set(x, y, z, name, param2) end end end
	end
	-- fn(x, y, z) -> nom, param2 ; nil laisse le terrain tel quel
	function Plan:draw(x0, y0, z0, x1, y1, z1, fn)
		for x = x0, x1 do for y = y0, y1 do for z = z0, z1 do
			local name, param2, what = fn(x, y, z)
			if name then self:set(x, y, z, name, param2, what) end
		end end end
	end
	-- loot : { { objet, min, max, chance }, ... }
	function Plan:chest(x, y, z, param2, loot)
		self:set(x, y, z, "default:chest", param2)
		self.chests[#self.chests + 1] = { pos = Plan.world(self.site, x, y, z), loot = loot, index = #self.chests + 1 }
	end

	function Plan:finish()
		local turn, cells = self.site.turn, {}
		for _, b in pairs(self.blocks) do
			rest(self)
			local def, p = core.registered_nodes[b[4]], b[5]
			assert(def, "bloc inconnu dans un plan : " .. b[4])
			assert(b[1] % 1 == 0 and b[2] % 1 == 0 and b[3] % 1 == 0, "bloc entre deux cases dans un plan : " .. b[4])
			if def.paramtype2 == "facedir" then
				if p < 4 then p = (p + turn) % 4 elseif p >= 20 then p = 20 + (p - 20 - turn) % 4 end
			elseif def.paramtype2 == "wallmounted" and p >= 2 then
				local d = core.wallmounted_to_dir(p)
				local x, z = turned(turn, d.x, d.z)
				p = core.dir_to_wallmounted({ x = x, y = 0, z = z })
			end
			local w = Plan.world(self.site, b[1], b[2], b[3])
			-- bibliothèque, fourneau : leur inventaire doit être préparé après la pose
			if def.on_construct and b[4]:sub(1, 8) == "default:" then self.constructs[#self.constructs + 1] = w end
			cells[#cells + 1] = { w.x, w.y, w.z, core.get_content_id(b[4]), floor(p), b[4], x = w.x, y = w.y, z = w.z,
				what = b[6] }
		end
		self.cells, self.blocks = cells, nil -- le brouillon ne sert plus
	end

	return Plan
end
