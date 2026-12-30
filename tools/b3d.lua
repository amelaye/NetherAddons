-- Lit un modèle .b3d à une image donnée : liste de triangles { {x, y, z, u, v} x 3, brush }. Pour les aperçus.
local ffi = require("ffi")
local M = {}

local function rotate(q, x, y, z)
	-- le moteur applique le conjugué du quaternion écrit dans le fichier
	local w, a, b, c = q[1], -q[2], -q[3], -q[4]
	local tx, ty, tz = b * z - c * y + w * x, c * x - a * z + w * y, a * y - b * x + w * z
	return x + 2 * (b * tz - c * ty), y + 2 * (c * tx - a * tz), z + 2 * (a * ty - b * tx)
end

function M.load(path, frame)
	local f = assert(io.open(path, "rb"), "modèle absent : " .. path)
	local d = f:read("*a")
	f:close()
	local function int(p) return ffi.cast("const int32_t*", ffi.cast("const char*", d) + p - 1)[0] end
	local function num(p) return ffi.cast("const float*", ffi.cast("const char*", d) + p - 1)[0] end
	local verts, tris, bones = {}, {}, {}

	local function read(p, last, bone)
		while p < last do
			local tag, size = d:sub(p, p + 3), int(p + 4)
			local q, e = p + 8, p + 8 + size
			if tag == "NODE" then
				local z = d:find("\0", q, true) + 1
				local b = { parent = bone, pos = { num(z), num(z + 4), num(z + 8) },
					rot = { num(z + 24), num(z + 28), num(z + 32), num(z + 36) }, weights = {}, keys = {} }
				b.bind = { pos = b.pos, rot = b.rot }
				bones[#bones + 1] = b
				read(z + 40, e, b)
			elseif tag == "BB3D" or tag == "MESH" then read(q + 4, e, bone)
			elseif tag == "VRTS" then
				local flags, sets, dims = int(q), int(q + 4), int(q + 8)
				local n = 3 + (flags % 2 == 1 and 3 or 0) + (flags >= 2 and 4 or 0)
				for i = q + 12, e - 1, 4 * (n + sets * dims) do
					verts[#verts + 1] = { num(i), num(i + 4), num(i + 8), num(i + 4 * n), num(i + 4 * n + 4) }
				end
			elseif tag == "TRIS" then
				for i = q + 4, e - 1, 12 do tris[#tris + 1] = { int(i) + 1, int(i + 4) + 1, int(i + 8) + 1, int(q) + 1 } end
			elseif tag == "BONE" then
				for i = q, e - 1, 8 do bone.weights[int(i) + 1] = num(i + 4) end
			elseif tag == "KEYS" then
				local flags = int(q)
				local i = q + 4
				while i < e do
					local k, at = int(i), i + 4
					if k <= frame then
						if flags % 2 == 1 then bone.pos = { num(at), num(at + 4), num(at + 8) } end
						if flags % 2 == 1 then at = at + 12 end
						if math.floor(flags / 2) % 2 == 1 then bone.scale = { num(at), num(at + 4), num(at + 8) } at = at + 12 end
						if flags >= 4 then bone.rot = { num(at), num(at + 4), num(at + 8), num(at + 12) } end
					end
					i = i + 4 + 4 * ((flags % 2 == 1 and 3 or 0) + (math.floor(flags / 2) % 2 == 1 and 3 or 0)
						+ (flags >= 4 and 4 or 0))
				end
			end
			p = e
		end
	end
	read(1, #d, nil)

	-- sommet : repère du modèle -> repère de l'os au repos -> pose de l'image
	local function inverse(b, x, y, z)
		if b.parent then x, y, z = inverse(b.parent, x, y, z) end
		local r = b.bind.rot
		return rotate({ r[1], -r[2], -r[3], -r[4] }, x - b.bind.pos[1], y - b.bind.pos[2], z - b.bind.pos[3])
	end
	local function forward(b, x, y, z)
		local s = b.scale
		if s then x, y, z = x * s[1], y * s[2], z * s[3] end
		x, y, z = rotate(b.rot, x, y, z)
		x, y, z = x + b.pos[1], y + b.pos[2], z + b.pos[3]
		if b.parent then return forward(b.parent, x, y, z) end
		return x, y, z
	end
	for _, b in ipairs(bones) do
		for i, weight in pairs(b.weights) do
			if weight > 0.5 then
				local v = verts[i]
				local x, y, z = forward(b, inverse(b, v[1], v[2], v[3]))
				v.posed = { x, y, z, v[4], v[5] }
			end
		end
	end
	local out = {}
	for i, t in ipairs(tris) do
		local function v(k) return verts[t[k]].posed or verts[t[k]] end
		out[i] = { v(1), v(2), v(3), brush = t[4] }
	end
	return out
end

return M
