-- Profile data lifecycle example (ProfileService-style pattern)
-- Loaded once, locked to one session, reconciled, saved deliberately.

local ProfileService = require(game.ServerScriptService.ProfileService)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ProfileStore = ProfileService.GetProfileStore(
	"PlayerData",
	{
		Coins = 0,
		Inventory = {},
		Stats = { Wins = 0, Losses = 0 },
		Settings = { Music = true, Sfx = true },
	}
)

local Profiles = {}
local Replica = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ProfileReplica")

local function onPlayerAdded(player)
	local profile = ProfileStore:LoadProfileAsync("Player_" .. player.UserId, "ForceLoad")
	if not profile then
		player:Kick("Could not load your data. Please rejoin.")
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile:ListenToRelease(function()
		Profiles[player] = nil
		player:Kick("Your session ended on another server.")
	end)

	if player:IsDescendantOf(game.Players) then
		Profiles[player] = profile
		-- Send a sanitized replica to the client; never send the raw profile.
		Replica:FireClient(player, {
			Coins = profile.Data.Coins,
			Inventory = profile.Data.Inventory,
			Settings = profile.Data.Settings,
		})
	else
		profile:Release()
	end
end

local function onPlayerRemoving(player)
	local profile = Profiles[player]
	if profile then profile:Release() end
end

game.Players.PlayerAdded:Connect(onPlayerAdded)
game.Players.PlayerRemoving:Connect(onPlayerRemoving)

return Profiles
