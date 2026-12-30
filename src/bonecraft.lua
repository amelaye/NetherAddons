-- Formes d'os, dessinées dans un plan (src/structures/plan.lua). Partagées par le relief du cimetière, ses petites
-- structures et la Nef des Côtes. Coordonnées locales du plan.
local floor, ceil, abs, min, max, sqrt = math.floor, math.ceil, math.abs, math.min, math.max, math.sqrt
local M = {}

-- Os long le long d'une suite de points { x, y, z } ; rayon r0 au départ, r1 à l'arrivée. La moelle est au cœur.
-- opts : bone, marrow (matières), hollow (vrai : ne remplace pas ce qui est déjà dessiné), tag
function M.limb(p, points, r0, r1, opts)
	opts = opts or {}
	local bone, marrow = opts.bone or "petrified_bone", opts.marrow or "marrow_glow"
	local lengths, total = {}, 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		lengths[i] = sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
		total = total + lengths[i]
	end
	local done = 0
	for i = 2, #points do
		local a, b, steps = points[i - 1], points[i], max(1, ceil(lengths[i] * 1.5))
		for k = 0, steps do
			local t = k / steps
			local x, y, z = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
			local r = r0 + (r1 - r0) * (done + lengths[i] * t) / total
			for cx = floor(x - r), ceil(x + r) do for cy = floor(y - r), ceil(y + r) do for cz = floor(z - r), ceil(z + r) do
				local d = (cx - x) ^ 2 + (cy - y) ^ 2 + (cz - z) ^ 2
				if d <= r * r + 0.3 then
					local core_part = r > 1.7 and d < (0.42 * r) ^ 2
					if core_part or p:get(cx, cy, cz) ~= marrow then p:set(cx, cy, cz, core_part and marrow or bone, 0, opts.tag) end
				end
			end end end
		end
		done = done + lengths[i]
	end
end

