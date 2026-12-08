--!strict
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.GameConfig)
local TableUtil = require(ReplicatedStorage.Shared.Util.TableUtil)
local Types = require(ReplicatedStorage.Shared.Types)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local DailyLogic = require(script.Parent.Parent.Gameplay.DailyLogic)
local SaveRecord = require(script.Parent.Parent.Gameplay.SaveRecord)

type Profile = {
	Data: Types.PlayerData,
	Store: DataStore?,
	Busy: boolean,
	Closing: boolean,
	Ranked: number,
	SessionId: string,
}
type FailedSave = { Data: Types.PlayerData, SessionId: string, Store: DataStore }
local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local failedSaves: { [number]: FailedSave } = {}
local studioProgress: { [number]: Types.PlayerData } = {}
local store: DataStore?
local ordered: OrderedDataStore?
local shuttingDown = false
local shutdownDeadline = math.huge
local pendingLoads = 0
local PlayerDataService = {}

local function keyFor(userId: number): string
	return `player_{userId}`
end

local function retry(fn: () -> any, attempts: number?, onFail: ((attempt: number, err: any) -> ())?): (boolean, any)
	local total = attempts or 3
	local result: any
	for attempt = 1, total do
		local ok
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		if onFail then
			onFail(attempt, result)
		end
		-- Backoff 1, 2, 4, 8, 8... s; never sleep past the server shutdown deadline.
		local delay = math.min(2 ^ (attempt - 1), 8)
		if attempt >= total or os.clock() + delay >= shutdownDeadline then
			break
		end
		task.wait(delay)
	end
	return false, result
end

-- Writes a queued snapshot while the old session still owns the lock.
-- Returns "saved", "lost" (the lock is gone: drop it, with the reason) or "error" (try again later).
local function flushFailed(userId: number, entry: FailedSave): (string, string?)
	local reason: string? = nil
	local ok, result = pcall(function()
		reason = nil
		return entry.Store:UpdateAsync(keyFor(userId), function(previous)
			if not (previous and previous.Session and previous.Session.Id == entry.SessionId) then
				reason = if previous == nil
					then "no record in the store"
					elseif previous.Session == nil then "lock was already released"
					else "another session took over the lock"
				return nil
			end
			return { Data = entry.Data, Session = nil }, { userId }
		end)
	end)
	if not ok then
		return "error"
	end
	if result then
		return "saved"
	end
	return "lost", reason
end

local function migrate(saved: any): Types.PlayerData
	if saved == nil then
		return TableUtil.deepCopy(Config.DefaultData)
	end
	if (saved.Version or 1) < 2 then
		if not saved.Coins or saved.Coins == 0 then
			saved.Coins = Config.DefaultData.Coins
		end
		saved.Version = 2
	end
	-- v3 adds Mop (mopping job progress); reconcile below fills it in.
	if saved.Version < 3 then
		saved.Version = 3
	end
	-- v4 adds Passes and Receipts (Robux purchases); reconcile below fills them in.
	if saved.Version < 4 then
		saved.Version = 4
	end
	-- v5 replaces DailyClaim with Daily (playtime rewards).
	if saved.Version < 5 then
		DailyLogic.fromLegacy(saved)
		saved.Version = 5
	end
	-- v6 adds Pipes (pipe repair job progress); reconcile below fills it in.
	if saved.Version < 6 then
		saved.Version = 6
	end
	return TableUtil.reconcile(saved, Config.DefaultData) :: Types.PlayerData
end

local function useCloudInStudio(): boolean
	return game.PlaceId ~= 0 and Workspace:GetAttribute("UseCloudDataInStudio") == true
end

