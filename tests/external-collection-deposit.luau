--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3

local env = {
	game = {
		GetService = function(_, name)
			assert(name == "ReplicatedStorage")
			return {
				Shared = {
					Catalog = "Catalog",
					Types = "Types",
					Config = { Texts = { Notices = "Notices" } },
					Util = { Format = "Format" },
				},
			}
		end,
	},
	script = {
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
	},
}
local fakeModules = {
	Catalog = {},
	Types = {},
	Notices = {},
	Format = function() end,
	Audio = { to = function() end },
	Economy = {
		collectible = function(kind)
			return kind == "valid"
		end,
	},
	World = {
		Near = function(actor, station, range)
			return (actor.Position - station.Position).Magnitude <= range
		end,
	},
	Rules = { Range = { Station = 11 } },
	State = { tell = function() end },
	Plots = {},
}
env.require = function(key)
	return assert(fakeModules[key], key)
end
local Inventory = luau.load(fs.readFile("src/server/Gameplay/Inventory.luau"), { environment = env })()
local first = { Id = "first", Kind = "valid", Quality = 55 }
local second = { Id = "second", Kind = "valid", Quality = 77 }
local other = { Id = "other", Kind = "uncatalogued", Quality = 33 }
local data = { Inventory = { first, second, other }, Collections = {}, Coins = 2500 }
local player = { Position = Vector3.new(11.01, 0, 0) }
local plot = { Stations = { collections = { Position = Vector3.zero } } }

local function deposit(id)
	return Inventory.act(player, plot, data, "collection", id, nil)
end
assert(not deposit(first.Id) and #data.Inventory == 3 and next(data.Collections) == nil)
player.Position = Vector3.new(11, 0, 0)
assert(not deposit("wrong-id") and #data.Inventory == 3)
assert(not deposit(other.Id) and #data.Inventory == 3)
assert(deposit(first.Id) and #data.Inventory == 2 and data.Collections.valid == first)
assert(not deposit(first.Id) and #data.Inventory == 2 and data.Collections.valid == first)
assert(deposit(second.Id) and #data.Inventory == 2 and data.Collections.valid == second)
assert(table.find(data.Inventory, first) and not table.find(data.Inventory, second))
assert(data.Coins == 2500)
print("existing individual deposit: distance, invalid ID and kind, atomic replacement, duplicate rejection; no sale")
