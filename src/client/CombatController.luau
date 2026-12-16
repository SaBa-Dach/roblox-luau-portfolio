--!strict
--- @module CombatController
--- Owns local input bindings and reports intent; the client never chooses a hit.
-- Client combat input. This script sends attack intent only: no target, no
-- damage values, no hit result. The server decides everything else.
-- Local cooldown gating exists only to avoid spamming the remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Maid = require(Shared:WaitForChild("Maid"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local attackRequest = remotes:WaitForChild("AttackRequest") :: RemoteEvent
local combatFeedback = remotes:WaitForChild("CombatFeedback") :: RemoteEvent

local player = Players.LocalPlayer
local REQUEST_INTERVAL = 0.25
local nextRequestAt = 0
local maid = Maid.new()

local function requestAttack()
	local now = os.clock()
	if now < nextRequestAt then
		return
	end
	nextRequestAt = now + REQUEST_INTERVAL
	attackRequest:FireServer()
end

maid:GiveTask(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end
	local inputType = input.UserInputType
	if
		inputType == Enum.UserInputType.MouseButton1
		or inputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonR1
	then
		requestAttack()
	end
end))

-- All feedback is server-driven. Hook UI flashes, sounds and local knockback
-- impulses here; never subtract health from this event.
maid:GiveTask(combatFeedback.OnClientEvent:Connect(function(feedback: { [string]: unknown })
	if feedback.ok ~= true then
		return
	end
	if feedback.attacker == player then
		-- feedback.knockback holds the server-approved knockback for this hit.
	elseif feedback.target == player then
		-- feedback.damage was already applied on the server.
	end
end))

return maid
