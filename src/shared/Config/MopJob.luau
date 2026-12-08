--!strict
-- Mopping job content: rewards, spot kinds, mop upgrades and milestones.
-- Server physics of scrubbing (radii, distances, anti-cheat limits) live in server/Config/Rules.luau (Mop).
export type SpotKind = {
	Key: string,
	-- Pieces of mud in the spot and how many mop passes each piece needs.
	Chunks: number,
	Passes: number,
	Reward: number,
	-- Chance in percent that a new spot is of this kind; the first kind takes the rest.
	Chance: number,
	-- Seconds to clean a rush spot; after that it pays like a normal one.
	Seconds: number?,
	-- Darker mud for stubborn spots.
	Tint: Color3?,
}

export type Upgrade = {
	Key: string,
	Name: string,
	-- {value} is replaced with the effect of the next level.
	Details: string,
	Costs: { number },
	Step: number,
}

export type Milestone = { Spots: number, Coins: number, Effect: string? }

local MopJob = {}

-- Reward of a spot at laboratory level 1: Base, +Bonus every StreakStep spots of one shift, up to Max.
-- It is multiplied by order price / ReferencePrice, so the job keeps its weight at higher levels.
MopJob.Reward = {
	Base = 40,
	Bonus = 20,
	StreakStep = 5,
	Max = 120,
	ReferencePrice = 2500,
	-- After earning HourCap order prices within an hour-long window, rewards are multiplied by CapFactor.
	-- The window starts with the first reward and is saved with the player, so rejoining does not reset it.
	HourCap = 4,
	CapFactor = 0.1,
	WindowSeconds = 3600,
}

MopJob.Spots = {
	{ Key = "normal", Chunks = 10, Passes = 1, Reward = 1, Chance = 0 },
	{ Key = "big", Chunks = 16, Passes = 1, Reward = 1.5, Chance = 20 },
	{ Key = "stubborn", Chunks = 10, Passes = 2, Reward = 1.3, Chance = 20, Tint = Color3.fromRGB(70, 48, 30) },
	{
		Key = "rush",
		Chunks = 8,
		Passes = 1,
		Reward = 2,
		Chance = 15,
		Seconds = 20,
		Tint = Color3.fromRGB(176, 112, 52),
	},
} :: { SpotKind }

-- The mop gets dirty after this many spots and scrubs at DirtyFactor until rinsed in the stand bucket.
MopJob.DirtyEvery = 5
MopJob.DirtyFactor = 0.5

MopJob.Upgrades = {
	{
		Key = "head",
		Name = "Широкая насадка",
		Details = "Насадка захватывает грязь шире: +{value} к радиусу",
		Costs = { 1500, 4000, 10000 },
		Step = 0.3,
	},
	{
		Key = "fiber",
		Name = "Впитывающий ворс",
		Details = "Каждый кусок грязи требует на {value}% меньше трения",
		Costs = { 1500, 4000, 10000 },
		Step = 0.12,
	},
	{
		Key = "soak",
		Name = "Пропитка",
		Details = "Швабра пачкается на {value} пятна позже",
		Costs = { 1500, 4000, 10000 },
		Step = 2,
	},
} :: { Upgrade }

MopJob.Milestones = {
	{ Spots = 50, Coins = 1000 },
	{ Spots = 250, Coins = 5000 },
	{ Spots = 1000, Coins = 20000, Effect = "clean" },
} :: { Milestone }

return table.freeze(MopJob)
