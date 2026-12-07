--!strict
-- Daily rewards for time played. Steps are the seconds of active play of the current UTC day
-- needed for each reward; the day resets at 00:00 UTC. Reward sizes are in server/Config/Balance.luau.
return table.freeze({
	Steps = table.freeze({ 600, 1800, 3600, 7200, 10800 }),
})
