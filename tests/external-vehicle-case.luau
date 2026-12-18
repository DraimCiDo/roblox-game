--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local native = require("@lune/roblox")
local Vector3, CFrame = native.Vector3, native.CFrame
local items = luau.load(fs.readFile("src/shared/Config/Items.luau"), { environment = { Color3 = native.Color3 } })()
local sizes = { "small", "small", "small", "small", "small", "small", "large", "car" }

local function object(name, class, children)
	local o = { Name = name, ClassName = class, Children = children or {} }
	function o:GetChildren()
		return self.Children
	end
	function o:FindFirstChild(wanted)
		for _, child in self.Children do
			if child.Name == wanted then
				return child
			end
		end
		return nil
	end
	function o:IsA(wanted)
		return wanted == self.ClassName or wanted == "BasePart" and self.ClassName == "Part"
	end
	function o:IsDescendantOf(ancestor)
		while self.Parent do
			self = self.Parent
			if self == ancestor then
				return true
			end
		end
		return false
	end
	function o:Destroy()
		self.Destroyed = true
		self.Parent = nil
	end
	return o
end

local function platform()
	local o = object("CarSupport", "Part")
	o.CFrame, o.Size = CFrame.new(100, 4, 200), Vector3.new(12, 0.4, 9)
	o.Anchored, o.CanQuery = true, true
	return o
end
local world = object("Workspace", "Workspace")
local room = object("FixtureRoom", "Model")
local case = object("CarCase", "Model")
local pad = platform()
room.Parent, case.Parent, pad.Parent = world, room, case
world.Children, room.Children, case.Children = { room }, { case }, { pad }
local layout = {
	CasePath = { "FixtureRoom", "CarCase" },
	PlatformPath = { "CarSupport" },
	PlatformClass = "Part",
	PlatformFrame = pad.CFrame,
	PlatformSize = pad.Size,
	Clearance = Vector3.new(10, 4, 7),
	PromptPosition = Vector3.new(100, 6, 195),
}
local markerRoot = object("CorpaLocalPreviewRuntime", "Folder")
local runtime = object("Gameplay", "Model")
runtime.Parent = markerRoot
local wantBlocked = false
local cloud
function world:GetPartBoundsInBox(frame, size, opts)
	assert(frame.Position.Y > pad.CFrame.Position.Y and size == layout.Clearance)
	assert(opts.FilterDescendantsInstances[1] == pad)
	return if wantBlocked then { pad } else {}
end
function world:GetAttribute()
	return cloud
end
local scene = { Enabled = true }
local created = {}
local deps = {
	Catalog = { Items = items, DisplaySizes = sizes },
	Scene = scene,
	ExternalScene = { RuntimeName = markerRoot.Name },
	Texts = { open = "Open" },
	UITexts = { sizeCar = "Vehicles" },
	Types = {},
	Rules = { Range = { Stand = 9 } },
	Props = {
		prompt = function(anchor, _, _, _, action, key, distance)
			assert(action == "menu" and key == "8" and distance == 9)
			local p = object("VehiclePrompt", "ProximityPrompt")
			p.Parent = anchor
			return p
		end,
	},
	ItemModels = {
		build = function(kind, model)
			assert(items[kind].Size == "car")
			model.ShapePart = object("PreviewPiece", "Part")
		end,
	},
}
local env = {
	game = {
		PlaceId = 0,
		GetService = function(_, name)
			if name == "Workspace" then
				return world
			end
			if name == "RunService" then
				return {
					IsStudio = function()
						return true
					end,
					IsServer = function()
						return true
					end,
				}
			end
			return {
				Shared = {
					Catalog = "Catalog",
					Types = "Types",
					Config = { LocalScenePreview = "Scene", Texts = { World = "Texts", UI = "UITexts" } },
					Models = { ItemModels = "ItemModels" },
				},
			}
		end,
	},
	script = {
		Parent = { ExternalScene = "ExternalScene", Props = "Props", Parent = { Config = { Rules = "Rules" } } },
	},
	Vector3 = Vector3,
	CFrame = CFrame,
	Enum = native.Enum,
	OverlapParams = {
		new = function()
			return {}
		end,
	},
	RaycastParams = {
		new = function()
			return {}
		end,
	},
	Instance = {
		new = function(class)
			local v = object(class, class)
			table.insert(created, v)
			if class == "Model" then
				v.Scale = 1
				function v:FindFirstChildWhichIsA()
					return self.ShapePart
				end
				function v:GetBoundingBox()
					return CFrame.new(0, 4 * self.Scale, 0), Vector3.new(40, 8, 14) * self.Scale
				end
				function v:ScaleTo(scale)
					self.Scale = scale
				end
				function v:PivotTo(frame)
					self.Pivot = frame
				end
				function v:GetDescendants()
					return { self.ShapePart }
				end
			end
			return v
		end,
	},
	require = function(name)
		return assert(deps[name], name)
	end,
}
local Vehicle = luau.load(fs.readFile("src/server/World/ExternalVehicleCase.luau"), { environment = env })()
local profile = luau.load(
	fs.readFile("src/server/Config/LocalPreviewVehicleCase.luau"),
	{ environment = { Vector3 = Vector3, CFrame = CFrame } }
)()
assert(Vehicle.Key == "8")
assert(Vehicle.resolve(world, nil) == nil)
assert(Vehicle.resolve(world, layout) == pad)
local function altered(key, value)
	local copy = table.clone(layout)
	copy[key] = value
	return copy
