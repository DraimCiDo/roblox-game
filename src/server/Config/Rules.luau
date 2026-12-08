--!strict
-- Server rules that are not prices or chances (those are in Balance.luau and Loot.luau). Distances in studs, time in seconds.
return {
	TickInterval = 0.1,
	-- Minimum pause between two actions of one player.
	ActionInterval = 0.14,
	GalleryInterval = 10,
	-- Test admin panel: these UserIds (and every player in Studio) may use it. Checked on the server only.
	Admins = { 2938679255, 3667796890, 11128439878 },
	-- Daily reward play time: counted while the player moved or acted within ActiveWindow seconds.
	-- Moving less than MoveDistance studs is not movement; one tick adds at most MaxTickSeconds.
	Playtime = { ActiveWindow = 60, MoveDistance = 1, MaxTickSeconds = 2 },
	Range = {
		-- Terminal, storage, collections, loot panel and most containers.
		Station = 11,
		Stand = 9,
		-- Opening a crate clamp or cargo lock.
		CloseOpening = 8,
		Pickup = 8.9,
		CargoPickup = 5.8,
	},
	-- Half size of the cargo container floor that counts as being inside.
	CargoInside = Vector2.new(6.6, 7.8),
	Rankings = { GlobalRefresh = 90, LobbyRefresh = 3 },
	-- Mopping job in the hall. Rewards, spot kinds and upgrades are in shared/Config/MopJob.luau.
	Mop = {
		StationOffset = Vector3.new(0, 0, 26),
		SpotMinRadius = 7,
		SpotMaxRadius = 20,
		MaxDistance = 70,
		-- The client warns that the streak will burn from this distance to the stand.
		WarnDistance = 55,
		-- Stepping this close to the middle of a spot starts the cleaning.
		MarkerRadius = 4,
		-- Each piece of mud needs ChunkWork studs of mop head movement within ScrubRadius and a number
		-- of separate passes (see MopJob.Spots). Upgrades change both radius and work.
		-- The radius covers a whole spot from its middle (mud spreads up to 2.6 studs), so the player
		-- scrubs by walking back and forth in the spot instead of circling every piece.
		ChunkWork = 40,
		ScrubRadius = 3.6,
		-- Fastest counted mop head movement, studs per second: turning on the spot sweeps the head too.
		MaxHeadSpeed = 20,
		-- A character step longer than WalkSpeed × time × StepTolerance + StepSlack is a teleport.
		StepTolerance = 1.5,
		StepSlack = 0.6,
		-- That many teleports within StrikeWindow seconds end the shift.
		StrikeLimit = 3,
		StrikeWindow = 10,
		-- Shortest possible cleaning of a spot, seconds.
		MinCleanTime = 5,
		-- Coming this close to the bucket rinses a dirty mop; buying upgrades works within ShopRange.
		RinseRadius = 6,
		ShopRange = 11,
	},
	-- Pipe repair job in the hall. Rewards, leak kinds and upgrades are in shared/Config/PipeJob.luau.
	Pipes = {
		StationOffset = Vector3.new(-26, 0, 8),
		SpotMinRadius = 8,
		SpotMaxRadius = 22,
		-- The shift ends when the player is farther than this from the stand.
		MaxDistance = 70,
		WarnDistance = 55,
		-- A leak can be opened from this distance; the answer is accepted from a bit farther.
		UseRange = 11,
		AnswerRange = 16,
		ShopRange = 11,
		-- An answer cannot come sooner than MinSeconds + TapSeconds per tap (minus the free hints).
		MinSeconds = 1.5,
		TapSeconds = 0.12,
		-- Extra time after the rush limit that still counts, for network lag.
		RushSlack = 2,
		-- An unanswered puzzle is closed after this many seconds.
		TaskSeconds = 180,
		-- That many wrong answers within StrikeWindow seconds end the shift.
		StrikeLimit = 3,
		StrikeWindow = 60,
	},
}
