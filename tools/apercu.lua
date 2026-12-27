-- Dessine un extrait de caverne (tools/apercu.sh). Usage : apercu.lua <extrait> <textures.raw> <sortie.ppm>
-- Rendu simplifié : textures et lumière du monde, sans brouillard, plantes ni ombres douces du vrai client.
local f = assert(io.open(arg[1], "rb"))
local W, H, view, list = f:read("*l"):match("^(%d+) (%d+) (%S+) (.*)$")
W, H = tonumber(W), tonumber(H)
local cells = f:read("*a")
f:close()

local tex = {}
do
	local t = assert(io.open(arg[2], "rb"))
	while true do
		local name = t:read("*l")
		if not name then break end
		local short, n = name:match("^(%S+) (%d+)$")
		tex[short] = { n = tonumber(n), px = t:read(n * n * 3) }
	end
	t:close()
end
local FLAT = { ["nether:rack"] = { 96, 34, 34 }, ["nether:rack_deep"] = { 40, 44, 72 },
	["nether:glowstone"] = { 255, 214, 120 },
	["nether:sand"] = { 110, 70, 60 }, ["default:lava_source"] = { 255, 110, 20 },
	["nether:lava_source"] = { 255, 110, 20 },
	["nether:geode"] = { 170, 30, 70 }, ["nether:brick"] = { 60, 20, 24 } }
local AIR = { air = true, ignore = true, ["nether:airlike_darkness"] = true }
local info = {}
for name in list:gmatch("[^,]+") do
	local short = name:match("^netheraddons:(.+)$")
	local liquid = short and (short:match("^(.+)_source$") or short:match("^(.+)_flowing$"))
	short = liquid or short
	info[#info + 1] = { air = AIR[name] or name:find("^xnether:grass") ~= nil, tex = short and tex[short],
		liquid = liquid,
		flat = FLAT[name] or { 90, 60, 80 }, glow = name:find("lava") or name:find("glowstone") }
end
local function at(x, y, z)
	if x < 0 or y < 0 or z < 0 or x >= W or y >= H or z >= W then return nil end
	local i = (z * W * H + y * W + x) * 2 + 1
	return info[cells:byte(i)], cells:byte(i + 1)
end

local function trace(ox, oy, oz, dx, dy, dz)
	local x, y, z = math.floor(ox), math.floor(oy), math.floor(oz)
	local sx, sy, sz = dx < 0 and -1 or 1, dy < 0 and -1 or 1, dz < 0 and -1 or 1
	local ax, ay, az = math.abs(1 / dx), math.abs(1 / dy), math.abs(1 / dz)
	local tx = (dx < 0 and ox - x or x + 1 - ox) * ax
	local ty = (dy < 0 and oy - y or y + 1 - oy) * ay
	local tz = (dz < 0 and oz - z or z + 1 - oz) * az
	local _, light = at(x, y, z)
	while true do
		local t, face
		if tx < ty and tx < tz then t, face, x, tx = tx, 1, x + sx, tx + ax
		elseif ty < tz then t, face, y, ty = ty, 2, y + sy, ty + ay
		else t, face, z, tz = tz, 3, z + sz, tz + az end
		local node, l = at(x, y, z)
		if not node then return nil, t end
		if not node.air then return node, t, face, light, face == 2 and sy or 0 end
		light = l
	end
end

