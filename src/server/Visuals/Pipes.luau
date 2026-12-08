--!strict
-- Looks of the pipe repair job: the tool stand, the wrench held by a character and the leaking pipes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local Pipes = {}

export type Leak = { Model: Model, Anchor: Part }

local STEEL = Color3.fromRGB(176, 184, 214)
local RED = Color3.fromRGB(255, 80, 90)
local STAND = Color3.fromRGB(98, 106, 178)
local PIPE = Color3.fromRGB(120, 132, 190)
local RUST = Color3.fromRGB(176, 104, 54)
local WATER = Color3.fromRGB(110, 200, 255)
local CAPTION = Color3.fromRGB(110, 230, 255)

local TINTS: { [string]: Color3 } = {
	normal = PIPE,
	big = Color3.fromRGB(150, 120, 210),
	rusty = RUST,
	rush = Color3.fromRGB(255, 120, 110),
}

local function part(
	parent: Instance,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	frame: CFrame,
	color: Color3
): Part
	local result = Instance.new("Part")
	result.Name = name
	result.Shape = shape
	result.Size = size
	result.CFrame = frame
	result.Color = color
	result.Material = Enum.Material.SmoothPlastic
	result.Anchored = true
	result.CanCollide = false
	result.CanQuery = false
	result.CanTouch = false
	result.Parent = parent
	return result
end

-- A wrench lying along the -Z axis of `frame`, its jaws at the far end.
local function wrench(parent: Instance, frame: CFrame): ()
	local block = Enum.PartType.Block
	part(parent, "Рукоять", block, Vector3.new(0.28, 0.16, 1.7), frame * CFrame.new(0, 0, -0.2), STEEL)
	part(parent, "Накладка", block, Vector3.new(0.34, 0.2, 0.7), frame * CFrame.new(0, 0, 0.35), RED)
	part(parent, "Головка", block, Vector3.new(0.8, 0.16, 0.5), frame * CFrame.new(0, 0, -1.2), STEEL)
	part(parent, "Губа", block, Vector3.new(0.26, 0.16, 0.55), frame * CFrame.new(-0.27, 0, -1.55), STEEL)
	part(parent, "Губа", block, Vector3.new(0.26, 0.16, 0.55), frame * CFrame.new(0.27, 0, -1.55), STEEL)
end

-- The stand: a board with a wrench on a hook and a short piece of pipe. Returns the part the prompts sit on.
function Pipes.station(parent: Instance, foot: CFrame): Part
	local block = Enum.PartType.Block
	local base = part(
		parent,
		"Стойка с инструментами",
		block,
		Vector3.new(5, 0.4, 2.4),
		foot * CFrame.new(0, 0.2, 0),
		STAND
	)
	base.CanQuery = true
	part(parent, "Щит", block, Vector3.new(4.6, 4.2, 0.3), foot * CFrame.new(0, 2.5, -0.8), STAND)
	part(parent, "Кант", block, Vector3.new(4.9, 0.3, 0.45), foot * CFrame.new(0, 4.7, -0.8), RED)
	part(parent, "Крюк", Enum.PartType.Ball, Vector3.new(0.3, 0.3, 0.3), foot * CFrame.new(0, 3.6, -0.55), STEEL)
	wrench(parent, foot * CFrame.new(0, 2.9, -0.55) * CFrame.Angles(math.rad(90), 0, 0))
	local upright = CFrame.Angles(0, 0, math.rad(90))
	part(
		parent,
		"Труба",
		Enum.PartType.Cylinder,
		Vector3.new(2.2, 1, 1),
		foot * CFrame.new(1.4, 1.3, 0.3) * upright,
		PIPE
	)
	part(
		parent,
		"Фланец",
		Enum.PartType.Cylinder,
		Vector3.new(0.3, 1.5, 1.5),
		foot * CFrame.new(1.4, 0.55, 0.3) * upright,
		STEEL
	)
	return base
end