local function load(player: Player): ()
	local sessionId = HttpService:GenerateGUID(false)
	local memoryOnly = RunService:IsStudio() and (not useCloudInStudio() or player.UserId <= 0)
	local currentStore = if memoryOnly then nil else store
	if currentStore == nil and not memoryOnly then
		player:Kick(Texts.storageUnavailable)
		return
	end
	local data = if memoryOnly then migrate(studioProgress[player.UserId]) else migrate(nil)
	if currentStore then
		local deadline = os.clock() + Config.LoadWaitSeconds
		local queued = failedSaves[player.UserId]
		local busy = false
		local unreadable: string? = nil
		repeat
			local ok, saved = retry(function()
				busy = false
				unreadable = nil
				return currentStore:UpdateAsync(keyFor(player.UserId), function(previous)
					local verdict, detail = SaveRecord.inspect(
						previous,
						if queued then queued.SessionId else nil,
						sessionId,
						os.time(),
						Config.DataSchemaVersion
					)
					if verdict == "unreadable" then
						unreadable = detail
						return nil
					elseif verdict == "busy" then
						busy = true
						return nil
					end
					-- A snapshot that failed to save earlier on this server is newer than the store.
					local lock = if previous then previous.Session else nil
					local ownQueued = queued ~= nil and lock ~= nil and lock.Id == queued.SessionId
					local raw = if ownQueued and queued
						then queued.Data
						elseif type(previous) == "table" then previous.Data or previous
						else nil
					return {
						Data = migrate(raw),
						Session = { Id = sessionId, Expires = os.time() + Config.SessionLockSeconds },
					}, {
						player.UserId,
					}
				end)
			end)
			if ok and saved then
				data = saved.Data
				failedSaves[player.UserId] = nil
				break
			end
			if ok and unreadable then
				-- Waiting cannot fix this; refuse to overwrite the record and leave at once.
				warn(`[PlayerDataService] Cannot load {player.UserId}: {unreadable}`)
				player:Kick(Texts.loadFailed)
				return
			end
			if not ok or os.clock() >= deadline or player.Parent ~= Players or shuttingDown then
				if ok and busy then
					warn(
						`[PlayerDataService] Session lock of {player.UserId} is still held after {Config.LoadWaitSeconds}s`
					)
				end
				player:Kick(if ok and busy then Texts.sessionBusy else Texts.loadFailed)
				return
			end
			task.wait(2)
		until false
	end
	if player.Parent ~= Players or shuttingDown then
		if currentStore then
			retry(function()
				return currentStore:UpdateAsync(keyFor(player.UserId), function(previous)
					if previous and previous.Session and previous.Session.Id == sessionId then
						previous.Session = nil
						return previous, { player.UserId }
					end
					return nil
				end)
			end)
		end
		return
	end
	if memoryOnly then
		studioProgress[player.UserId] = nil
	end
	profiles[player] =
		{ Data = data, Store = currentStore, Busy = false, Closing = false, Ranked = 0, SessionId = sessionId }
end

-- Returns whether this snapshot reached the store (always true without a store, as in Studio).
local function save(player: Player, closing: boolean): boolean
	local profile = profiles[player]
	if not profile or profile.Closing then
		return false
	end
	if closing then
		profile.Closing = true
		while profile.Busy do
			task.wait()
		end
	elseif profile.Busy then
		return false
	end
	profile.Busy = true
	local currentStore = profile.Store
	local snapshot = TableUtil.deepCopy(profile.Data)
	local saved = currentStore == nil
	if currentStore then
		local attempts = if closing then Config.SaveRetryAttempts else 3
		local ok, result = retry(
			function()
				return currentStore:UpdateAsync(keyFor(player.UserId), function(previous)
					if not (previous and previous.Session and previous.Session.Id == profile.SessionId) then
						return nil
					end
					local lock = if closing
						then nil
						else { Id = profile.SessionId, Expires = os.time() + Config.SessionLockSeconds }
					return { Data = snapshot, Session = lock }, { player.UserId }
				end)
			end,
			attempts,
			function(attempt, err)
				warn(`[PlayerDataService] save failed userId={player.UserId} attempt={attempt}/{attempts}: {err}`)
			end
		)
		if not ok then
			if closing then
				failedSaves[player.UserId] = { Data = snapshot, SessionId = profile.SessionId, Store = currentStore }
				warn(`[PlayerDataService] userId={player.UserId} queued for background retry`)
			end
		elseif not result then
			warn(`[PlayerDataService] userId={player.UserId} LOST: another session owns the lock, the save was skipped`)
			if not closing then
				player:Kick(Texts.sessionEnded)
			end
		else
			saved = true
		end
		if saved and ordered and snapshot.Earned > profile.Ranked then
			local leaderboard = ordered
			local ranked, err = pcall(function()
				leaderboard:UpdateAsync(tostring(player.UserId), function(previous)
					return math.max(previous or 0, snapshot.Earned)
				end)
			end)
			if ranked then
				profile.Ranked = snapshot.Earned
			else
				warn(`[PlayerDataService] Failed to update the ranking: {err}`)
			end
		end
	elseif closing then
		studioProgress[player.UserId] = snapshot
	end
	profile.Busy = false
	if closing then
		profiles[player] = nil
	end
	return saved
