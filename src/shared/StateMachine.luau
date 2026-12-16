--!strict
-- Explicit finite state machine. Transitions are declared per state so an
-- invalid transition fails closed instead of silently changing phase.

local Signal = require("./Signal")

export type StateDefinition = {
	-- Allowed target states. Leaving this nil allows any transition.
	Allowed: { string }?,
	Entered: ((from: string?, payload: any?) -> ())?,
	Exited: ((to: string) -> ())?,
}

local StateMachine = {}
StateMachine.__index = StateMachine

function StateMachine.new(initialState: string, states: { [string]: StateDefinition })
	assert(states[initialState] ~= nil, string.format("unknown initial state %q", initialState))
	local self = setmetatable({
		state = initialState,
		states = states,
		changed = Signal.new(),
	}, StateMachine)
	return self
end

function StateMachine:CanTransition(toState: string): boolean
	local current = self.states[self.state]
	local target = self.states[toState]
	if current == nil or target == nil then
		return false
	end
	if current.Allowed == nil then
		return true
	end
	return table.find(current.Allowed, toState) ~= nil
end

-- Returns true when the transition ran. Disallowed transitions leave the
-- machine untouched and return false.
function StateMachine:Transition(toState: string, payload: any?): boolean
	if not self:CanTransition(toState) then
		return false
	end

	local fromState = self.state
	local fromDefinition = self.states[fromState]
	local toDefinition = self.states[toState]

	self.state = toState

	if fromDefinition.Exited ~= nil then
		fromDefinition.Exited(toState)
	end
	if toDefinition.Entered ~= nil then
		toDefinition.Entered(fromState, payload)
	end

	self.changed:Fire(toState, fromState, payload)
	return true
end

return StateMachine
