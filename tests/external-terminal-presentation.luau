--!strict
-- Exercise the exact server presentation module and the public (off) profile.
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local approvals = require("../src/server/Config/LocalPreviewTerminalSkins")
assert(next(approvals.ByRank) == nil)
local world = require("../src/shared/Config/Texts/World")
local ui = require("../src/shared/Config/Texts/UI")
local calls = {}
local site = { ByRank = { [3] = { order = true, storage = true }, [9] = { storage = true }, [5] = { order = false } } }
local modules = {
	config = site,
	skin = {
		mount = function(...)
			table.insert(calls, table.pack(...))
			return {}, nil
		end,
	},
	world = world,
	ui = ui,
}
local inject = {
	game = {
		GetService = function()
			return { Shared = { Config = { Texts = { World = "world", UI = "ui" } } } }
		end,
	},
	script = {
		Parent = { ExternalTerminalSkins = "skin", Parent = { Config = { LocalPreviewTerminalSkins = "config" } } },
	},
	require = function(key)
		return modules[key]
	end,
}
local mount =
	luau.load(fs.readFile("src/server/World/ExternalTerminalPresentation.luau"), { environment = inject })().decorate
local owner, other, order, stock = {}, {}, {}, {}
mount(owner, 1, { terminal = order, inventory = stock })
mount(owner, 5, { terminal = order, inventory = stock })
assert(#calls == 0)
mount(owner, 3, { terminal = order, inventory = stock })
assert(#calls == 2)
assert(
	calls[1][1] == owner
		and calls[1][2] == order
		and calls[1][3] == "order"
		and calls[1][4] == "Терминал заказов"
		and calls[1][5] == true
)
assert(calls[2][1] == owner and calls[2][2] == stock and calls[2][3] == "storage" and calls[2][4] == "Склад")
mount(other, 9, { terminal = order })
assert(#calls == 2)
mount(other, 9, { terminal = order, inventory = stock })
assert(#calls == 3 and calls[3][1] == other and calls[3][2] == stock and calls[3][3] == "storage")
local s = fs.readFile("src/server/Services/SimulatorService.luau")
assert(s:find("local plots = State.plots\n\tif ExternalScene.Enabled then", 1, true))
assert(
	s:find(
		'if plot.Mode == "External" then\n\t\t\t\tPresentation.decorate(plot.Model, plot.Rank, plot.Stations)',
		1,
		true
	)
)
print("public profile off; per-rank/per-kind dispatch, isolation and missing station checked")