end

function PlayerDataService:Init(): ()
	if RunService:IsStudio() and not useCloudInStudio() then
		return
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		store = result
	else
		warn(`[PlayerDataService] DataStore unavailable: {result}`)
	end
	local rankingOk, rankingStore = pcall(function()
		return DataStoreService:GetOrderedDataStore(Config.RankingStoreName)
	end)
	if rankingOk then
		ordered = rankingStore
	else
		warn(`[PlayerDataService] Ranking store unavailable: {rankingStore}`)
	end
end

local function loadProfile(player: Player): ()
	if shuttingDown or loading[player] or profiles[player] or player.Parent ~= Players then
		return
	end
	loading[player] = true
	pendingLoads += 1
	local ok, err = pcall(load :: (Player) -> any, player)
	pendingLoads -= 1
	loading[player] = nil
	if not ok and player.Parent == Players then
		warn(`[PlayerDataService] Failed to prepare the profile of {player.UserId}: {err}`)
		player:Kick(Texts.loadFailed)
	end
end

function PlayerDataService:Start(): ()
	Players.PlayerAdded:Connect(loadProfile)
	Players.PlayerRemoving:Connect(function(player)
		loading[player] = nil
		save(player, true)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadProfile, player)
	end
	task.spawn(function()
		while not shuttingDown do
			task.wait(Config.FailedSaveRetryInterval)
			for userId, entry in failedSaves do
				local result, reason = flushFailed(userId, entry)
				if result == "saved" then
					failedSaves[userId] = nil
					warn(`[PlayerDataService] userId={userId} saved after background retry`)
				elseif result == "lost" then
					failedSaves[userId] = nil
					warn(`[PlayerDataService] userId={userId} LOST: snapshot discarded, {reason}`)
				end
			end
		end
	end)
	game:BindToClose(function()
		shuttingDown = true
		shutdownDeadline = os.clock() + 27
		for player in profiles do
			task.spawn(save, player, true)
		end
		while (next(profiles) or pendingLoads > 0) and os.clock() < shutdownDeadline do
			task.wait(0.1)
		end
		-- Flush the queue in parallel so one slow request cannot starve the others.
		local flushing = 0
		for userId, entry in failedSaves do
			flushing += 1
			task.spawn(function()
				local result, reason = flushFailed(userId, entry)
				if result == "saved" then
					failedSaves[userId] = nil
				elseif result == "lost" then
					failedSaves[userId] = nil
					warn(`[PlayerDataService] userId={userId} LOST: snapshot discarded, {reason}`)
				end
				flushing -= 1
			end)
		end
		local flushDeadline = shutdownDeadline + 2
		while flushing > 0 and os.clock() < flushDeadline do
			task.wait(0.1)
		end
		for userId in failedSaves do
			warn(`[PlayerDataService] userId={userId} DROPPED: server closing, progress not saved`)
		end
	end)
	while not shuttingDown do
		task.wait(Config.AutosaveInterval)
		for player in profiles do
			task.spawn(save, player, false)
		end
	end
end

function PlayerDataService:Get(player: Player): Types.PlayerData?
	local profile = profiles[player]
	return if profile and not profile.Closing then profile.Data else nil
end

function PlayerDataService:Update(player: Player, mutator: (data: Types.PlayerData) -> ()): ()
	local profile = profiles[player]
	local data = if profile and not profile.Closing then profile.Data else nil
	if data then
		mutator(data)
	end
end

-- Saves the profile now and reports whether it reached the store. Used before a paid purchase is confirmed.
function PlayerDataService:Flush(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local deadline = os.clock() + 15
	while profile.Busy and os.clock() < deadline do
		task.wait(0.1)
	end
	return save(player, false)
end

function PlayerDataService:GetRanking(): { { Key: string, Value: number } }?
	local leaderboard = ordered
	if not leaderboard then
		return nil
	end
	local ok, result = pcall(function()
		return leaderboard:GetSortedAsync(false, 10):GetCurrentPage()
	end)
	if not ok then
		warn(`[PlayerDataService] Failed to read the ranking: {result}`)
		return nil
	end
	local entries = {}
	for _, entry in result do
		table.insert(entries, { Key = entry.key, Value = entry.value })
	end
	return entries
end

return PlayerDataService
