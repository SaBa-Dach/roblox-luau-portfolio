--!strict
--- @module ProfileManager
--- Adapts ProfileStore's single-writer sessions to the Roblox player lifecycle.
--- Store API: https://github.com/MadStudioRoblox/ProfileStore/blob/main/docs/api.md
-- Session lifecycle adapter for ProfileStore. The external store owns retries,
-- autosaves and UpdateAsync session locking; this layer owns player lifetime.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Maid = require(Shared:WaitForChild("Maid"))
local Signal = require(Shared:WaitForChild("Signal"))

export type ProfileData = { [string]: unknown }

export type Profile = {
	Data: ProfileData,
	AddUserId: (self: Profile, userId: number) -> (),
	Reconcile: (self: Profile) -> (),
	IsActive: (self: Profile) -> boolean,
	EndSession: (self: Profile) -> (),
	OnSessionEnd: RBXScriptSignal,
}

export type ProfileStore = {
	StartSessionAsync: (
		self: ProfileStore,
		key: string,
		params: { Cancel: () -> boolean }
	) -> Profile?,
}

export type Options = {
	Store: ProfileStore,
	KeyPrefix: string?,
}

export type ProfileManager = {
	_store: ProfileStore,
	_keyPrefix: string,
	_loading: { [Player]: boolean },
	_started: boolean,
	_destroyed: boolean,
	_profiles: { [Player]: Profile },
	_profileConnections: { [Player]: RBXScriptConnection },
	_maid: Maid.Maid,
	ProfileLoaded: Signal.Signal,
	ProfileReleased: Signal.Signal,
	_load: (self: ProfileManager, player: Player) -> (),
	Start: (self: ProfileManager) -> (),
	Get: (self: ProfileManager, player: Player) -> Profile?,
	Release: (self: ProfileManager, player: Player) -> (),
	Stop: (self: ProfileManager) -> (),
	Destroy: (self: ProfileManager) -> (),
}

local ProfileManager = {}
ProfileManager.__index = ProfileManager

function ProfileManager.new(options: Options): ProfileManager
	assert(options.Store ~= nil, "options.Store is required")
	return setmetatable({
		_store = options.Store,
		_keyPrefix = options.KeyPrefix or "Player_",
		_profiles = {} :: { [Player]: Profile },
		_profileConnections = {} :: { [Player]: RBXScriptConnection },
		_loading = {} :: { [Player]: boolean },
		_started = false,
		_destroyed = false,
		_maid = Maid.new(),
		ProfileLoaded = Signal.new(),
		ProfileReleased = Signal.new(),
	}, ProfileManager) :: ProfileManager
end

function ProfileManager._load(self: ProfileManager, player: Player): ()
	if self._loading[player] or self._profiles[player] ~= nil or not self._started or self._destroyed then
		return
	end
	self._loading[player] = true

	-- Cancel ends a potentially long datastore wait as soon as this player leaves.
	-- pcall resets the loading guard even if the store adapter throws; joining
	-- with empty data after a persistence failure could overwrite a valid profile.
	local succeeded, result = pcall(function(): Profile?
		return self._store:StartSessionAsync(self._keyPrefix .. tostring(player.UserId), {
			Cancel = function(): boolean
				return not self._started or not player:IsDescendantOf(Players)
			end,
		})
	end)
	self._loading[player] = nil
	if not succeeded then
		warn(`Profile session request failed for user {player.UserId}: {result}`)
		if player:IsDescendantOf(Players) then
			player:Kick("Your data session could not be opened safely. Please rejoin.")
		end
		return
	end
	local profile = result :: Profile?

	if profile == nil then
		if player:IsDescendantOf(Players) then
			player:Kick("Your data session could not be opened safely. Please rejoin.")
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()

	local sessionConnection = profile.OnSessionEnd:Connect(function()
		local wasLoaded = self._profiles[player] == profile
		self._profiles[player] = nil
		local connection = self._profileConnections[player]
		self._profileConnections[player] = nil
		if connection ~= nil then
			connection:Disconnect()
		end
		if wasLoaded then
			self.ProfileReleased:Fire(player)
		end
		if wasLoaded and player:IsDescendantOf(Players) then
			player:Kick("Your data session ended. Please rejoin.")
		end
	end)
	self._profileConnections[player] = sessionConnection

	-- A player can leave while StartSessionAsync yields; release instead of
	-- retaining a live session that has no owner in this server.
	if not player:IsDescendantOf(Players) or not self._started or self._destroyed then
		self._profileConnections[player] = nil
		sessionConnection:Disconnect()
		profile:EndSession()
		return
	end
	if not profile:IsActive() then
		self._profileConnections[player] = nil
		sessionConnection:Disconnect()
		if player:IsDescendantOf(Players) then
			player:Kick("Your data session ended while joining. Please rejoin.")
		end
		return
	end

	self._profiles[player] = profile
	self.ProfileLoaded:Fire(player, profile)
end

function ProfileManager:Start()
	if self._started or self._destroyed then
		return
	end
	self._started = true

	self._maid:GiveTask(Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(ProfileManager._load, self, player)
	end))
	self._maid:GiveTask(Players.PlayerRemoving:Connect(function(player: Player)
		self:Release(player)
	end))

	-- Covers players who arrived before this service started during a hot reload.
	for _, player in Players:GetPlayers() do
		task.spawn(ProfileManager._load, self, player)
	end
end

function ProfileManager:Get(player: Player): Profile?
	return self._profiles[player]
end

function ProfileManager:Release(player: Player)
	local profile = self._profiles[player]
	if profile == nil then
		return
	end
	self._profiles[player] = nil
	local connection = self._profileConnections[player]
	self._profileConnections[player] = nil
	if connection ~= nil then
		connection:Disconnect()
	end
	profile:EndSession()
	self.ProfileReleased:Fire(player)
end

function ProfileManager:Stop()
	if not self._started then
		return
	end
	self._started = false
	self._maid:DoCleaning()

	local activePlayers: { Player } = {}
	for player in self._profiles do
		table.insert(activePlayers, player)
	end
	for _, player in activePlayers do
		self:Release(player)
	end
end

function ProfileManager:Destroy()
	if self._destroyed then
		return
	end
	self:Stop()
	self._destroyed = true
	for _, connection in self._profileConnections do
		connection:Disconnect()
	end
	table.clear(self._profileConnections)
	self.ProfileLoaded:DisconnectAll()
	self.ProfileReleased:DisconnectAll()
	self._maid:Destroy()
end

-- Create the store once with `ProfileStore.New(name, template)`, then inject it:
--   local manager = ProfileManager.new({ Store = playerStore })
-- The template belongs to ProfileStore so Reconcile remains versioned centrally.

return ProfileManager
