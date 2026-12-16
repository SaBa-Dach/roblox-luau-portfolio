--!strict
--- @module ServerBootstrap
--- Validates remote instances before starting server-owned services.
-- Server bootstrap for the Rojo demo place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Maid = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Maid"))

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if remotes ~= nil and not remotes:IsA("Folder") then
	error("ReplicatedStorage.Remotes must be a Folder")
end
local remoteFolder: Folder
if remotes == nil then
	remoteFolder = Instance.new("Folder")
	remoteFolder.Name = "Remotes"
	remoteFolder.Parent = ReplicatedStorage
else
	remoteFolder = remotes :: Folder
end

local function getRemoteEvent(name: string): RemoteEvent
	local existing = remoteFolder:FindFirstChild(name)
	if existing ~= nil then
		assert(existing:IsA("RemoteEvent"), string.format("Remotes.%s must be a RemoteEvent", name))
		return existing
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remoteFolder
	return remote
end

getRemoteEvent("AttackRequest")
getRemoteEvent("CombatFeedback")

local RoundService = require(script.Rounds.RoundService)
local rounds = RoundService.new()
rounds:Start()

local combat = require(script.Combat.CombatService)
local maid = Maid.new()
maid:GiveTask(script.Destroying:Connect(function()
	rounds:Destroy()
	combat:Destroy()
	maid:Destroy()
end))

print("[demo] combat and round services running")
