--!strict
local Slots = require("../src/server/World/ExternalVitrineSlots")

local count = 0

local function fixtures()
	local expected, observed = {}, {}
	for i = 1, 6 do
		local data = { X = i * 8, Y = 3, Z = 42, W = 3, H = 0.25, D = 3 }
		expected[i] = table.clone(data)
		observed[i] = table.clone(data)
		observed[i].Upright = 1
	end
	return expected, observed
end

local function check(change, reasonPart)
	local expected, observed = fixtures()
	change(expected, observed)
	local result, reason = Slots.match(expected, observed)
	if reasonPart then
		assert(result == nil and reason and string.find(reason, reasonPart, 1, true), tostring(reason))
	else
		assert(result and #result == 6 and not reason)
	end
	count += 1
end

check(function() end)
local expected, reversed = fixtures()
for first = 1, 3 do
	local opposite = 7 - first
	reversed[first], reversed[opposite] = reversed[opposite], reversed[first]
end
local matched = assert(Slots.match(expected, reversed))
for i = 1, 6 do
	assert(matched[i] == 7 - i)
end
count += 1
check(function(_, observed)
	observed[3].Y += 0.03
end)
check(function(_, observed)
	table.remove(observed, 3)
end, "exactly six")
check(function(_, observed)
	table.insert(observed, table.clone(observed[2]))
end, "exactly six")
check(function(_, observed)
	observed[2].X = observed[3].X
end, "ambiguous")
check(function(_, observed)
	observed[3].Z = -6
end, "missing measured")
check(function(_, observed)
	observed[1].W = 4
end, "unexpected")
check(function(_, observed)
	observed[4].Upright = 0.98
end, "tilted")
check(function(expected)
	expected[2] = expected[1]
end, "ambiguous")
check(function(_, observed)
	observed[1].X = 0 / 0
end, "invalid")
check(function(expected)
	expected[6].D = math.huge
end, "invalid measured")
for i = 1, 6 do
	assert(Slots.index(tostring(i)) == i)
end
assert(Slots.index(nil) == nil)
for _, illegal in { "", "-1", "0", "7", "8", "1.5", "01", " 1", "1e0", "inf" } do
	assert(Slots.index(illegal) == nil, illegal)
end
count += 1
local function panels()
	local all = {}
	local platforms = fixtures()
	for _, pad in platforms do
		table.insert(all, { X = pad.X - 2.1, Y = 5.2, Z = pad.Z, W = 0.12, H = 4.1, D = 3.8 })
		table.insert(all, { X = pad.X + 2.1, Y = 5.2, Z = pad.Z, W = 0.12, H = 4.1, D = 3.8 })
		table.insert(all, { X = pad.X, Y = 5.2, Z = pad.Z - 2.1, W = 3.8, H = 4.1, D = 0.12 })
		table.insert(all, { X = pad.X, Y = 5.2, Z = pad.Z + 2.1, W = 3.8, H = 4.1, D = 0.12 })
	end
	return all
end

local function paneCase(change, expect)
	local all = panels()
	change(all)
	assert(Slots.panelsMatch(panels(), all) == expect)
	count += 1
end

paneCase(function() end, true)
paneCase(function(all)
	all[1], all[22] = all[22], all[1]
end, true)
paneCase(function(all)
	table.remove(all, 1)
end, false)
paneCase(function(all)
	all[1].W = 0.5
end, false)
paneCase(function(all)
	all[1] = table.clone(all[2])
end, false)
paneCase(function(all)
	all[1].Z += 0.5
end, false)
print(`external vitrines resolver, panes and canonical keys: {count} cases passed`)
