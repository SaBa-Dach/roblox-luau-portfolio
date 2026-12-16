--!strict
--- @module HitValidator
--- Reads current server character state because client positions and targets are untrusted.
-- Server-side hit validation. Every check runs on the server against live
-- character state. The client never supplies a target or a hit result.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CombatConfig = require(script.Parent.CombatConfig)
type Config = typeof(CombatConfig)

export type HitValidatorAPI = {
	Validate: (attacker: Player, target: Player, config: Config) -> (boolean, string?),
	SelectTarget: (attacker: Player, config: Config) -> Player?,
}

local HitValidator: HitValidatorAPI = {}

local function getAliveCharacter(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	if character == nil then
		return nil, nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		return nil, nil
	end
	if humanoid.Health <= 0 then
		return nil, nil
	end
	return root, humanoid
end

-- Returns (ok, reason). Reason is a short machine-readable string used only
-- for server logs and feedback events, never for control flow on the client.
function HitValidator.Validate(attacker: Player, target: Player, config: Config): (boolean, string?)
	if attacker == target then
		return false, "self_target"
	end
	if target.Parent ~= Players then
		return false, "target_not_in_game"
	end
	if not config.FriendlyFire and attacker.Team ~= nil and attacker.Team == target.Team then
		return false, "friendly_fire"
	end

	local attackerRoot = getAliveCharacter(attacker)
	if attackerRoot == nil then
		return false, "attacker_unavailable"
	end
	local targetRoot = getAliveCharacter(target)
	if targetRoot == nil then
		return false, "target_unavailable"
	end

	local offset = targetRoot.Position - attackerRoot.Position
	local flatOffset = Vector3.new(offset.X, 0, offset.Z)
	local horizontalDistance = flatOffset.Magnitude

	if horizontalDistance > config.MaxRange + config.TargetRadius then
		return false, "out_of_range"
	end
	if math.abs(offset.Y) > config.MaxVerticalOffset then
		return false, "vertical_out_of_range"
	end

	-- Facing check in the horizontal plane. Skipped when attacker and target
	-- are essentially on top of each other to avoid normalizing a zero vector.
	local look = attackerRoot.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if horizontalDistance > 0.05 and flatLook.Magnitude > 0.05 then
		local minDot = math.cos(math.rad(config.MaxAngleDegrees))
		if flatLook.Unit:Dot(flatOffset.Unit) < minDot then
			return false, "not_facing_target"
		end
	end

	-- Line of sight: raycast chest to chest, ignoring both characters, so a
	-- target behind a wall cannot be hit through it.
	local origin = attackerRoot.Position + Vector3.new(0, 1, 0)
	local goal = targetRoot.Position + Vector3.new(0, 1, 0)
	local direction = goal - origin
	local distance = direction.Magnitude
	if distance > 0 then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.IgnoreWater = true
		local filter: { Instance } = {}
		if attacker.Character ~= nil then
			table.insert(filter, attacker.Character)
		end
		if target.Character ~= nil then
			table.insert(filter, target.Character)
		end
		params.FilterDescendantsInstances = filter

		local result = Workspace:Raycast(origin, direction.Unit * distance, params)
		if result ~= nil then
			return false, "line_of_sight_blocked"
		end
	end

	return true, nil
end

-- Picks the closest valid target in front of the attacker. Because the server
-- chooses the target, a client cannot request damage on an arbitrary player.
function HitValidator.SelectTarget(attacker: Player, config: Config): Player?
	local attackerRoot = getAliveCharacter(attacker)
	if attackerRoot == nil then
		return nil
	end

	local bestTarget: Player? = nil
	local bestDistance = math.huge

	for _, candidate in Players:GetPlayers() do
		local ok = HitValidator.Validate(attacker, candidate, config)
		if ok then
			local targetRoot = getAliveCharacter(candidate)
			if targetRoot ~= nil then
				local distance = (targetRoot.Position - attackerRoot.Position).Magnitude
				if distance < bestDistance then
					bestDistance = distance
					bestTarget = candidate
				end
			end
		end
	end

	return bestTarget
end

return HitValidator
