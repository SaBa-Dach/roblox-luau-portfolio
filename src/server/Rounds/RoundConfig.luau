--!strict
--- @module RoundConfig
--- Keeps phase timing and map choices reviewable separately from orchestration.
-- Round and matchmaking tuning for RoundService.

export type Config = {
	MinPlayers: number,
	TickInterval: number,
	VotingDuration: number,
	RoundDuration: number,
	EndingDuration: number,
	Maps: { string },
}

local RoundConfig: Config = {
	MinPlayers = 2,
	TickInterval = 0.25,
	VotingDuration = 15,
	RoundDuration = 180,
	EndingDuration = 8,
	Maps = {
		"Arena_01",
		"Arena_02",
		"Arena_03",
		"Arena_04",
	},
}

return RoundConfig
