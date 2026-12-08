--!strict
-- Pure rules of the pipe repair job: rewards, leak kinds, puzzle size, upgrade effects and milestones.
-- No instances here, so tests/pipes.luau can check it under Lune.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PipeJob = require(ReplicatedStorage.Shared.Config.PipeJob)

local PipeLogic = {}

export type Stats = { Hints: number, RustFactor: number, ExtraSeconds: number }
export type Plan = { Size: number, RustyPercent: number }

local R = PipeJob.Reward

-- Streak part of the reward for the n-th leak of one shift, before any multiplier.
function PipeLogic.streakReward(count: number): number
	local steps = math.floor((math.max(count, 1) - 1) / R.StreakStep)
	return math.min(R.Base + steps * R.Bonus, R.Max)
end

-- Leaks left until the streak reward grows after `count` fixed leaks; nil once it is at the maximum.
function PipeLogic.nextBonusIn(count: number): number?
	if PipeLogic.streakReward(count + 1) >= R.Max then
		return nil
	end
	return R.StreakStep - count % R.StreakStep
end

-- Coins for the n-th leak: streak × leak kind × order price scale, cut past the hourly cap.
-- hourEarned comes from MopLogic.hourEarned: both jobs share one window.
function PipeLogic.reward(count: number, kindReward: number, orderPrice: number, hourEarned: number): number
	local value = PipeLogic.streakReward(count) * kindReward * orderPrice / R.ReferencePrice
	if hourEarned >= R.HourCap * orderPrice then
		value *= R.CapFactor
	end
	return math.max(1, math.round(value))
end

-- roll is a number from 0 to 100.
function PipeLogic.pickKind(roll: number): PipeJob.LeakKind
	local edge = 0
	for index = #PipeJob.Leaks, 2, -1 do
		local kind = PipeJob.Leaks[index]
		edge += kind.Chance
		if roll < edge then
			return kind
		end
	end
	return PipeJob.Leaks[1]
end

function PipeLogic.kind(key: string): PipeJob.LeakKind?
	for _, kind in PipeJob.Leaks do
		if kind.Key == key then
			return kind
		end
	end
	return nil
end

function PipeLogic.upgrade(key: string): PipeJob.Upgrade?
	for _, upgrade in PipeJob.Upgrades do
		if upgrade.Key == key then
			return upgrade
		end
	end
	return nil
end

-- Price of the next level, nil when the upgrade is unknown or maxed.
function PipeLogic.upgradeCost(key: string, level: number): number?
	local upgrade = PipeLogic.upgrade(key)
	return if upgrade then upgrade.Costs[level + 1] else nil
end

local function step(upgrades: { [string]: number }, key: string): number
	local upgrade = PipeLogic.upgrade(key)
	return if upgrade then upgrade.Step * (upgrades[key] or 0) else 0
end

function PipeLogic.stats(upgrades: { [string]: number }): Stats
	return {
		Hints = math.floor(step(upgrades, "gauge")),
		RustFactor = math.max(1 - step(upgrades, "oil"), 0),
		ExtraSeconds = step(upgrades, "timer"),
	}
end

function PipeLogic.tier(fixed: number): PipeJob.Tier
	local result = PipeJob.Tiers[1]
	for _, tier in PipeJob.Tiers do
		if fixed >= tier.Fixed then
			result = tier
		end
	end
	return result
end

-- Grid size and rusty share of the puzzle of one leak.
function PipeLogic.plan(kind: PipeJob.LeakKind, fixed: number, stats: Stats): Plan
	local tier = PipeLogic.tier(fixed)
	local rusty = math.min(tier.Rusty + kind.Rusty, 100) * stats.RustFactor
	return {
		Size = math.min(tier.Size + kind.SizeBonus, PipeJob.MaxSize),
		RustyPercent = math.floor(rusty + 0.5),
	}
end

-- Fastest believable time for an answer that needs `taps` taps; hints turn a tile without a tap.
function PipeLogic.minSeconds(taps: number, hints: number, minSeconds: number, tapSeconds: number): number
	return minSeconds + math.max(taps - hints, 0) * tapSeconds
end

-- Whether a leak fixed after `seconds` still pays the rush reward.
function PipeLogic.inTime(kind: PipeJob.LeakKind, seconds: number, stats: Stats, slack: number): boolean
	return kind.Seconds ~= nil and seconds <= kind.Seconds + stats.ExtraSeconds + slack
end

-- Milestones passed when the total of fixed leaks goes from `before` to `after`.
function PipeLogic.milestones(before: number, after: number): { PipeJob.Milestone }
	local reached = {}
	for _, milestone in PipeJob.Milestones do
		if before < milestone.Fixed and after >= milestone.Fixed then
			table.insert(reached, milestone)
		end
	end
	return reached
end

return PipeLogic
