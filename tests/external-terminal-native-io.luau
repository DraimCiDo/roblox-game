--!strict
local R = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local luau = require("@lune/luau")
local I, V, C = R.Instance, R.Vector3, R.CFrame
local skin = luau.load(fs.readFile("src/server/World/ExternalTerminalSkins.luau"), { environment = table.clone(R) })()
local titles = {
	order = require("../src/shared/Config/Texts/World").orderTerminalTitle,
	storage = require("../src/shared/Config/Texts/UI").titleInventory,
}
local container = I.new("Model")
container.Name = "CORPA_Terminal_Study"
local function build(kind: string, x: number, height: number, yaw: number)
	local owner = I.new("Model")
	owner.Name = kind
	local marker = I.new("Part")
	marker.Name = "Station"
	marker.Anchored = true
	marker.Size = V.new(3, height, 1.6)
	marker.CFrame = C.new(x, height / 2, 0) * C.Angles(0, math.rad(yaw), 0)
	marker.Parent = owner
	local trigger = I.new("Part")
	trigger.Name = "PromptAnchor"
	trigger.Size = V.one
	trigger.Anchored = true
	trigger.Transparency = 1
	trigger.CanCollide, trigger.CanTouch, trigger.CanQuery = false, false, false
	trigger.CFrame = marker.CFrame * C.new(0, height / 2 + 0.25, 0)
	trigger.Parent = owner
	local prompt = I.new("ProximityPrompt")
	prompt.Name = "FixturePrompt"
	prompt.Enabled = false
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.ObjectText = titles[kind]
	prompt.Parent = trigger
	local created, why = skin.mount(owner, marker, kind, titles[kind], true)
	assert(created, why)
	owner.Parent = container
end
build("order", -3.25, 2.6, -8)
build("storage", 3.25, 2.2, 8)
local function prove(root)
	for kind, skinName in { order = "OrderStationSkin", storage = "StorageStationSkin" } do
		local grid = root[kind]
		local model = grid[skinName]
		assert(model.ModelStreamingMode == R.Enum.ModelStreamingMode.Atomic)
		local marker = grid.Station
		assert(model.StationMarker.Value == marker, "station references crossed on reload")
		local trigger = grid.PromptAnchor
		assert(trigger ~= marker and trigger.Parent == grid and trigger.FixturePrompt.Enabled == false)
		assert(trigger.FixturePrompt.ObjectText == titles[kind] and trigger.FixturePrompt.MaxActivationDistance == 9)
		assert(
			(trigger.CFrame.Position - (marker.CFrame * C.new(0, marker.Size.Y / 2 + 0.25, 0)).Position).Magnitude
				< 0.0001
		)
		local pieces, screens, prompts = 0, 0, 0
		for _, v in grid:GetDescendants() do
			assert(not v:IsA("LuaSourceContainer") and not v:IsA("RemoteEvent") and not v:IsA("RemoteFunction"))
			if v:IsA("ProximityPrompt") then
				prompts += 1
				assert(v == trigger.FixturePrompt and not v:IsDescendantOf(model))
			elseif v:IsDescendantOf(model) and v:IsA("BasePart") then
				pieces += 1
				assert(v.Anchored and not v.CanCollide and not v.CanTouch and not v.CanQuery)
			elseif v:IsA("TextLabel") then
				screens += 1
				local face = R.Font.fromEnum(R.Enum.Font.GothamBold)
				assert(v.FontFace.Weight == face.Weight and v.FontFace.Family == face.Family)
				assert(v.Text:gsub("\n", " ") == titles[kind] and not v.Active)
			end
		end
		assert(pieces == 17 and screens == 1 and prompts == 1)
	end
end
prove(container)
local rbxm = R.serializeModel({ container })
local read = R.deserializeModel(rbxm)
assert(#read == 1)
prove(read[1])
local game = I.new("DataModel")
local room = game:GetService("Workspace")
container.Parent = room
local floor = I.new("Part")
floor.Name = "ReviewFloor"
floor.Anchored = true
floor.Size = V.new(22, 0.3, 16)
floor.CFrame = C.new(0, -0.15, 0)
floor.Color = R.Color3.fromRGB(102, 115, 119)
floor.Material = R.Enum.Material.SmoothPlastic
floor.Parent = room
local cam = I.new("Camera")
cam.Name = "ReviewCamera"
cam.FieldOfView = 42
cam.CFrame = C.lookAt(V.new(0.6, 5.25, -14), V.new(0, 2.1, 0))
cam.Focus = C.new(0, 2.1, 0)
cam.Parent = room
room.CurrentCamera = cam
local rbxl = R.serializePlace(game)
local restored = R.deserializePlace(rbxl):GetService("Workspace")
prove(restored.CORPA_Terminal_Study)
assert(restored.CurrentCamera == restored.ReviewCamera)
if process.args[1] then
	local prefix = process.args[1] .. "/CORPA-Terminals"
	fs.writeFile(prefix .. ".rbxm", rbxm)
	fs.writeFile(prefix .. ".rbxl", rbxl)
end
print(
	"Terminal pair: model and place round trips retained 34 non-interactive visual parts, two localized screens, two independent marker references and original stand-in prompts, plus the saved inspection camera. No engine streaming claimed."
)
