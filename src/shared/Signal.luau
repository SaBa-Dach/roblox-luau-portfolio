--!strict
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

local Signal = {}
Signal.__index = Signal

function Signal.new()
	local self = setmetatable({
		_listeners = {} :: { Listener },
	}, Signal)
	return self
end

function Signal:_add(callback: (...any) -> (), once: boolean): Connection
	assert(type(callback) == "function", "Signal expects a function")
	local signal = self
	local listener: Listener = {
		callback = callback,
		once = once,
		connected = true,
	}
	table.insert(signal._listeners, listener)

	local connection = {}
	function connection.Disconnect(_: any)
		if not listener.connected then
			return
		end
		listener.connected = false
		local index = table.find(signal._listeners, listener)
		if index ~= nil then
			table.remove(signal._listeners, index)
		end
	end

	return connection :: any
end

function Signal:Connect(callback: (...any) -> ()): Connection
	return self:_add(callback, false)
end

function Signal:Once(callback: (...any) -> ()): Connection
	return self:_add(callback, true)
end

function Signal:Fire(...)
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

function Signal:DisconnectAll()
	for _, listener in self._listeners do
		listener.connected = false
	end
	table.clear(self._listeners)
end

return Signal
