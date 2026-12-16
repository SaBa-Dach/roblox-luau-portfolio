--!strict
-- Server bootstrap for the Rojo demo place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if remotes == nil then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"

	local attackRequest = Instance.new("RemoteEvent")
	attackRequest.Name = "AttackRequest"
	attackRequest.Parent = remotes

	local combatFeedback = Instance.new("RemoteEvent")
	combatFeedback.Name = "CombatFeedback"
	combatFeedback.Parent = remotes

	remotes.Parent = ReplicatedStorage
end

local RoundService = require(script.Rounds.RoundService)
local rounds = RoundService.new()
rounds:Start()

require(script.Combat.CombatService)

print("[demo] combat and round services running")
