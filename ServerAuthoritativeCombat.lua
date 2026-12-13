-- Server-authoritative combat validation pattern
-- Client sends intent, never a damage result.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AttackRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AttackRequest")

local ATTACK_RANGE = 6
local COOLDOWN = 0.6
local nextAttack = {}

local function validateHit(attacker, target)
	if not attacker.Character or not target.Character then return false end
	local aRoot = attacker.Character:FindFirstChild("HumanoidRootPart")
	local tRoot = target.Character:FindFirstChild("HumanoidRootPart")
	if not aRoot or not tRoot then return false end
	if (aRoot.Position - tRoot.Position).Magnitude > ATTACK_RANGE then return false end
	return true
end

AttackRequest.OnServerEvent:Connect(function(player, target)
	local now = os.clock()
	if now - (nextAttack[player] or 0) < COOLDOWN then return end
	if typeof(target) ~= "Instance" or not target:IsA("Player") then return end
	if not validateHit(player, target) then return end

	nextAttack[player] = now
	local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid:TakeDamage(15) end
end)

return true
