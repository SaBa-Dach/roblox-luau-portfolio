--!strict
--- @module ComboTracker
--- Pure timing rules remain easy to test without a running DataModel.
-- Pure Luau combo tracker. No Roblox globals, so the timing rules are covered
-- by unit tests in tests/ComboTrackerSpec.luau.

export type ComboStep = {
	Damage: number,
	Knockback: number,
	HitDelay: number,
}

export type ComboConfig = {
	Window: number,
	ResetAfterMiss: number,
	Steps: { ComboStep },
}

type TrackerState = {
	step: number,
	lastHitAt: number,
}

export type ActorKey = Player | string | number | { [string]: unknown }
export type ComboTracker = {
	config: ComboConfig,
	_states: { [ActorKey]: TrackerState },
	Peek: (self: ComboTracker, actor: ActorKey, now: number) -> number,
	ConfirmHit: (self: ComboTracker, actor: ActorKey, now: number) -> number,
	Clear: (self: ComboTracker, actor: ActorKey) -> (),
	Prune: (self: ComboTracker, now: number) -> number,
}

local ComboTracker = {}
ComboTracker.__index = ComboTracker

function ComboTracker.new(config: ComboConfig): ComboTracker
	assert(#config.Steps > 0, "ComboConfig.Steps must not be empty")
	assert(config.Window > 0, "ComboConfig.Window must be positive")
	local self = setmetatable({
		config = config,
		_states = {} :: { [ActorKey]: TrackerState },
	}, ComboTracker)
	return self :: ComboTracker
end

-- Returns the step index that would be used if a hit landed at `now`.
function ComboTracker:Peek(actor: ActorKey, now: number): number
	local state = self._states[actor]
	if state == nil or now - state.lastHitAt > self.config.Window then
		return 1
	end
	local nextStep = state.step + 1
	if nextStep > #self.config.Steps then
		return 1
	end
	return nextStep
end

-- Advances the chain and returns the 1-based step index for the hit.
function ComboTracker:ConfirmHit(actor: ActorKey, now: number): number
	local step = self:Peek(actor, now)
	self._states[actor] = { step = step, lastHitAt = now }
	return step
end

function ComboTracker:Clear(actor: ActorKey)
	self._states[actor] = nil
end

-- Drops idle players so the table stays bounded on long-running servers.
function ComboTracker:Prune(now: number): number
	local expiry = self.config.Window + self.config.ResetAfterMiss
	local removed = 0
	for player, state in self._states do
		if now - state.lastHitAt > expiry then
			self._states[player] = nil
			removed += 1
		end
	end
	return removed
end

return ComboTracker
