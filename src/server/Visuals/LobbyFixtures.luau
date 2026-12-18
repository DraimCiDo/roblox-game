--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Maintenance)
local Art = {}
local iron = Color3.fromRGB(46, 57, 65)
local enamel = Color3.fromRGB(207, 215, 211)
local steel = Color3.fromRGB(132, 152, 158)
local rubber = Color3.fromRGB(30, 39, 45)
local teal = Color3.fromRGB(69, 206, 191)
local amber = Color3.fromRGB(250, 173, 68)
local water = Color3.fromRGB(66, 144, 157)
local metal = Enum.Material.Metal
local plastic = Enum.Material.SmoothPlastic
local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Size = size
	p.CFrame = cf
	p.Material = mat or metal
	p.Color = color
	p.Shape = shape or Enum.PartType.Block
	p.Parent = parent
	return p
end
local v = Vector3.new
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	mat: Enum.Material?
): Part
	local axis = (b - a).Unit
	local ref = if math.abs(axis.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	local up = (ref - axis * ref:Dot(axis)).Unit
	return part(
		parent,
		name,
		v((b - a).Magnitude, d, d),
		CFrame.fromMatrix((a + b) * 0.5, axis, up, axis:Cross(up)),
		color,
		mat,
		Enum.PartType.Cylinder
	)
end
local function board(parent: Instance, f: CFrame, w: number, h: number, text: string, color: Color3): TextLabel
	local plate = part(parent, "EnamelTag", v(w, h, 0.08), f, iron)
	local ui = Instance.new("SurfaceGui")
	ui.Face = Enum.NormalId.Front
	ui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	ui.PixelsPerStud = 45
	ui.LightInfluence = 0.15
	ui.Parent = plate
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.82)
	label.Position = UDim2.fromScale(0.03, 0.09)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.FontFace =
		Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
	label.Parent = ui
	return label
end
local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
export type Port = { Anchor: Part, Lamp: Part, Status: TextLabel, Spray: ParticleEmitter }
function Art.pipe(parent: Instance, foot: CFrame, width: number, index: number): Port
	local m = model(parent, string.format("TransferBay%02d", index))
	local function cf(x: number, y: number, z: number): CFrame
		return foot * CFrame.new(x, y, z)
	end
	local function pipe(
		name: string,
		x1: number,
		y1: number,
		z1: number,
		x2: number,
		y2: number,
		z2: number,
		d: number,
		c: Color3
	): Part
		return beam(m, name, cf(x1, y1, z1).Position, cf(x2, y2, z2).Position, d, c)
	end
	-- Compact cassette: fit between existing signal lights, not on top of them.
	local compact = width == 6
	local half = width / 2 - (if compact then 0.57 else 0.42)
	for line, y in { 12.2, 13.33 } do
		local d = if line == 1 then 0.62 else 0.32
		pipe("Main", -half, y, -0.65, half, y, -0.65, d, if line == 1 then enamel else steel)
		for _, side in { -1, 1 } do
			local x = side * half
			pipe("WallReturn", x, y, -0.65, x, y, -0.03, d, steel)
			part(m, "RadiusElbow", v(d, d, d), cf(x, y, -0.65), steel, metal, Enum.PartType.Ball)
			pipe("BulkheadFlange", x, y, -0.15, x, y, -0.03, d + 0.38, iron)
			pipe("Union", x * 0.64 - 0.11, y, -0.65, x * 0.64 + 0.11, y, -0.65, d + 0.22, steel)
			part(m, "Saddle", v(0.38, d + 0.12, 0.6), cf(x * 0.63, y, -0.32), iron)
		end
	end
	pipe("DropLeg", -1.45, 12.2, -0.65, -1.45, 3.15, -0.65, 0.36, enamel)
	pipe("LowBranch", -1.45, 3.15, -0.65, 1.35, 3.15, -0.65, 0.41, steel)
	pipe("ServiceReturn", 1.35, 3.15, -0.65, 1.35, 3.15, -0.02, 0.41, steel)
	for _, y in { 5.4, 8.2, 10.6 } do
		part(m, "DropClamp", v(0.36, 0.22, 0.71), cf(-1.45, y, -0.37), iron)
		pipe("CompressionNut", -1.45, y - 0.12, -0.65, -1.45, y + 0.12, -0.65, 0.48, steel)
	end
	for _, x in { -1.45, 1.35 } do
		part(m, "ServiceElbow", v(0.46, 0.46, 0.46), cf(x, 3.15, -0.65), steel, metal, Enum.PartType.Ball)
	end
	pipe("PackingNut", -0.28, 3.15, -0.65, 0.28, 3.15, -0.65, 0.66, iron)
	pipe("ValveStem", 0, 3.15, -0.53, 0, 3.15, -1.13, 0.32, steel)
	local anchor = part(
		m,
		"WheelBoss",
		v(0.29, 0.32, 0.32),
		cf(0, 3.15, -1.19) * CFrame.Angles(0, math.pi / 2, 0),
		iron,
		metal,
		Enum.PartType.Cylinder
	)
	for i = 0, 7 do
		local a = i * math.pi / 4
		local b = (i + 1) * math.pi / 4
		pipe(
			"WheelGrip",
			0.57 * math.cos(a),
			3.15 + 0.57 * math.sin(a),
			-1.19,
			0.57 * math.cos(b),
			3.15 + 0.57 * math.sin(b),
			-1.19,
			0.14,
			amber
		)
		if i % 2 == 0 then
			pipe("Spoke", 0, 3.15, -1.19, 0.54 * math.cos(a), 3.15 + 0.54 * math.sin(a), -1.19, 0.09, steel)
		end
	end
	-- Stack the two plates on the compact rail. Keep letter size, wheel and interaction height unchanged.
	local statusX = if compact then 0.55 else -half * 0.42
	local idX = if compact then 0.75 else half * 0.45
	local status = board(m, cf(statusX, 4.65, -0.16), 2.85, 0.56, Texts.healthy, teal)
	board(
		m,
		cf(idX, if compact then 5.42 else 3.78, -0.17),
		3.5,
		0.49,
		string.format("→  %s  %02d", Texts.line, index),
		enamel
	)
	local lamp = part(
		m,
		"StateLens",
		v(0.27, 0.27, 0.15),
		cf(if compact then statusX + 1.65 else statusX - 1.65, 4.65, -0.19),
		teal,
		Enum.Material.Neon
	)
	local outlet = Instance.new("Attachment")
	outlet.Name = "ServiceOutlet"
	outlet.CFrame = anchor.CFrame:ToObjectSpace(cf(0.28, 3.15, -1.19))
	outlet.Parent = anchor
	local fx = Instance.new("ParticleEmitter")
	fx.Enabled = false
	fx.EmissionDirection = Enum.NormalId.Front
	fx.Rate = 8
	fx.Lifetime = NumberRange.new(0.28, 0.55)
	fx.Speed = NumberRange.new(2.4, 4.8)
	fx.Acceleration = v(0, -12, 0)
	fx.Color = ColorSequence.new(water)
	fx.Size = NumberSequence.new(0.13)
	fx.SpreadAngle = Vector2.new(14, 14)
	fx.Parent = outlet
	return { Anchor = anchor, Lamp = lamp, Status = status, Spray = fx }
