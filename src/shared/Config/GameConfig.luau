--!strict
local Types = require(script.Parent.Parent.Types)

local DEFAULT_DATA: Types.PlayerData = {
	Version = 6,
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
	Daily = { Day = -1, Seconds = 0, Claimed = 0 },
	Effect = "standard",
	Effects = {},
	Mop = { Spots = 0, Upgrades = {}, HourStart = 0, HourEarned = 0 },
	Pipes = { Fixed = 0, Upgrades = {} },
	Passes = {},
	Receipts = {},
}

return table.freeze({
	DataStoreName = "PlayerData_v1",
	RankingStoreName = "LifetimeCoinsEarned_v1",
	DataSchemaVersion = 6,
	DefaultData = table.freeze(DEFAULT_DATA),
	AutosaveInterval = 45,
	SessionLockSeconds = 90,
	LoadWaitSeconds = 30,
	SaveRetryAttempts = 6,
	FailedSaveRetryInterval = 10,
	MaxPlayers = 6,
	OrderPrice = 2500,
	-- Off: no guide hints are sent and TutorialDone is left untouched. Set true to bring the tutorial back.
	TutorialEnabled = false,
})