-- Caméra : au centre, à hauteur d'yeux au-dessus du sol, tournée vers la plus belle perspective
local cx, cz, cy = W / 2 + 0.5, W / 2 + 0.5, 20
while at(W / 2, cy - 1, W / 2) and at(W / 2, cy - 1, W / 2).air and cy > 2 do cy = cy - 1 end
while at(W / 2, cy, W / 2) and not at(W / 2, cy, W / 2).air and cy < H - 6 do cy = cy + 1 end
cy = cy + 4.6
local yaw, best, pitch = 0, -1, -0.08
local rx, rz = view:match("^lac,(%d+),(%d+)$")
if rx then
	-- Lac au centre de l'extrait (surface à la hauteur 20) : essayer beaucoup de points de vue, garder celui d'où l'on
	-- voit le plus de liquide sans être collé à une paroi
	local mx, mz = W / 2, W / 2
	for i = 0, 31 do
		for _, reach in ipairs({ 0.9, 1.15, 1.4, 1.7 }) do
			for _, up in ipairs({ 4, 7, 11, 16 }) do
				local a = i * math.pi / 16
				local x, y, z = mx + math.cos(a) * rx * reach + 0.5, 19 + up + 0.5, mz + math.sin(a) * rz * reach + 0.5
				local node = at(math.floor(x), math.floor(y), math.floor(z))
				if node and node.air then
					local look, score = math.atan2(mz - z, mx - x), 0
					local tilt = -math.min(0.55, up / (rx * reach + 1) * 0.6)
					for h = -5, 5 do
						for v = -3, 3 do
							local b = look + h * 0.13
							local hit, t = trace(x, y, z, math.cos(b) + 1e-6, tilt + v * 0.13, math.sin(b) + 1e-6)
							if t < 4 then score = score - 1.5 end
							if hit and hit.liquid then score = score + 0.7 end
							score = score + math.min(t, 40) / 80
						end
					end
					if score > best then best, cx, cy, cz, yaw, pitch = score, x, y, z, look, tilt end
				end
			end
		end
	end
end
for i = 0, rx and -1 or 35 do
	local a, sum = i * math.pi / 18, 0
	for d = -3, 3 do
		for p = -1, 1 do
			local b = a + d * 0.13
			local _, t = trace(cx, cy, cz, math.cos(b) + 1e-6, p * 0.2 - 0.05, math.sin(b) + 1e-6)
			sum = sum + math.min(t, 45)
		end
	end
	if sum > best then yaw, best = a, sum end
end

local PW, PH, SS = 640, 360, 1
local out = { ("P6\n%d %d\n255\n"):format(PW, PH) }
local ca, sa = math.cos(yaw), math.sin(yaw)
local function shade(px, py)
	local u, v = (px / PW * 2 - 1) * 0.95, (1 - py / PH * 2) * 0.95 * PH / PW + pitch
	local dx, dy, dz = ca - sa * u + 1e-7, v + 1e-7, sa + ca * u + 1e-7
	local len = math.sqrt(dx * dx + dy * dy + dz * dz)
	dx, dy, dz = dx / len, dy / len, dz / len
	local node, t, face, light, up = trace(cx, cy, cz, dx, dy, dz)
	if not node then return 0, 0, 0 end
	local x, y, z = cx + dx * t, cy + dy * t, cz + dz * t
	local r, g, b
	if node.tex then
		local a1, a2 = face == 1 and z or x, face == 2 and z or -y
		local n = node.tex.n
		local i = ((math.floor(a2 * 16) % n) * n + math.floor(a1 * 16) % n) * 3 + 1
		r, g, b = node.tex.px:byte(i, i + 2)
	else r, g, b = node.flat[1], node.flat[2], node.flat[3] end
	local k = (light / 15) ^ 1.15 * 0.97 + 0.05
	k = k * (face == 2 and (up < 0 and 1 or 0.6) or face == 1 and 0.8 or 0.7)
	if node.glow then k = 1 end
	return r * k, g * k, b * k
end
for py = 0, PH - 1 do
	local row = {}
	for px = 0, PW - 1 do
		local r, g, b = 0, 0, 0
		for i = 0, SS - 1 do for j = 0, SS - 1 do
			local r1, g1, b1 = shade(px + (i + 0.5) / SS, py + (j + 0.5) / SS)
			r, g, b = r + r1, g + g1, b + b1
		end end
		local function c(v) return math.floor(math.min(255, 255 * (v / SS / SS / 255) ^ 0.8)) end
		row[#row + 1] = string.char(c(r), c(g), c(b))
	end
	out[#out + 1] = table.concat(row)
end
local o = assert(io.open(arg[3], "wb"))
o:write(table.concat(out))
o:close()
