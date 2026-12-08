--!strict
-- Pipe repair job content: rewards, leak kinds, puzzle tiers, wrench upgrades and milestones.
-- Server limits (distances, minimum solving time, anti-cheat) live in server/Config/Rules.luau (Pipes).
export type LeakKind = {
	Key: string,
	Reward: number,
	-- Chance in percent that a new leak is of this kind; the first kind takes the rest.
	Chance: number,
	-- Added to the grid size of the current tier.
	SizeBonus: number,
	-- Added to the percent of rusty tiles of the current tier.
	Rusty: number,
	-- Seconds to fix a rush leak for the full reward; after that it pays like a normal one.
	Seconds: number?,
}

-- Fixed is the number of leaks fixed in total at which the tier starts.
export type Tier = { Fixed: number, Size: number, Rusty: number }

export type Upgrade = {
	Key: string,
	Name: string,
	-- {value} is replaced with the effect of the next level.
	Details: string,
	Costs: { number },
	Step: number,
}

export type Milestone = { Fixed: number, Coins: number }

local PipeJob = {}

-- Reward of a leak at laboratory level 1: Base, +Bonus every StreakStep leaks of one shift, up to Max.
-- It is multiplied by order price / ReferencePrice. The hourly income window is shared with the mopping
-- job (PlayerData.Mop.HourStart/HourEarned), so switching jobs does not double the cap.
PipeJob.Reward = {
	Base = 40,
	Bonus = 20,
	StreakStep = 5,
	Max = 120,
	ReferencePrice = 2500,
	HourCap = 4,
	CapFactor = 0.1,
}

PipeJob.Leaks = {
	{ Key = "normal", Reward = 1, Chance = 0, SizeBonus = 0, Rusty = 0 },
	{ Key = "big", Reward = 1.5, Chance = 20, SizeBonus = 1, Rusty = 0 },
	{ Key = "rusty", Reward = 1.3, Chance = 20, SizeBonus = 0, Rusty = 40 },
	{ Key = "rush", Reward = 2, Chance = 15, SizeBonus = 0, Rusty = 0, Seconds = 25 },
} :: { LeakKind }

-- The puzzle grows with experience; the largest grid is MaxSize (its answer must fit a remote argument).
PipeJob.Tiers = {
	{ Fixed = 0, Size = 3, Rusty = 0 },
	{ Fixed = 30, Size = 4, Rusty = 15 },
	{ Fixed = 120, Size = 5, Rusty = 30 },
} :: { Tier }
PipeJob.MaxSize = 6

PipeJob.Upgrades = {
	{
		Key = "gauge",
		Name = "Манометр",
		Details = "Подсказка выправляет неверную трубу: {value} на каждую протечку",
		Costs = { 1500, 4000, 10000 },
		Step = 1,
	},
	{
		Key = "oil",
		Name = "Антикоррозийная смазка",
		Details = "Ржавых кусков на {value}% меньше",
		Costs = { 1500, 4000, 10000 },
		Step = 0.3,
	},
	{
		Key = "timer",
		Name = "Запас времени",
		Details = "Ещё {value} с на срочную протечку",
		Costs = { 1500, 4000, 10000 },
		Step = 5,
	},
} :: { Upgrade }

PipeJob.Milestones = {
	{ Fixed = 25, Coins = 1000 },
	{ Fixed = 100, Coins = 5000 },
	{ Fixed = 400, Coins = 20000 },
} :: { Milestone }

return table.freeze(PipeJob)
