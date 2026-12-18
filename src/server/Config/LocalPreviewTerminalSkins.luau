--!strict
-- Art never creates a station. Only opt in the rank and concrete kinds checked in a local
-- clearance pass. Empty on purpose: this public profile contains no site calibration.
export type Approval = { order: boolean?, storage: boolean? }
return table.freeze({
	ByRank = table.freeze({}) :: { [number]: Approval },
})
