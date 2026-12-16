local harness = require("./harness")
local StateMachine = require("../src/shared/StateMachine")

local test = harness.test
local expect = harness.expect

local function newMachine()
	return StateMachine.new("Idle", {
		Idle = { Allowed = { "Running" } },
		Running = { Allowed = { "Idle", "Done" } },
		Done = { Allowed = {} },
	})
end

test("StateMachine starts in the requested state", function()
	local machine = newMachine()
	expect(machine.state):toBe("Idle")
end)

test("StateMachine declared transition updates state and fires hooks in order", function()
	local machine = newMachine()
	local events = {}

	machine.states.Idle.Exited = function(toState)
		table.insert(events, "exit:" .. toState)
	end
	machine.states.Running.Entered = function(fromState, payload)
		table.insert(events, string.format("enter:%s:%s", fromState, tostring(payload)))
	end
	machine.changed:Connect(function(toState, fromState, payload)
		table.insert(events, string.format("changed:%s:%s:%s", toState, fromState, tostring(payload)))
	end)

	expect(machine:Transition("Running", 5)):toBe(true)
	expect(machine.state):toBe("Running")
	expect(events):toEqual({
		"exit:Running",
		"enter:Idle:5",
		"changed:Running:Idle:5",
	})
end)

test("StateMachine undeclared transition fails closed with no side effects", function()
	local machine = newMachine()
	local events = {}
	machine.states.Idle.Exited = function()
		table.insert(events, "exit")
	end
	machine.states.Done.Entered = function()
		table.insert(events, "enter")
	end
	machine.changed:Connect(function()
		table.insert(events, "changed")
	end)

	expect(machine:CanTransition("Done")):toBe(false)
	expect(machine:Transition("Done")):toBe(false)
	expect(machine.state):toBe("Idle")
	expect(events):toEqual({})
end)

test("StateMachine transitions to unknown states are rejected", function()
	local machine = newMachine()
	expect(machine:CanTransition("Missing")):toBe(false)
	expect(machine:Transition("Missing")):toBe(false)
	expect(machine.state):toBe("Idle")
end)

test("StateMachine nil Allowed permits any known state, empty Allowed blocks everything", function()
	local machine = StateMachine.new("A", {
		A = {},
		B = {},
		C = { Allowed = {} },
	})

	expect(machine:Transition("B")):toBe(true)
	expect(machine:Transition("C")):toBe(true)
	expect(machine:CanTransition("A")):toBe(false)
	expect(machine:Transition("A")):toBe(false)
	expect(machine.state):toBe("C")
end)

test("StateMachine knows the current state after a declared chain", function()
	local machine = newMachine()
	expect(machine:Transition("Running")):toBe(true)
	expect(machine:Transition("Done")):toBe(true)
	expect(machine.state):toBe("Done")
	expect(machine:Transition("Running")):toBe(false)
end)

test("StateMachine rejects an unknown initial state", function()
	expect(function()
		StateMachine.new("Nowhere", { Idle = {} })
	end):toThrow()
end)
