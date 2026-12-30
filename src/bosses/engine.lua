-- Moteur de boss, commun aux six grands sites.
--
-- L'état vit dans le mod storage, attaché au LIEU, jamais à la créature : mobs_redo peut supprimer celle-ci à tout
-- moment (zone déchargée, trop de créatures). Seule sa mort (on_die) est une victoire ; toute autre disparition la
-- rendort.
--   veille -> combat -> vaincu -> (renaissance) -> veille
--
-- Un boss se déclare en table (src/bosses/lady_vitriol.lua) :
--   kind, title, entity, hp            lieu, nom affiché, créature, PV pour un joueur
--   in_arena(site, pos)                vrai dans l'arène ; bed(site) où elle dort ; chest(site) où vient le coffre
--   phases = { { from = 1, enter = fn, attacks = { nom, ... } }, ... }   de la plus haute part de PV à la plus basse
--   attacks = { nom = { windup, tell(fight, boss), warn(fight, boss, dt) pendant l'annonce, act(fight, boss),
--                       tick(fight, boss, dt), last, rest } }
--   phase.peace : plus d'attaque ; attack.pick(fight) : quelle créature la porte
--   boss.limb : un membre, hors barre de vie
--   trophy : un objet, ou { fin = objet } quand M.win est appelée avec le nom d'une autre fin que « defeated »
--   on_wake, on_tick, on_reset, on_victory, on_rebirth, on_death (renvoie vrai si le combat continue), loot, trophy

local STEP = 0.25
local EMPTY = 30 -- secondes d'arène vide avant qu'elle ne se rendorme
local MAX_PLAYERS = 4
local MIN_WINDUP = 0.8
local NEAR, FAR = 60, 64 -- on montre le boss endormi ; on n'agit jamais sur un lieu si un joueur est plus près que FAR

