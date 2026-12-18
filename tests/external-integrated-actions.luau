--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local ExternalStorage = require("../src/server/World/ExternalStorage")
local Slots = require("../src/server/World/ExternalVitrineSlots")
local Native = require("@lune/roblox")
local Vector3, CFrame = Native.Vector3, Native.CFrame
local collectionEnvironment = { environment = { Vector3 = Vector3 } }
local ExternalCollections = luau.load(fs.readFile("src/server/World/ExternalCollections.luau"), collectionEnvironment)()
local CollectionsProfile = {
	Layout = {
		Path = { "FixtureRoom", "FixtureShelf" },
		Center = Vector3.new(20, 2, 30),
		Size = Vector3.new(8, 1, 16),
		FloorPoint = Vector3.new(21, 2.5, 30),
	},
}

local workspace, players = {}, {}
local time = 0
function workspace:GetServerTimeNow()
	time += 1
	return time
end

local player = { Parent = players, Distance = 0 }
local terminal, anchor, warehouse, collect = {}, {}, { Name = "FixtureWarehouse", Anchored = true }, {}
local room = { Name = "FixtureRoom" }
local strip = {
	Name = "FixtureShelf",
	Position = Vector3.new(20, 2, 30),
	Size = Vector3.new(8, 1, 16),
	Anchored = true,
	CanCollide = true,
}
strip.CFrame = CFrame.new(strip.Position)
function strip:IsA(class)
	return class == "Part"
end
warehouse.Position = Vector3.new(10, 20, 30)
function warehouse:IsA(class)
	return class == "Part"
end
function room:GetChildren()
	return { warehouse, strip }
end
function workspace:GetChildren()
	return { room }
end

local data = { Orders = {} }
local opened, updates, inventoryCalls = {}, 0, {}
local profile = {}
local plot = { Mode = "External", Stations = { terminal = terminal }, Stands = {}, Model = {} }
local session = { Plot = plot, Initialized = true, RemoteAt = -math.huge, PhysicalAt = {} }
local environment = {
	game = {
		GetService = function(_, name)
			if name == "Workspace" then
				return workspace
			elseif name == "Players" then
				return players
			end
			return {
				Shared = {
					Types = "Types",
					Catalog = "Catalog",
					Network = { Remotes = "Remotes" },
					Config = { Texts = { Notices = "Notices" } },
				},
			}
		end,
	},
}
local gameplay, world, config = {}, {}, {}
for _, name in
	{
		"Inventory",
		"Loot",
		"Mop",
		"Pipes",
		"Opening",
		"Orders",
		"Perks",
		"Plots",
		"Rankings",
		"Rewards",
		"Settings",
		"State",
		"View",
	}
do
	gameplay[name] = name
end
for _, name in
	{ "World", "Hall", "ItemAssets", "ExternalScene", "ExternalStorage", "ExternalCollections", "ExternalMaintenance" }
do
	world[name] = name
