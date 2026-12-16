local harness = require("./harness")
local ComboTracker = require("../src/server/Combat/ComboTracker")

local test = harness.test
local expect = harness.expect

local function newTracker()
	return ComboTracker.new({
		Window = 0.85,
		ResetAfterMiss = 0.6,
		Steps = {
			{ Damage = 10, Knockback = 8, HitDelay = 0.08 },
			{ Damage = 12, Knockback = 10, HitDelay = 0.08 },
			{ Damage = 18, Knockback = 28, HitDelay = 0.12 },
		},
	})
end

test("ComboTracker first hit is step 1 and consecutive hits advance then wrap", function()
	local tracker = newTracker()
	local player = {}

	expect(tracker:ConfirmHit(player, 0.0)):toBe(1)
	expect(tracker:ConfirmHit(player, 0.3)):toBe(2)
	expect(tracker:ConfirmHit(player, 0.6)):toBe(3)
	expect(tracker:ConfirmHit(player, 0.9)):toBe(1)
end)

test("ComboTracker gap longer than the window restarts at step 1", function()
	local tracker = newTracker()
	local player = {}

	expect(tracker:ConfirmHit(player, 0.0)):toBe(1)
	expect(tracker:ConfirmHit(player, 0.4)):toBe(2)
	expect(tracker:ConfirmHit(player, 1.4)):toBe(1)
end)

test("ComboTracker a hit exactly at the window edge still continues the chain", function()
	local tracker = newTracker()
	local player = {}

	expect(tracker:ConfirmHit(player, 0.0)):toBe(1)
	expect(tracker:ConfirmHit(player, 0.85)):toBe(2)
end)

test("ComboTracker Peek does not advance the chain", function()
	local tracker = newTracker()
	local player = {}

	expect(tracker:Peek(player, 0.0)):toBe(1)
	expect(tracker:ConfirmHit(player, 0.0)):toBe(1)
	expect(tracker:Peek(player, 0.1)):toBe(2)
	expect(tracker:Peek(player, 0.2)):toBe(2)
	expect(tracker:ConfirmHit(player, 0.2)):toBe(2)
	expect(tracker:ConfirmHit(player, 0.3)):toBe(3)
end)

test("ComboTracker Clear resets a player to step 1", function()
	local tracker = newTracker()
	local player = {}

	tracker:ConfirmHit(player, 0.0)
	expect(tracker:ConfirmHit(player, 0.1)):toBe(2)
	tracker:Clear(player)
	expect(tracker:ConfirmHit(player, 0.2)):toBe(1)
end)

test("ComboTracker tracks players independently", function()
	local tracker = newTracker()
	local alice = {}
	local bob = {}

	expect(tracker:ConfirmHit(alice, 0.0)):toBe(1)
	expect(tracker:ConfirmHit(alice, 0.1)):toBe(2)
	expect(tracker:ConfirmHit(bob, 0.2)):toBe(1)
	expect(tracker:ConfirmHit(alice, 0.2)):toBe(3)
	expect(tracker:ConfirmHit(bob, 0.3)):toBe(2)
end)

test("ComboTracker Prune removes only expired players and reports the count", function()
	local tracker = newTracker()
	local old = {}
	local fresh = {}

	tracker:ConfirmHit(old, 0.0)
	tracker:ConfirmHit(fresh, 1.0)

	-- Expiry is Window + ResetAfterMiss = 1.45 seconds after the last hit.
	expect(tracker:Prune(1.45)):toBe(0)
	expect(tracker:Prune(1.46)):toBe(1)
	expect(tracker:Prune(1.5)):toBe(0)

	-- The fresh player's chain is untouched.
	expect(tracker:ConfirmHit(fresh, 1.6)):toBe(2)
end)

test("ComboTracker rejects configs without steps", function()
	expect(function()
		ComboTracker.new({ Window = 1, ResetAfterMiss = 1, Steps = {} })
	end):toThrow()
	expect(function()
		ComboTracker.new({ Window = 0, ResetAfterMiss = 1, Steps = { { Damage = 1, Knockback = 1, HitDelay = 0 } } })
	end):toThrow()
end)
