--!strict
-- Read-only instruments. Parent to the unscaled ScreenGui (default CoreUISafeInsets),
-- not the landscape-scaled action rail. Never covers a modal or captures taps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Style = require(script.Parent.Style)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)

local StatusStrip = {}

-- Local-only palette of the technical theme. No dependencies on common UI tokens.
local COLORS = table.freeze({
	Surface = Color3.fromRGB(26, 32, 36),
	Border = Color3.fromRGB(184, 138, 78),
	Divider = Color3.fromRGB(102, 84, 61),
	Track = Color3.fromRGB(65, 64, 58),
	Value = Color3.fromRGB(251, 246, 237),
	Muted = Color3.fromRGB(233, 216, 189),
	Accent = Color3.fromRGB(244, 187, 106),
	Level = Color3.fromRGB(255, 205, 130),
	Progress = Color3.fromRGB(239, 180, 87),
	Coin = Color3.fromRGB(255, 203, 115),
	CoinInner = Color3.fromRGB(128, 92, 53),
	CoinStamp = Color3.fromRGB(255, 235, 169),
})
local BEVEL = 7
local SEGMENTS = 12
local GAP = 2

export type Widgets = {
	Balance: TextLabel,
	Pop: UIScale,
	Level: TextLabel,
	SetProgress: (number) -> (),
	Count: TextLabel,
	Queue: TextLabel,
}

local function staticFrame(parent: Instance, name: string, color: Color3?, z: number): Frame
	local frame = Style.frame(parent, color)
	frame.Name = name
	frame.Active, frame.Selectable, frame.Interactable = false, false, false
	frame.ZIndex = z
	return frame
end

-- Construct the 7 px chamfers using axial scanlines, so there is no asset,
-- opaque rounded corner or rotated rectangular surface outside the outline.
local function bevel(parent: Frame, name: string, color: Color3, cut: number, inset: number, z: number): Frame
	local layer = staticFrame(parent, name, nil, z)
	layer.Position = UDim2.fromOffset(inset, inset)
	layer.Size = UDim2.new(1, -2 * inset, 1, -2 * inset)
	local mid = staticFrame(layer, "Body", color, z)
	mid.Position = UDim2.fromOffset(0, cut)
	mid.Size = UDim2.new(1, 0, 1, -2 * cut)
	for row = 0, cut - 1 do
		local offset = cut - row
		local top = staticFrame(layer, "TopEdge", color, z)
		top.Position = UDim2.fromOffset(offset, row)
		top.Size = UDim2.new(1, -2 * offset, 0, 1)
		local bottom = staticFrame(layer, "BottomEdge", color, z)
		bottom.Position = UDim2.new(0, offset, 1, -row - 1)
		bottom.Size = top.Size
	end
	return layer
end

