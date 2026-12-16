--!strict
--- @module MapVoteService
--- Isolates vote policy so validation and tie behavior stay deterministic.
-- Pure Luau map voting. One changeable vote per player, a deterministic
-- tally, and a tie break that accepts an injectable random source so the
-- result is testable.

export type TallyRow = {
	mapId: string,
	votes: number,
}

export type VoterKey = Player | string | number | { [string]: unknown }
export type MapVoteService = {
	maps: { string },
	votes: { [VoterKey]: string },
	GetMaps: (self: MapVoteService) -> { string },
	CastVote: (self: MapVoteService, voter: VoterKey, mapId: string) -> boolean,
	ClearVote: (self: MapVoteService, voter: VoterKey) -> (),
	GetVote: (self: MapVoteService, voter: VoterKey) -> string?,
	Reset: (self: MapVoteService) -> (),
	Tally: (self: MapVoteService) -> { TallyRow },
	Winner: (self: MapVoteService, random: (() -> number)?) -> string?,
}

local MapVoteService = {}
MapVoteService.__index = MapVoteService

function MapVoteService.new(mapIds: { string }): MapVoteService
	local self = setmetatable({
		maps = {} :: { string },
		votes = {} :: { [VoterKey]: string },
	}, MapVoteService)

	for _, mapId in mapIds do
		assert(type(mapId) == "string" and #mapId > 0, "mapId must be a non-empty string")
		if table.find(self.maps, mapId) == nil then
			table.insert(self.maps, mapId)
		end
	end
	assert(#self.maps > 0, "at least one map is required")
	return self :: MapVoteService
end

function MapVoteService:GetMaps(): { string }
	return table.clone(self.maps)
end

function MapVoteService:CastVote(player: VoterKey, mapId: string): boolean
	if type(mapId) ~= "string" or table.find(self.maps, mapId) == nil then
		return false
	end
	self.votes[player] = mapId
	return true
end

function MapVoteService:ClearVote(player: VoterKey)
	self.votes[player] = nil
end

function MapVoteService:GetVote(player: VoterKey): string?
	return self.votes[player]
end

function MapVoteService:Reset()
	table.clear(self.votes)
end

-- Sorted by vote count (descending), then map id (ascending) for a stable
-- order regardless of hash table iteration.
function MapVoteService:Tally(): { TallyRow }
	local counts: { [string]: number } = {}
	for _, mapId in self.maps do
		counts[mapId] = 0
	end
	for _, mapId in self.votes do
		counts[mapId] = (counts[mapId] or 0) + 1
	end

	local rows: { TallyRow } = {}
	for _, mapId in self.maps do
		table.insert(rows, { mapId = mapId, votes = counts[mapId] })
	end
	table.sort(rows, function(a, b)
		if a.votes ~= b.votes then
			return a.votes > b.votes
		end
		return a.mapId < b.mapId
	end)
	return rows
end

-- Returns nil when nobody has voted. Ties are broken with `random`, which
-- must return a number in [0, 1); defaults to math.random.
function MapVoteService:Winner(random: (() -> number)?): string?
	local tally = self:Tally()
	if #tally == 0 or tally[1].votes == 0 then
		return nil
	end

	local topVotes = tally[1].votes
	local tied: { string } = {}
	for _, row in tally do
		if row.votes == topVotes then
			table.insert(tied, row.mapId)
		end
	end
	if #tied == 1 then
		return tied[1]
	end

	local rng = random or math.random
	local index = math.clamp(math.floor(rng() * #tied) + 1, 1, #tied)
	return tied[index]
end

return MapVoteService
