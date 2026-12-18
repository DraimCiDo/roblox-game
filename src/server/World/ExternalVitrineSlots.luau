--!strict
local POSITION_EPSILON = 0.08
local SIZE_EPSILON = 0.03
local UPRIGHT_MINIMUM = 0.9995
local SLOT_COUNT = 6

export type Geometry = { X: number, Y: number, Z: number, W: number, H: number, D: number }
export type Candidate = Geometry & { Upright: number }

local Slots = {}

local function finite(n: number): boolean
	return n == n and math.abs(n) < math.huge
end

local function valid(g: Geometry): boolean
	return finite(g.X)
		and finite(g.Y)
		and finite(g.Z)
		and finite(g.W)
		and finite(g.H)
		and finite(g.D)
		and g.W > 0
		and g.H > 0
		and g.D > 0
end

local function near(a: Geometry, b: Geometry): boolean
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return dx * dx + dy * dy + dz * dz <= POSITION_EPSILON * POSITION_EPSILON
end

function Slots.match(expected: { Geometry }, observed: { Candidate }): ({ number }?, string?)
	if #expected ~= SLOT_COUNT or #observed ~= SLOT_COUNT then
		return nil, "expected exactly six display platforms"
	end
	for index, found in observed do
		if not valid(found) or not finite(found.Upright) or found.Upright < UPRIGHT_MINIMUM or found.Upright > 1 then
			return nil, "invalid or tilted display platform"
		end
		for previous = 1, index - 1 do
			if near(found, observed[previous]) then
				return nil, "ambiguous display platform position"
			end
		end
	end

	local used: { [number]: boolean } = {}
	local matches: { number } = {}
	for slot, wanted in expected do
		if not valid(wanted) then
			return nil, "invalid measured display platform"
		end
		local match: number? = nil
		for index, found in observed do
			if near(found, wanted) then
				if match or used[index] then
					return nil, "ambiguous display platform position"
				end
				if
					math.abs(found.W - wanted.W) > SIZE_EPSILON
					or math.abs(found.H - wanted.H) > SIZE_EPSILON
					or math.abs(found.D - wanted.D) > SIZE_EPSILON
				then
					return nil, "unexpected display platform size"
				end
				match = index
			end
		end
		if not match then
			return nil, "missing measured display platform"
		end
		used[match] = true
		matches[slot] = match
	end
	return matches, nil
end

function Slots.panelsMatch(expected: { Geometry }, observed: { Geometry }): boolean
	if #expected ~= SLOT_COUNT * 4 or #observed ~= #expected then
		return false
	end
	local used: { [number]: boolean } = {}
	for _, target in expected do
		if not valid(target) then
			return false
		end
		local matched: number? = nil
		for i, pane in observed do
			if near(target, pane) then
				if
					matched
					or used[i]
					or not valid(pane)
					or math.abs(target.W - pane.W) > SIZE_EPSILON
					or math.abs(target.H - pane.H) > SIZE_EPSILON
					or math.abs(target.D - pane.D) > SIZE_EPSILON
				then
					return false
				end
				matched = i
			end
		end
		if not matched then
			return false
		end
		used[matched] = true
	end
	return true
end

function Slots.index(key: string?): number?
	local index = if key then tonumber(key) else nil
	return if index
			and index >= 1
			and index <= SLOT_COUNT
			and index % 1 == 0
			and tostring(index) == key
		then index
		else nil
end

return Slots
