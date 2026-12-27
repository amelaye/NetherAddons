-- Mini-framework de tests simulés, dans l'esprit de celui de chester.
local T = { passed = 0, failures = {} }
local current = ""

function T.describe(name, fn) current = name; io.write("  ", name, "\n"); fn() end

function T.it(label, fn)
	local ok, err = xpcall(fn, debug.traceback)
	if ok then T.passed = T.passed + 1 else T.failures[#T.failures + 1] = current .. " > " .. label .. "\n" .. err end
	io.write(ok and "    ok      " or "    ÉCHEC   ", label, "\n")
end

function T.eq(actual, expected, msg)
	if actual ~= expected then
		error((msg and msg .. " : " or "") .. "attendu " .. tostring(expected) .. ", obtenu " .. tostring(actual), 2)
	end
end

function T.ok(v, msg) if not v then error(msg or "condition fausse", 2) end return v end

function T.contains(text, needle)
	if not tostring(text):find(needle, 1, true) then
		error("« " .. needle .. " » absent de « " .. tostring(text) .. " »", 2)
	end
end

-- Faux moteur : le strict nécessaire pour charger init.lua
function T.env(opts)
	opts = opts or {}
	local env = { settings = opts.settings or {}, storage = opts.storage or {}, logs = {}, commands = {}, players = {},
		nodes = {} }
	string.trim = function(s) return (s:gsub("^%s*(.-)%s*$", "%1")) end -- luacheck: ignore
	core = {
		settings = { get = function(_, k) return env.settings[k] end },
		get_modpath = function(m)
			if m == "netheraddons" then return T.root end
			return (opts.mods or {})[m] and "/mods/" .. m or nil
		end,
		get_mapgen_setting = function() return opts.seed or "12345678901234567890" end,
		get_translator = function()
			return function(text, ...)
				local args = { ... }
				return (text:gsub("@(%d)", function(i) return tostring(args[tonumber(i)]) end))
			end
		end,
		get_mod_storage = function()
			return {
				get_string = function(_, k) return env.storage[k] or "" end,
				set_string = function(_, k, v) env.storage[k] = v end,
			}
		end,
		register_node = function(name, def)
			assert(not env.nodes[name], "bloc en double : " .. name)
			env.nodes[name] = def
		end,
		get_content_id = function(name) return name end,
		register_on_generated = function() end,
		register_chatcommand = function(name, def) env.commands[name] = def end,
		get_player_by_name = function(name)
			local pos = env.players[name]
			return pos and { get_pos = function() return pos end }
		end,
		log = function(level, text) env.logs[#env.logs + 1] = level .. ": " .. (text or "") end,
	}
	nether = {
		NETHER_REALM_ENABLED = opts.realm ~= false, useBiomes = true,
		mapgen = { decorate_dungeons = function() end },
		DEPTH_CEILING = opts.ceiling or -5000, DEPTH_FLOOR = opts.floor or -10000 }
	table.copy = function(t) -- luacheck: ignore
		local c = {}
		for k, v in pairs(t) do c[k] = v end
		return c
	end
	local sounds = setmetatable({}, { __index = function() return function() return {} end end })
	default = sounds
	netheraddons = nil
	dofile(T.root .. "/init.lua")
	env.log = table.concat(env.logs, "\n")
	return env
end

return T