end
config.Rules = "Rules"
config.LocalPreviewStorage = "LocalPreviewStorage"
config.LocalPreviewCollections = "LocalPreviewCollections"
local services = {
	PlayerDataService = "Data",
	MonetizationService = "Monetization",
	Parent = {
		Economy = { Economy = "Economy" },
		Gameplay = gameplay,
		World = world,
		Config = config,
		Visuals = { Containers = { Assets = "Assets" } },
	},
}
services.Parent.Services = services
local fake = setmetatable({
	ExternalStorage = ExternalStorage,
	LocalPreviewStorage = profile,
	ExternalCollections = ExternalCollections,
	LocalPreviewCollections = CollectionsProfile,
	Rules = { ActionInterval = 0.1, Range = { Station = 11, Stand = 9 } },
	State = {
		sessions = { [player] = session },
		interface = {
			FireClient = function(_, target, kind, key)
				assert(target == player and kind == "menu")
				table.insert(opened, key)
			end,
		},
	},
	World = {
		ExternalStand = function(_, key)
			return if Slots.index(key) == 1 then anchor else nil
		end,
		Near = function(acting, target, range)
			return acting == player and target ~= nil and acting.Distance <= range
		end,
	},
	Data = {
		Get = function(_, target)
			if target == player then
				return data
			end
		end,
		Update = function(_, target, mutate)
			assert(target == player)
			updates += 1
			mutate(data)
		end,
	},
	Inventory = {
		act = function(actor, given, profileData, action, id, key)
			assert(actor == player and given == plot and profileData == data)
			inventoryCalls[#inventoryCalls + 1] = { action, id, key }
			return false
		end,
	},
	Monetization = {
		prompt = function()
			error("local preview called commerce")
		end,
	},
}, {
	__index = function()
		return {}
	end,
})
environment.require = function(key)
	return fake[key]
end
environment.script = { Parent = { Parent = services.Parent, State = "State", View = "View" } }
fake.Plots = luau.load(fs.readFile("src/server/Gameplay/Plots.luau"), { environment = environment })()
environment.script = { Parent = services }
local Simulator = luau.load(fs.readFile("src/server/Services/SimulatorService.luau"), { environment = environment })()

local function use(action, argument, physical, extra)
	Simulator:Use(player, action, argument, physical == true, extra)
end

use("menu", "terminal", true)
use("menu", "terminal", false)
use("menu", "inventory", true)
use("menu", "collections", true)
use("menu", "01", true)
use("menu", "7", true)
player.Distance = 9.01
use("menu", "1", true)
player.Distance = 9
use("menu", "1", true)
assert(table.concat(opened, ",") == "terminal,1")
use("display", "small-id", true, "1")
use("display", "small-id", false, "01")
use("display", "small-id", false, "7")
use("removeDisplay", nil, false, "8")
use("sell", "small-id", false)
for _, job in { "pipeDone", "pipeCancel", "pipeUpgrade", "mopUpgrade" } do
	use(job, "x", false)
end
use("shopBuy", "paid-id", false)
use("quickSell", nil, false)
assert(updates == 0 and #inventoryCalls == 0)
use("display", "small-id", false, "1")
use("removeDisplay", nil, false, "1")
assert(updates == 2 and inventoryCalls[1][1] == "display" and inventoryCalls[2][1] == "removeDisplay")
assert(inventoryCalls[1][2] == "small-id" and inventoryCalls[2][3] == "1")

plot.Stations.inventory = warehouse
use("menu", "inventory", true)
use("sell", "small-id", false)
assert(#opened == 2 and updates == 2, "nil center must fail even with a marker present")
profile.Layout = { Center = warehouse.Position, Path = { room.Name, warehouse.Name } }
use("menu", "inventory", true)
use("menu", "inventory", false)
use("sell", "small-id", true)
use("sell", "small-id", false)
assert(opened[3] == "inventory" and #opened == 3 and updates == 3 and inventoryCalls[3][1] == "sell")
warehouse.Position += Vector3.new(0.11, 0, 0)
use("sell", "small-id", false)
assert(updates == 3)

use("collection", "small-id", false)
assert(updates == 3)
collect.Name = "CollectionsPrompt"
collect.Parent = plot.Model
collect.Position = ExternalCollections.promptPosition(CollectionsProfile.Layout.FloorPoint)
plot.Stations.collections = collect
assert(fake.Plots.menuPart(plot, "collections") == collect)
assert(fake.Plots.menuPart(plot, "1") == anchor)
assert(fake.Plots.menuPart(plot, "unknown") == nil)
use("menu", "collections", true)
use("menu", "collections", false)
use("collection", "small-id", true)
use("collection", "small-id", false)
assert(opened[4] == "collections" and #opened == 4 and updates == 4 and inventoryCalls[4][1] == "collection")
collect.Parent = nil
use("collection", "small-id", false)
session.Initialized = false
use("display", "small-id", false, "1")
assert(updates == 4)
print(
	"combined external dispatch: local session, station/slot routing, canonical vitrine range, storage fail-closed, commerce rejected"
)
