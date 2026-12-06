--!nocheck
-- Rules of the mopping job: rewards, the hourly cap, movement checks, spot kinds, upgrades and milestones.
--   lune run tests/mop.luau

local Harness = require("./harness")

local MopJob = Harness.require("ReplicatedStorage.Shared.Config.MopJob")
local MopLogic = Harness.require("ServerScriptService.Server.Gameplay.MopLogic")

local checks = 0

local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local R = MopJob.Reward
local PRICE = R.ReferencePrice

-- Streak: Base for the first StreakStep spots, then +Bonus each StreakStep, capped at Max.
expect(MopLogic.streakReward(1) == R.Base, "first spot pays the base")
expect(MopLogic.streakReward(R.StreakStep) == R.Base, "no bonus inside the first step")
expect(MopLogic.streakReward(R.StreakStep + 1) == R.Base + R.Bonus, "bonus after the first step")
expect(MopLogic.streakReward(10000) == R.Max, "streak is capped")
local previous = 0
for count = 1, 60 do
	local value = MopLogic.streakReward(count)
	expect(value >= previous, `streak never drops (spot {count})`)
	previous = value
end

-- Spots until the next bonus agree with the streak itself.
for count = 0, 40 do
	local left = MopLogic.nextBonusIn(count)
	local now = MopLogic.streakReward(count + 1)
	if left then
		expect(MopLogic.streakReward(count + left) == now, `no bonus before the promised spot ({count})`)
		expect(MopLogic.streakReward(count + left + 1) > now, `bonus arrives as promised ({count})`)
	else
		expect(now == R.Max, `no promise only at the maximum ({count})`)
	end
end

-- Reward: scales with the order price and the spot kind, halves past the hourly cap, never zero.
expect(MopLogic.reward(1, 1, PRICE, 0) == R.Base, "level 1 normal spot pays the base")
expect(MopLogic.reward(1, 1, PRICE * 4, 0) == R.Base * 4, "reward follows the order price")
expect(MopLogic.reward(1, 2, PRICE, 0) == R.Base * 2, "rush spot doubles the reward")
local capped = MopLogic.reward(100, 1, PRICE, R.HourCap * PRICE)
expect(capped == math.round(R.Max * R.CapFactor), "hourly cap reduces the reward")
expect(MopLogic.reward(100, 1, PRICE, R.HourCap * PRICE - 1) == R.Max, "cap starts exactly at the limit")
expect(MopLogic.reward(1, 0.01, 10, 0) >= 1, "reward is at least one coin")

-- Pace at level 1: the best streak, a normal spot every 6 s and the cap keep income below 20 000 coins an hour.
local window = R.HourCap * PRICE
expect(window + (R.WindowSeconds / 6 - window / R.Max) * R.Max * R.CapFactor < 20000, "hourly income is bounded")
expect(R.CapFactor <= 0.1, "past the cap the reward falls to about a tenth")

-- The hourly window is saved with the player: it survives rejoining and ends after WindowSeconds.
-- Times are os.time() values, far past the zero HourStart of a fresh save.
local T = 1800000000
local mop = { Spots = 0, Upgrades = {}, HourStart = 0, HourEarned = 0 }
expect(MopLogic.hourEarned(mop, T) == 0, "a fresh save has nothing earned")
MopLogic.recordEarned(mop, 30, T)
MopLogic.recordEarned(mop, 20, T + 500)
expect(mop.HourStart == T and mop.HourEarned == 50, "payments add up inside one window")
expect(MopLogic.hourEarned(mop, T + R.WindowSeconds - 1) == 50, "window still counts just before its end")
expect(MopLogic.hourEarned(mop, T + R.WindowSeconds) == 0, "window ends after WindowSeconds")
MopLogic.recordEarned(mop, 10, T + R.WindowSeconds)
expect(mop.HourStart == T + R.WindowSeconds and mop.HourEarned == 10, "a new window starts with the next payment")

-- Movement: walking pace passes, a teleport does not.
expect(MopLogic.plausibleStep(1.6, 0.1, 16, 1.5, 0.6), "walking step is fine")
expect(MopLogic.plausibleStep(2.9, 0.1, 16, 1.5, 0.6), "lag spike within slack is fine")
expect(not MopLogic.plausibleStep(10, 0.1, 16, 1.5, 0.6), "teleport is rejected")
expect(not MopLogic.plausibleStep(5, -1, 16, 1.5, 0.6), "negative time does not widen the limit")

-- Spot kinds: rolls cover every kind with its chance and the rest is normal.
local seen = {}
for roll = 0, 99.5, 0.5 do
	local kind = MopLogic.pickKind(roll)
	seen[kind.Key] = (seen[kind.Key] or 0) + 0.5
end
local special = 0
for index = 2, #MopJob.Spots do
	local kind = MopJob.Spots[index]
	expect(seen[kind.Key] == kind.Chance, `{kind.Key} appears with its chance`)
	special += kind.Chance
end
expect(seen.normal == 100 - special, "normal spots take the rest")
expect(MopLogic.kind("rush").Seconds ~= nil, "rush spots have a timer")
expect(MopLogic.kind("missing") == nil, "unknown kind")

-- Upgrades: costs per level, maxed upgrades and their effect on the stats.
for _, upgrade in MopJob.Upgrades do
	for level = 0, #upgrade.Costs - 1 do
		expect(MopLogic.upgradeCost(upgrade.Key, level) == upgrade.Costs[level + 1], `{upgrade.Key} cost {level}`)
	end
	expect(MopLogic.upgradeCost(upgrade.Key, #upgrade.Costs) == nil, `{upgrade.Key} has a maximum`)
end
expect(MopLogic.upgradeCost("missing", 0) == nil, "unknown upgrade has no price")
local base = MopLogic.stats(1.8, 5, {})
expect(base.Radius == 1.8 and base.Work == 5 and base.DirtyEvery == MopJob.DirtyEvery, "no upgrades keep the base")
local full = MopLogic.stats(1.8, 5, { head = 3, fiber = 3, soak = 3 })
expect(full.Radius > base.Radius, "head widens the radius")
expect(full.Work < base.Work and full.Work > 0, "fiber lowers the work")
expect(full.DirtyEvery > base.DirtyEvery, "soak delays dirt")

-- Milestones: each is paid once, when the total crosses it.
expect(#MopLogic.milestones(0, 49) == 0, "nothing before the first milestone")
expect(#MopLogic.milestones(49, 50) == 1, "first milestone at its count")
expect(#MopLogic.milestones(50, 51) == 0, "not paid twice")
expect(#MopLogic.milestones(0, 100000) == #MopJob.Milestones, "all milestones over a long run")
local last = MopJob.Milestones[#MopJob.Milestones]
expect(last.Effect ~= nil, "the last milestone unlocks an effect")
local Catalog = Harness.require("ReplicatedStorage.Shared.Catalog")
local effect = Catalog.dropEffect(last.Effect)
expect(effect ~= nil, "milestone effect exists")
expect(not Catalog.effectAvailable(effect, 100000, {}), "milestone effect is not free")
expect(Catalog.effectAvailable(effect, 0, { [effect.Key] = true }), "granted milestone effect is available")

print(`mop OK: {checks} checks`)