end
function Art.signal(port: Port, active: boolean): ()
	local prompt = port.Anchor:FindFirstChild("PipeLeak")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = active
	end
	port.Status.Text = if active then Texts.fault else Texts.healthy
	local c = if active then amber else teal
	port.Lamp.Color = c
	port.Status.TextColor3 = c
	port.Spray.Enabled = active
end
function Art.tools(parent: Instance, f: CFrame): Part
	local m = model(parent, "ToolIssue")
	local function cf(x: number, y: number, z: number): CFrame
		return f * CFrame.new(x, y, z)
	end
	part(m, "KickPlate", v(4.5, 0.24, 1.08), cf(0, 0.12, -0.64), iron)
	part(m, "Cabinet", v(4.16, 1.24, 0.9), cf(0, 0.82, -0.59), enamel)
	part(m, "DrawerRail", v(3.84, 0.12, 0.19), cf(0, 1.05, -1.09), iron)
	local panel = part(m, "ToolPanel", v(4.3, 2.60, 0.30), cf(0, 2.75, -0.42), iron)
	part(m, "TopRail", v(3.66, 0.25, 0.19), cf(0, 4.09, -0.26), steel)
	board(m, cf(0, 4.35, -0.42), 4.45, 0.64, Texts.tools, amber)
	for i, x in { -1.18, 0, 1.18 } do
		local p = cf(x, 2.60, -0.68)
		local function item(
			name: string,
			s: Vector3,
			dx: number,
			dy: number,
			dz: number,
			color: Color3,
			tilt: number?
		): Part
			return part(m, name, s, p * CFrame.new(dx, dy, dz) * CFrame.Angles(0, 0, tilt or 0), color)
		end
		item("ShadowInset", v(0.89, 2.03, 0.095), 0, 0.02, 0, rubber)
		item("ToolClip", v(0.43, 0.11, 0.31), 0, -0.8, -0.095, iron)
		if i == 2 then
			item("DriverGrip", v(0.29, 0.83, 0.26), 0, -0.32, -0.157, teal)
			item("DriverCollar", v(0.31, 0.1, 0.28), 0, 0.08, -0.157, iron)
			item("DriverShank", v(0.082, 0.81, 0.11), 0, 0.52, -0.16, steel)
			item("DriverTip", v(0.14, 0.14, 0.12), 0, 0.90, -0.16, steel)
			for _, dy in { -0.57, -0.39, -0.21 } do
				item("GripRib", v(0.17, 0.043, 0.028), 0, dy, -0.296, iron)
			end
		else
			local slant = if i == 1 then 0.13 else -0.13
			item("ForgedHandle", v(0.23, 1.35, 0.17), 0, -0.13, -0.147, steel, slant)
			item("GripSleeve", v(0.29, 0.78, 0.226), 0.035 * (if i == 1 then 1 else -1), -0.47, -0.15, amber, slant)
			item("Ferrule", v(0.28, 0.14, 0.215), 0, -0.10, -0.15, rubber, slant)
			if i == 1 then
				item("ForgedHead", v(0.59, 0.40, 0.19), -0.065, 0.55, -0.15, steel, -0.22)
				item("OpenJaw", v(0.23, 0.43, 0.20), -0.30, 0.78, -0.15, steel, -0.47)
				item("OpenJaw", v(0.22, 0.37, 0.20), 0.10, 0.77, -0.15, steel, 0.10)
			else
				item("AdjusterBody", v(0.63, 0.39, 0.22), 0.06, 0.50, -0.15, steel)
				item("FixedJaw", v(0.25, 0.55, 0.23), 0.28, 0.74, -0.15, steel, -0.14)
				item("MovingJaw", v(0.25, 0.31, 0.23), -0.16, 0.68, -0.15, steel, 0.14)
				item("AdjusterWheel", v(0.25, 0.13, 0.06), -0.02, 0.47, -0.31, rubber)
				for _, dx in { -0.08, 0, 0.08 } do
					item("Knurl", v(0.028, 0.12, 0.028), dx - 0.02, 0.47, -0.35, steel)
				end
			end
		end
	end
	return panel
