local harness = require("./harness")
local Signal = require("../src/shared/Signal")

local test = harness.test
local expect = harness.expect

test("Signal delivers arguments to listeners in connection order", function()
	local signal = Signal.new()
	local calls = {}

	signal:Connect(function(a, b)
		table.insert(calls, { "first", a, b })
	end)
	signal:Connect(function(a, b)
		table.insert(calls, { "second", a, b })
	end)

	signal:Fire("x", 2)

	expect(calls):toEqual({
		{ "first", "x", 2 },
		{ "second", "x", 2 },
	})
end)

test("Signal Disconnect stops future calls and is safe to call twice", function()
	local signal = Signal.new()
	local count = 0
	local connection = signal:Connect(function()
		count += 1
	end)

	signal:Fire()
	connection:Disconnect()
	connection:Disconnect()
	signal:Fire()

	expect(count):toBe(1)
end)

test("Signal Once listeners run a single time", function()
	local signal = Signal.new()
	local count = 0
	signal:Once(function(value)
		count += value
	end)

	signal:Fire(1)
	signal:Fire(2)
	signal:Fire(3)

	expect(count):toBe(1)
end)

test("Signal Fire uses a snapshot so listeners connected during Fire wait for the next Fire", function()
	local signal = Signal.new()
	local calls = {}

	signal:Connect(function()
		table.insert(calls, "first")
		signal:Connect(function()
			table.insert(calls, "late")
		end)
	end)

	signal:Fire()
	expect(calls):toEqual({ "first" })

	signal:Fire()
	expect(calls):toEqual({ "first", "first", "late" })
end)

test("Signal Fire skips a later listener that an earlier listener disconnected mid Fire", function()
	local signal = Signal.new()
	local calls = {}
	local secondConnection

	signal:Connect(function()
		table.insert(calls, "first")
		secondConnection:Disconnect()
	end)
	secondConnection = signal:Connect(function()
		table.insert(calls, "second")
	end)

	signal:Fire()
	expect(calls):toEqual({ "first" })

	signal:Fire()
	expect(calls):toEqual({ "first", "first" })
end)

test("Signal listener can disconnect itself without skipping the next listener", function()
	local signal = Signal.new()
	local calls = {}
	local firstConnection

	firstConnection = signal:Connect(function()
		table.insert(calls, "first")
		firstConnection:Disconnect()
	end)
	signal:Connect(function()
		table.insert(calls, "second")
	end)

	signal:Fire()
	signal:Fire()

	expect(calls):toEqual({ "first", "second", "second" })
end)

test("Signal DisconnectAll clears every listener", function()
	local signal = Signal.new()
	local count = 0
	signal:Connect(function()
		count += 1
	end)
	signal:Once(function()
		count += 10
	end)

	signal:DisconnectAll()
	signal:Fire()

	expect(count):toBe(0)
end)

test("Signal rejects non function listeners", function()
	local signal = Signal.new()
	expect(function()
		signal:Connect("not a function")
	end):toThrow()
end)
