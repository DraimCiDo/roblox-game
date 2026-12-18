--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local native = require("@lune/roblox")
local Vector3, CFrame = native.Vector3, native.CFrame
local ExternalCollections = luau.load(fs.readFile("src/server/World/ExternalCollections.luau"), {
	environment = { Vector3 = Vector3 },
})()

local center = Vector3.new(20, 2, 30)
local config = luau.load(fs.readFile("src/server/Config/LocalPreviewCollections.luau"), {
	environment = { Vector3 = Vector3 },
})()
assert(config.Layout == nil)
local testOnlyFloor = Vector3.new(21, 2.5, 30)
local layout =
	{ Path = { "FixtureRoom", "FixtureShelf" }, Center = center, Size = Vector3.new(8, 1, 16), FloorPoint = testOnlyFloor }
local function displaced(offset)
	local copy = table.clone(layout)
	copy.FloorPoint += offset
	return copy
end
assert((ExternalCollections.promptPosition(testOnlyFloor) - Vector3.new(21, 4.1, 30)).Magnitude < 0.001)
local strip = {
	Name = "FixtureShelf",
	Position = center,
	CFrame = CFrame.new(center),
	Size = Vector3.new(8, 1, 16),
	Anchored = true,
	CanCollide = true,
}
function strip:IsA(check)
	return check == "Part"
end
local room = { Name = "FixtureRoom" }
local world = {}
room.Children = { strip }
world.Children = { room }
function room:GetChildren()
	return self.Children
end
function world:GetChildren()
	return self.Children
end
local runtime = {}
local prompt =
	{ Name = "CollectionsPrompt", Parent = runtime, Position = ExternalCollections.promptPosition(testOnlyFloor) }

assert(ExternalCollections.resolve(world, nil) == nil)
assert(ExternalCollections.resolve(world, layout) == strip)
assert(ExternalCollections.resolve(world, displaced(Vector3.new(4, 0, 0))) == nil)
assert(ExternalCollections.resolve(world, displaced(Vector3.new(0, 0.2, 0))) == nil)
assert(ExternalCollections.resolve(world, displaced(Vector3.new(0, 0, 20))) == nil)
assert(ExternalCollections.authorized(world, runtime, layout, prompt, "menu", "collections", true))
assert(not ExternalCollections.authorized(world, runtime, layout, prompt, "menu", "collections", false))
assert(not ExternalCollections.authorized(world, runtime, layout, prompt, "menu", "inventory", true))
assert(ExternalCollections.authorized(world, runtime, layout, prompt, "collection", "item-id", false))
assert(not ExternalCollections.authorized(world, runtime, layout, prompt, "collection", "item-id", true))
assert(not ExternalCollections.authorized(world, runtime, layout, prompt, "sell", "item-id", false))
assert(not ExternalCollections.authorized(world, runtime, layout, prompt, "display", "item-id", false))
assert(not ExternalCollections.authorized(world, {}, layout, prompt, "collection", "item-id", false))
prompt.Position += Vector3.new(0.11, 0, 0)
assert(not ExternalCollections.authorized(world, runtime, layout, prompt, "collection", "item-id", false))
strip.CanCollide = false
assert(ExternalCollections.resolve(world, layout) == nil)
strip.CanCollide = true
strip.Position += Vector3.new(0, 0.11, 0)
assert(ExternalCollections.resolve(world, layout) == nil)
strip.Position = center
strip.CFrame = CFrame.new(center) * CFrame.Angles(0.2, 0, 0)
assert(ExternalCollections.resolve(world, layout) == nil)
strip.CFrame = CFrame.new(center)
table.insert(room.Children, strip)
assert(ExternalCollections.resolve(world, layout) == nil)
table.remove(room.Children, 2)
table.insert(world.Children, room)
assert(ExternalCollections.resolve(world, layout) == nil)
print("external collections: 20 focused anchor and dispatch cases passed")
