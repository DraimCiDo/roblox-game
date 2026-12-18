--!strict
local ExternalAnchors = require("../src/server/World/ExternalAnchors")

local function instance(name, class, children)
	local object = {
		Name = name,
		Class = class,
		Anchored = true,
		CanCollide = true,
		Enabled = true,
		Children = children or {},
	}
	function object:IsA(check)
		return self.Class == check or (self.Class == "SpawnLocation" and check == "Part")
	end
	function object:GetChildren()
		return self.Children
	end
	return object
end

local function fixture()
	local pad = instance("FixturePad", "Part")
	local terminal = instance("FixtureOrder", "Part")
	local spawn = instance("SpawnLocation", "SpawnLocation")
	local room = instance("FixtureRoom", "Model", { pad, terminal })
	local mock = instance("Workspace", "Workspace", { room, spawn })
	local paths = {
		PadPath = { "FixtureRoom", "FixturePad" },
		SpawnPath = { "SpawnLocation" },
		TerminalPath = { "FixtureRoom", "FixtureOrder" },
	}
	return mock, paths, room, pad, spawn, terminal
end

local count = 0

local function check(change, reasonPart)
	local mock, paths, room, pad, spawn, terminal = fixture()
	change(paths, room, pad, spawn, terminal)
	local result, reason = ExternalAnchors.resolve(mock, paths)
	if reasonPart then
		assert(result == nil and reason and string.find(reason, reasonPart, 1, true), tostring(reason))
	else
		assert(result and result.Pad == pad and result.Spawn == spawn and result.Terminal == terminal)
	end
	count += 1
end

check(function() end)
check(function(paths)
	paths.TerminalPath = {}
end, "no exact path configured")
check(function(paths)
	paths.PadPath = { "UnconfiguredBase" }
end, "missing direct child")
check(function(_, room)
	table.insert(room.Children, instance("FixturePad", "Part"))
end, "duplicate name")
check(function(_, room)
	local terminal = table.remove(room.Children, 2)
	table.insert(room.Children, instance("Wrapper", "Folder", { terminal }))
end, "missing direct child: FixtureOrder")
check(function(_, _, pad)
	pad.CanCollide = false
end, "anchored, collidable")
check(function(_, _, pad)
	pad.Class = "Model"
end, "anchored, collidable")
check(function(_, _, _, spawn)
	spawn.Enabled = false
end, "enabled SpawnLocation")
check(function(_, _, _, _, terminal)
	terminal.Anchored = false
end, "anchored terminal Part")
check(function(paths)
	paths.PadPath = paths.TerminalPath
end, "distinct")
print(`external anchors: {count} cases passed`)
