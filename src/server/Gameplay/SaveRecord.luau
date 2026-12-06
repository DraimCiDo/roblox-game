--!strict
-- Pure check of a stored player record at load time, so tests/saverecord.luau can run it under Lune.
local SaveRecord = {}

export type Verdict = "ok" | "unreadable" | "busy"

-- Unreadable records are reported before the session lock: waiting for a lock cannot make them loadable.
-- ownLockId is the session that queued a failed save on this server; its lock is ours to take over.
function SaveRecord.inspect(
	previous: any,
	ownLockId: string?,
	sessionId: string,
	now: number,
	schemaVersion: number
): (Verdict, string?)
	if previous ~= nil and type(previous) ~= "table" then
		return "unreadable", "the stored record is not a table"
	end
	local lock = if previous then previous.Session else nil
	local own = ownLockId ~= nil and lock ~= nil and lock.Id == ownLockId
	if previous and not own then
		local raw = previous.Data or previous
		local version = if type(raw) == "table" then raw.Version else nil
		if version and version > schemaVersion then
			return "unreadable", `the stored data version {version} is newer than {schemaVersion}`
		end
	end
	if not own and lock and lock.Id ~= sessionId and lock.Expires > now then
		return "busy", nil
	end
	return "ok", nil
end

return SaveRecord