-- Welds a wrench to the right hand. Returns the model.
function Pipes.equip(character: Model): Model?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not hand or not hand:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Гаечный ключ в руках"
	local drop = if hand.Name == "RightHand" then 0.1 else -0.9
	wrench(model, hand.CFrame * CFrame.new(0, drop, -0.4))
	for _, piece in model:GetChildren() do
		if piece:IsA("BasePart") then
			piece.Massless = true
			piece.Anchored = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = hand
			weld.Part1 = piece
			weld.Parent = piece
		end
	end
	model.Parent = character
	return model
end

-- A burst pipe standing on the floor: spraying water, a puddle, a glow and a caption.
function Pipes.leak(parent: Instance, at: Vector3, kind: string, caption: string): Leak
	local model = Instance.new("Model")
	model.Name = "Протечка"
	local tint = TINTS[kind] or PIPE
	local upright = CFrame.Angles(0, 0, math.rad(90))
	local floor = CFrame.new(at)
	part(
		model,
		"Лужа",
		Enum.PartType.Cylinder,
		Vector3.new(0.05, 8, 8),
		floor * CFrame.new(0, 0.04, 0) * upright,
		WATER
	).Transparency =
		0.4
	part(
		model,
		"Фланец",
		Enum.PartType.Cylinder,
		Vector3.new(0.5, 3.2, 3.2),
		floor * CFrame.new(0, 0.25, 0) * upright,
		STEEL
	)
	local riser = part(
		model,
		"Труба",
		Enum.PartType.Cylinder,
		Vector3.new(5, 1.5, 1.5),
		floor * CFrame.new(0, 3, 0) * upright,
		tint
	)
	part(
		model,
		"Муфта",
		Enum.PartType.Cylinder,
		Vector3.new(0.6, 2, 2),
		floor * CFrame.new(0, 1.6, 0) * upright,
		STEEL
	)
	part(
		model,
		"Муфта",
		Enum.PartType.Cylinder,
		Vector3.new(0.6, 2, 2),
		floor * CFrame.new(0, 4.4, 0) * upright,
		STEEL
	)
	part(model, "Колпак", Enum.PartType.Ball, Vector3.new(1.9, 1.9, 1.9), floor * CFrame.new(0, 5.5, 0), tint)
	part(
		model,
		"Трещина",
		Enum.PartType.Block,
		Vector3.new(0.18, 1.1, 0.18),
		floor * CFrame.new(0, 3.2, 0.72),
		Color3.fromRGB(30, 30, 50)
	)

	local jet = part(
		model,
		"Струя",
		Enum.PartType.Block,
		Vector3.new(0.3, 0.3, 0.3),
		floor * CFrame.new(0, 3.2, 0.9),
		WATER
	)
	jet.Transparency = 1
	local spray = Instance.new("ParticleEmitter")
	spray.Color = ColorSequence.new(WATER)
	spray.LightEmission = 0.4
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.15) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.8) })
	spray.Lifetime = NumberRange.new(0.6, 1.1)
	spray.Speed = NumberRange.new(12, 18)
	spray.SpreadAngle = Vector2.new(14, 14)
	spray.Acceleration = Vector3.new(0, -32, 0)
	spray.EmissionDirection = Enum.NormalId.Back
	spray.Rate = 70
	spray.Parent = jet
	local steam = Instance.new("ParticleEmitter")
	steam.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.6) })
	steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	steam.Lifetime = NumberRange.new(1, 1.6)
	steam.Speed = NumberRange.new(2, 4)
	steam.SpreadAngle = Vector2.new(35, 35)
	steam.Acceleration = Vector3.new(0, 4, 0)
	steam.EmissionDirection = Enum.NormalId.Top
	steam.Rate = 12
	steam.Parent = jet

	local glow = Instance.new("Highlight")
	glow.FillTransparency = 1
	glow.OutlineColor = CAPTION
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	glow.Parent = model

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(200, 34)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 3.4, 0)
	billboard.MaxDistance = 90
	billboard.LightInfluence = 0
	billboard.Parent = riser
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Text = caption
	text.TextColor3 = CAPTION
	text.TextStrokeTransparency = 0.2
	text.TextScaled = true
	text.FontFace = Theme.Fonts.Display
	text.Parent = billboard

	model.PrimaryPart = riser
	model.Parent = parent
	return { Model = model, Anchor = riser }
end

return Pipes
