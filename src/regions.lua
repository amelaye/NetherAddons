-- Découpage du Nether : étage, région et biome d'une position.
--
-- Fonctions PURES de la graine et des réglages : aucune lecture de la carte, aucun math.random. Le résultat ne dépend
-- donc jamais de l'ordre d'exploration, et ce fichier se teste avec luajit seul.
--
-- Trois étages se partagent la hauteur utile. Chacun a sa propre grille de régions : un centre décalé au hasard par
-- cellule, chaque point appartient au centre le plus proche (Voronoï), et les frontières sont ondulées par un bruit.

local M = {}
local Regions = {}
Regions.__index = Regions

-- À augmenter si le calcul change : les mondes existants auraient une couture (voir worldgen_guard.lua).
-- 2 : lacs déplacés ; 3 : grands sites ; 4 : désert, lieux tenus dans leur étage ; 5 : mécanique ; 6 : manège
M.ALGORITHM = 6
M.STAGES = 3
M.CAP = 128 -- croûte pleine en haut et en bas, comme BLEND dans le mod nether

local floor, max, sqrt = math.floor, math.max, math.sqrt

local JITTER = 0.6 -- au-delà, un voisin à deux cellules pourrait être le plus proche et échapper à la recherche 3x3
local WARP = 0.08 -- ondulation des frontières, en part de la taille d'une région
local WARP_SPREAD = 0.26
local STAGE_WAVE = 24 -- ondulation des limites entre étages, en nœuds
local STAGE_SPREAD = 200
local STAGE_MARGIN = STAGE_WAVE + 8

local bxor, rol, rshift = bit.bxor, bit.rol, bit.rshift
local U32 = 4294967296

-- Produit modulo 2^32 sans dépasser la précision des nombres Lua (53 bits)
local function mul32(a, b)
	local ah = floor(a / 65536)
	return ((ah * b % 65536) * 65536 + (a - ah * 65536) * b) % U32
end

local function mix(h, v)
	local k = mul32(v % U32, 0xcc9e2d51)
	k = mul32(rol(k, 15) % U32, 0x1b873593)
	h = rol(bxor(h, k), 13) % U32
	return (h * 5 + 0xe6546b64) % U32
end