end
assert(Vehicle.resolve(world, altered("PlatformClass", "UnionOperation")) == nil)
assert(Vehicle.resolve(world, altered("PlatformFrame", CFrame.new(100, 4, 201))) == nil)
assert(Vehicle.resolve(world, altered("PlatformFrame", pad.CFrame * CFrame.Angles(0, math.pi / 2, 0))) == nil)
assert(Vehicle.resolve(world, altered("PromptPosition", Vector3.new(100, 6, 200))) == nil)
assert(Vehicle.resolve(world, altered("Clearance", Vector3.new(13, 4, 7))) == nil)
assert(Vehicle.resolve(world, altered("SurfaceOffset", Vector3.new(0.5, 0, 0))) == pad)
assert(Vehicle.resolve(world, altered("SurfaceOffset", Vector3.new(1.1, 0, 0))) == nil)
assert(Vehicle.resolve(world, altered("SurfaceOffset", Vector3.new(0, 1.1, 0))) == nil)
case.Children = { pad, platform() }
assert(Vehicle.resolve(world, layout) == nil)
case.Children = { pad }
local ordinary = object("FixtureOrdinaryPad", "Part")
ordinary.CFrame, ordinary.Size, ordinary.Anchored, ordinary.CanQuery, ordinary.Parent =
	pad.CFrame, pad.Size, true, true, room