local function coinPlate(parent: Frame, name: string, color: Color3, scale: number, z: number): Frame
	local plate = staticFrame(parent, name, nil, z)
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.fromScale(0.5, 0.5)
	plate.Size = UDim2.fromScale(scale, scale * 0.88)
	-- Each row ends exactly at the next row; sizing uses scales to follow coin pulse.
	local widths = { 0.57, 0.73, 0.89, 1, 1, 1, 0.89, 0.73, 0.57 }
	for i, ratio in widths do
		local band = staticFrame(plate, "Band", color, z)
		band.Position = UDim2.fromScale((1 - ratio) / 2, (i - 1) / #widths)
		band.Size = UDim2.fromScale(ratio, 1 / #widths)
	end
	return plate
end

local function gauge(track: Frame): (number) -> ()
	local fraction = Instance.new("NumberValue")
	fraction.Name = "Fraction"
	fraction.Value = 0
	fraction.Parent = track
	local fills: { Frame } = {}
	for i = 1, SEGMENTS do
		local step = staticFrame(track, "Segment" .. i, COLORS.Track, 3)
		step.Position = UDim2.fromScale((i - 1) / SEGMENTS, 0)
		step.Size = UDim2.new(1 / SEGMENTS, -GAP, 1, 0)
		local fill = staticFrame(step, "Fill", COLORS.Progress, 4)
		fill.Size = UDim2.fromScale(0, 1)
		table.insert(fills, fill)
	end
	fraction.Changed:Connect(function(value: number)
		for i, fill in fills do
			local portion = math.clamp(value * SEGMENTS - (i - 1), 0, 1)
			fill.Size = UDim2.fromScale(portion, 1)
			fill.Visible = portion > 0
		end
	end)
	for _, fill in fills do
		fill.Visible = false
	end
	local desired = 0
	local active: Tween? = nil
	return function(progress: number): ()
		local bounded = math.clamp(progress, 0, 1)
		if desired == bounded then
			return
		end
		desired = bounded
		if active then
			active:Cancel()
		end
		active = Style.tween(fraction, { Value = bounded }, 0.25)
	end
end

local function text(parent: Instance, name: string, value: string, color: Color3, font: Font): TextLabel
	local label = Style.label(parent, value, 14, color, font)
	label.Name = name
	label.Active, label.Selectable, label.Interactable = false, false, false
	label.ZIndex = 3
	label.TextWrapped = false
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	-- Prevent normal values from ballooning; allow translated labels to fit their own column.
	local limit = Instance.new("UITextSizeConstraint")
	limit.Name = "TypeSize"
	limit.MinTextSize, limit.MaxTextSize = 10, 14
	limit.Parent = label
	return label
end

local function rect(gui: GuiObject, x: number, y: number, w: number, h: number): ()
	gui.Position = UDim2.fromOffset(x, y)
	gui.Size = UDim2.fromOffset(math.max(0, w), h)
end

local function typeSize(label: TextLabel, maximum: number): ()
	local limit = label:FindFirstChild("TypeSize") :: UITextSizeConstraint
	limit.MaxTextSize = maximum
end

function StatusStrip.build(overlay: ScreenGui): Widgets
	local card = staticFrame(overlay, "PlayerStatus", nil, 1)
	card.AnchorPoint = Vector2.new(0.5, 0)
	bevel(card, "Rim", COLORS.Border, BEVEL, 0, 1)
	bevel(card, "Face", COLORS.Surface, BEVEL - 1, 1, 2)
	local upper = staticFrame(card, "IndexUpper", COLORS.Accent, 3)
	upper.Position, upper.Size = UDim2.fromOffset(8, 3), UDim2.fromOffset(20, 1)
	local lower = staticFrame(card, "IndexLower", COLORS.Accent, 3)
	lower.Position, lower.Size = UDim2.new(1, -28, 1, -4), UDim2.fromOffset(20, 1)

	local coin = staticFrame(card, "Coin", nil, 3)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coinPlate(coin, "Token", COLORS.Coin, 0.98, 3)
	coinPlate(coin, "Inset", COLORS.CoinInner, 0.74, 4)
	local stamp = staticFrame(coin, "Stamp", COLORS.CoinStamp, 5)
	stamp.AnchorPoint = Vector2.new(0.5, 0.5)
	stamp.Position, stamp.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.26, 0.26)
	stamp.Rotation = 45
	-- Only the coin animates when money is earned; the card never changes footprint.
	local pop = Instance.new("UIScale")
	pop.Parent = coin
	local caption = text(card, "BalanceCaption", Texts.hudBalanceCaption, COLORS.Muted, Style.Bold)
	local balance = text(card, "Balance", "0", COLORS.Value, Style.Mono)
	local divider = staticFrame(card, "Divider", nil, 3)
	for i = 1, 8 do
		local tick = staticFrame(divider, "Notch", COLORS.Divider, 3)
		tick.Position = UDim2.fromScale(0, (i - 0.5) / 8)
		tick.Size = UDim2.new(1, 0, 0, 1)
	end
	local level = text(card, "Level", Texts.levelInitial, COLORS.Level, Style.Bold)
	local queue = text(card, "Orders", "", COLORS.Muted, Style.Body)
	queue.TextXAlignment = Enum.TextXAlignment.Right
	local track = staticFrame(card, "Progress", nil, 3)
	local setProgress = gauge(track)
	local count = text(card, "ProgressCount", "", COLORS.Value, Style.Body)
	count.TextXAlignment = Enum.TextXAlignment.Right

	local function fit(): ()
		local safe = overlay.AbsoluteSize
		if safe.X <= 0 or safe.Y <= 0 then
			return
		end -- engine updates AbsoluteSize on mounting
		local compact = safe.X < 560 or safe.Y < 420
		local width = math.max(1, math.min(if compact then 344 else 376, math.floor(safe.X) - 16))
		local height = if compact then 40 else 56
		local split = math.floor(width * 0.36)
		local pad = if compact then 8 else 12
		local dotSize = if compact then 19 else 25
		local textX = pad + dotSize + (if compact then 6 else 8)
		local right = split + pad + 2
		local rightWidth = width - right - pad
		local levelWidth = math.floor(rightWidth * 0.42)
		local countWidth = math.min(if compact then 66 else 76, math.floor(rightWidth * 0.49))
		card.Position = UDim2.new(0.5, 0, 0, if compact then 4 else 8)
		card.Size = UDim2.fromOffset(width, height)
		rect(coin, pad + dotSize * 0.5, height * 0.5, dotSize, dotSize)
		rect(caption, textX, if compact then 2 else 7, split - textX - 6, if compact then 12 else 16)
		rect(balance, textX, if compact then 15 else 23, split - textX - 6, if compact then 23 else 29)
		rect(divider, split - 2, if compact then 7 else 10, 5, if compact then 26 else 36)
		rect(level, right, if compact then 1 else 5, levelWidth, if compact then 18 else 21)
		rect(
			queue,
			right + levelWidth + 3,
			if compact then 1 else 5,
			rightWidth - levelWidth - 3,
			if compact then 18 else 21
		)
		local trackWidth = rightWidth - countWidth - 8
		track.Visible = trackWidth >= 48
		rect(track, right, if compact then 27 else 36, trackWidth, if compact then 4 else 5)
		rect(count, width - pad - countWidth, if compact then 20 else 28, countWidth, if compact then 18 else 24)
		typeSize(caption, if compact then 11 else 12)
		typeSize(balance, if compact then 18 else 24)
		typeSize(level, if compact then 14 else 17)
		typeSize(queue, if compact then 12 else 14)
		typeSize(count, if compact then 12 else 14)
	end
	overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return { Balance = balance, Pop = pop, Level = level, SetProgress = setProgress, Count = count, Queue = queue }
end

return StatusStrip
