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

-- Ready-made mud textures from the Creator Store (transparent background, checked in Studio as Texture).
-- The first one is the dense cartoon blob and is used for the middle of a spot.
local BLOB = "rbxassetid://12610563725"
local TEXTURES = {
	"rbxassetid://96077765093233", -- splashes
	"rbxassetid://12101365822", -- soft stain
	"rbxassetid://135240380826970", -- specks
	BLOB,
}

-- One piece of mud: an invisible flat part with the texture drawn on its top. `size` is the diameter.
local function chunk(parent: Instance, at: Vector3, size: number, image: string, tint: Color3?): Chunk
	local model = Instance.new("Model")
	model.Name = "Грязь"
	model.Parent = parent
	local piece = Instance.new("Part")
	piece.Name = "Грязь"
	piece.Size = Vector3.new(size, 0.05, size)
	piece.CFrame = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	piece.Transparency = 1
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Parent = model
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Top
	face.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	face.CanvasSize = Vector2.new(256, 256)
	face.LightInfluence = 0.6
	face.Parent = piece
	local label = Instance.new("ImageLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Image = image
	-- The tint multiplies the texture, so it is applied only partly to keep dark textures readable.
	label.ImageColor3 = if tint then Color3.new(1, 1, 1):Lerp(tint, 0.6) else Color3.new(1, 1, 1)
	label.Parent = face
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
	local chunks = { chunk(model, center + Vector3.yAxis * 0.02, rng:NextNumber(3.4, 4), BLOB, tint) }
	for index = 2, count do
		local angle = (index + rng:NextNumber(-0.35, 0.35)) / (count - 1) * math.pi * 2
		local distance = rng:NextNumber(SPREAD * 0.45, SPREAD)
		-- Different heights keep overlapping pieces from flickering.
		local lift = 0.02 + (index % 4) * 0.012
		local at = center + Vector3.new(math.cos(angle) * distance, lift, math.sin(angle) * distance)
		table.insert(chunks, chunk(model, at, rng:NextNumber(1.8, 2.8), TEXTURES[(index - 1) % #TEXTURES + 1], tint))
	end
	return { Model = model, Center = center, Marker = marker(model, center, markerRadius, caption), Chunks = chunks }
end

-- A piece fades while it is being scrubbed.
function Dirt.fade(piece: Chunk, share: number): ()
	for _, child in piece.Model:GetDescendants() do
		if child:IsA("ImageLabel") then
			child.ImageTransparency = math.clamp(share, 0, 1) * 0.65
		end
	end
end

return Dirt
