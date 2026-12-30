-- Entretien d'un lieu : appelé une fois par seconde tant qu'un joueur est près de lui. Sert à tout ce qui bouge et
-- n'est pas sauvegardé (aiguilles, jardinier, manège) : `ensure` remet ce qui manque.
return function(kit)
	local watched, seen = {}, {}
	-- fn(site, pieces, tour) ; reach : distance au centre du lieu
	function kit.upkeep(kind, reach, fn) watched[kind] = { reach = reach, fn = fn } end

	-- L'objet `key` du lieu, ou un neuf. at : position du monde ; setup(objet) à sa création
	function kit.ensure(pieces, key, name, at, setup)
		local obj = pieces[key]
		if obj and obj:get_pos() then return obj, false end
		if not core.get_node_or_nil(at) then return nil end
		obj = core.add_entity(at, name)
		pieces[key] = obj
		if obj and setup then setup(obj) end
		return obj, obj ~= nil
	end
	-- Lacet du monde qui regarde de (x, z) vers (fx, fz), en coordonnées du lieu
	function kit.yaw_toward(site, fx, fz)
		local a, b = kit.world(site, 0, 0, 0), kit.world(site, fx, 0, fz)
		return math.atan2(-(b.x - a.x), b.z - a.z)
	end

	function kit.start_upkeep(players)
		local time, turn = 0, 0
		players.register_watcher(function(_, state)
			if state.count % 4 ~= 0 then return end
			local far = vector.new(80, 60, 80)
			-- la liste des lieux voisins ne change pas vite : une lecture toutes les cinq secondes
			if not state.places and not kit.structures.is_ready(state.pos, far.x) then return end
			if state.count % 20 == 0 or not state.places then
				state.places = {}
				for _, s in ipairs(kit.structures.list(vector.subtract(state.pos, far), vector.add(state.pos, far))) do
					if watched[s.kind] then table.insert(state.places, s) end
				end
			end
			for _, s in ipairs(state.places) do
				if (s.x - state.pos.x) ^ 2 + (s.z - state.pos.z) ^ 2 + (s.y + 8 - state.pos.y) ^ 2
					< watched[s.kind].reach ^ 2 then
					seen[s.key] = seen[s.key] or { site = s, pieces = {} }
					seen[s.key].last = core.get_gametime()
				end
			end
		end)
		core.register_globalstep(function(dtime)
			time = time + dtime
			if time < 1 then return end
			time, turn = 0, turn + 1
			for key, s in pairs(seen) do
				if core.get_gametime() - s.last > 4 then seen[key] = nil
				elseif core.get_node_or_nil(kit.world(s.site, 0, 1, 0)) then
					watched[s.site.kind].fn(s.site, s.pieces, turn)
				end
			end
		end)
	end
	function kit.pieces_of(site) return seen[site.key] and seen[site.key].pieces or {} end
end
