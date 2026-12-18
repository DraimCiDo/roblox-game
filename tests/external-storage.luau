--!strict
local ExternalStorage = require("../src/server/World/ExternalStorage")
local Vector3 = require("@lune/roblox").Vector3

local function instance(name, class, children)
	local object = {
		Name = name,
		Class = class,
		Anchored = true,
		Children = children or {},
	}
	function object:IsA(check)
		return self.Class == check
	end
	function object:GetChildren()
		return self.Children
	end
	return object
end

local center = Vector3.new(10, 20, 30)
local marker = instance("FixtureWarehouse", "Part")
marker.Position = center
local room = instance("FixtureRoom", "Model", { marker })
local layout = { Path = { room.Name, marker.Name }, Center = center }
local world = instance("Workspace", "Workspace", { room })

assert(ExternalStorage.resolve(world, nil) == nil)
assert(ExternalStorage.resolve(world, layout) == marker)
assert(ExternalStorage.authorized(world, layout, marker, "menu", "inventory", true))
assert(not ExternalStorage.authorized(world, layout, marker, "menu", "inventory", false))
assert(not ExternalStorage.authorized(world, layout, marker, "menu", "terminal", true))
assert(ExternalStorage.authorized(world, layout, marker, "sell", "loot-id", false))
assert(not ExternalStorage.authorized(world, layout, marker, "sell", "loot-id", true))
assert(not ExternalStorage.authorized(world, layout, marker, "display", "loot-id", false))
assert(not ExternalStorage.authorized(world, layout, marker, "quickSell", nil, false))
assert(not ExternalStorage.authorized(world, layout, nil, "sell", "loot-id", false))

marker.Position = center + Vector3.new(0.11, 0, 0)
assert(not ExternalStorage.authorized(world, layout, marker, "sell", "loot-id", false))
marker.Position = center
marker.Anchored = false
assert(ExternalStorage.resolve(world, layout) == nil)
marker.Anchored = true
table.insert(room.Children, marker)
assert(ExternalStorage.resolve(world, layout) == nil)
table.remove(room.Children, 2)
room.Children = { instance(marker.Name, "Model", { marker }) }
assert(ExternalStorage.resolve(world, layout) == nil)
room.Children = { marker }
local replacement = instance(marker.Name, "Part")
replacement.Position = center
room.Children = { replacement }
assert(not ExternalStorage.authorized(world, layout, marker, "sell", "loot-id", false))
print("external storage: 15 scope, anchor and dispatch cases passed")
