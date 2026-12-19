local Tools = module("lib/Tools")

local TriggerRemoteEvent = nil
local RegisterLocalEvent = nil

if IsDuplicityVersion() then
	TriggerRemoteEvent = TriggerClientEvent
	RegisterLocalEvent = RegisterServerEvent
else
	TriggerRemoteEvent = TriggerServerEvent
	RegisterLocalEvent = RegisterNetEvent
end

local Tunnel = {}
Tunnel.delays = {}

function Tunnel.setDestDelay(dest, delay)
	Tunnel.delays[dest] = { delay, 0 }
end

local function tunnel_resolve(itable, key)
	local mtable = getmetatable(itable)
	local iname = mtable.name
	local ids = mtable.tunnel_ids
	local callbacks = mtable.tunnel_callbacks
	local identifier = mtable.identifier

	local fname = key
	local no_wait = false

	if string.sub(key, 1, 1) == "_" then
		fname = string.sub(key, 2)
		no_wait = true
	end

	local fcall = function(...)
		local r = nil
		local values = table.pack(...)
		local dest = nil
		local first = 1

		if IsDuplicityVersion() then
			dest = values[1]
			first = 2
		end

		local args
		local legacy = type(values[first]) == "table"
			and (values.n == first or (values.n == first + 1 and type(values[first + 1]) == "function"))
		if legacy and not no_wait then
			args = values[first]
			r = values[first + 1]
		else
			args = { table.unpack(values, first, values.n) }
			if not no_wait and (not IsDuplicityVersion() or dest >= 0) then
				r = async()
			end
		end

		local delay_data = dest and Tunnel.delays[dest] or { 0, 0 }
		local add_delay = delay_data[1]
		delay_data[2] = delay_data[2] + add_delay

		local function send()
			delay_data[2] = delay_data[2] - add_delay

			local rid = -1
			if r and (not IsDuplicityVersion() or dest >= 0) then
				rid = ids:gen()
				callbacks[rid] = r
			end

			if IsDuplicityVersion() then
				TriggerRemoteEvent(iname..":tunnel_req", dest, fname, args, identifier, rid)
			else
				TriggerRemoteEvent(iname..":tunnel_req", fname, args, identifier, rid)
			end
		end

		if delay_data[2] > 0 then
			SetTimeout(delay_data[2], send)
		else
			send()
		end

		if r and not legacy then
			return r:wait()
		end
	end

	itable[key] = fcall
	return fcall
end

function Tunnel.bindInterface(name, interface)
	RegisterLocalEvent(name..":tunnel_req")
	AddEventHandler(name..":tunnel_req", function(member, args, identifier, rid)
		local source = source
		local f = interface[member]
		local rets = {}

		if type(f) == "function" then
			rets = { f(table.unpack(args or {})) }
		end

		if rid and rid >= 0 then
			if IsDuplicityVersion() then
				TriggerClientEvent(name..":"..identifier..":tunnel_res", source, rid, rets)
			else
				TriggerServerEvent(name..":"..identifier..":tunnel_res", rid, rets)
			end
		end
	end)
end

function Tunnel.getInterface(name, identifier)
	if not identifier then
		identifier = GetCurrentResourceName()
	end

	local ids = Tools.newIDGenerator()
	local callbacks = {}

	local r = setmetatable({}, {
		__index = tunnel_resolve,
		name = name,
		tunnel_ids = ids,
		tunnel_callbacks = callbacks,
		identifier = identifier
	})

	RegisterLocalEvent(name..":"..identifier..":tunnel_res")
	AddEventHandler(name..":"..identifier..":tunnel_res", function(rid, args)
		local callback = callbacks[rid]
		if callback then
			ids:free(rid)
			callbacks[rid] = nil
			callback(table.unpack(args or {}))
		end
	end)

	return r
end

return Tunnel