--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local slots = require("../src/server/World/ExternalVitrineSlots")

local stand = {}
local deps = {
	Catalog = {
		DisplaySizes = { "small", "small", "small", "small", "small", "small", "large", "car" },
		Items = { small = { Size = "small" }, large = { Size = "large" } },
	},
	Types = {},
	Notices = {},
	Format = function() end,
	Audio = { to = function() end },
	Economy = {
		capacity = function()
			return 3
		end,
	},
	World = {
		Near = function(player, target, range)
			return target == stand and player.Distance <= range
		end,
	},
	Rules = { Range = { Stand = 9 } },
	State = { tell = function() end, warn = function() end },
	Plots = {
		standPart = function(_, key)
			return if slots.index(key) == 1 then stand else nil
		end,
		member = function(key)
			return slots.index(key)
		end,
	},
}
local env = {
	game = {
		GetService = function()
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
	require = function(name)
		return assert(deps[name], name)
	end,
}
local Inventory = luau.load(fs.readFile("src/server/Gameplay/Inventory.luau"), { environment = env })()
local first, second, tooLarge =
	{ Id = "a", Kind = "small" }, { Id = "b", Kind = "small" }, { Id = "xx", Kind = "large" }
local data = { Inventory = { first, second, tooLarge }, Displays = {}, Coins = 23 }
local player, plot = { Distance = 9.01 }, { Mode = "External" }
local function use(action, id, key)
	return Inventory.act(player, plot, data, action, id, key)
end

assert(not use("display", "a", "1") and #data.Inventory == 3)
player.Distance = 9
assert(not use("display", "a", "01") and not use("display", "a", "7"))
assert(not use("display", "xx", "1") and #data.Inventory == 3)
assert(use("display", "a", "1") and #data.Inventory == 2 and data.Displays["1"] == first)
assert(not use("display", "b", "1") and data.Inventory[1] == second and data.Displays["1"] == first)
assert(not use("display", "a", "1") and #data.Inventory == 2)
player.Distance = 9.01
assert(not use("removeDisplay", nil, "1") and data.Displays["1"] == first)
player.Distance = 9
table.insert(data.Inventory, { Id = "other", Kind = "small" })
assert(not use("removeDisplay", nil, "1") and #data.Inventory == 3)
table.remove(data.Inventory, 3)
assert(use("removeDisplay", nil, "1") and #data.Inventory == 3 and data.Inventory[3] == first)
assert(not use("removeDisplay", nil, "1") and #data.Inventory == 3 and data.Coins == 23)
print("existing vitrine transfer: distance, slot/size, occupied, capacity, and exactly-once placement/removal; no sale")
