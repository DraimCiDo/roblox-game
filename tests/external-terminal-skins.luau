--!strict
-- Mount the real builder on real local Instance datatypes (no game or live workspace).
local rb = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")

local Skins = luau.load(fs.readFile("src/server/World/ExternalTerminalSkins.luau"), {
	environment = {
		Instance = rb.Instance,
		Font = rb.Font,
		Enum = rb.Enum,
		Vector2 = rb.Vector2,
		Color3 = rb.Color3,
		CFrame = rb.CFrame,
		Vector3 = rb.Vector3,
		UDim2 = rb.UDim2,
	},
})()
local T = require("../src/shared/Config/Texts/World")
local V, CF = rb.Vector3, rb.CFrame
local function marker(w, h, d, yaw)
	local p = rb.Instance.new("Part")
	p.Name = "synthetic anchor"
	p.Size = V.new(w, h, d)
	p.CFrame = CF.new(5, 6, 8) * CF.Angles(0, math.rad(yaw), 0)
	p.Anchored = true
	p.CanCollide = true
	local old = rb.Instance.new("ProximityPrompt")
	old.Name = "original prompt"
	old.ObjectText = "untouched"
	old.HoldDuration = 0.125
	old.MaxActivationDistance = 9
	old.Parent = p
	return p
end
local expected = { order = "Терминал заказов", storage = "Склад" }
local titles = { order = T.orderTerminalTitle, storage = require("../src/shared/Config/Texts/UI").titleInventory }
local preview = {}
local mounts = 0
for _, shape in { { 1.5, 1, 1 }, { 3, 2.4, 1.8 }, { 2.35, 2.1, 2.35 }, { 5, 4, 4 } } do
	for _, yaw in { 0, 90, 177, -42 } do
		local original = marker(shape[1], shape[2], shape[3], yaw)
		local originalCF = original.CFrame
		local originalSZ = original.Size
		local owner = rb.Instance.new("Model")
		local oldPrompt = original:GetChildren()[1]
		for _, kind in { "order", "storage" } do
			local title = titles[kind]
			assert(title == expected[kind])
			assert(not Skins.mount(owner, original, kind, title))
			assert(not Skins.mount(owner, original, kind, title, false))
			local model, problem = Skins.mount(owner, original, kind, title, true)
			assert(model, problem)
			assert(model == Skins.mount(owner, original, kind, title, true))
			assert(not Skins.mount(owner, marker(shape[1], shape[2], shape[3], yaw), kind, title, true))
			assert(model:FindFirstChild("StationMarker").Value == original)
			local num, lamps, signs, marks = 0, 0, 0, 0
			local origin = originalCF * CF.new(0, -originalSZ.Y / 2, 0)
			local out = {}
			local maxY = 0
			for _, child in model:GetDescendants() do
				if child:IsA("BasePart") then
					num += 1
					if child.Material == rb.Enum.Material.Neon then
						lamps += 1
					end
					assert(child.Anchored and not child.CanCollide and not child.CanQuery and not child.CanTouch)
					local rel = origin:ToObjectSpace(child.CFrame)
					for _, x in { -1, 1 } do
						for _, y in { -1, 1 } do
							for _, z in { -1, 1 } do
								local corner = rel
									* V.new(x * child.Size.X / 2, y * child.Size.Y / 2, z * child.Size.Z / 2)
								assert(math.abs(corner.X) <= shape[1] / 2 + 0.10, child.Name)
								assert(math.abs(corner.Z) <= shape[3] / 2 + 0.10, child.Name)
								assert(corner.Y >= -0.001 and corner.Y <= shape[2] + 2.37, child.Name)
								maxY = math.max(maxY, corner.Y)
							end
						end
					end
					local stencilRects = {}
					local stencil = child:FindFirstChild("ServiceMark")
					if stencil then
						for _, line in stencil:GetChildren() do
							assert(line:IsA("Frame") and not line.Active)
							table.insert(stencilRects, {
								line.Position.X.Offset / stencil.CanvasSize.X,
								line.Position.Y.Offset / stencil.CanvasSize.Y,
								line.Size.X.Offset / stencil.CanvasSize.X,
								line.Size.Y.Offset / stencil.CanvasSize.Y,
							})
						end
					end
					table.insert(out, {
						stencil = stencilRects,
						name = child.Name,
						size = { child.Size.X, child.Size.Y, child.Size.Z },
						cf = { rel:GetComponents() },
						rgb = { child.Color.R, child.Color.G, child.Color.B },
						shape = if child.Shape == rb.Enum.PartType.Cylinder then "cylinder-x" else "box",
						neon = child.Material == rb.Enum.Material.Neon,
					})
				elseif child:IsA("SurfaceGui") then
					if child.Name == "ServiceMark" then
						marks += 1
						assert(not child.Active and not child.AlwaysOnTop and #child:GetChildren() >= 7)
						continue
					end
					signs += 1
					assert(child.Face == rb.Enum.NormalId.Front and not child.AlwaysOnTop and not child.Active)
					assert(child.MaxDistance > 9 and child.Parent.CFrame.LookVector:Dot(originalCF.LookVector) > 0.91)
					local label = child:FindFirstChild("StationTitle")
					assert(label and label.TextScaled and not label.Active and label.Text:gsub("\n", " ") == title)
				else
					assert(child:IsA("ObjectValue") or child:IsA("TextLabel") or child:IsA("Frame"))
				end
			end
			assert(num <= 20 and num >= 12 and signs == 1 and lamps == 1 and marks == 1)
			assert(original.CFrame == originalCF and original.Size == originalSZ)
			assert(
				original.Transparency == 0
					and original.CanCollide
					and original.Anchored
					and #original:GetChildren() == 1
			)
			assert(
				oldPrompt.Parent == original
					and oldPrompt.ObjectText == "untouched"
					and oldPrompt.HoldDuration == 0.125
					and oldPrompt.MaxActivationDistance == 9
			)
			if shape[1] == 3 and yaw == 0 then
				preview[kind] = { parts = out, title = title, top = maxY }
				print(kind, num, "visual parts; full synthetic height", maxY)
			end
			mounts += 1
		end
		owner:Destroy()
		assert(oldPrompt.Parent == original and #original:GetChildren() == 1)
	end
end
local owner = rb.Instance.new("Model")
local bad = marker(2, 2, 2, 0)
assert(not Skins.mount(owner, bad, "invalid", "unknown", true))
assert(not Skins.mount(owner, bad, "order", "", true))
bad.Anchored = false
assert(not Skins.mount(owner, bad, "order", titles.order, true))
bad.Anchored = true
bad.CFrame = CF.Angles(math.rad(15), 0, 0)
assert(not Skins.mount(owner, bad, "order", titles.order, true))
bad.CFrame = CF.identity
bad.Size = V.new(6, 2, 2)
assert(not Skins.mount(owner, bad, "order", titles.order, true))
bad.Size = V.new(2, 2, 2)
bad.Shape = rb.Enum.PartType.Ball
assert(not Skins.mount(owner, bad, "order", titles.order, true))
bad.Shape = rb.Enum.PartType.Block
local foreign = rb.Instance.new("Folder")
foreign.Name = "OrderStationSkin"
foreign.Parent = owner
assert(not Skins.mount(owner, bad, "order", titles.order, true) and #foreign:GetChildren() == 0)
if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", preview, true))
end
print(mounts, "independent skin mounts validated over 4 marker sizes × 4 facing angles × 2 kinds")
