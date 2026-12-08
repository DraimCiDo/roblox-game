--!nocheck
-- Rules of the pipe repair job: the puzzle (solvable, deterministic, checkable), rewards, leak kinds,
-- upgrades and milestones.
--   lune run tests/pipes.luau

local Harness = require("./harness")

local PipeJob = Harness.require("ReplicatedStorage.Shared.Config.PipeJob")
local PipePuzzle = Harness.require("ReplicatedStorage.Shared.Util.PipePuzzle")
local PipeLogic = Harness.require("ServerScriptService.Server.Gameplay.PipeLogic")
local MopLogic = Harness.require("ServerScriptService.Server.Gameplay.MopLogic")

local checks = 0

local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

-- Puzzle: every seed and size gives a puzzle that is not solved at the start and can be solved by
-- turning the tiles of its route.
for size = 3, PipeJob.MaxSize do
	for seed = 1, 300 do
		local puzzle = PipePuzzle.generate(seed * 7919, size, 40)
		local start = PipePuzzle.startRots(puzzle)
		expect(#puzzle.Tiles == size * size, `tile count ({size}, {seed})`)
		expect(not PipePuzzle.isSolved(puzzle, start), `unsolved at the start ({size}, {seed})`)
		local rots = table.clone(start)
		for _, index in puzzle.Route do
			rots[index] = puzzle.Tiles[index].Solved
		end
		expect(PipePuzzle.isSolved(puzzle, rots), `route solves the puzzle ({size}, {seed})`)
		expect(PipePuzzle.hint(puzzle, rots) == nil, `no hint once solved ({size}, {seed})`)
		local reached = PipePuzzle.flow(puzzle, rots)
		expect(reached[puzzle.Outlet * size], `water reaches the outlet ({size}, {seed})`)
		local hinted = PipePuzzle.hint(puzzle, start)
		expect(hinted ~= nil and puzzle.Tiles[hinted].Path, `hint points at the route ({size}, {seed})`)
		for index, tile in puzzle.Tiles do
			if tile.Rusty then
				expect(tile.Path and tile.Rot ~= tile.Solved, `rust only where a tile must turn ({size}, {seed})`)
			end
			expect(tile.Rot >= 0 and tile.Rot <= 3, "rotation range")
		end
	end
end

-- The same seed gives the same puzzle; other seeds differ.
local a = PipePuzzle.generate(12345, 4, 30)
local b = PipePuzzle.generate(12345, 4, 30)
expect(
	PipePuzzle.encode(PipePuzzle.startRots(a)) == PipePuzzle.encode(PipePuzzle.startRots(b)),
	"same seed, same puzzle"
)
local differs = false
for seed = 1, 20 do
	local other = PipePuzzle.generate(seed, 4, 30)
	if PipePuzzle.encode(PipePuzzle.startRots(other)) ~= PipePuzzle.encode(PipePuzzle.startRots(a)) then
		differs = true
	end
end
expect(differs, "different seeds give different puzzles")

-- Answers: encode/decode round trip, bad texts are refused.
local puzzle = PipePuzzle.generate(777, 4, 0)
local rots = PipePuzzle.startRots(puzzle)
local text = PipePuzzle.encode(rots)
expect(#text == 16, "answer length")
expect(PipePuzzle.decode(puzzle, text)[5] == rots[5], "answer round trip")
expect(PipePuzzle.decode(puzzle, string.sub(text, 2)) == nil, "short answer refused")
expect(PipePuzzle.decode(puzzle, text .. "0") == nil, "long answer refused")
expect(PipePuzzle.decode(puzzle, string.rep("4", 16)) == nil, "digit out of range refused")
expect(PipePuzzle.decode(puzzle, string.rep("a", 16)) == nil, "letters refused")
expect(#text <= 40 and PipeJob.MaxSize * PipeJob.MaxSize <= 40, "largest answer fits a remote argument")

-- Taps: zero at the start, a quarter turn costs one, a rusty tile one more, a straight pipe repeats after two.
expect(PipePuzzle.taps(puzzle, rots) == 0, "no taps at the start")
local rusty = PipePuzzle.generate(31, 4, 100)
local scraped = 0
for _, tile in rusty.Tiles do
	if tile.Rusty then
		scraped += 1
	end
end
expect(scraped > 0, "rusty puzzle has rusty tiles")
local fixed = PipePuzzle.startRots(rusty)
local turns = 0
for _, index in rusty.Route do
	local tile = rusty.Tiles[index]
	local need = (tile.Solved - tile.Rot) % PipePuzzle.period(tile.Kind)
	turns += need
	fixed[index] = tile.Solved
end
expect(PipePuzzle.taps(rusty, fixed) == turns + scraped, "taps count turns and scraped rust")
local straight
for index, tile in puzzle.Tiles do
	if tile.Kind == "I" then
		straight = index
		break
	end
end
if straight then
	local twice = table.clone(rots)
	twice[straight] = (rots[straight] + 2) % 4
	expect(PipePuzzle.taps(puzzle, twice) == 0, "a straight pipe turned twice looks the same")
end

-- Rewards: same shape as the mopping job, shared hourly window.
local R = PipeJob.Reward
local PRICE = R.ReferencePrice
expect(PipeLogic.streakReward(1) == R.Base, "first leak pays the base")
expect(PipeLogic.streakReward(R.StreakStep) == R.Base, "no bonus inside the first step")
expect(PipeLogic.streakReward(R.StreakStep + 1) == R.Base + R.Bonus, "bonus after the first step")
expect(PipeLogic.streakReward(10000) == R.Max, "streak is capped")
for count = 0, 40 do
	local left = PipeLogic.nextBonusIn(count)
	local now = PipeLogic.streakReward(count + 1)
	if left then
		expect(PipeLogic.streakReward(count + left) == now, `no bonus before the promised leak ({count})`)
		expect(PipeLogic.streakReward(count + left + 1) > now, `bonus arrives as promised ({count})`)
	else
		expect(now == R.Max, `no promise only at the maximum ({count})`)
	end
end
expect(PipeLogic.reward(1, 1, PRICE, 0) == R.Base, "level 1 normal leak pays the base")
expect(PipeLogic.reward(1, 1, PRICE * 4, 0) == R.Base * 4, "reward follows the order price")
expect(PipeLogic.reward(1, 2, PRICE, 0) == R.Base * 2, "rush leak doubles the reward")
expect(
	PipeLogic.reward(100, 1, PRICE, R.HourCap * PRICE) == math.round(R.Max * R.CapFactor),
	"hourly cap cuts the reward"
)
expect(PipeLogic.reward(100, 1, PRICE, R.HourCap * PRICE - 1) == R.Max, "cap starts exactly at the limit")
expect(PipeLogic.reward(1, 0.001, 1, R.HourCap * 1) >= 1, "reward is never zero")

-- Both jobs fill one window: the mop job's cap logic sees the earnings of the pipes.
local progress = { Spots = 0, Upgrades = {}, HourStart = 0, HourEarned = 0 }
MopLogic.recordEarned(progress, R.HourCap * PRICE, 1000)
expect(MopLogic.hourEarned(progress, 1001) >= R.HourCap * PRICE, "window counts pipe income")
expect(
	PipeLogic.reward(1, 1, PRICE, MopLogic.hourEarned(progress, 1001)) == math.round(R.Base * R.CapFactor),
	"pipes are capped by the shared window"
)

-- Leak kinds: chances never exceed 100 and each roll maps to a kind.
local total = 0
for index = 2, #PipeJob.Leaks do
	total += PipeJob.Leaks[index].Chance
end
expect(total < 100, "the first kind keeps a share")
expect(PipeLogic.pickKind(99.9).Key == "normal", "high roll falls back to the first kind")
expect(PipeLogic.pickKind(0).Key == PipeJob.Leaks[#PipeJob.Leaks].Key, "lowest roll hits the last kind")
local seen = {}
for roll = 0, 99 do
	seen[PipeLogic.pickKind(roll).Key] = true
end
for _, kind in PipeJob.Leaks do
	expect(seen[kind.Key], `kind {kind.Key} can be rolled`)
	expect(PipeLogic.kind(kind.Key) == kind, "kind lookup")
end
expect(PipeLogic.kind("nope") == nil, "unknown kind")

-- Plan: the grid grows with experience and with big leaks, never past the maximum; oil cuts rust.
local none = PipeLogic.stats({})
local normal = PipeLogic.kind("normal")
local big = PipeLogic.kind("big")
local rustyKind = PipeLogic.kind("rusty")
expect(PipeLogic.plan(normal, 0, none).Size == 3, "beginners get the smallest grid")
expect(PipeLogic.plan(big, 0, none).Size == 4, "a big leak adds a row")
expect(PipeLogic.plan(big, 100000, none).Size == PipeJob.MaxSize, "grid is capped")
expect(PipeLogic.plan(normal, 0, none).RustyPercent == 0, "no rust at the start")
local rust = PipeLogic.plan(rustyKind, 0, none).RustyPercent
expect(rust == rustyKind.Rusty, "rusty leaks bring rust")
local oiled = PipeLogic.plan(rustyKind, 0, PipeLogic.stats({ oil = 3 })).RustyPercent
expect(oiled < rust, "oil removes rust")
local last = 0
for fixedCount = 0, 600, 10 do
	local size = PipeLogic.plan(normal, fixedCount, none).Size
	expect(size >= last, "grid never shrinks")
	last = size
end

-- Upgrades: effects grow with levels, costs are listed, lookups work.
for _, upgrade in PipeJob.Upgrades do
	expect(#upgrade.Costs == 3, `three levels of {upgrade.Key}`)
	expect(PipeLogic.upgrade(upgrade.Key) == upgrade, "upgrade lookup")
	expect(PipeLogic.upgradeCost(upgrade.Key, 0) == upgrade.Costs[1], "first level price")
	expect(PipeLogic.upgradeCost(upgrade.Key, 3) == nil, "maxed upgrade has no price")
end
expect(PipeLogic.upgrade("nope") == nil and PipeLogic.upgradeCost("nope", 0) == nil, "unknown upgrade")
expect(none.Hints == 0 and none.ExtraSeconds == 0 and none.RustFactor == 1, "no upgrades, no effect")
local full = PipeLogic.stats({ gauge = 3, oil = 3, timer = 3 })
expect(full.Hints == 3 and full.ExtraSeconds == 15 and full.RustFactor < 0.2, "full upgrades")

-- Time: hints do not count as taps; rush needs the answer within the limit plus slack.
expect(PipeLogic.minSeconds(0, 0, 1.5, 0.12) == 1.5, "base time")
expect(PipeLogic.minSeconds(10, 0, 1.5, 0.12) > PipeLogic.minSeconds(10, 3, 1.5, 0.12), "hints save taps")
expect(PipeLogic.minSeconds(2, 5, 1.5, 0.12) == 1.5, "hints never give negative time")
local rushKind = PipeLogic.kind("rush")
expect(PipeLogic.inTime(rushKind, rushKind.Seconds, none, 0), "rush in time")
expect(not PipeLogic.inTime(rushKind, rushKind.Seconds + 1, none, 0), "rush too late")
expect(PipeLogic.inTime(rushKind, rushKind.Seconds + 1, full, 0), "timer upgrade extends rush")
expect(not PipeLogic.inTime(normal, 1, none, 5), "normal leaks have no rush")

-- Milestones: paid once, on crossing.
local pipeMilestones = PipeJob.Milestones
expect(#PipeLogic.milestones(0, 1) == 0, "nothing at the start")
expect(
	#PipeLogic.milestones(pipeMilestones[1].Fixed - 1, pipeMilestones[1].Fixed) == 1,
	"first milestone paid on crossing"
)
expect(#PipeLogic.milestones(pipeMilestones[1].Fixed, pipeMilestones[1].Fixed + 1) == 0, "milestone is paid once")
expect(#PipeLogic.milestones(0, 100000) == #pipeMilestones, "all milestones can be passed at once")
for index = 2, #pipeMilestones do
	expect(pipeMilestones[index].Fixed > pipeMilestones[index - 1].Fixed, "milestones ascend")
	expect(pipeMilestones[index].Coins > pipeMilestones[index - 1].Coins, "rewards grow")
end

print(`pipes: {checks} checks passed`)
