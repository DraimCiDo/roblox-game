--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Roblox = require("@lune/roblox")
local Vector3, CFrame, Color3, Enum = Roblox.Vector3, Roblox.CFrame, Roblox.Color3, Roblox.Enum
local profile = { DeliveryFloor = Vector3.new(20, 2, 30), DeliveryHallAxis = Vector3.new(45, 0, 30) }
local Facing = luau.load(fs.readFile("src/server/World/ExternalContainerFacing.luau"), {
	environment = { Vector3 = Vector3, CFrame = CFrame },
})()
local ring = assert(Facing.ring(profile.DeliveryFloor, profile.DeliveryHallAxis))
local expected = Vector3.xAxis
assert((ring.Position - profile.DeliveryFloor).Magnitude < 0.00001)
assert(ring.LookVector:Dot(expected) > 0.99999 and ring.UpVector.Y > 0.99999)
assert(not Facing.ring(profile.DeliveryFloor, profile.DeliveryFloor))
local base = ring * CFrame.new(0, 0.025 - 1.05, 0) * CFrame.new(0, 1.05, 0)
assert(math.abs(base.Position.Y - profile.DeliveryFloor.Y - 0.025) < 0.00001)
assert(math.abs(base.Position.X - profile.DeliveryFloor.X) < 0.00001)
assert(math.abs(base.Position.Z - profile.DeliveryFloor.Z) < 0.00001)

local function piece(build, name, frame, size)
	local created = { Name = name, CFrame = frame, Size = size }
	table.insert(build.Parts, created)
	return created
end
local Common = setmetatable({
	TEXTURES = setmetatable({}, {
		__index = function()
			return ""
		end,
	}),
	add = piece,
	addCylinder = function(build, name, at, _, depth, diameter)
		return piece(build, name, CFrame.new(at), Vector3.new(diameter, diameter, depth))
	end,
	join = function(build, group, item)
		build.Layout.Groups[group] = build.Layout.Groups[group] or {}
		table.insert(build.Layout.Groups[group], item)
	end,
	hinge = function() end,
	skin = function() end,
	light = function()
		return {}
	end,
	sign = function()
		return {}
	end,
	outerFace = function()
		return Enum.NormalId.Front
	end,
}, {
	__index = function()
		return Color3.new(1, 1, 1)
	end,
})
local labels = setmetatable({}, {
	__index = function(_, k)
		return k
	end,
})
local deps = {
	Texts = labels,
	Audio = {},
	Common = Common,
	Assets = {
		place = function()
			return nil
		end,
	},
}
local parent = { Common = "Common", Assets = "Assets", Parent = { Parent = { Network = { Audio = "Audio" } } } }
local env = {
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
	game = {
		GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return { Shared = { Config = { Texts = { World = "Texts" } } } }
			end
			return {}
		end,
	},
	script = { Parent = parent },
	require = function(name)
		return assert(deps[name], tostring(name))
	end,
	Instance = {
		new = function()
			return {}
		end,
	},
}
local function execute(name, isVariant)
	local module = luau.load(fs.readFile("src/server/Visuals/Containers/" .. name .. ".luau"), { environment = env })()
	local slots, prompts = {}, {}
	local build = {
		Layout = { Rest = {}, Named = {}, Groups = {}, Hinges = {} },
		Kit = {
			Prompt = function(part, text, _, _, action, key)
				assert(action == "open")
				table.insert(prompts, { Part = part, Text = text, Key = key })
				return {}
			end,
			Click = function() end,
		},
		Model = { Name = name },
		Parts = {},
		Use = function() end,
		Variant = isVariant,
	}
	module["build" .. name](build, slots)
	return slots, prompts, build
end
local function hallProjection(node)
	return (base:PointToWorldSpace(node.CFrame.Position) - base.Position):Dot(base.LookVector)
end
for _, variant in { false, true } do
	local _, _, box = execute("Box", variant)
	assert(hallProjection(box.Layout.Named.Front) > 2)
	local _, cratePrompts = execute("Crate", variant)
	assert(#cratePrompts == 4 and cratePrompts[1].Key == "1" and cratePrompts[2].Key == "2")
	assert(hallProjection(cratePrompts[1].Part) > 2 and hallProjection(cratePrompts[3].Part) < -2)
	local safeSlots, safePrompts = execute("Safe", variant)
	assert(safePrompts[1].Part == safeSlots[3] and safePrompts[1].Text == "safeTurn")
	assert(safeSlots[3].Name == "Ручка" and hallProjection(safeSlots[3]) > 3.5)
	local _, cargoPrompts = execute("Cargo", variant)
	assert(#cargoPrompts == 3 and cargoPrompts[3].Key == "doors")
	for _, prompt in cargoPrompts do
		assert(hallProjection(prompt.Part) > 7.5)
	end
	local _, _, secret = execute("Secret", variant)
	assert(math.abs(hallProjection(secret.Layout.Named.Orb)) < 0.00001)
end
print(
	"Local container orientation: exact hall direction, ring position and +.025 gap; actual safe crank, cargo locks/handle, crate clamps, box front, centered secret orb verified"
)