room.Children = { case, ordinary }
local legacy = altered("CasePath", { "FixtureRoom" })
legacy.PlatformPath = { "FixtureOrdinaryPad" }
assert(Vehicle.resolve(world, legacy, { ordinary }) == nil)
assert(Vehicle.fitScale(Vector3.new(40, 8, 14), layout.Clearance) == 0.225)
assert(Vehicle.fitScale(Vector3.one, layout.Clearance) == 1)
assert(Vehicle.fitScale(Vector3.new(0, 7, 4), layout.Clearance) == nil)
assert(Vehicle.fitScale(Vector3.new(math.huge, 7, 4), layout.Clearance) == nil)
assert(not Vehicle.attach(runtime, nil, {}, function()
	error("disabled prompt")
end) and #created == 0)
env.game.PlaceId = 1
assert(not Vehicle.attach(runtime, layout, {}, function() end) and #created == 0)
env.game.PlaceId = 0
cloud = true
assert(not Vehicle.attach(runtime, layout, {}, function() end) and #created == 0)
cloud = nil
wantBlocked = true
assert(not Vehicle.attach(runtime, layout, {}, function() end) and #created == 0)
wantBlocked = false
table.freeze(pad)
table.freeze(ordinary)
table.freeze(case)
table.freeze(room)
assert(Vehicle.attach(runtime, layout, {}, function() end))
assert(#created == 2 and created[1].Parent == runtime and created[2].Parent == created[1])
assert(Vehicle.stand(runtime) == nil)
markerRoot.Parent = world
assert(Vehicle.stand(runtime) == created[2])
Vehicle.sync(runtime, { Id = "ordinary", Kind = "ball" })
assert(#created == 2)
Vehicle.sync(runtime, { Id = "valid", Kind = "rover" })
assert(#created == 3 and created[3].Parent == created[1] and created[3].Scale == 0.225)
assert(not created[3].ShapePart.CanCollide and not created[3].ShapePart.CanQuery and not created[3].ShapePart.CanTouch)
local originalPreview = created[3]
wantBlocked = true
assert(Vehicle.stand(runtime) == nil)
Vehicle.sync(runtime, { Id = "valid", Kind = "rover" })
assert(originalPreview.Destroyed and #created == 3 and pad.Parent == case and ordinary.Parent == room)
print(
	"vehicle case: exact anchor, duplicate/ordinary/tilt/drift denial, outside approach, local guard, blocked clearance, bounded preview, authored objects untouched"
)

assert(profile.Layout == nil)
local verified = {
	CasePath = { "FixtureRoom" },
	PlatformPath = { "FixtureDeck" },
	PlatformClass = "Part",
	PlatformFrame = CFrame.new(80, 2, 100),
	PlatformSize = Vector3.new(12, 0.5, 12),
	CircularSupport = { Name = "FixtureDisk", Center = Vector3.new(80, 2.9, 100), Size = Vector3.new(0.4, 10, 10) },
	Clearance = Vector3.new(5, 5, 8),
	PromptPosition = Vector3.new(80, 3, 92),
}
local exactDeck = object("FixtureDeck", "Part")
exactDeck.CFrame, exactDeck.Size, exactDeck.CanQuery, exactDeck.Anchored =
	verified.PlatformFrame, verified.PlatformSize, true, true
local oldFloor = world.GetPartBoundsInBox
local upper = object("FixtureDisk", "Part")
upper.Shape = native.Enum.PartType.Cylinder
upper.Position, upper.Size = verified.CircularSupport.Center, verified.CircularSupport.Size
upper.CanQuery, upper.CanCollide, upper.Anchored = true, true, true
upper.CFrame = CFrame.new(upper.Position) * CFrame.Angles(0, 0, math.pi / 2)
local lower = table.clone(upper)
lower.Position, lower.Size = Vector3.new(80, 2.55, 100), Vector3.new(0.3, 11, 11)
local exactRoom = object("FixtureRoom", "Model", { exactDeck, lower, upper })
exactDeck.Parent, lower.Parent, upper.Parent = exactRoom, exactRoom, exactRoom
local savedChildren = world.Children
world.Children = { exactRoom }
local deck, _, support = Vehicle.resolve(world, verified)
assert(deck == exactDeck and support == upper)
local duplicates = table.clone(upper)
exactRoom.Children = { exactDeck, lower, upper, duplicates }
assert(Vehicle.resolve(world, verified) == nil)
exactRoom.Children = { exactDeck, lower, upper }
local tooWide = table.clone(verified)
tooWide.Clearance = Vector3.new(9, 5.5, 9)
assert(Vehicle.resolve(world, tooWide) == nil)
local secondRoot = object("CorpaLocalPreviewRuntime", "Folder")
local secondRuntime = object("Gameplay", "Model")
secondRuntime.Parent = secondRoot
local top = upper.Position.Y + upper.Size.X / 2
local rays, overlap = 0, 0
local missingCorner = true
function world:Raycast(origin)
	rays += 1
	if missingCorner and rays % 9 == 1 then
		return nil
	end
	return { Instance = upper, Normal = Vector3.yAxis, Position = Vector3.new(origin.X, top, origin.Z) }
end
function world:GetPartBoundsInBox(frame, size, opts)
	overlap += 1
	assert(opts.FilterDescendantsInstances[1] == upper and size == verified.Clearance)
	assert(math.abs(frame.Position.Y - size.Y / 2 - (top + 0.035)) < 0.0001)
	return {}
end
local before = #created
assert(not Vehicle.attach(secondRuntime, verified, {}, function() end) and #created == before)
missingCorner = false
rays = 0
assert(Vehicle.attach(secondRuntime, verified, {}, function() end))
assert(rays == 9 and overlap == 1 and #created == before + 2)
secondRoot.Parent = world
assert(Vehicle.stand(secondRuntime) == created[before + 2])
upper.CFrame += Vector3.new(0.01, 0, 0)
assert(Vehicle.stand(secondRuntime) == nil)
world.Children, world.GetPartBoundsInBox = savedChildren, oldFloor

local nativeEnv = {
	Instance = native.Instance,
	Color3 = native.Color3,
	CFrame = native.CFrame,
	Vector3 = native.Vector3,
	Enum = native.Enum,
	UDim2 = native.UDim2,
}
local tools = luau.load(fs.readFile("src/shared/Models/ItemModels/Tools.luau"), { environment = nativeEnv })()
nativeEnv.require = function(key)
	assert(key == "Tools")
	return tools
end
nativeEnv.script = { Parent = { Tools = "Tools" } }
local assets = luau.load(fs.readFile("src/shared/Models/ItemModels/Advanced.luau"), { environment = nativeEnv })()
for _, kind in { "rover", "coupe", "concept" } do
	local model = native.Instance.new("Model")
	assets[kind](tools.makeTools(model, false, items[kind].Color))
	local min = Vector3.one * math.huge
	local max = -min
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			for _, x in { -0.5, 0.5 } do
				for _, y in { -0.5, 0.5 } do
					for _, z in { -0.5, 0.5 } do
						local v = part.CFrame:PointToWorldSpace(part.Size * Vector3.new(x, y, z))
						min = Vector3.new(math.min(min.X, v.X), math.min(min.Y, v.Y), math.min(min.Z, v.Z))
						max = Vector3.new(math.max(max.X, v.X), math.max(max.Y, v.Y), math.max(max.Z, v.Z))
					end
				end
			end
		end
	end
	local raw = max - min
	assert(Vehicle.fitScale(raw, verified.Clearance) == 1, kind)
	print(
		string.format("%s actual built-in preview bounds: %.2f x %.2f x %.2f (fits scale 1)", kind, raw.X, raw.Y, raw.Z)
	)
end

local stand, player, plot = {}, { Distance = 9 }, { Mode = "External" }
deps.Notices, deps.Format, deps.Audio, deps.State =
	{}, function() end, { to = function() end }, { tell = function() end, warn = function() end }
deps.Economy = {
	capacity = function()
		return 5
	end,
}
deps.World = {
	Near = function(actor, target, range)
		return actor.Distance <= range and target == stand
	end,
}
deps.Plots = {
	standPart = function(_, key)
		return if key == "8" or key == "1" then stand else nil
	end,
	member = function(key)
		return if key == "8" then 8 elseif key == "1" then 1 else nil
	end,
}
env.game.GetService = function()
	return {
		Shared = {
			Catalog = "Catalog",
			Types = "Types",
			Config = { Texts = { Notices = "Notices" } },
			Util = { Format = "Format" },
		},
	}
end
env.script = {
	Parent = {
		Parent = {
			Network = { Audio = "Audio" },
			Economy = { Economy = "Economy" },
			World = { World = "World" },
			Config = { Rules = "Rules" },
		},
		State = "State",
		Plots = "Plots",
	},
}
local Inventory = luau.load(fs.readFile("src/server/Gameplay/Inventory.luau"), { environment = env })()
for _, kind in { "rover", "coupe", "concept" } do
	local entry = { Id = "candidate", Kind = kind }
	local data = { Inventory = { entry }, Displays = {}, Coins = 12 }
	assert(Inventory.act(player, plot, data, "display", "candidate", "8"))
	assert(#data.Inventory == 0 and data.Displays["8"] == entry)
	assert(not Inventory.act(player, plot, data, "display", "candidate", "8"))
	assert(Inventory.act(player, plot, data, "removeDisplay", nil, "8"))
	assert(#data.Inventory == 1 and data.Inventory[1] == entry and not data.Displays["8"] and data.Coins == 12)
end
for _, kind in { "ball", "tv", "unknown" } do
	local entry = { Id = "candidate", Kind = kind, Size = "car" } -- client-style metadata must be ignored.
	local data = { Inventory = { entry }, Displays = {}, Coins = 12 }
	assert(not Inventory.act(player, plot, data, "display", "candidate", "8"))
	assert(#data.Inventory == 1 and data.Inventory[1] == entry and not data.Displays["8"] and data.Coins == 12)
end
local data = { Inventory = { { Id = "car", Kind = "rover" }, { Id = "small", Kind = "ball" } }, Displays = {} }
assert(not Inventory.act(player, plot, data, "display", "car", "1"))
player.Distance = 9.01
assert(not Inventory.act(player, plot, data, "display", "car", "8"))
player.Distance = 9
assert(Inventory.act(player, plot, data, "display", "small", "1"))
assert(Inventory.act(player, plot, data, "display", "car", "8"))
assert(data.Displays["1"].Kind == "ball" and data.Displays["8"].Kind == "rover")
print(
	"server inventory: accepts all 3 catalog vehicles at 8; rejects small/large/unknown and forged size; distance, exactly once, ordinary coexistence"
)