return function(S, storage, structures, players, config)
	local M = { fights = {}, defs = {}, now = os.time }
	local states = {} -- [clé du lieu] = { status, count, reborn, x, y, z, kind, dirty, met = { [joueur] = numéro } }

	local function save(key) storage:set_string("boss:" .. key, core.serialize(states[key])) end
	function M.state(site)
		local s = states[site.key]
		if not s then
			s = core.deserialize(storage:get_string("boss:" .. site.key), true)
				or { status = "sleep", count = 0, x = site.x, y = site.y, z = site.z, kind = site.kind, met = {} }
			-- le serveur s'est arrêté en plein combat : rien n'est gagné, l'arène est à remettre en ordre
			if s.status == "fight" then s.status, s.dirty = "sleep", true end
			states[site.key] = s
		end
		return s
	end

	function M.register(def)
		M.defs[def.kind] = def
		for name, a in pairs(def.attacks) do assert(a.windup >= MIN_WINDUP, name .. " : annonce trop courte") end
	end

	function M.site_at(pos)
		local site = structures.big_near(pos, NEAR + 20)
		return site and M.defs[site.kind] and site or nil
	end

	-- Barre de vie -------------------------------------------------------------------------------------------------
	local bars = {}
	local function hide_bar(name)
		local bar, player = bars[name], core.get_player_by_name(name)
		if bar and player then for _, id in pairs(bar.ids) do player:hud_remove(id) end end
		bars[name] = nil
	end
	local WIDTH = 256
	local function show_bar(player, def, share)
		local name = player:get_player_name()
		local bar = bars[name]
		if not bar then
			local top = { x = 0.5, y = 0.06 }
			bar = { ids = {
				back = player:hud_add({ type = "image", position = top, text = "netheraddons_bar_back.png",
					scale = { x = (WIDTH + 8) / 16, y = 1 }, alignment = { x = 0, y = 0 } }),
				fill = player:hud_add({ type = "image", position = top, text = "netheraddons_bar_fill.png",
					scale = { x = WIDTH / 16, y = 0.5 }, alignment = { x = 1, y = 0 }, offset = { x = -WIDTH / 2, y = 0 },
						z_index = 1 }),
				title = player:hud_add({ type = "text", position = top, text = def.title, number = 0xFFF2D0,
					alignment = { x = 0, y = 0 }, offset = { x = 0, y = -20 } }),
			} }
			bars[name] = bar
		end
		local step = math.ceil(share * 128)
		if bar.step ~= step then
			bar.step = step
			player:hud_change(bar.ids.fill, "scale", { x = math.max(0.02, share) * WIDTH / 16, y = 0.5 })
		end
	end
	core.register_on_leaveplayer(function(player) bars[player:get_player_name()] = nil end)
	M.bars = bars

	-- Combat -------------------------------------------------------------------------------------------------------
	function M.scale(count) return 1 + 0.5 * (math.min(math.max(count, 1), MAX_PLAYERS) - 1) end

	function M.alive(player) return player:get_hp() > 0 end

	-- Joueurs vivants dans l'arène
	function M.fighters(fight)
		local list = {}
		for _, player in ipairs(core.get_connected_players()) do
			if M.alive(player) and fight.def.in_arena(fight.site, player:get_pos()) then list[#list + 1] = player end
		end
		return list
	end

	-- Dégâts à un joueur : jamais plus de `cap`, jamais mortels depuis la pleine santé
	function M.hurt(boss, player, damage)
		if not M.alive(player) then return end
		damage = math.min(damage, 12)
		if boss then
			player:punch(boss.object, 1, { full_punch_interval = 1, damage_groups = { fleshy = damage } }, nil)
		else -- éclaboussure : personne ne frappe, l'armure n'y peut rien
			player:set_hp(math.max(0, player:get_hp() - damage), { type = "set_hp", from = "mod", netheraddons = "boss" })
		end
	end

	-- Une ou plusieurs créatures portent la vie du boss (fight.parts)
	function M.add_part(fight, pos, entity, health, size, limb)
		local obj = core.add_entity(pos, entity)
		local boss = obj and obj:get_luaentity()
		if not boss then return nil end
		boss.health, boss.hp_full, boss.fight_key, boss.awake, boss.limb = health, health, fight.site.key, true, limb
		obj:set_properties({ hp_max = 65535, static_save = false })
		boss.prop = obj:get_properties()
		if size then fight.def.resize(boss, size) end
		fight.parts[#fight.parts + 1] = boss
		return boss
	end
	local function is_there(boss) return boss.object and boss.object:get_pos() ~= nil and boss.health > 0 end
	function M.health(fight)
		local sum = 0
		for _, boss in ipairs(fight.parts) do if is_there(boss) and not boss.limb then sum = sum + boss.health end end
		return sum
	end

	local function remove_parts(fight)
		for _, boss in ipairs(fight.parts) do if boss.object and boss.object:get_pos() then mobs:remove(boss, true) end end
		fight.parts = {}
	end

	local sleepers = {}
	local function clear_sleeper(key)
		local boss = sleepers[key]
		if boss and boss.object and boss.object:get_pos() then mobs:remove(boss, true) end
		sleepers[key] = nil
	end

	function M.wake(site)
		local state, def = M.state(site), M.defs[site.kind]
		if state.status ~= "sleep" or M.fights[site.key] or state.dirty then return false end
		clear_sleeper(site.key)
		local fight = { site = site, def = def, parts = {}, players = {}, joined = 0, empty = 0, phase = 0, clock = 0,
			rest = 2.5 }
		local count = #M.fighters(fight)
		fight.full = def.hp * config.boss_hp * M.scale(count)
		if not M.add_part(fight, def.bed(site), def.entity, fight.full) then return false end
		fight.joined = math.min(MAX_PLAYERS, math.max(1, count))
		M.fights[site.key] = fight
		state.status = "fight"
		save(site.key)
		if def.on_wake then def.on_wake(fight, fight.parts[1]) end
		return fight
	end

	local function finish(fight)
		for name in pairs(fight.players) do hide_bar(name) end
		remove_parts(fight)
		M.fights[fight.site.key] = nil
	end

	-- Arène vide, créature envolée, redémarrage : le combat repart de zéro
	function M.reset(site)
		local fight, state = M.fights[site.key], M.state(site)
		if fight then finish(fight) end
		if state.status == "fight" then state.status = "sleep" end
		state.dirty = true
		save(site.key)
	end

	-- ending : nil pour une victoire ordinaire, ou le nom d'une autre issue
	local function victory(fight, pos, ending)
		local site, def, state = fight.site, fight.def, M.state(fight.site)
		state.status, state.count = "defeated", state.count + 1
		state.reborn = M.now() + config.boss_rebirth_days * 86400
		state.winners, state.ending = {}, ending
		for name in pairs(fight.players) do state.winners[name] = true end
		finish(fight)
		save(site.key)
		core.set_node(def.chest(site), { name = "netheraddons:boss_chest" })
		if def.on_victory then def.on_victory(site, pos, ending) end
		if netheraddons.on_discovery then netheraddons.on_discovery("boss_" .. site.kind .. (ending and "_" .. ending or ""),
			pos) end
	end

	-- Appelé par la créature. Vrai si c'est bien la fin de cette créature-là.
	function M.part_died(boss, pos)
		local fight = M.fights[boss.fight_key or ""]
		if not fight then return end
		for i, other in ipairs(fight.parts) do if other == boss then table.remove(fight.parts, i) break end end
		if fight.def.on_death and fight.def.on_death(fight, boss, pos) then return end
		for _, other in ipairs(fight.parts) do if not other.limb then return end end
		victory(fight, pos)
	end
	M.win = victory

	local function next_attack(fight)
		local list = fight.def.phases[fight.phase].attacks
		local name = list[math.random(#list)]
		if name == fight.last_attack and #list > 1 then name = list[math.random(#list)] end
		fight.last_attack = name
		return name
	end

	-- Une seule attaque à la fois par combat, portée par une des créatures
	-- Interrompt l'attaque en cours
	function M.interrupt(fight, rest) fight.attack, fight.rest = nil, rest or 1 end

	local function run_attack(fight, dt)
		local current = fight.attack
		if not current then
			fight.rest = fight.rest - dt
			if fight.rest > 0 or #fight.parts == 0 or fight.def.phases[fight.phase].peace then return end
			local name = fight.forced or next_attack(fight)
			local pick = fight.def.attacks[name].pick
			local boss = pick and pick(fight) or fight.parts[math.random(#fight.parts)]
			fight.forced = nil
			current = { name = name, def = fight.def.attacks[name], boss = boss, time = 0 }
			fight.attack = current
			current.began = core.get_us_time()
			current.def.tell(fight, boss, current)
			return
		end
		if not is_there(current.boss) then fight.attack, fight.rest = nil, 1 return end
		current.time = current.time + dt
		if not current.acting then
			if current.time >= current.def.windup then
				current.acting, current.time = true, 0
				fight.last_warning = (core.get_us_time() - current.began) / 1000000 -- secondes d'annonce, pour les tests
				current.def.act(fight, current.boss, current)
			elseif current.def.warn then
				current.def.warn(fight, current.boss, dt, current)
			end
			return
		end
		local last = current.def.last or 0
		if current.time < last and not current.over then
			if current.def.tick then current.def.tick(fight, current.boss, dt, current) end
			return
		end
		if current.def.done then current.def.done(fight, current.boss, current) end
		fight.attack, fight.rest = nil, (current.def.rest or 2) * (fight.def.phases[fight.phase].haste or 1)
		if fight.stunned then fight.rest = math.max(fight.rest, fight.stunned) end
	end

	local function step_fight(fight, dt)
		local here = M.fighters(fight)
		if #here == 0 then
			fight.empty = fight.empty + dt
			if fight.empty >= EMPTY then return M.reset(fight.site) end
		else
			fight.empty = 0
		end
		-- zone déchargée ou créature supprimée par le jeu : ce n'est pas une victoire
		for _, boss in ipairs(fight.parts) do
			if not (boss.object and boss.object:get_pos()) then return M.reset(fight.site) end
		end
		-- renforts : la vie monte en proportion, sans soigner
		local before = math.max(fight.joined, 1)
		if #here > before and before < MAX_PLAYERS then
			local ratio = M.scale(#here) / M.scale(before)
			fight.joined, fight.full = math.min(#here, MAX_PLAYERS), fight.full * ratio
			for _, boss in ipairs(fight.parts) do boss.health, boss.hp_full = boss.health * ratio, boss.hp_full * ratio end
		end
		local share, inside = M.health(fight) / fight.full, {}
		for _, player in ipairs(here) do
			local name = player:get_player_name()
			inside[name], fight.players[name] = true, true
			show_bar(player, fight.def, share)
		end
		for name in pairs(fight.players) do if not inside[name] then hide_bar(name) end end
		local phases = fight.def.phases
		while phases[fight.phase + 1] and share <= phases[fight.phase + 1].from do
			fight.phase = fight.phase + 1
			if phases[fight.phase].enter then phases[fight.phase].enter(fight) end
		end
		fight.clock = fight.clock + dt
		if fight.def.on_tick then fight.def.on_tick(fight, dt, here) end
		if #here > 0 and M.fights[fight.site.key] then run_attack(fight, dt) end
	end

	-- Entretien des lieux ------------------------------------------------------------------------------------------
	-- Remet le lieu en ordre, puis laisse revenir le boss endormi. `dirty` et `rebuild` sont dans l'état sauvegardé : un
	-- arrêt du serveur au milieu des travaux les fait simplement reprendre au prochain passage.
	--   dirty seul        combat interrompu : on nettoie l'arène
	--   dirty et rebuild  renaissance : tout ce que la victoire avait changé revient
	local busy = {}
	function M.clean(site, done)
		local state, def = M.state(site), M.defs[site.kind]
		if busy[site.key] then return end
		busy[site.key] = true
		structures.with_site(site, function()
			local chest = def.chest(site)
			if state.rebuild and core.get_node(chest).name == "netheraddons:boss_chest" then core.remove_node(chest) end
			local work = state.rebuild and def.on_rebirth or def.on_reset
			work(site, function()
				busy[site.key], state.dirty, state.rebuild = nil, nil, nil
				save(site.key)
				if done then done() end
			end)
		end)
	end

	function M.rebirth(site, done)
		local state = M.state(site)
		if M.fights[site.key] then finish(M.fights[site.key]) end
		clear_sleeper(site.key)
		state.status, state.reborn, state.winners, state.dirty, state.rebuild = "sleep", nil, nil, true, true
		save(site.key)
		M.clean(site, done)
	end

	local function is_alone(site)
		for _, player in ipairs(core.get_connected_players()) do
			if vector.distance(player:get_pos(), vector.new(site.x, site.y + 20, site.z)) < FAR then return false end
		end
		return true
	end

	-- Le boss endormi, visible derrière le verre
	local function show_sleeper(site)
		local state = M.state(site)
		if state.status ~= "sleep" or state.dirty or M.fights[site.key] then return end
		local boss = sleepers[site.key]
		if boss and boss.object and boss.object:get_pos() then return end
		local def = M.defs[site.kind]
		local pos = def.bed(site)
		if not core.get_node_or_nil(pos) then return end
		local obj = core.add_entity(pos, def.entity)
		local entity = obj and obj:get_luaentity()
		if entity then
			entity.asleep = true
			obj:set_properties({ static_save = false })
			sleepers[site.key] = entity
			if def.on_sleep then def.on_sleep(entity) end
		end
	end

	local time, slow = 0, 0
	core.register_globalstep(function(dtime)
		time = time + dtime
		if time < STEP then return end
		local dt = time
		time, slow = 0, slow + dt
		for _, fight in pairs(M.fights) do step_fight(fight, dt) end
		if slow < 2 then return end
		slow = 0
		for _, player in ipairs(core.get_connected_players()) do
			local pos = player:get_pos()
			local site = pos.y < nether.DEPTH_CEILING and pos.y > nether.DEPTH_FLOOR and structures.is_ready(pos)
				and M.site_at(pos)
			if site then
				if M.state(site).dirty and not M.fights[site.key] then M.clean(site) else show_sleeper(site) end
			end
		end
		for key, state in pairs(states) do
			if state.status == "defeated" and M.now() >= (state.reborn or 0) then
				local site = structures.site_at(vector.new(state.x, state.y, state.z), state.kind)
				if site and site.key == key and is_alone(site) then M.rebirth(site) end
			end
		end
	end)
	-- Les lieux vaincus avant ce démarrage : à surveiller aussi
	for key in pairs(storage:to_table().fields) do
		local name = key:match("^boss:(.+)$")
		if name then
			local s = core.deserialize(storage:get_string(key), true)
			if s then
				if s.status == "fight" then s.status, s.dirty = "sleep", true end
				states[name] = s
			end
		end
	end

	-- Arène protégée jusqu'à la victoire. L'ancienne fonction (areas, protector) garde toujours son mot à dire.
	-- Très souvent appelée (chaque bloc cassé, par tous les mods) : le lieu est retenu par case de seize blocs.
	local is_protected, near, near_count = core.is_protected, {}, 0
	local function arena_site(pos)
		local key = core.hash_node_position({ x = math.floor(pos.x / 16), y = math.floor(pos.y / 16),
			z = math.floor(pos.z / 16) })
		local site = near[key]
		if site == nil then
			if near_count > 4000 then near, near_count = {}, 0 end
			site = M.site_at({ x = math.floor(pos.x / 16) * 16 + 8, y = math.floor(pos.y / 16) * 16 + 8,
				z = math.floor(pos.z / 16) * 16 + 8 }) or false
			near[key], near_count = site, near_count + 1
		end
		return site
	end
	function core.is_protected(pos, name)
		if pos.y < nether.DEPTH_CEILING and pos.y > nether.DEPTH_FLOOR then
			local site = arena_site(pos)
			if site and M.defs[site.kind].in_arena(site, pos, true) and M.state(site).status ~= "defeated"
				and not core.check_player_privs(name or "", "protection_bypass") then
				return true
			end
		end
		return is_protected(pos, name)
	end

	-- Coffre : chacun le sien, une fois par renaissance ---------------------------------------------------------------
	local function chest_id(name) return "netheraddons:boss_" .. name end
	local function fill(site, name)
		local def, state = M.defs[site.kind], M.state(site)
		local items, random = {}, PcgRandom(site.seed + state.count * 977 + #name * 31 + name:byte(1) * 7)
		for _, loot in ipairs(def.loot) do
			if core.registered_items[loot[1]] and random:next(1, 1000) <= (loot[4] or 1) * 1000 then
				items[#items + 1] = loot[1] .. " " .. random:next(loot[2], loot[3])
			end
		end
		-- trophée : certain à la première victoire sur ce boss, puis une chance sur cinq
		local trophy = type(def.trophy) == "table" and def.trophy[state.ending or "defeated"] or def.trophy
		local won = "trophy:" .. def.kind .. (state.ending and "_" .. state.ending or "") .. ":" .. name
		if storage:get_string(won) == "" or random:next(1, 5) == 1 then table.insert(items, 1, trophy) end
		storage:set_string(won, "1")
		return items
	end
	function M.open_chest(site, player)
		local state, name = M.state(site), player:get_player_name()
		if not (state.winners or {})[name] then
			core.chat_send_player(name, S("Ce coffre ne reconnaît que ceux qui ont combattu."))
			return nil
		end
		local key = "loot:" .. site.key .. ":" .. state.count .. ":" .. name
		local items = core.deserialize(storage:get_string(key), true)
		if not items then
			items = fill(site, name)
			storage:set_string(key, core.serialize(items))
		end
		local inv = core.create_detached_inventory(chest_id(name), {
			allow_put = function() return 0 end, allow_move = function() return 0 end,
			allow_take = function(_, _, _, stack, taker) return taker:get_player_name() == name and stack:get_count() or 0 end,
			on_take = function(self)
				local left = {}
				for _, stack in ipairs(self:get_list("main")) do left[#left + 1] = stack:to_string() end
				storage:set_string(key, core.serialize(left))
			end,
		}, name)
		inv:set_size("main", 16)
		for i, item in ipairs(items) do inv:set_stack("main", i, ItemStack(item)) end
		core.show_formspec(name, "netheraddons:boss_chest", "size[8,7]label[0,0;"
			.. core.formspec_escape(M.defs[site.kind].title)
			.. "]list[detached:" .. core.formspec_escape(chest_id(name)) .. ";main;0,0.6;8,2;]list[current_player;main;0,3;8,4;]"
			.. "listring[]")
		return inv
	end
	core.register_node("netheraddons:boss_chest", { description = S("Coffre du vainqueur"), paramtype = "light",
		light_source = 10,
		tiles = { { name = "netheraddons_boss_chest_top.png" }, { name = "netheraddons_boss_chest_top.png" },
			{ name = "netheraddons_boss_chest.png" } },
		groups = { unbreakable = 1, not_in_creative_inventory = 1 }, diggable = false, drop = "", is_ground_content = false,
		on_blast = function() end,
		on_rightclick = function(pos, _, player)
			local site = M.site_at(pos)
			if site then M.open_chest(site, player) end
		end })

	return M
end
