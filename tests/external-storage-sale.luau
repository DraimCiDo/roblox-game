--!strict
local ExternalStorage = require("../src/server/World/ExternalStorage")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Vector3 = require("@lune/roblox").Vector3

local center = Vector3.new(10, 20, 30)
local marker = { Name = "FixtureWarehouse", Position = center, Anchored = true }
function marker:IsA(class)
	return class == "Part"
end
local room = { Name = "FixtureRoom" }
function room:GetChildren()
	return { marker }
end
local layout = { Path = { room.Name, marker.Name }, Center = center }
local world = {}
function world:GetChildren()
	return { room }
end

local function moduleTree()
	local storage = {
		Shared = {
			Catalog = "Catalog",
			Types = "Types",
			Config = { Texts = { Notices = "Notices" } },
			Util = { Format = "Format" },
		},
	}
	local server = {
		Network = { Audio = "Audio" },
		Economy = { Economy = "Economy" },
		World = { World = "World" },
		Config = { Rules = "Rules" },
	}
	return {
		game = {
			GetService = function(_, name)
				assert(name == "ReplicatedStorage")
				return storage
			end,
		},
		script = {
			Parent = { Parent = server, State = "State", Plots = "Plots" },
		},
	}
end

local env = moduleTree()
local fakeModules = {
	Catalog = {},
	Types = {},
	Notices = {},
	Format = function() end,
	Audio = { to = function() end },
	Economy = {
		payout = function(_, item)
			return item.Value
		end,
		credit = function(data, value)
			data.Coins += value
			data.Earned += value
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
local data = { Inventory = { { Id = "starter-find", Value = 125 } }, Coins = 2500, Earned = 0 }
local player = { Position = center + Vector3.new(11.01, 0, 0) }
local plot = { Stations = { inventory = marker } }

local function sell(id)
	if not ExternalStorage.authorized(world, layout, plot.Stations.inventory, "sell", id, false) then
		return false
	end
	return Inventory.act(player, plot, data, "sell", id, nil)
end
assert(not sell("starter-find") and #data.Inventory == 1 and data.Coins == 2500)
player.Position = center + Vector3.new(11, 0, 0)
assert(not sell("wrong-id") and #data.Inventory == 1 and data.Coins == 2500)
assert(sell("starter-find") and #data.Inventory == 0 and data.Coins == 2625 and data.Earned == 125)
assert(not sell("starter-find") and data.Coins == 2625)
print("existing warehouse sale: outside radius, wrong ID, exact radius, duplicate requests all behave")
