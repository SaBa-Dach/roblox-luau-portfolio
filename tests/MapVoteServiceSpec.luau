local harness = require("./harness")
local MapVoteService = require("../src/server/Rounds/MapVoteService")

local test = harness.test
local expect = harness.expect

test("MapVoteService stores unique map ids and returns a copy", function()
	local voting = MapVoteService.new({ "arena", "harbor", "arena" })
	local maps = voting:GetMaps()
	expect(maps):toEqual({ "arena", "harbor" })

	table.insert(maps, "injected")
	expect(voting:GetMaps()):toEqual({ "arena", "harbor" })
end)

test("MapVoteService rejects empty or invalid map lists", function()
	expect(function()
		MapVoteService.new({})
	end):toThrow()
	expect(function()
		MapVoteService.new({ "arena", "" })
	end):toThrow()
end)

test("MapVoteService one changeable vote per player", function()
	local voting = MapVoteService.new({ "arena", "harbor", "foundry" })
	local player = {}

	expect(voting:CastVote(player, "arena")):toBe(true)
	expect(voting:GetVote(player)):toBe("arena")

	expect(voting:CastVote(player, "harbor")):toBe(true)
	expect(voting:GetVote(player)):toBe("harbor")

	expect(voting:Tally()):toEqual({
		{ mapId = "harbor", votes = 1 },
		{ mapId = "arena", votes = 0 },
		{ mapId = "foundry", votes = 0 },
	})
end)

test("MapVoteService invalid votes do not overwrite an existing vote", function()
	local voting = MapVoteService.new({ "arena", "harbor" })
	local player = {}

	expect(voting:CastVote(player, "arena")):toBe(true)
	expect(voting:CastVote(player, "unknown")):toBe(false)
	expect(voting:CastVote(player, 42)):toBe(false)
	expect(voting:GetVote(player)):toBe("arena")
end)

test("MapVoteService ClearVote and Reset remove ballots", function()
	local voting = MapVoteService.new({ "arena", "harbor" })
	local alice = {}
	local bob = {}

	voting:CastVote(alice, "arena")
	voting:CastVote(bob, "harbor")
	voting:ClearVote(alice)
	expect(voting:GetVote(alice)):toBe(nil)
	expect(voting:GetVote(bob)):toBe("harbor")

	voting:Reset()
	expect(voting:GetVote(bob)):toBe(nil)
	expect(voting:Tally()):toEqual({
		{ mapId = "arena", votes = 0 },
		{ mapId = "harbor", votes = 0 },
	})
end)

test("MapVoteService Tally sorts by votes descending then map id ascending", function()
	local voting = MapVoteService.new({ "harbor", "arena", "foundry", "citadel" })

	voting:CastVote({}, "harbor")
	voting:CastVote({}, "harbor")
	voting:CastVote({}, "arena")
	voting:CastVote({}, "foundry")

	expect(voting:Tally()):toEqual({
		{ mapId = "harbor", votes = 2 },
		{ mapId = "arena", votes = 1 },
		{ mapId = "foundry", votes = 1 },
		{ mapId = "citadel", votes = 0 },
	})
end)

test("MapVoteService Winner returns nil when nobody voted", function()
	local voting = MapVoteService.new({ "arena", "harbor" })
	expect(voting:Winner()):toBe(nil)
end)

test("MapVoteService Winner returns the single top map", function()
	local voting = MapVoteService.new({ "arena", "harbor", "foundry" })
	voting:CastVote({}, "harbor")
	voting:CastVote({}, "arena")
	voting:CastVote({}, "harbor")

	expect(voting:Winner()):toBe("harbor")
end)

test("MapVoteService tied votes are broken with the injected random source", function()
	local voting = MapVoteService.new({ "b", "a" })
	voting:CastVote({}, "b")
	voting:CastVote({}, "a")

	-- Tied maps are ordered as { "a", "b" } before the random pick.
	expect(voting:Winner(function()
		return 0
	end)):toBe("a")
	expect(voting:Winner(function()
		return 0.999
	end)):toBe("b")
	expect(voting:Winner(function()
		return -1
	end)):toBe("a")
	expect(voting:Winner(function()
		return 5
	end)):toBe("b")
end)
