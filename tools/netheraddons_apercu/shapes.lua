-- Forme d'un bloc pour l'aperçu, orientation comprise : { name, tiles, glow, kind, boxes, faces, liquid }
local LIQUID = { liquid = true, flowingliquid = true }
local GLASS = { glasslike = true, glasslike_framed = true, glasslike_framed_optional = true, allfaces = true,
	allfaces_optional = true }
local AXES = { { 0, 1, 0 }, { 0, -1, 0 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }
-- facedir : direction du haut du bloc, par groupe de quatre
local UPS = { [0] = { 0, 1, 0 }, { 0, 0, 1 }, { 0, 0, -1 }, { 1, 0, 0 }, { -1, 0, 0 }, { 0, -1, 0 } }

return function(name, param2)
	local def = core.registered_nodes[name] or {}
	local draw, out = def.drawtype or "normal", { name = name, tiles = {}, glow = def.light_source }
	for i, t in ipairs(def.tiles or {}) do out.tiles[i] = type(t) == "table" and t.name or t end
	out.liquid = LIQUID[draw]
	if out.glow == 0 then out.glow = nil end
	if draw == "airlike" or name == "ignore" or #out.tiles == 0 then out.kind = "air" return out end
	if draw == "plantlike" or draw == "firelike" then out.kind = "plant" return out end
	if def.use_texture_alpha == "blend" and not out.liquid then out.kind = "blend" return out end
	local boxes = draw == "nodebox" and def.node_box and def.node_box.type == "fixed" and def.node_box.fixed
	if boxes and type(boxes[1]) == "number" then boxes = { boxes } end
	if draw == "mesh" then
		boxes = { { -0.06, -0.5, -0.06, 0.06, 0.1, 0.06 } }
		local wall = def.paramtype2 == "wallmounted" and core.wallmounted_to_dir(param2)
		if wall and wall.y == 0 then
			boxes = { { -0.06 + wall.x * 0.4, -0.4, -0.06 + wall.z * 0.4, 0.06 + wall.x * 0.4, 0.2, 0.06 + wall.z * 0.4 } }
		end
	elseif def.paramtype2 == "facedir" and param2 > 0 and param2 < 24 then
		local back, u = core.facedir_to_dir(param2), UPS[math.floor(param2 / 4)]
		local up = vector.new(u[1], u[2], u[3])
		local right = vector.cross(up, back)
		local function turn(x, y, z)
			return right.x * x + up.x * y + back.x * z, right.y * x + up.y * y + back.y * z,
				right.z * x + up.z * y + back.z * z
		end
		if boxes then
			local turned = {}
			for i, b in ipairs(boxes) do
				local x0, y0, z0 = turn(b[1], b[2], b[3])
				local x1, y1, z1 = turn(b[4], b[5], b[6])
				turned[i] = { math.min(x0, x1), math.min(y0, y1), math.min(z0, z1), math.max(x0, x1), math.max(y0, y1),
					math.max(z0, z1) }
			end
			boxes = turned
		end
		out.faces = {}
		for i, a in ipairs(AXES) do
			local x, y, z = turn(a[1], a[2], a[3])
			for j, b in ipairs(AXES) do
				if x * b[1] + y * b[2] + z * b[3] > 0.9 then out.faces[j] = i end
			end
		end
	end
	if boxes then out.kind, out.boxes = "boxes", boxes return out end
	if GLASS[draw] then out.kind, out.boxes = "boxes", { { -0.5, -0.5, -0.5, 0.5, 0.5, 0.5 } } return out end
	out.kind = "cube"
	return out
end
