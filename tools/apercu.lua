-- Dessine un extrait du monde (tools/apercu.sh).
-- Usage : apercu.lua <extrait> <textures.raw> <dossier models> <sortie.ppm>
-- Rendu simplifié : textures, formes, lumière du monde, brouillard et créatures ; sans ombres douces ni animation.
local root = arg[0]:match("^(.*)/[^/]+$")
local b3d = dofile(root .. "/b3d.lua")
local f = assert(io.open(arg[1], "rb"))
local head = assert(loadstring(f:read("*l")))()
local cells = f:read("*a")
f:close()
local W, H, info = head.w, head.h, head.nodes
local floor, abs, min, max, sqrt = math.floor, math.abs, math.min, math.max, math.sqrt

local tex = {}
do
	local t = assert(io.open(arg[2], "rb"))
	while true do
		local line = t:read("*l")
		if not line then break end
		local name, w, h = line:match("^(%S+) (%d+) (%d+)$")
		tex[name] = { w = tonumber(w), h = tonumber(h), px = t:read(w * h * 4) }
	end
	t:close()
end
local MISSING = { w = 1, h = 1, px = "\170\80\170\255" }
local function find_tex(name) return tex[(name or ""):match("^%(*([%w_%.%-]+%.png)") or ""] or MISSING end
for _, n in ipairs(info) do
	n.tex = {}
	for i = 1, 6 do n.tex[i] = find_tex(n.tiles[i] or n.tiles[#n.tiles]) end
end

local function at(x, y, z)
	if x < 0 or y < 0 or z < 0 or x >= W or y >= H or z >= W then return nil end
	local i = (z * W * H + y * W + x) * 3 + 1
	local a, b, c = cells:byte(i, i + 2)
	return info[a * 256 + b], c
end

local function sample(t, u, v)
	local side = t.w -- image animée : première vignette
	local rows = t.h > t.w and t.h % t.w == 0 and side or t.h
	local x, y = floor(u * side) % side, floor(v * rows) % rows
	local i = (y * t.w + x) * 4 + 1
	return t.px:byte(i, i + 3)
end

-- Face touchée d'une boîte : t, normale, u, v
local function hit_box(b, ox, oy, oz, dx, dy, dz)
	local t0, t1, axis, sign = -1e9, 1e9, 1, 1
	for i = 1, 3 do
		local o, d = i == 1 and ox or i == 2 and oy or oz, i == 1 and dx or i == 2 and dy or dz
		local a, c = (b[i] - o) / d, (b[i + 3] - o) / d
		local s = -1
		if a > c then a, c, s = c, a, 1 end
		if a > t0 then t0, axis, sign = a, i, s end
		t1 = min(t1, c)
	end
	if t0 > t1 or t0 < 1e-4 then return nil end
	return t0, axis, sign
end
local function face_uv(axis, sign, x, y, z)
	if axis == 1 then return sign > 0 and 3 or 4, z, -y end
	if axis == 2 then return sign > 0 and 1 or 2, x, z end
	return sign > 0 and 5 or 6, x, -y
end

-- Créatures : triangles dans le repère de l'extrait
local meshes = {}
for _, e in ipairs(head.entities or {}) do
	local m = b3d.load(arg[3] .. "/" .. e.mesh, e.frame or 1)
	local c, s, scale = math.cos(e.yaw), math.sin(e.yaw), (e.scale or 1) / 10
	local cr, sr = math.cos(e.roll or 0), math.sin(e.roll or 0)
	local tris, r2 = {}, 0
	for _, t in ipairs(m) do
		local q = { tex = find_tex(e.textures[t.brush] or e.textures[1]), light = e.light }
		for i = 1, 3 do
			local v = t[i]
			local x, y, z = v[1] * scale, v[2] * scale, v[3] * scale
			x, y = x * cr + y * sr, y * cr - x * sr -- roulis : +y va vers +x, comme set_rotation dans le moteur
			q[i] = { x * c - z * s + e.x, y + e.y, x * s + z * c + e.z, v[4], v[5] }
			r2 = max(r2, x * x + y * y + z * z)
		end
		tris[#tris + 1] = q
	end
	meshes[#meshes + 1] = { x = e.x, y = e.y, z = e.z, r2 = r2, tris = tris, alpha = e.alpha }
end
local function hit_mesh(ox, oy, oz, dx, dy, dz, limit)
	local br, bg, bb, bt, bn, ba
	for _, m in ipairs(meshes) do
		local cx, cy, cz = m.x - ox, m.y - oy, m.z - oz
		local along = cx * dx + cy * dy + cz * dz
		if cx * cx + cy * cy + cz * cz - along * along <= m.r2 then
			for _, q in ipairs(m.tris) do
				local a, b, c = q[1], q[2], q[3]
				local e1x, e1y, e1z = b[1] - a[1], b[2] - a[2], b[3] - a[3]
				local e2x, e2y, e2z = c[1] - a[1], c[2] - a[2], c[3] - a[3]
				local px, py, pz = dy * e2z - dz * e2y, dz * e2x - dx * e2z, dx * e2y - dy * e2x
				local det = e1x * px + e1y * py + e1z * pz
				if abs(det) > 1e-9 then
					local tx, ty, tz = ox - a[1], oy - a[2], oz - a[3]
					local u = (tx * px + ty * py + tz * pz) / det
					if u >= 0 and u <= 1 then
						local qx, qy, qz = ty * e1z - tz * e1y, tz * e1x - tx * e1z, tx * e1y - ty * e1x
						local v = (dx * qx + dy * qy + dz * qz) / det
						local t = (e2x * qx + e2y * qy + e2z * qz) / det
						if v >= 0 and u + v <= 1 and t > 0.01 and t < (bt or limit) then
							local w = 1 - u - v
							local r, g, bl, al = sample(q.tex, a[4] * w + b[4] * u + c[4] * v, a[5] * w + b[5] * u + c[5] * v)
							if al > 100 then
								local ny = abs(e1z * e2x - e1x * e2z) / sqrt((e1y * e2z - e1z * e2y) ^ 2
									+ (e1z * e2x - e1x * e2z) ^ 2 + (e1x * e2y - e1y * e2x) ^ 2)
								br, bg, bb, bt, bn, ba = r, g, bl, t, 0.7 + 0.3 * ny, m.alpha or 1
								br, bg, bb = br * q.light, bg * q.light, bb * q.light
							end
						end
					end
				end
			end
		end
	end
	return bt, br, bg, bb, bn, ba
end

local fog = head.fog
local function fog_at(t) return fog and max(0, min(1, (t / fog[4] - fog[5]) / (1 - fog[5]))) or 0 end

local function bright(l) return (l / 15) ^ 1.15 * 0.97 + 0.05 end

-- Suit un rayon : couleur, distance. Les blocs translucides s'accumulent en chemin.
-- stop : distance d'une entité opaque ; rien de ce qui est derrière ne compte
local function trace(ox, oy, oz, dx, dy, dz, stop)
	local x, y, z = floor(ox), floor(oy), floor(oz)
	local sx, sy, sz = dx < 0 and -1 or 1, dy < 0 and -1 or 1, dz < 0 and -1 or 1
	local ax, ay, az = abs(1 / dx), abs(1 / dy), abs(1 / dz)
	local tx, ty = (dx < 0 and ox - x or x + 1 - ox) * ax, (dy < 0 and oy - y or y + 1 - oy) * ay
	local tz = (dz < 0 and oz - z or z + 1 - oz) * az
	local prev, light = at(x, y, z)
	local vr, vg, vb, clear = 0, 0, 0, 1 -- voile traversé, transparence restante
	while true do
		local t, face, sign
		if tx < ty and tx < tz then t, face, sign, x, tx = tx, 1, -sx, x + sx, tx + ax
		elseif ty < tz then t, face, sign, y, ty = ty, 2, -sy, y + sy, ty + ay
		else t, face, sign, z, tz = tz, 3, -sz, z + sz, tz + az end
		if stop and t > stop then return nil, t, nil, nil, vr, vg, vb, clear end
		local node, l = at(x, y, z)
		if not node then return nil, t, nil, nil, vr, vg, vb, clear end
		if node.kind == "cube" then
			local px, py, pz = ox + dx * t, oy + dy * t, oz + dz * t
			local side, u, v = face_uv(face, sign, px, py, pz)
			local r, g, b = sample(node.tex[node.faces and node.faces[side] or side], u, v)
			local k = max(bright(light), node.glow and bright(node.glow) or 0)
				* (face == 2 and (sign > 0 and 1 or 0.6) or face == 1 and 0.8 or 0.7)
			return node, t, r * k, { g * k, b * k }, vr, vg, vb, clear
		elseif node.kind == "blend" then
			if prev ~= node then
				local px, py, pz = ox + dx * t, oy + dy * t, oz + dz * t
				local _, u, v = face_uv(face, sign, px, py, pz)
				local r, g, b, a = sample(node.tex[1], u, v)
				local k, o = bright(l), a / 255 * clear
				k = max(k, node.glow and bright(node.glow) or 0)
				local m = fog_at(t) -- le verre aussi se perd dans la brume, à sa propre distance
				local fr, fg, fb = fog and fog[1] or 0, fog and fog[2] or 0, fog and fog[3] or 0
				r, g, b = r * k * (1 - m) + fr * m, g * k * (1 - m) + fg * m, b * k * (1 - m) + fb * m
				vr, vg, vb, clear = vr + r * o, vg + g * o, vb + b * o, clear - o
			end
			light = l
		elseif node.kind ~= "air" then
			local lx, ly, lz = ox - x - 0.5, oy - y - 0.5, oz - z - 0.5
			local best, br, bg, bb
			if node.kind == "plant" then
				for i = -1, 1, 2 do
					-- plan vertical en diagonale : x = i * z
					local d = dx - i * dz
					local q = abs(d) > 1e-6 and (i * lz - lx) / d or -1
					local px, py = lx + dx * q, ly + dy * q
					if q > 0 and abs(px) <= 0.36 and abs(py) <= 0.5 and q < (best or 1e9) then
						local r, g, b, a = sample(node.tex[1], px / 0.72 + 0.5, 0.5 - py)
						if a > 100 then best, br, bg, bb = q, r, g, b end
					end
				end
			else
				for _, box in ipairs(node.boxes) do
					local q, axis, s = hit_box(box, lx, ly, lz, dx, dy, dz)
					if q and q < (best or 1e9) then
						local side, u, v = face_uv(axis, s, lx + dx * q + 0.5, ly + dy * q + 0.5, lz + dz * q + 0.5)
						local r, g, b, a = sample(node.tex[node.faces and node.faces[side] or side], u, v)
						if a > 100 then
							local k = axis == 2 and (s > 0 and 1 or 0.6) or axis == 1 and 0.8 or 0.7
							best, br, bg, bb = q, r * k, g * k, b * k
						end
					end
				end
			end
			if best and stop and best > stop then return nil, best, nil, nil, vr, vg, vb, clear end
			if best then
				local k = max(bright(l), node.glow and bright(node.glow) or 0)
				return node, best, br * k, { bg * k, bb * k }, vr, vg, vb, clear
			end
			light = l
		else
			light = l
		end
		prev = node
	end
end
local function free(node) return node and (node.kind == "air" or node.kind == "plant") end

-- Caméra ---------------------------------------------------------------------------------------------------------
local cx, cy, cz, yaw, pitch
local function liquid_view(rx, rz)
	-- Liquide au centre de l'extrait (surface à la hauteur 20) : garder le point de vue d'où l'on en voit le plus
	local best, mx, mz = -1e9, W / 2, W / 2
	for i = 0, 31 do for _, reach in ipairs({ 0.9, 1.15, 1.4, 1.7 }) do for _, up in ipairs({ 4, 7, 11, 16 }) do
		local a = i * math.pi / 16
		local x, y, z = mx + math.cos(a) * rx * reach + 0.5, 19 + up + 0.5, mz + math.sin(a) * rz * reach + 0.5
		if free(at(floor(x), floor(y), floor(z))) then
			local look, score = math.atan2(mz - z, mx - x), 0
			local tilt = -min(0.55, up / (rx * reach + 1) * 0.6)
			for h = -5, 5 do for v = -3, 3 do
				local b = look + h * 0.13
				local hit, t = trace(x, y, z, math.cos(b) + 1e-6, tilt + v * 0.13, math.sin(b) + 1e-6)
				if t < 4 then score = score - 1.5 end
				if hit and hit.liquid then score = score + 0.7 end
				score = score + min(t, 40) / 80
			end end
			if score > best then best, cx, cy, cz, yaw, pitch = score, x, y, z, look, tilt end
		end
	end end end
end
-- Tourne autour d'un sujet pour trouver le point de vue le plus dégagé
local function orbit_view(o)
	local best = -1e9
	for i = 0, 47 do for _, reach in ipairs(o.reach) do for _, up in ipairs(o.up) do
		local a = i * math.pi / 24
		local x, y, z = o.x + math.cos(a) * reach, o.y + up, o.z + math.sin(a) * reach
		if free(at(floor(x), floor(y), floor(z))) then
			local look, dist = math.atan2(o.z - z, o.x - x), sqrt(reach * reach + up * up)
			local tilt, score = -up / reach, 0
			for h = -4, 4 do for v = -3, 3 do
				local b, p = look + h * o.wide / 4, tilt + v * o.wide / 6
				local n = sqrt(1 + p * p)
				local _, t = trace(x, y, z, math.cos(b) / n + 1e-6, p / n, math.sin(b) / n + 1e-6)
				score = score + min(t / dist, 1) - (t < 3 and 2 or 0)
			end end
			if o.from then score = score - 30 * (1 - math.cos(a - o.from)) end
			if score > best then best, cx, cy, cz, yaw, pitch = score, x, y, z, look, tilt end
		end
	end end end
end

if head.camera then
	local c = head.camera
	cx, cy, cz, yaw, pitch = c.x, c.y, c.z, c.yaw, c.pitch
elseif head.lake then liquid_view(head.lake[1], head.lake[2])
elseif head.orbit then orbit_view(head.orbit) end
if not cx then
	cx, cz, cy = W / 2 + 0.5, W / 2 + 0.5, 20
	while free(at(W / 2, cy - 1, W / 2)) and cy > 2 do cy = cy - 1 end
	while at(W / 2, cy, W / 2) and not free(at(W / 2, cy, W / 2)) and cy < H - 6 do cy = cy + 1 end
	cy, pitch, yaw = cy + 4.6, -0.08, 0
	local best = -1
	for i = 0, 35 do
		local a, sum = i * math.pi / 18, 0
		for d = -3, 3 do for p = -1, 1 do
			local b = a + d * 0.13
			local _, t = trace(cx, cy, cz, math.cos(b) + 1e-6, p * 0.2 - 0.05, math.sin(b) + 1e-6)
			sum = sum + min(t, 45)
		end end
		if sum > best then yaw, best = a, sum end
	end
end

local PW, PH = 640, 360
local SS = tonumber(os.getenv("NA_LISSAGE") or 1)
local zoom = head.zoom or 0.95
local out = { ("P6\n%d %d\n255\n"):format(PW, PH) }
local ca, sa = math.cos(yaw), math.sin(yaw)
local function shade(px, py)
	-- l'axe des x de Luanti va vers la droite quand on regarde vers +z : la droite est (sin, -cos)
	local u, v = (px / PW * 2 - 1) * zoom, (1 - py / PH * 2) * zoom * PH / PW + pitch
	local dx, dy, dz = ca + sa * u + 1e-7, v + 1e-7, sa - ca * u + 1e-7
	local len = sqrt(dx * dx + dy * dy + dz * dz)
	dx, dy, dz = dx / len, dy / len, dz / len
	local et, er, eg, eb, ek, ea
	if #meshes > 0 then et, er, eg, eb, ek, ea = hit_mesh(cx, cy, cz, dx, dy, dz, 200) end
	local node, t, r, gb, vr, vg, vb, clear = trace(cx, cy, cz, dx, dy, dz, ea == 1 and et or nil)
	local g, b
	if node then g, b = gb[1], gb[2] elseif fog then r, g, b = fog[1], fog[2], fog[3] else r, g, b = 0, 0, 0 end
	if et and (not node or et < t) then
		t, node = et, true
		r, g, b = r + (er * ek - r) * ea, g + (eg * ek - g) * ea, b + (eb * ek - b) * ea
	end
	if fog and node then
		local k = fog_at(t)
		r, g, b = r + (fog[1] - r) * k, g + (fog[2] - g) * k, b + (fog[3] - b) * k
	end
	r, g, b = r * clear + vr, g * clear + vg, b * clear + vb
	return r, g, b
end
for py = 0, PH - 1 do
	local row = {}
	for px = 0, PW - 1 do
		local r, g, b = 0, 0, 0
		for i = 0, SS - 1 do for j = 0, SS - 1 do
			local r1, g1, b1 = shade(px + (i + 0.5) / SS, py + (j + 0.5) / SS)
			r, g, b = r + r1, g + g1, b + b1
		end end
		local function c(v) return floor(min(255, 255 * (max(v, 0) / SS / SS / 255) ^ 0.8)) end
		row[#row + 1] = string.char(c(r), c(g), c(b))
	end
	out[#out + 1] = table.concat(row)
end
local o = assert(io.open(arg[4], "wb"))
o:write(table.concat(out))
o:close()
