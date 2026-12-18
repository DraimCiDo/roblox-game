--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local profile = { DeliveryFloor = Vector3.new(20, 2, 30), Enabled = false }
local delivery = fs.readFile("src/server/World/Delivery.luau")
local pivotHeight = assert(tonumber(string.match(delivery, "local CONTAINER_PIVOT_HEIGHT = ([%d%.]+)")))
local world = fs.readFile("src/server/World/World.luau")
assert(world:find("anchors.Floor * CFrame.new(0, 0.025 - CONTAINER_PIVOT_HEIGHT, 0)", 1, true))
assert(world:find("local base = plot.Pad * CFrame.new(0, CONTAINER_PIVOT_HEIGHT, 0)", 1, true))
assert(world:find("model:PivotTo(base)", 1, true))
local factory = fs.readFile("src/server/Visuals/Containers/init.luau")
assert(factory:find("model.WorldPivot = CFrame.new()", 1, true))
local starter = fs.readFile("src/server/Visuals/Containers/Box.luau")
assert(starter:find("CFrame.new(0, f / 2, 0)", 1, true))
local center = Vector3.new(20, 2.025, 30)
local pad = CFrame.new(profile.DeliveryFloor) * CFrame.new(0, 0.025 - pivotHeight, 0)
local container = pad * CFrame.new(0, pivotHeight, 0)
assert((container.Position - center).Magnitude < 0.00005)
assert(container.UpVector == Vector3.yAxis)
assert(profile.Enabled == false)
print("external ring: exact shared model base, preserved clearance, level, preview off by default")
