--!strict
--- @module Signal
--- Snapshot iteration makes disconnects during dispatch safe and ordered.
-- Lightweight, dependency-free signal used by server and client code.
-- Listeners run in connection order. Disconnecting inside a listener is safe.

export type Connection = {
	Disconnect: (self: Connection) -> (),
}

type Listener = {
	callback: (...any) -> (),
	once: boolean,
	connected: boolean,
}

export type Signal = {
	_listeners: { Listener },
	Connect: (self: Signal, callback: (...any) -> ()) -> Connection,
	Once: (self: Signal, callback: (...any) -> ()) -> Connection,
	Fire: (self: Signal, ...any) -> (),
	DisconnectAll: (self: Signal) -> (),
}

local Signal = {}
Signal.__index = Signal

function Signal.new(): Signal
	local self = setmetatable({
		_listeners = {} :: { Listener },
	}, Signal)
	return self :: Signal
end

function Signal._add(signal: Signal, callback: (...any) -> (), once: boolean): Connection
	assert(type(callback) == "function", "Signal expects a function")
	local listener: Listener = {
		callback = callback,
		once = once,
		connected = true,
	}
	table.insert(signal._listeners, listener)

	local connection: Connection = {
		Disconnect = function(_connection: Connection)
			if not listener.connected then
				return
			end
			listener.connected = false
			local index = table.find(signal._listeners, listener)
			if index ~= nil then
				table.remove(signal._listeners, index)
			end
		end,
	}

	return connection
end

function Signal.Connect(self: Signal, callback: (...any) -> ()): Connection
	return Signal._add(self, callback, false)
end

function Signal.Once(self: Signal, callback: (...any) -> ()): Connection
	return Signal._add(self, callback, true)
end

function Signal.Fire(self: Signal, ...: any)
	local snapshot = table.clone(self._listeners)
	for _, listener in snapshot do
		if listener.connected then
			if listener.once then
				listener.connected = false
				local index = table.find(self._listeners, listener)
				if index ~= nil then
					table.remove(self._listeners, index)
				end
			end
			listener.callback(...)
		end
	end
end

function Signal.DisconnectAll(self: Signal)
	for _, listener in self._listeners do
		listener.connected = false
	end
	table.clear(self._listeners)
end

return Signal
