--!strict
local Types = require(script.Parent.Parent.Types)

local DEFAULT_DATA: Types.PlayerData = {
	Version = 3,
	Coins = 2500,
	Earned = 0,
	Opened = 0,
	TutorialDone = false,
	VolumeUi = 0.6,
	VolumeWorld = 0.6,
	StarterGranted = false,
	Inventory = {},
	Collections = {},
	Displays = {},
	Perks = {},
	Orders = {},
	DailyClaim = -1,
	Effect = "standard",
	Effects = {},
	Mop = { Spots = 0, Upgrades = {}, HourStart = 0, HourEarned = 0 },
}

return table.freeze({
	DataStoreName = "PlayerData_v1",
	RankingStoreName = "LifetimeCoinsEarned_v1",
	DataSchemaVersion = 3,
	DefaultData = table.freeze(DEFAULT_DATA),
	AutosaveInterval = 45,
	SessionLockSeconds = 180,
	LoadWaitSeconds = 30,
	SaveRetryAttempts = 6,
	FailedSaveRetryInterval = 10,
	MaxPlayers = 6,
	OrderPrice = 2500,
	DailySeconds = 900,
})
