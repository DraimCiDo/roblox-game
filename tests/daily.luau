--!nocheck
-- Playtime rewards: steps and reward config, day rollover, progress cap, claiming and the v4 -> v5 migration.
--   lune run tests/daily.luau

local Harness = require("./harness")

local DailyRewards = Harness.require("ReplicatedStorage.Shared.Config.DailyRewards")
local GameConfig = Harness.require("ReplicatedStorage.Shared.Config.GameConfig")
local Balance = Harness.require("ServerScriptService.Server.Config.Balance")
local DailyLogic = Harness.require("ServerScriptService.Server.Gameplay.DailyLogic")
local Economy = Harness.require("ServerScriptService.Server.Economy.Economy")

local checks = 0
local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local STEPS = DailyRewards.Steps

-- Config: every step has a reward, steps grow, rewards never shrink with a longer play time.
expect(#STEPS == #Balance.DailyRewardOrders, "one reward per step")
for index = 2, #STEPS do
	expect(STEPS[index] > STEPS[index - 1], `steps grow (step {index})`)
	expect(Balance.DailyRewardOrders[index] >= Balance.DailyRewardOrders[index - 1], `rewards grow (step {index})`)
end
expect(
	GameConfig.DefaultData.Daily.Seconds == 0 and GameConfig.DefaultData.Daily.Claimed == 0,
	"new player starts empty"
)
expect(GameConfig.DefaultData.Version == GameConfig.DataSchemaVersion, "default data has the current version")

-- Day number and reset time.
local NOON = 19700 * 86400 + 43200
expect(DailyLogic.day(NOON) == 19700, "day number")
expect(
	DailyLogic.day(19701 * 86400 - 1) == 19700 and DailyLogic.day(19701 * 86400) == 19701,
	"day changes at 00:00 UTC"
)
expect(DailyLogic.untilReset(NOON) == 43200, "time until reset")

-- Rollover drops progress and claims once.
local daily = { Day = 19699, Seconds = 5000, Claimed = 3 }
expect(DailyLogic.roll(daily, 19700), "new day rolls")
expect(daily.Day == 19700 and daily.Seconds == 0 and daily.Claimed == 0, "rolled progress is empty")
daily.Seconds = 700
expect(not DailyLogic.roll(daily, 19700) and daily.Seconds == 700, "same day keeps progress")

-- Steps are reached exactly at their time.
expect(DailyLogic.reached(0, STEPS) == 0, "nothing at zero")
expect(DailyLogic.reached(STEPS[1] - 1, STEPS) == 0, "just before the first step")
expect(DailyLogic.reached(STEPS[1], STEPS) == 1, "first step")
expect(DailyLogic.reached(STEPS[3], STEPS) == 3, "third step")
expect(DailyLogic.reached(STEPS[#STEPS] * 10, STEPS) == #STEPS, "last step")

-- Progress is capped at the last step.
daily = { Day = 1, Seconds = STEPS[#STEPS] - 5, Claimed = 0 }
DailyLogic.add(daily, 100, STEPS)
expect(daily.Seconds == STEPS[#STEPS], "play time stops at the last step")

-- Claimable range: reached steps after the claimed ones; nothing claimable gives first > last.
daily = { Day = 1, Seconds = STEPS[2], Claimed = 0 }
local first, last = DailyLogic.claimable(daily, STEPS)
expect(first == 1 and last == 2, "two steps ready")
daily.Claimed = 2
first, last = DailyLogic.claimable(daily, STEPS)
expect(first > last, "nothing ready after claiming")
daily.Seconds = STEPS[3]
first, last = DailyLogic.claimable(daily, STEPS)
expect(first == 3 and last == 3, "only the new step is ready")

-- Reward scales with the order price and with the perk, and is never below the cheapest step.
local plain = { Opened = 0, Perks = {} }
local generous = { Opened = 0, Perks = { daily = 3 } }
local base = Economy.dailyReward(plain, 1)
expect(base == Economy.orderPrice(plain), "one order price at level 1")
expect(Economy.dailyReward(plain, 4) == base * 4, "reward is proportional to the step")
expect(Economy.dailyReward(generous, 1) > base, "the perk raises the reward")
expect(Economy.dailyReward({ Opened = 400, Perks = {} }, 1) > base, "reward grows with the level")

-- Migration from v4: the old claim day is kept, progress starts at zero and DailyClaim is removed.
local saved = { Version = 4, DailyClaim = 19700 }
DailyLogic.fromLegacy(saved)
expect(saved.DailyClaim == nil, "old field removed")
expect(saved.Daily.Day == 19700 and saved.Daily.Seconds == 0 and saved.Daily.Claimed == 0, "old claim day kept")
saved = { Version = 4 }
DailyLogic.fromLegacy(saved)
expect(saved.Daily.Day == -1, "no old claim")
saved = { Version = 5, Daily = { Day = 5, Seconds = 30, Claimed = 0 } }
DailyLogic.fromLegacy(saved)
expect(saved.Daily.Seconds == 30, "existing progress is not overwritten")

print(`daily OK: {checks} checks`)