-- Côte : part de l'épine (x proche de 0), s'écarte, se referme. side = 1 ou -1 ; reach < 1 : brisée à cette part.
-- low : vrai si l'épine est au sol et les pointes en l'air ; sinon la côte descend de l'épine vers le sol.
function M.rib(p, side, z, half, height, reach, r, opts)
	local pts = {}
	for i = 0, 16 do
		local t = i / 16 * reach
		pts[#pts + 1] = { side * half * (0.12 + 0.88 * math.sin(math.pi * (0.06 + 0.72 * t))), height * t, z + 1.5 * t * t }
	end
	M.limb(p, pts, r, reach < 1 and r * 0.8 or r * 0.5, opts)
end

function M.blob(p, x, y, z, rx, ry, rz, name)
	for cx = floor(x - rx), ceil(x + rx) do for cy = floor(y - ry), ceil(y + ry) do for cz = floor(z - rz), ceil(z + rz) do
		if ((cx - x) / rx) ^ 2 + ((cy - y) / ry) ^ 2 + ((cz - z) / rz) ^ 2 <= 1 then p:set(cx, cy, cz, name) end
	end end end
end

-- Vertèbre : un corps, une épine, deux ailes. s : taille (1 = corps de trois blocs de rayon)
function M.vertebra(p, x, y, z, s)
	M.blob(p, x, y, z, 3 * s, 2.4 * s, 2.1 * s, "petrified_bone")
	M.blob(p, x, y, z, 1.2 * s, 1 * s, 2.3 * s, "marrow_glow")
	M.limb(p, { { x, y + 2 * s, z }, { x, y + 5.5 * s, z - 1.5 * s } }, 1.2 * s, 0.6 * s)
	for side = -1, 1, 2 do
		M.limb(p, { { x + side * 2.5 * s, y + 0.5 * s, z }, { x + side * 6 * s, y + 1.5 * s, z - s } }, 1.1 * s, 0.5 * s)
	end
end

-- Doigt : trois phalanges qui se replient. dir : angle au sol, curl : 0 tendu, 1 fermé
function M.finger(p, x, y, z, dir, length, curl, r, opts)
	local pitch, px, py, pz = 1.25, x, y, z
	local pts = { { px, py, pz } }
	for i = 1, 3 do
		local len = length * ({ 0.45, 0.32, 0.23 })[i]
		px, py = px + math.cos(dir) * math.cos(pitch) * len, py + math.sin(pitch) * len
		pz = pz + math.sin(dir) * math.cos(pitch) * len
		pts[#pts + 1] = { px, py, pz }
		-- la jointure, un peu plus épaisse
		if i < 3 then M.blob(p, px, py, pz, r * 1.25, r * 1.1, r * 1.25, "petrified_bone") end
		pitch = pitch - curl * 1.3
	end
	M.limb(p, pts, r, r * 0.6, opts)
	return px, py, pz
end

-- Crâne : R est la demi-largeur, il regarde vers +z, posé sur y0. Renvoie son centre. opts :
--   shell    épaisseur ; eyes : bloc des orbites (sinon vides)
--   brow     vrai : le tour des orbites est étiqueté « brow », pour l'illuminer plus tard
--   jaw      false : sans mâchoire ; crack : fracture à l'arrière
--   floor_y  niveau du sol intérieur ; turn : quarts de tour (0 : +z, 1 : +x, 2 : -z, 3 : -x)
--   floor    matière du sol intérieur ; tilt : la tête penche en avant (blocs de décalage par bloc de haut)
function M.skull(p, x, y0, z, R, opts)
	opts = opts or {}
	local shell, tilt, ground = opts.shell or max(1.2, R * 0.16), opts.tilt or 0, opts.floor_y or y0
	local ry, rz = R * 0.95, R * 1.15
	local cy = y0 + R * 0.95
	local eye_x, eye_y, eye_r = R * 0.42, cy - R * 0.08, R * 0.29
	for cx = floor(-R - 1), ceil(R + 1) do for yy = floor(y0), ceil(cy + ry + 1) do
		for cz = floor(-rz - 1), ceil(rz + 1) do
			local dy, dz = yy - cy, cz - tilt * (yy - cy)
			-- le crâne s'étrécit vers la mâchoire et la face est plus plate que la nuque
			local narrow = dy < 0 and 1 + 0.3 * (dy / ry) ^ 2 or 1
			local fz = dz > 0 and rz * (0.86 - 0.12 * (dy < 0 and -dy / ry or 0)) or rz
			local d = sqrt((cx * narrow / R) ^ 2 + (dy / ry) ^ 2 + (dz / fz) ^ 2)
			if d <= 1 then
				local inside = d < 1 - shell / R
				local face = dz > 0.25 * rz
				local eye = face and (abs(cx) - eye_x) ^ 2 + (yy - eye_y) ^ 2 < eye_r ^ 2
				local nose = face and yy < eye_y - eye_r * 0.7 and yy > eye_y - eye_r * 2.1
					and abs(cx) < (eye_y - eye_r * 0.4 - yy) * 0.42
				local mouth = face and opts.jaw ~= false and yy <= y0 + R * 0.34 and yy > y0 + R * 0.05 and abs(cx) < R * 0.5
				local tooth = mouth and not inside and floor(cx + 0.5) % max(2, floor(R / 4)) ~= 0 and (yy - y0) < R * 0.16
				local crack = opts.crack and dz < -0.55 * rz and yy < y0 + R * 0.75
					and abs(cx - 0.18 * (yy - y0)) < max(1.2, R * 0.16)
				local name = "petrified_bone"
				if inside then
					name = yy <= ground and (opts.floor or "bone_dust") or "air"
				elseif eye then
					name = opts.eyes and d > 1 - 0.5 * shell / R and opts.eyes or "air"
				elseif nose or crack or mouth and not tooth then
					name = yy <= ground and (opts.floor or "bone_dust") or "air"
				elseif p:dice(cx + 40, yy, cz) < 0.05 then
					name = "ossuary_rock"
				end
				local wx, wz = cx, cz
				if opts.turn == 1 then wx, wz = cz, -cx elseif opts.turn == 2 then wx, wz = -cx, -cz
				elseif opts.turn == 3 then wx, wz = -cz, cx end
				local brow = opts.brow and face and not eye and name ~= "air"
					and (abs(cx) - eye_x) ^ 2 + (yy - eye_y) ^ 2 < (eye_r + 1.3) ^ 2
				p:set(x + wx, yy, z + wz, name, 0, eye and "eye" or brow and "brow" or nil)
			end
		end
	end end
	return x, cy, z
end

-- Main ouverte, paume vers le ciel. Les bouts de doigts reviennent dans une liste { x, y, z }.
function M.hand(p, x, y, z, s, curl)
	M.blob(p, x, y, z, 5 * s, 1.8 * s, 4.5 * s, "petrified_bone")
	local tips = {}
	for i = 0, 3 do
		local dx = (i - 1.5) * 2.7 * s
		tips[#tips + 1] = { M.finger(p, x + dx, y, z + 3.6 * s, math.pi / 2 + (1.5 - i) * 0.13, (11 - abs(i - 1.2) * 1.3) * s,
			curl, 1.15 * s) }
	end
	tips[#tips + 1] = { M.finger(p, x + 4.6 * s, y, z - s, 0.35, 8 * s, curl * 0.8, 1.3 * s) }
	return tips
end

M.min, M.max = min, max
return M
