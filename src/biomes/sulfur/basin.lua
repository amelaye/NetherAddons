-- Remplir un creux de gaz. Même calcul à la génération (dans le tableau du chunk) et en jeu (recharge de l'évent).
--
-- basin(x, y, z, look) : (x, y, z) est le bloc du fond, `look(x, y, z)` dit si un bloc est libre et donne ce qu'il faut
-- retenir de lui. Renvoie la liste des blocs à remplir, ou nil si le creux est trop ouvert ou trop petit.
local REACH, RISE, MIN, MAX = 6, 3, 14, 260

return function(x, y, z, look)
	local cells, count = {}, 0
	for rise = 1, RISE do
		-- une couche entière, ou rien : dès que la nappe s'échappe du rayon, on s'arrête à la couche d'en dessous
		local layer, seen, queue = {}, {}, { x, z }
		local head, spilled = 1, false
		seen[0] = true
		while head < #queue do
			local px, pz = queue[head], queue[head + 1]
			head = head + 2
			local free, keep = look(px, y + rise, pz)
			if free then
				layer[#layer + 1] = keep
				if (px - x) ^ 2 + (pz - z) ^ 2 > REACH * REACH then spilled = true break end
				for i = 1, 4 do
					local nx, nz = px + (i == 1 and 1 or i == 2 and -1 or 0), pz + (i == 3 and 1 or i == 4 and -1 or 0)
					local key = (nx - x) * 64 + nz - z
					if not seen[key] then
						seen[key] = true
						queue[#queue + 1], queue[#queue + 2] = nx, nz
					end
				end
			end
		end
		if spilled or #layer == 0 or count + #layer > MAX then break end
		for i = 1, #layer do cells[count + i] = layer[i] end
		count = count + #layer
	end
	return count >= MIN and cells or nil
end
