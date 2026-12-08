--!strict
-- A dirty spot of the mopping job: separate pieces of mud that get scrubbed away and a hologram marker above.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

export type Chunk = { Model: Model, Position: Vector3, Progress: number }
export type Spot = { Model: Model, Center: Vector3, Marker: Model, Chunks: { Chunk } }

local Dirt = {}

-- Client animates the models with this tag (spinning and bobbing).
Dirt.MARKER_TAG = "MopMarker"

local SPREAD = 2.6
-- Bright lemon stands out against the cyan interface and floor (playtest 21.11: the marker was too dim).
local HOLOGRAM = Color3.fromRGB(255, 236, 60)
local rng = Random.new()

local function neon(parent: Instance, name: string, size: Vector3, frame: CFrame, transparency: number): Part
	local result = Instance.new("Part")
	result.Name = name
	result.Size = size
	result.CFrame = frame
	result.Color = HOLOGRAM
	result.Material = Enum.Material.Neon
	result.Transparency = transparency
	result.Anchored = true
	result.CanCollide = false
	result.CanQuery = false
	result.CanTouch = false
	result.CastShadow = false
	result.Parent = parent
	return result
end

local function marker(parent: Instance, center: Vector3, radius: number, caption: string): Model
	local model = Instance.new("Model")
	model.Name = "Метка"

	-- Dashed ring on the floor showing where to step in.
	for index = 0, 15 do
		local angle = index / 16 * math.pi * 2
		local at = center + Vector3.new(math.cos(angle) * radius, 0.2, math.sin(angle) * radius)
		neon(
			model,
			"Кольцо",
			Vector3.new(radius * 0.25, 0.16, 0.4),
			CFrame.lookAt(at, center + Vector3.yAxis * 0.2),
			0
		)
	end
	local diamond = CFrame.new(center + Vector3.yAxis * 4.2) * CFrame.Angles(math.rad(45), 0, math.rad(45))
	local gem = neon(model, "Ромб", Vector3.one * 1.1, diamond, 0.1)

	local light = Instance.new("PointLight")
	light.Color = HOLOGRAM
	light.Range = 16
	light.Brightness = 2
	light.Parent = gem

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(180, 34)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0)
	billboard.MaxDistance = 80
	billboard.LightInfluence = 0
	billboard.Parent = gem
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = caption
	text.TextColor3 = HOLOGRAM
	text.TextStrokeTransparency = 0.2
	text.TextScaled = true
	text.FontFace = Theme.Fonts.Display
	text.Parent = billboard

	model.PrimaryPart = gem
	CollectionService:AddTag(model, Dirt.MARKER_TAG)
	model.Parent = parent
	return model
end

local MUD = Color3.fromRGB(138, 92, 56)
local SHINE = Color3.fromRGB(214, 162, 108)

local function blob(parent: Instance, shape: Enum.PartType, size: Vector3, frame: CFrame, color: Color3): Part
	local result = Instance.new("Part")
	result.Name = "Грязь"
	result.Shape = shape
	result.Size = size
	result.CFrame = frame
	result.Color = color
	result.Material = Enum.Material.SmoothPlastic
	result.Anchored = true
	result.CanCollide = false
	result.CanQuery = false
	result.CanTouch = false
	result.CastShadow = false
	result.Parent = parent
	return result
end

-- A cartoon splat: a glossy flat puddle with a lighter top layer, and for some pieces a round blob with
-- a highlight. `at` is on the floor; `size` is the puddle diameter. Built in code, nothing to download.
local function chunk(parent: Instance, at: Vector3, size: number, round: boolean, tint: Color3?): Chunk
	local model = Instance.new("Model")
	model.Name = "Грязь"
	model.Parent = parent
	local base = tint or MUD
	local shine = if tint then tint:Lerp(SHINE, 0.45) else SHINE
	local yaw = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	-- Cylinders lie along X, turned to stand up.
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	local height = size * 0.07
	blob(
		model,
		Enum.PartType.Cylinder,
		Vector3.new(height, size, size * rng:NextNumber(0.8, 1)),
		yaw * CFrame.new(0, height / 2, 0) * upright,
		base
	)
	local top = size * 0.7
	blob(
		model,
		Enum.PartType.Cylinder,
		Vector3.new(height, top, top * 0.85),
		yaw * CFrame.new(size * 0.05, height * 1.5, 0) * upright,
		base:Lerp(shine, 0.35)
	)
	if round then
		local ball = size * 0.55
		local sphere = blob(
			model,
			Enum.PartType.Ball,
			Vector3.new(ball, ball * 0.8, ball),
			yaw * CFrame.new(0, height * 2 + ball * 0.3, 0),
			base
		)
		blob(
			model,
			Enum.PartType.Ball,
			Vector3.one * ball * 0.22,
			sphere.CFrame * CFrame.new(-ball * 0.18, ball * 0.28, -ball * 0.18),
			shine
		)
	else
		local bubble = size * 0.16
		blob(
			model,
			Enum.PartType.Ball,
			Vector3.one * bubble,
			yaw * CFrame.new(-size * 0.16, height * 2 + bubble * 0.3, size * 0.12),
			shine
		)
	end
	return { Model = model, Position = at, Progress = 0 }
end

-- `center` lies on the floor; `count` pieces of mud are spread around it. `tint` darkens stubborn mud.
function Dirt.spawn(
	parent: Instance,
	center: Vector3,
	count: number,
	markerRadius: number,
	caption: string,
	tint: Color3?
): Spot
	local model = Instance.new("Model")
	model.Name = "Грязное пятно"
	model.Parent = parent
	local chunks = { chunk(model, center + Vector3.yAxis * 0.02, rng:NextNumber(2.4, 2.9), true, tint) }
	for index = 2, count do
		local angle = (index + rng:NextNumber(-0.35, 0.35)) / (count - 1) * math.pi * 2
		local distance = rng:NextNumber(SPREAD * 0.45, SPREAD)
		-- Different heights keep overlapping pieces from flickering.
		local lift = 0.02 + (index % 4) * 0.012
		local at = center + Vector3.new(math.cos(angle) * distance, lift, math.sin(angle) * distance)
		table.insert(chunks, chunk(model, at, rng:NextNumber(1.5, 2.3), index % 3 == 0, tint))
	end
	return { Model = model, Center = center, Marker = marker(model, center, markerRadius, caption), Chunks = chunks }
end

-- A piece fades while it is being scrubbed.
function Dirt.fade(piece: Chunk, share: number): ()
	for _, child in piece.Model:GetDescendants() do
		if child:IsA("BasePart") then
			child.Transparency = math.clamp(share, 0, 1) * 0.65
		end
	end
end

return Dirt
