--!strict
-- Pure rules of the playtime rewards: day rollover, step progress and the migration of old saves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local DailyLogic = {}

local DAY = 86400

-- UTC day number of a Unix time.
function DailyLogic.day(now: number): number
	return math.floor(now / DAY)
end

-- Seconds until the next 00:00 UTC.
function DailyLogic.untilReset(now: number): number
	return DAY - now % DAY
end

-- Starts a new day: progress and claims of an earlier day are dropped. Returns true when it did.
function DailyLogic.roll(daily: Types.DailyProgress, day: number): boolean
	if daily.Day == day then
		return false
	end
	daily.Day, daily.Seconds, daily.Claimed = day, 0, 0
	return true
end

-- How many steps are reached with this many seconds.
function DailyLogic.reached(seconds: number, steps: { number }): number
	local count = 0
	for index, need in steps do
		if seconds >= need then
			count = index
		end
	end
	return count
end

-- Adds play time; the total stops at the last step because nothing is gained beyond it.
function DailyLogic.add(daily: Types.DailyProgress, seconds: number, steps: { number }): ()
	daily.Seconds = math.min(daily.Seconds + seconds, steps[#steps])
end

-- Steps that are reached but not claimed yet: first index and last index (first > last when none).
function DailyLogic.claimable(daily: Types.DailyProgress, steps: { number }): (number, number)
	return daily.Claimed + 1, DailyLogic.reached(daily.Seconds, steps)
end

-- v5 replaced DailyClaim (day of the last claim) with Daily. Progress of the old day cannot be known: start from zero.
function DailyLogic.fromLegacy(saved: { [string]: any }): ()
	if type(saved.Daily) ~= "table" then
		local day = if type(saved.DailyClaim) == "number" then saved.DailyClaim else -1
		saved.Daily = { Day = day, Seconds = 0, Claimed = 0 }
	end
	saved.DailyClaim = nil
end

return DailyLogic
