--!strict
-- Pure rules of the mopping job: rewards, movement plausibility and upgrade effects.
-- No instances here, so tests/mop.luau can check it under Lune.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MopJob = require(ReplicatedStorage.Shared.Config.MopJob)
local Types = require(ReplicatedStorage.Shared.Types)

local MopLogic = {}

export type Stats = { Radius: number, Work: number, DirtyEvery: number }

local R = MopJob.Reward

-- Streak part of the reward for the n-th spot of one shift, before any multiplier.
function MopLogic.streakReward(count: number): number
	local steps = math.floor((math.max(count, 1) - 1) / R.StreakStep)
	return math.min(R.Base + steps * R.Bonus, R.Max)
end

-- Spots left until the streak reward grows after `count` cleaned spots; nil once it is at the maximum.
function MopLogic.nextBonusIn(count: number): number?
	if MopLogic.streakReward(count + 1) >= R.Max then
		return nil
	end
	return R.StreakStep - count % R.StreakStep
end

-- Coins for the n-th spot: streak × spot kind × order price scale, halved past the hourly cap.
function MopLogic.reward(count: number, kindReward: number, orderPrice: number, hourEarned: number): number
	local value = MopLogic.streakReward(count) * kindReward * orderPrice / R.ReferencePrice
	if hourEarned >= R.HourCap * orderPrice then
		value *= R.CapFactor
	end
	return math.max(1, math.round(value))
end

-- Coins the job paid within the current window; 0 once the window is over.
function MopLogic.hourEarned(mop: Types.MopProgress, time: number): number
	if time >= mop.HourStart + MopJob.Reward.WindowSeconds then
		return 0
	end
	return mop.HourEarned
end

-- Adds a payment to the window, starting a new one when the previous is over.
function MopLogic.recordEarned(mop: Types.MopProgress, amount: number, time: number): ()
	if time >= mop.HourStart + MopJob.Reward.WindowSeconds then
		mop.HourStart = time
		mop.HourEarned = 0
	end
	mop.HourEarned += amount
end

-- A character cannot move farther than its walk speed allows, with some slack for physics and lag.
function MopLogic.plausibleStep(
	distance: number,
	seconds: number,
	walkSpeed: number,
	tolerance: number,
	slack: number
): boolean
	return distance <= walkSpeed * math.max(seconds, 0) * tolerance + slack
end

-- roll is a number from 0 to 100.
function MopLogic.pickKind(roll: number): MopJob.SpotKind
	local edge = 0
	for index = #MopJob.Spots, 2, -1 do
		local kind = MopJob.Spots[index]
		edge += kind.Chance
		if roll < edge then
			return kind
		end
	end
	return MopJob.Spots[1]
end

function MopLogic.kind(key: string): MopJob.SpotKind?
	for _, kind in MopJob.Spots do
		if kind.Key == key then
			return kind
		end
	end
	return nil
end

function MopLogic.upgrade(key: string): MopJob.Upgrade?
	for _, upgrade in MopJob.Upgrades do
		if upgrade.Key == key then
			return upgrade
		end
	end
	return nil
end

-- Price of the next level, nil when the upgrade is unknown or maxed.
function MopLogic.upgradeCost(key: string, level: number): number?
	local upgrade = MopLogic.upgrade(key)
	return if upgrade then upgrade.Costs[level + 1] else nil
end

local function step(upgrades: { [string]: number }, key: string): number
	local upgrade = MopLogic.upgrade(key)
	return if upgrade then upgrade.Step * (upgrades[key] or 0) else 0
end

-- Scrub radius, work per piece of mud and spots until the mop gets dirty with the bought upgrades.
function MopLogic.stats(radius: number, work: number, upgrades: { [string]: number }): Stats
	return {
		Radius = radius + step(upgrades, "head"),
		Work = work * math.max(1 - step(upgrades, "fiber"), 0.1),
		DirtyEvery = MopJob.DirtyEvery + math.floor(step(upgrades, "soak")),
	}
end

-- Milestones passed when the total of cleaned spots goes from `before` to `after`.
function MopLogic.milestones(before: number, after: number): { MopJob.Milestone }
	local reached = {}
	for _, milestone in MopJob.Milestones do
		if before < milestone.Spots and after >= milestone.Spots then
			table.insert(reached, milestone)
		end
	end
	return reached
end

return MopLogic
