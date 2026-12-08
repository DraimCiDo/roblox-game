--!strict
export type Item = { Id: string, Kind: string, Quality: number }
export type Loot = { Item: Item, X: number, Z: number }
export type Stage = "queued" | "delivery" | "sealed" | "open" | "clear"
export type Order = {
	Id: string,
	Kind: string,
	Variant: boolean,
	Stage: Stage,
	Deadline: number,
	Progress: number,
	Target: number,
	DialStarted: number,
	Loot: { Loot },
}

export type PlayerData = {
	Version: number,
	Coins: number,
	Earned: number,
	Opened: number,
	TutorialDone: boolean,
	-- Громкость звуков интерфейса и мира, 0..1.
	VolumeUi: number,
	VolumeWorld: number,
	StarterGranted: boolean,
	Inventory: { Item },
	Collections: { [string]: Item },
	Displays: { [string]: Item },
	Perks: { [string]: number },
	Orders: { Order },
	-- Playtime reward progress of the current UTC day.
	Daily: DailyProgress,
	-- Выбранный эффект выпадения и купленные эффекты.
	Effect: string,
	Effects: { [string]: boolean },
	-- Mopping job: spots cleaned over all time and bought mop upgrade levels.
	Mop: MopProgress,
	-- Pipe repair job: leaks fixed over all time and bought wrench upgrade levels.
	Pipes: PipeProgress,
	-- Game passes owned by the player (offer keys of Config/Monetization) and the latest handled purchase ids.
	Passes: { [string]: boolean },
	Receipts: { string },
}

-- Day is the UTC day number, Seconds the active play time of that day (capped at the last step),
-- Claimed how many steps of DailyRewards.Steps were already paid out.
export type DailyProgress = { Day: number, Seconds: number, Claimed: number }

-- Seconds is the server value as of AsOf (server time); the client adds the time since while Counting is true.
export type DailyView = {
	Day: number,
	Seconds: number,
	Claimed: number,
	AsOf: number,
	Counting: boolean,
	Rewards: { number },
}

-- HourStart (os.time) and HourEarned describe the current hourly earning window of the job.
export type MopProgress = { Spots: number, Upgrades: { [string]: number }, HourStart: number, HourEarned: number }

export type PipeProgress = { Fixed: number, Upgrades: { [string]: number } }

export type View = {
	Coins: number,
	Earned: number,
	Opened: number,
	OrderPrice: number,
	VolumeUi: number,
	VolumeWorld: number,
	Inventory: { Item },
	Collections: { [string]: Item },
	Displays: { [string]: Item },
	Perks: { [string]: number },
	Orders: number,
	OrderStage: Stage?,
	OrderKind: string?,
	OrderVariant: boolean?,
	OrderProgress: number?,
	OrderGoal: number?,
	OrderDeadline: number?,
	RemainingLoot: number,
	Prices: { [string]: number },
	Daily: DailyView,
	Effect: string,
	Effects: { [string]: boolean },
	Mop: MopProgress,
	Pipes: PipeProgress,
	Passes: { [string]: boolean },
}

return {}