end
function Art.cleaning(parent: Instance, f: CFrame): (Part, Part)
	local m = model(parent, "JanitorialDock")
	local function cf(x: number, y: number, z: number): CFrame
		return f * CFrame.new(x, y, z)
	end
	local function rod(
		n: string,
		x: number,
		y: number,
		z: number,
		xx: number,
		yy: number,
		zz: number,
		d: number,
		c: Color3
	): Part
		return beam(m, n, cf(x, y, z).Position, cf(xx, yy, zz).Position, d, c)
	end
	part(m, "DrainPan", v(3.25, 0.16, 2.2), cf(0, 0.08, -1.30), iron)
	part(m, "DockSpine", v(2.7, 4.66, 0.19), cf(0, 2.38, -0.29), iron)
	part(m, "GripClip", v(0.82, 0.22, 0.42), cf(0.64, 4.13, -0.41), steel)
	local pail = rod("PailShell", -0.47, 0.18, -1.24, -0.47, 1.59, -1.24, 1.48, enamel)
	rod("RolledRim", -0.47, 1.52, -1.24, -0.47, 1.68, -1.24, 1.61, steel)
	rod("InnerShadow", -0.47, 1.665, -1.24, -0.47, 1.69, -1.24, 1.39, rubber)
	rod("Waterline", -0.47, 1.69, -1.24, -0.47, 1.705, -1.24, 1.24, water)
	rod("BailLeft", -1.19, 1.28, -1.24, -1.03, 2.13, -1.24, 0.08, steel)
	rod("BailRight", 0.24, 1.28, -1.24, 0.10, 2.13, -1.24, 0.08, steel)
	rod("BailGrip", -1.03, 2.13, -1.24, 0.10, 2.13, -1.24, 0.13, rubber)
	rod("BroomShaft", -0.33, 1.04, -1.22, 0.63, 4.53, -0.42, 0.16, enamel)
	rod("GripBand", 0.49, 4.03, -0.54, 0.63, 4.53, -0.42, 0.22, teal)
	part(m, "SpareBrushBack", v(1.02, 0.18, 0.32), cf(1.04, 1.26, -0.53), iron)
	for i = -3, 3 do
		part(m, "BrushTuft", v(0.12, 0.37, 0.27), cf(1.04 + i * 0.133, 1.04, -0.53), steel, plastic)
	end
	board(m, cf(0, 4.84, -0.29), 3.75, 0.65, Texts.cleaning, teal)
	return pail, pail
end
return Art
