local T = ...

T.describe("moteur de boss", function()
	T.it("PV : plus 50 % par joueur, plafond à quatre", function()
		T.env()
		local scale = netheraddons.bosses.scale
		T.eq(scale(0), 1)
		T.eq(scale(1), 1)
		T.eq(scale(2), 1.5)
		T.eq(scale(4), 2.5)
		T.eq(scale(12), 2.5)
	end)
	T.it("chaque attaque est annoncée au moins 0,8 s, et chaque phase ne cite que des attaques connues", function()
		T.env()
		for kind, def in pairs(netheraddons.bosses.defs) do
			T.ok(netheraddons.structures.kinds[kind].big, kind)
			local last = 1.01
			for _, phase in ipairs(def.phases) do
				T.ok(phase.from < last, "phases dans le désordre")
				last = phase.from
				for _, name in ipairs(phase.attacks) do T.ok(def.attacks[name], name) end
			end
			for name, attack in pairs(def.attacks) do T.ok(attack.windup >= 0.8 and attack.tell and attack.act, name) end
		end
	end)
	T.it("un combat interrompu par un arrêt du serveur n'est ni gagné ni repris", function()
		local site = { key = "alembic:1,-6000,1", kind = "alembic", x = 1, y = -6000, z = 1 }
		local env = T.env({ storage = { ["boss:" .. site.key] = "status=fight" } })
		local state = netheraddons.bosses.state(site)
		T.eq(state.status, "sleep")
		T.eq(state.dirty, true)
		T.ok(env)
	end)
end)

T.describe("Alambic Noyé", function()
	T.it("les serpentins descendent, sans trou, d'une fiole à la suivante", function()
		T.env()
		local alembic = netheraddons.structures.kinds.alembic
		for i, tube in ipairs(alembic.TUBES) do
			local axis = alembic.axis(i)
			T.ok(axis[1][2] > axis[#axis][2], "le serpentin " .. i .. " monte")
			for k = 2, #axis do
				local a, b = axis[k - 1], axis[k]
				T.ok((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2 < 1.5, "trou dans le serpentin " .. i)
			end
			T.ok(#alembic.bore(i) > 60, tube.color)
		end
	end)
	T.it("l'arène contient la coursive et pas la Nef", function()
		local alembic, site = netheraddons.structures.kinds.alembic, { x = 0, y = 0, z = 0 }
		T.ok(alembic.in_arena(site, { x = 13, y = 8, z = 0 }))
		T.ok(alembic.in_arena(site, { x = 0, y = 3, z = 8 }))
		T.ok(not alembic.in_arena(site, { x = 0, y = 29, z = 0 }))
		T.ok(not alembic.in_arena(site, { x = 0, y = 3, z = 22 }))
	end)
end)
