--!strict
-- Pure Luau combo tracker. No Roblox globals, so the timing rules are covered
-- by unit tests in tests/ComboTracker.spec.luau.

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

local ComboTracker = {}
ComboTracker.__index = ComboTracker

function ComboTracker.new(config: ComboConfig)
	assert(#config.Steps > 0, "ComboConfig.Steps must not be empty")
	assert(config.Window > 0, "ComboConfig.Window must be positive")
	local self = setmetatable({
		config = config,
		_states = {} :: { [any]: TrackerState },
	}, ComboTracker)
	return self
end

-- Returns the step index that would be used if a hit landed at `now`.
function ComboTracker:Peek(player: any, now: number): number
	local state = self._states[player]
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
function ComboTracker:ConfirmHit(player: any, now: number): number
	local step = self:Peek(player, now)
	self._states[player] = { step = step, lastHitAt = now }
	return step
end

function ComboTracker:Clear(player: any)
	self._states[player] = nil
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
