--!nocheck
-- Load-time check of a stored player record: unreadable data must fail at once, even under a foreign lock.
--   lune run tests/saverecord.luau

local Harness = require("./harness")

local SaveRecord = Harness.require("ServerScriptService.Server.Gameplay.SaveRecord")

local checks = 0
local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local NOW = 1000
local VERSION = 3
local ME = "me"
local function inspect(previous: any, ownLockId: string?)
	return SaveRecord.inspect(previous, ownLockId, ME, NOW, VERSION)
end
local foreignLock = { Id = "other", Expires = NOW + 100 }

expect(inspect(nil) == "ok", "new player")
expect(inspect({ Data = { Version = 3 } }) == "ok", "current version")
expect(inspect({ Data = { Version = 1 } }) == "ok", "older version is migrated")
expect(inspect({ Version = 3 }) == "ok", "legacy record without wrapper")
expect(
	inspect({ Data = { Version = 3 }, Session = { Id = "other", Expires = NOW - 1 } }) == "ok",
	"expired foreign lock"
)
expect(inspect({ Data = { Version = 3 }, Session = { Id = ME, Expires = NOW + 5 } }) == "ok", "own lock")

local verdict = inspect({ Data = { Version = 3 }, Session = foreignLock })
expect(verdict == "busy", "foreign lock is busy")

verdict = inspect("garbage")
expect(verdict == "unreadable", "non-table record")
verdict = inspect({ Data = { Version = 4 } })
expect(verdict == "unreadable", "newer schema version")
verdict = inspect({ Version = 4 })
expect(verdict == "unreadable", "newer schema version in a legacy record")

-- The point of the fix: an unreadable record behind a foreign lock fails at once instead of waiting for the lock.
verdict = inspect({ Data = { Version = 4 }, Session = foreignLock })
expect(verdict == "unreadable", "newer schema under a foreign lock is unreadable, not busy")
verdict = inspect({ Data = { Version = 4 }, Session = { Id = "other", Expires = NOW - 1 } })
expect(verdict == "unreadable", "newer schema under an expired lock")

-- A snapshot queued by this server takes over its own lock.
verdict = inspect({ Data = { Version = 3 }, Session = { Id = "old", Expires = NOW + 100 } }, "old")
expect(verdict == "ok", "own queued lock is taken over")
verdict = inspect({ Data = { Version = 3 }, Session = foreignLock }, "old")
expect(verdict == "busy", "queued id does not match the lock")

print(`saverecord OK: {checks} checks`)
