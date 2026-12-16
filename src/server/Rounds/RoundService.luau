--!strict
--- @module RoundService
--- One short tick loop prevents stale long-delay callbacks from changing phases.
-- Server-owned round lifecycle:
--   Waiting -> Voting -> Playing -> Ending -> (Voting or Waiting)
--
-- All phase timing uses a single short tick loop instead of long task.wait
-- calls, so leaving players, early round ends and timer expiry never race
-- with stale timers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Maid = require(Shared:WaitForChild("Maid"))
local Signal = require(Shared:WaitForChild("Signal"))
local StateMachine = require(Shared:WaitForChild("StateMachine"))

local RoundConfig = require(script.Parent.RoundConfig)
local MapVoteService = require(script.Parent.MapVoteService)

export type RoundResults = { [string]: unknown }
export type RoundPayload = {
	mapId: string?,
	reason: string?,
	results: RoundResults?,
}
export type RoundState = {
	phase: string,
	remaining: number,
	roundNumber: number,
	mapId: string?,
}
export type RoundService = {
	config: RoundConfig.Config,
	voting: MapVoteService.MapVoteService,
	machine: StateMachine.StateMachine,
	roundNumber: number,
	currentMap: string?,
	phaseEndsAt: number,
	running: boolean,
	_destroyed: boolean,
	_tickThread: thread?,
	_maid: Maid.Maid,
	PhaseChanged: Signal.Signal,
	RoundStarted: Signal.Signal,
	RoundEnded: Signal.Signal,
	Start: (self: RoundService) -> (),
	Stop: (self: RoundService) -> (),
	Destroy: (self: RoundService) -> (),
	_transition: (self: RoundService, toPhase: string, payload: RoundPayload?) -> boolean,
	_tick: (self: RoundService) -> (),
	_durationFor: (self: RoundService, phase: string) -> number,
	RequestEnd: (self: RoundService, reason: string?, results: RoundResults?) -> boolean,
	CastVote: (self: RoundService, player: Player, mapId: string) -> boolean,
	GetState: (self: RoundService) -> RoundState,
}

local RoundService = {}
RoundService.__index = RoundService

function RoundService.new(config: RoundConfig.Config?): RoundService
	local resolvedConfig = config or RoundConfig
	local self = setmetatable({
		config = resolvedConfig,
		voting = MapVoteService.new(resolvedConfig.Maps),
		roundNumber = 0,
		currentMap = nil :: string?,
		phaseEndsAt = 0,
		running = false,
		_destroyed = false,
		_tickThread = nil :: thread?,
		_maid = Maid.new(),
		PhaseChanged = Signal.new(),
		RoundStarted = Signal.new(),
		RoundEnded = Signal.new(),
	}, RoundService)

	self.machine = StateMachine.new("Waiting", {
		Waiting = { Allowed = { "Voting" } },
		Voting = { Allowed = { "Playing", "Waiting" } },
		Playing = { Allowed = { "Ending" } },
		Ending = { Allowed = { "Voting", "Waiting" } },
	})

	return self :: RoundService
end

function RoundService:_durationFor(phase: string): number
	if phase == "Voting" then
		return self.config.VotingDuration
	elseif phase == "Playing" then
		return self.config.RoundDuration
	elseif phase == "Ending" then
		return self.config.EndingDuration
	end
	return math.huge
end

function RoundService:_transition(toPhase: string, payload: RoundPayload?): boolean
	local duration = self:_durationFor(toPhase)
	if not self.machine:Transition(toPhase, payload) then
		return false
	end

	self.phaseEndsAt = os.clock() + duration
	self.PhaseChanged:Fire(toPhase, payload)

	if toPhase == "Playing" then
		self.roundNumber += 1
		self.currentMap = payload and payload.mapId or nil
		self.RoundStarted:Fire(self.roundNumber, self.currentMap)
	elseif toPhase == "Ending" then
		self.RoundEnded:Fire(self.roundNumber, self.currentMap, payload)
	end

	return true
end

-- Lets gameplay code finish a round early with results for the End screen.
function RoundService:RequestEnd(reason: string?, results: RoundResults?): boolean
	if self.machine.state ~= "Playing" then
		return false
	end
	return self:_transition("Ending", {
		reason = reason or "requested",
		results = results,
	})
end

-- Votes are only accepted during the Voting phase.
function RoundService:CastVote(player: Player, mapId: string): boolean
	if self.machine.state ~= "Voting" then
		return false
	end
	return self.voting:CastVote(player, mapId)
end

function RoundService:_tick()
	local phase = self.machine.state
	local playerCount = #Players:GetPlayers()
	local now = os.clock()

	if phase == "Waiting" then
		if playerCount >= self.config.MinPlayers then
			self.voting:Reset()
			self:_transition("Voting")
		end
		return
	end

	if phase == "Ending" then
		if now >= self.phaseEndsAt then
			if playerCount >= self.config.MinPlayers then
				self.voting:Reset()
				self:_transition("Voting")
			else
				self:_transition("Waiting")
			end
		end
		return
	end

	-- Voting or Playing: return to the lobby if the server dropped below the
	-- minimum player count.
	if playerCount < self.config.MinPlayers then
		if phase == "Voting" then
			self:_transition("Waiting")
		elseif phase == "Playing" then
			self:_transition("Ending", { reason = "not_enough_players" })
		end
		return
	end

	if now >= self.phaseEndsAt then
		if phase == "Voting" then
			local winner = self.voting:Winner()
			local mapId = winner or self.config.Maps[1]
			self:_transition("Playing", { mapId = mapId })
		elseif phase == "Playing" then
			self:_transition("Ending", { reason = "time_up" })
		end
	end
end

function RoundService:Start()
	if self.running or self._destroyed then
		return
	end
	self.running = true

	self._maid:GiveTask(Players.PlayerRemoving:Connect(function(player: Player)
		self.voting:ClearVote(player)
	end))

	self._tickThread = task.spawn(function()
		while self.running do
			self:_tick()
			task.wait(self.config.TickInterval)
		end
	end)
	self._maid:GiveTask(self._tickThread)
end

function RoundService:Stop()
	if not self.running then
		return
	end
	self.running = false
	self._maid:DoCleaning()
	self._tickThread = nil
end

function RoundService:Destroy()
	if self._destroyed then
		return
	end
	self:Stop()
	self._destroyed = true
	self.PhaseChanged:DisconnectAll()
	self.RoundStarted:DisconnectAll()
	self.RoundEnded:DisconnectAll()
	self._maid:Destroy()
end

function RoundService:GetState(): RoundState
	local phase = self.machine.state
	local remaining = 0
	if phase == "Voting" or phase == "Playing" or phase == "Ending" then
		remaining = math.max(0, self.phaseEndsAt - os.clock())
	end
	return {
		phase = phase,
		remaining = remaining,
		roundNumber = self.roundNumber,
		mapId = self.currentMap,
	}
end

return RoundService
