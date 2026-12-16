--!strict
-- Profile lifecycle wrapper around ProfileService / ProfileStore.
--
-- The store is injected by the caller (see the example at the bottom of this
-- comment), so this module owns only the session rules:
--   * retry loading before kicking
--   * lock the profile to one server session
--   * reconcile missing template fields
--   * handle the player leaving while the profile is still loading
--   * release cleanly and kick when another server takes over the session

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Signal"))

export type Options = {
	Store: any,
	Template: { [string]: any },
	KeyPrefix: string?,
	MaxAttempts: number?,
	RetryDelay: number?,
}

local ProfileManager = {}
ProfileManager.__index = ProfileManager

function ProfileManager.new(options: Options)
	assert(options ~= nil and options.Store ~= nil, "options.Store is required")
	assert(type(options.Template) == "table", "options.Template is required")

	local self = setmetatable({
		_store = options.Store,
		_template = options.Template,
		_keyPrefix = options.KeyPrefix or "Player_",
		_maxAttempts = options.MaxAttempts or 5,
		_retryDelay = options.RetryDelay or 5,
		_profiles = {} :: { [Player]: any },
		_loading = {} :: { [Player]: boolean },
		_connections = {} :: { RBXScriptConnection },
		ProfileLoaded = Signal.new(),
		ProfileReleased = Signal.new(),
	}, ProfileManager)

	return self
end

function ProfileManager:_load(player: Player)
	if self._loading[player] or self._profiles[player] ~= nil then
		return
	end
	self._loading[player] = true

	local key = self._keyPrefix .. tostring(player.UserId)
	local profile = nil

	for attempt = 1, self._maxAttempts do
		profile = self._store:LoadProfileAsync(key, "ForceLoad")
		if profile ~= nil then
			break
		end
		if not player:IsDescendantOf(Players) then
			self._loading[player] = nil
			return
		end
		if attempt < self._maxAttempts then
			task.wait(self._retryDelay)
		end
	end

	self._loading[player] = nil

	if profile == nil then
		player:Kick("Your data could not be loaded. Please rejoin.")
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	profile:ListenToRelease(function()
		self._profiles[player] = nil
		self.ProfileReleased:Fire(player)
		if player:IsDescendantOf(Players) then
			player:Kick("Your session was opened on another server.")
		end
	end)

	-- The player may have left while LoadProfileAsync was yielding.
	if not player:IsDescendantOf(Players) then
		profile:Release()
		return
	end

	self._profiles[player] = profile
	self.ProfileLoaded:Fire(player, profile)
end

function ProfileManager:Start()
	table.insert(self._connections, Players.PlayerAdded:Connect(function(player: Player)
		self:_load(player)
	end))
	table.insert(self._connections, Players.PlayerRemoving:Connect(function(player: Player)
		self:Release(player)
	end))

	-- Covers players that joined before Start ran (Studio play solo, hot reload).
	for _, player in Players:GetPlayers() do
		task.spawn(function()
			self:_load(player)
		end)
	end
end

function ProfileManager:Get(player: Player): any?
	return self._profiles[player]
end

function ProfileManager:Release(player: Player)
	local profile = self._profiles[player]
	if profile ~= nil then
		self._profiles[player] = nil
		profile:Release()
	end
end

function ProfileManager:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)

	local pending: { Player } = {}
	for player in self._profiles do
		table.insert(pending, player)
	end
	for _, player in pending do
		self:Release(player)
	end
end

-- Usage inside your own bootstrap:
--
--   local ProfileService = require(ServerScriptService.ProfileService)
--   local ProfileManager = require(script.Parent.ProfileManager)
--   local store = ProfileService.GetProfileStore("PlayerData", Template)
--   local profiles = ProfileManager.new({ Store = store, Template = Template })
--   profiles:Start()
--   profiles.ProfileLoaded:Connect(function(player, profile)
--       -- reconcile shop state from profile.Data here
--   end)

return ProfileManager
