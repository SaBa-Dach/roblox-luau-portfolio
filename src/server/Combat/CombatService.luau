--!strict
--- @module CombatService
--- Resolves attack intent on the server to avoid trusting client hit claims.
-- Server-authoritative melee combat.
--
-- Flow:
--   1. Client fires AttackRequest with no arguments (intent only).
--   2. Server rate limits the request.
--   3. Server selects and validates a target from live characters.
--   4. Server advances the combo chain and applies damage.
--   5. Server sends feedback events to both players.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Maid = require(Shared:WaitForChild("Maid"))
local CombatConfig = require(script.Parent.CombatConfig)
local ComboTracker = require(script.Parent.ComboTracker)
local HitValidator = require(script.Parent.HitValidator)

export type Service = {
	Config: typeof(CombatConfig),
	Combo: ComboTracker.ComboTracker,
	Destroy: () -> (),
}

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local attackRequest = remotes:WaitForChild("AttackRequest") :: RemoteEvent
local combatFeedback = remotes:WaitForChild("CombatFeedback") :: RemoteEvent

local combo = ComboTracker.new(CombatConfig.Combo)
local lastRequestAt: { [Player]: number } = {}
local maid = Maid.new()

local function reject(player: Player, reason: string)
	combatFeedback:FireClient(player, { ok = false, reason = reason })
end

local function handleAttack(player: Player)
	local now = os.clock()

	-- Rate limit every request before doing any gameplay work.
	local previous = lastRequestAt[player]
	if previous ~= nil and now - previous < CombatConfig.RequestCooldown then
		-- Drop early requests silently: echoing a rejection for every spammed
		-- packet would turn the input remote into a response-amplification path.
		return
	end
	lastRequestAt[player] = now

	local target = HitValidator.SelectTarget(player, CombatConfig)
	if target == nil then
		combo:Clear(player)
		return reject(player, "no_target")
	end

	local stepIndex = combo:ConfirmHit(player, now)
	local step = CombatConfig.Combo.Steps[stepIndex]
	if step == nil then
		combo:Clear(player)
		return reject(player, "invalid_step")
	end

	local targetCharacter = target.Character
	local targetHumanoid = targetCharacter and targetCharacter:FindFirstChildOfClass("Humanoid")
	if targetHumanoid == nil or targetHumanoid.Health <= 0 then
		combo:Clear(player)
		return reject(player, "target_unavailable")
	end

	targetHumanoid:TakeDamage(step.Damage)

	combatFeedback:FireClient(player, {
		ok = true,
		target = target,
		step = stepIndex,
		damage = step.Damage,
	})
	combatFeedback:FireClient(target, {
		ok = true,
		attacker = player,
		step = stepIndex,
		damage = step.Damage,
		knockback = step.Knockback,
	})
end

maid:GiveTask(attackRequest.OnServerEvent:Connect(function(player: Player)
	handleAttack(player)
end))

maid:GiveTask(Players.PlayerRemoving:Connect(function(player: Player)
	lastRequestAt[player] = nil
	combo:Clear(player)
end))

local service: Service = {
	Config = CombatConfig,
	Combo = combo,
	Destroy = function()
		maid:Destroy()
		for player in lastRequestAt do
			combo:Clear(player)
		end
		table.clear(lastRequestAt)
	end,
}

return service
