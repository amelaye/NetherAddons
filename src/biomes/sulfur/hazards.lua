-- Ce que le marais fait aux joueurs : boue qui ralentit, nénuphars qui coulent, acide, gaz, eau des vasques.
local M = {}
local GAS = "netheraddons:sulfur_gas"
local ACID = { ["netheraddons:acid_source"] = true, ["netheraddons:acid_flowing"] = true }
local MUD_SPEED = 0.78
local LILY_HOLD, LILY_DOWN = 3, 6
local GAS_GRACE = 5 -- secondes avant que le gaz ne blesse
local FUSE = 1.5 -- une flamme à la main crépite avant d'embraser la nappe
local WAX_TIME = 60
local HEAL_EVERY = 4
local FLAMES = { ["fire:flint_and_steel"] = true }

return function(S, players, ambiance, gas)
	-- Nénuphars -----------------------------------------------------------------------------------------------------
	local LILY, SUNK = "netheraddons:sulfur_lily", "netheraddons:sulfur_lily_sunk"
	core.override_item(LILY, {
		on_timer = function(pos)
			core.swap_node(pos, { name = SUNK })
			core.sound_play("netheraddons_plop", { pos = pos, gain = 0.6, max_hear_distance = 12 }, true)
			core.get_node_timer(pos):start(LILY_DOWN)
		end,
	})
	core.override_item(SUNK, { on_timer = function(pos) core.swap_node(pos, { name = LILY }) end })

	local function step_on_lily(state)
		for _, pos in ipairs({ state.pos, vector.offset(state.pos, 0, -1, 0) }) do
			if core.get_node(pos).name == LILY then
				local timer = core.get_node_timer(pos)
				if not timer:is_started() then
					timer:start(LILY_HOLD)
					core.sound_play("default_water_footstep", { pos = pos, gain = 0.4, max_hear_distance = 8 }, true)
				end
				return
			end
		end
	end

	-- Cire antiacide ------------------------------------------------------------------------------------------------
	-- Portées aux pieds avec 3d_armor ; sans lui, il suffit de les avoir sur soi.
	local BOOTS = "netheraddons:boots_waxed"
	function M.has_boots(player)
		local armor_mod = core.global_exists("armor") and armor.get_weared_armor_elements
		if armor_mod then
			for _, name in pairs(armor:get_weared_armor_elements(player) or {}) do
				if name == BOOTS then return true end
			end
			return false
		end
		return player:get_inventory():contains_item("main", BOOTS)
	end

	-- La réserve se vide dans l'acide et revient, deux fois plus vite, au sec. Le mucus en donne trente secondes.
	local function wax_left(state) return (state.wax or WAX_TIME) + (state.mucus or 0) end
	function M.is_waxed(player)
		local state = players.state[player:get_player_name()]
		if not state then return false end
		if (state.mucus or 0) > 0 then return true end
		return state.boots and (state.wax or WAX_TIME) > 0
	end
	function M.add_mucus(player, seconds)
		local state = players.state[player:get_player_name()]
		if not state then return false end
		state.mucus = seconds
		return true
	end

	core.register_on_player_hpchange(function(player, change, reason)
		if change < 0 and reason.type == "node_damage" and ACID[reason.node or ""] and M.is_waxed(player) then return 0 end
		return change
	end, true)

	local function show_wax(player, state, text)
		if state.wax_text == text then return end
		state.wax_text = text
		if not text then
			if state.wax_hud then player:hud_remove(state.wax_hud) end
			state.wax_hud = nil
		elseif state.wax_hud then
			player:hud_change(state.wax_hud, "text", text)
		else
			state.wax_hud = player:hud_add({ type = "text", position = { x = 0.5, y = 0.8 }, text = text,
				number = 0xF6CC62, alignment = { x = 0, y = 0 } })
		end
	end

	local function step_acid(player, state, dtime)
		local inside = ACID[state.feet] or ACID[state.head]
		if state.count % 4 == 0 then state.boots = M.has_boots(player) end
		if inside and (state.boots or state.mucus) then
			if state.mucus then
				state.mucus = state.mucus > dtime and state.mucus - dtime or nil
			else
				state.wax = math.max(0, (state.wax or WAX_TIME) - dtime)
			end
			local left = wax_left({ wax = state.boots and state.wax or 0, mucus = state.mucus })
			show_wax(player, state, left > 0 and S("Cire : @1 s", math.ceil(left)) or S("La cire a fondu !"))
		else
			if state.wax and state.wax < WAX_TIME then state.wax = math.min(WAX_TIME, state.wax + 2 * dtime) end
			show_wax(player, state, nil)
		end
	end

	-- Gaz -----------------------------------------------------------------------------------------------------------
	local function sick(player, state, on)
		if on and not state.gas_hud then
			state.gas_hud = player:hud_add({ type = "image", position = { x = 0.5, y = 0.5 }, scale = { x = -100, y = -100 },
				text = "netheraddons_gas_overlay.png", z_index = -300 })
		elseif not on and state.gas_hud then
			player:hud_remove(state.gas_hud)
			state.gas_hud = nil
			if state.gas_fov then player:set_fov(0, false, 0.6) end
			state.gas_fov = nil
		end
	end

	local function holds_flame(player)
		local name = player:get_wielded_item():get_name()
		return FLAMES[name] or core.get_item_group(name, "torch") > 0
	end

	local function step_gas(player, state, dtime)
		local inside = state.head == GAS
		if inside then
			if not state.gas and core.find_node_near(state.pos, 6, { "nether:portal", "nether:portal_alt" }) then
				return gas.clear(state.eye)
			end
			local before = state.gas or 0
			state.gas = before + dtime
			sick(player, state, true)
			if not state.soft then
				-- le vertige : le champ de vision enfle et se resserre
				state.gas_fov = true
				player:set_fov(1 + 0.12 * math.sin(state.gas * 2.2), true, 0.3)
			end
			if state.gas > GAS_GRACE and math.floor(state.gas) > math.floor(before) then
				player:set_hp(player:get_hp() - 1, { type = "set_hp", from = "mod", netheraddons = "gas" })
			end
		else
			if state.gas then state.gas = state.gas > 2 * dtime and state.gas - 2 * dtime or nil end
			sick(player, state, false)
		end
		-- La flamme à la main : elle crépite, puis tout s'embrase
		local near = holds_flame(player) and (inside or core.find_node_near(state.pos, 2, { GAS }, true))
		if near then
			if not state.fuse then
				core.sound_play("netheraddons_sparks", { pos = state.pos, gain = 0.8, max_hear_distance = 12 }, true)
				core.chat_send_player(state.name, S("Ta flamme crépite et bleuit : il y a du gaz !"))
			end
			state.fuse = (state.fuse or 0) + dtime
			if state.fuse >= FUSE then
				state.fuse = nil
				gas.explode(inside and state.eye or core.find_node_near(state.pos, 2, { GAS }, true))
			end
		else
			state.fuse = nil
		end
	end

	-- Boue et vasques -----------------------------------------------------------------------------------------------
	local function set_mud(player, state, on)
		if (state.mud or false) == on then return end
		state.mud = on
		-- speed_walk : un réglage à part, pour ne pas écraser la vitesse posée par 3d_armor
		player:set_physics_override({ speed_walk = on and MUD_SPEED or 1 })
	end

	local function step_spring(player, state, dtime)
		if state.feet ~= "netheraddons:mineral_water_source" then state.bath = nil return end
		state.bath = (state.bath or 0) + dtime
		if state.bath >= HEAL_EVERY then
			state.bath = 0
			local hp = player:get_hp()
			if hp > 0 and hp < player:get_properties().hp_max then player:set_hp(hp + 1) end
		end
	end

	players.register_watcher(function(player, state, dtime)
		if state.biome ~= "sulfur" and not (state.gas or state.mud or state.gas_hud or state.wax_hud or state.mucus) then
			return
		end
		set_mud(player, state, state.below == "netheraddons:sulfur_mud")
		step_on_lily(state)
		step_acid(player, state, dtime)
		step_gas(player, state, dtime)
		step_spring(player, state, dtime)
	end)
	players.register_on_leave(function(player, state)
		set_mud(player, state, false)
		sick(player, state, false)
		show_wax(player, state, nil)
	end)

	return M
end