-- Nombre dans [0, 1[ tiré de la graine et de trois entiers (MurmurHash3)
function Regions:hash(salt, a, b)
	local h = mix(mix(mix(self.seed_hash, salt), a), b)
	h = bxor(h, rshift(h, 16)) % U32
	h = mul32(h, 0x85ebca6b)
	h = bxor(h, rshift(h, 13)) % U32
	h = mul32(h, 0xc2b2ae35)
	return (bxor(h, rshift(h, 16)) % U32) / U32
end

-- La graine est un entier 64 bits : trop grand pour un nombre Lua, donc lue caractère par caractère
local function hash_seed(seed)
	local h = 0
	for i = 1, #seed do h = mix(h, seed:byte(i)) end
	return h
end

-- Bruit lisse dans [-1, 1]
function Regions:noise(salt, x, z)
	local x0, z0 = floor(x), floor(z)
	local u, v = x - x0, z - z0
	u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
	-- Un chunk entier tombe dans une ou deux mailles du bruit : on garde les derniers coins calculés
	local last = self.corners[salt]
	if not last then last = {}; self.corners[salt] = last end
	if last.x ~= x0 or last.z ~= z0 then
		last.x, last.z = x0, z0
		last.a, last.b = self:hash(salt, x0, z0), self:hash(salt, x0 + 1, z0)
		last.c, last.d = self:hash(salt, x0, z0 + 1), self:hash(salt, x0 + 1, z0 + 1)
	end
	local a, b, c, d = last.a, last.b, last.c, last.d
	local top = a + (b - a) * u
	return (top + (c + (d - c) * u - top) * v) * 2 - 1
end

function M.new(def)
	local self = setmetatable({}, Regions)
	self.seed_hash = hash_seed(tostring(def.seed))
	self.ceiling, self.floor, self.size = def.ceiling, def.floor, def.size
	self.top, self.bottom = def.ceiling - M.CAP, def.floor + M.CAP
	self.stage_height = (self.top - self.bottom) / M.STAGES
	self.cells, self.corners = {}, {}
	-- Tirage dans l'ordre fixe des biomes, jamais avec pairs() dont l'ordre change d'un démarrage à l'autre
	self.draw = {}
	for stage = 1, M.STAGES do
		local list, total = {}, 0
		for _, id in ipairs(def.biomes) do
			local w = def.weights[stage][id] or 0
			if w > 0 then
				total = total + w
				list[#list + 1] = { id = id, upto = total }
			end
		end
		list.total = total
		self.draw[stage], self.cells[stage] = list, {}
	end
	return self
end

-- Résumé de tout ce qui détermine la carte des biomes
function Regions:signature()
	local parts = { "v" .. M.ALGORITHM, self.ceiling, self.floor, self.size }
	for stage = 1, M.STAGES do
		local last = 0
		for _, e in ipairs(self.draw[stage]) do
			parts[#parts + 1] = stage .. e.id .. (e.upto - last)
			last = e.upto
		end
	end
	return table.concat(parts, " ")
end

-- Étage (1 = haut) ou nil dans la croûte et hors du Nether
function Regions:stage_at(x, y, z)
	if y > self.top or y < self.bottom then return nil end
	local limit1, limit2 = self:stage_limits(x, z)
	if y > limit1 then return 1 end
	return y > limit2 and 2 or 3
end

-- Altitudes des deux limites entre étages à la verticale d'un point
function Regions:stage_limits(x, z)
	local u, v = x / STAGE_SPREAD, z / STAGE_SPREAD
	return self.top - self.stage_height + STAGE_WAVE * self:noise(91, u, v),
		self.top - 2 * self.stage_height + STAGE_WAVE * self:noise(92, u, v)
end

-- L'étage d'une tranche d'altitudes si elle n'en touche qu'un, où que l'on soit ; nil sinon
function Regions:single_stage(y0, y1)
	for stage = 1, M.STAGES do
		local high = stage == 1 and math.huge or self.top - (stage - 1) * self.stage_height - STAGE_WAVE
		local low = stage == M.STAGES and -math.huge or self.top - stage * self.stage_height + STAGE_WAVE
		if y0 > low and y1 < high then return stage end
	end
end

-- Altitudes entièrement comprises dans un étage, ondulation exclue
function Regions:stage_bounds(stage)
	local high = self.top - (stage - 1) * self.stage_height
	local low = self.top - stage * self.stage_height
	if stage > 1 then high = high - STAGE_MARGIN end
	if stage < M.STAGES then low = low + STAGE_MARGIN end
	return floor(low), floor(high)
end

function Regions:cell(stage, cx, cz)
	local key = (cx + 32768) * 65536 + cz + 32768
	local cell = self.cells[stage][key]
	if cell then return cell end
	local salt = stage * 10
	local pick, biome = self:hash(salt + 3, cx, cz) * self.draw[stage].total, nil
	for _, e in ipairs(self.draw[stage]) do
		if pick < e.upto then biome = e.id break end
	end
	cell = {
		stage = stage, cx = cx, cz = cz, biome = biome,
		x = floor((cx + 0.5 + (self:hash(salt + 1, cx, cz) - 0.5) * JITTER) * self.size),
		z = floor((cz + 0.5 + (self:hash(salt + 2, cx, cz) - 0.5) * JITTER) * self.size),
	}
	self.cells[stage][key] = cell
	return cell
end

-- Région d'une colonne, distance approchée à la frontière du biome voisin (au plus la taille d'une région), et
-- région voisine de l'autre côté de cette frontière (nil si elle est loin)
function Regions:cell_at(stage, x, z)
	local size = self.size
	local spread, amp, salt = size * WARP_SPREAD, size * WARP, stage * 10
	local wx = x + amp * (self:noise(salt + 4, x / spread, z / spread)
		+ 0.5 * self:noise(salt + 5, 2 * x / spread, 2 * z / spread))
	local wz = z + amp * (self:noise(salt + 6, x / spread, z / spread)
		+ 0.5 * self:noise(salt + 7, 2 * x / spread, 2 * z / spread))
	local cx, cz = floor(wx / size), floor(wz / size)
	local best, best_d
	for i = cx - 1, cx + 1 do
		for j = cz - 1, cz + 1 do
			local c = self:cell(stage, i, j)
			local d = (c.x - wx) ^ 2 + (c.z - wz) ^ 2
			if not best or d < best_d then best, best_d = c, d end
		end
	end
	local edge, near = size, nil
	for i = cx - 1, cx + 1 do
		for j = cz - 1, cz + 1 do
			local c = self:cell(stage, i, j)
			if c.biome ~= best.biome then
				local gap = sqrt((c.x - best.x) ^ 2 + (c.z - best.z) ^ 2)
				local e = ((c.x - wx) ^ 2 + (c.z - wz) ^ 2 - best_d) / (2 * gap)
				if e < edge then edge, near = e, c end
			end
		end
	end
	return best, max(edge, 0), near
end

-- { stage, cell, biome, edge } ou nil hors des étages
function Regions:locate(x, y, z)
	local stage = self:stage_at(x, y, z)
	if not stage then return nil end
	local cell, edge = self:cell_at(stage, x, z)
	return { stage = stage, cell = cell, biome = cell.biome, edge = edge }
end

-- Région la plus proche d'un biome, sur tous les étages où il existe, dans un rayon de `rings` cellules
function Regions:find_nearest(biome, x, z, rings)
	local cx, cz = floor(x / self.size), floor(z / self.size)
	local best, best_d
	for stage = 1, M.STAGES do
		for i = cx - rings, cx + rings do
			for j = cz - rings, cz + rings do
				local c = self:cell(stage, i, j)
				if c.biome == biome then
					local d = (c.x - x) ^ 2 + (c.z - z) ^ 2
					if not best or d < best_d then best, best_d = c, d end
				end
			end
		end
	end
	return best, best and sqrt(best_d)
end

return M
