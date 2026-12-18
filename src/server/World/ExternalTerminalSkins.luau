--!strict
-- Original modular lab furniture. The authored marker remains the hitbox and authority.
-- The caller passes the two EXISTING station parts after external-map validation, one skin per plot/kind.
local Skins = {}

export type Kind = "order" | "storage"

local ENAMEL = Color3.fromRGB(209, 221, 218)
local GRAPHITE = Color3.fromRGB(50, 64, 69)
local SHADOW = Color3.fromRGB(27, 38, 42)
local GASKET = Color3.fromRGB(18, 30, 34)
local SCREEN = Color3.fromRGB(15, 33, 38)
local WHITE = Color3.fromRGB(241, 247, 241)
local AMBER = Color3.fromRGB(255, 183, 70)
local TEAL = Color3.fromRGB(74, 221, 204)
local MATTE = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local REVISION = 1

local function solid(
	model: Model,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = material ~= Enum.Material.Neon
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Rounded-end extrusion. A full dark bezel sits behind the flat panel; front glass is
-- never coplanar with the trim. Rounded shoulders are actual geometry in silhouette.
local function capsule(model: Model, name: string, cf: CFrame, w: number, h: number, z: number, col: Color3)
	local r = h / 2
	solid(model, name, cf, Vector3.new(w - h, h, z), col, MATTE)
	for _, side in { -1, 1 } do
		solid(
			model,
			name .. (if side == -1 then "L" else "R"),
			cf * CFrame.new(side * (w / 2 - r), 0, 0) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(z - 0.006, h, h),
			col,
			MATTE,
			Enum.PartType.Cylinder
		)
	end
end

local function textScreen(panel: Part, title: string, accent: Color3, stacked: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Legend"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(600, math.round(600 * panel.Size.Y / panel.Size.X))
	gui.MaxDistance = 36
	gui.LightInfluence = 0.12
	gui.AlwaysOnTop = false
	gui.Active = false
	gui.ClipsDescendants = true
	gui.Parent = panel

	local stripe = Instance.new("Frame")
	stripe.Name = "SignalStripe"
	stripe.BorderSizePixel = 0
	stripe.BackgroundColor3 = accent
	stripe.Size = UDim2.fromScale(0.026, 0.66)
	stripe.Position = UDim2.fromScale(0.045, 0.17)
	stripe.Active = false
	stripe.Parent = gui

	local label = Instance.new("TextLabel")
	label.Name = "StationTitle"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.105, 0.07)
	label.Size = UDim2.fromScale(0.85, 0.86)
	label.TextColor3 = WHITE
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	label.TextScaled = true
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	-- Preserve translated titles, no byte-based slicing or uppercase conversion.
	label.Text = if stacked then (string.gsub(title, " ", "\n", 1)) else title
	label.Active = false
	label.Parent = gui
end

-- Permanent service markings printed on the enamel. These are deliberately geometric:
-- no external graphic/asset id and no fake button competing with the real prompt.
local function stencil(panel: Part, storage: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ServiceMark"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	local canvasH = math.round(600 * panel.Size.Y / panel.Size.X)
	gui.CanvasSize = Vector2.new(600, canvasH)
	gui.MaxDistance = 18
	gui.LightInfluence = 1
	gui.Active = false
	gui.AlwaysOnTop = false
	gui.Parent = panel
	local function mark(x: number, y: number, w: number, h: number)
		local line = Instance.new("Frame")
		line.Name = "Ink"
		line.BackgroundColor3 = Color3.fromRGB(92, 113, 116)
		line.BorderSizePixel = 0
		line.Position = UDim2.fromOffset(28 + x, canvasH - 66 + y)
		line.Size = UDim2.fromOffset(w, h)
		line.Active = false
		line.Parent = gui
	end
	if storage then
		-- An open shelving unit with two trays.
		mark(0, 0, 5, 39)
		mark(42, 0, 5, 39)
		mark(0, 33, 47, 5)
		mark(0, 16, 47, 5)
		mark(8, 5, 14, 9)
		mark(28, 6, 9, 8)
		mark(9, 24, 23, 7)
	else
		-- A ticket, its perforation and the two information lines.
		mark(0, 0, 58, 4)
		mark(0, 28, 58, 4)
		mark(0, 0, 4, 32)
		mark(54, 0, 4, 32)
		mark(39, 5, 3, 7)
		mark(39, 17, 3, 7)
		mark(9, 9, 23, 4)
		mark(9, 18, 16, 3)
	end
end

local function dress(model: Model, anchor: BasePart, kind: Kind, title: string)
	local w, h, d = anchor.Size.X, anchor.Size.Y, anchor.Size.Z
	local origin = anchor.CFrame * CFrame.new(0, -h / 2, 0)
	local function piece(
		name: string,
		x: number,
		y: number,
		z: number,
		sx: number,
		sy: number,
		sz: number,
		color: Color3,
		mat: Enum.Material
	)
		return solid(model, name, origin * CFrame.new(x, y, z), Vector3.new(sx, sy, sz), color, mat)
	end

	-- The (opaque) authored cube is enclosed on all four sides. No hide/restore writes,
	-- no carved-out collision, no side effects on the existing prompt or its attachment.
	piece("Underframe", 0, (h + 0.015) / 2, 0, w + 0.036, h + 0.015, d + 0.036, SHADOW, MATTE)
	piece("ToeRail", 0, h * 0.09, 0, w + 0.07, 0.095, d + 0.07, GRAPHITE, METAL)
	-- Paired end plates show an intentional seam at every viewing angle.
	for _, side in { -1, 1 } do
		piece(
			if side == -1 then "EndPlateL" else "EndPlateR",
			side * (w / 2 + 0.028),
			h * 0.565,
			0,
			0.05,
			h * 0.80,
			d * 0.90,
			ENAMEL,
			MATTE
		)
	end
	piece("RearServicePanel", 0, h * 0.57, d / 2 + 0.026, w * 0.88, h * 0.78, 0.035, GRAPHITE, METAL)

	if kind == "order" then
		-- A light lectern with an offset cantilever, open negative space and a rounded
		-- hinge. Its double-line screen is upright enough for a player across the aisle.
		local apron = piece("CeramicApron", 0, h * 0.58, -d / 2 - 0.028, w * 0.91, h * 0.74, 0.036, ENAMEL, MATTE)
		stencil(apron, false)
		piece("ReceiptRecess", w * 0.13, h * 0.67, -d / 2 - 0.053, w * 0.47, 0.10, 0.035, GASKET, MATTE)
		piece("ReceiptLip", w * 0.13, h * 0.67 - 0.065, -d / 2 - 0.059, w * 0.54, 0.035, 0.044, GRAPHITE, METAL)
		piece("Worktop", 0, h + 0.065, 0, w + 0.085, 0.10, d + 0.095, GRAPHITE, METAL)
		local headW = math.min(w + 0.04, 3.25)
		local headH = headW * 0.54
		local headY = h + 0.48 + headH / 2
		piece("Cantilever", -headW * 0.28, h + 0.41, d * 0.23, headW * 0.21, 0.75, d * 0.26, GRAPHITE, METAL)
		piece("Spine", 0, headY, d * 0.20, headW * 0.63, headH * 0.55 + 0.38, d * 0.27, SHADOW, MATTE)
		local head = origin * CFrame.new(0, headY, 0) * CFrame.Angles(math.rad(12), 0, 0)
		-- Pill-shaped beam under a mostly rectangular panel: corners are readable from the arch.
		capsule(
			model,
			"LowerHinge",
			head * CFrame.new(0, -headH * 0.43, 0.05),
			headW * 0.94,
			headH * 0.27,
			0.32,
			GRAPHITE
		)
		solid(model, "UpperShell", head, Vector3.new(headW, headH, 0.22), ENAMEL, MATTE)
		local screen = solid(
			model,
			"OrderScreen",
			head * CFrame.new(0, 0, -0.126),
			Vector3.new(headW * 0.90, headH * 0.84, 0.033),
			SCREEN,
			MATTE
		)
		textScreen(screen, title, AMBER, true)
		piece("OrderBeacon", -w * 0.305, h * 0.67, -d / 2 - 0.054, w * 0.105, 0.085, 0.032, AMBER, Enum.Material.Neon)
	else
		-- Broad scanner cabinet with a deep dark intake, two cheeks and integral
		-- tilted reader. It reads as storage even with monochrome vision or the UI hidden.
		local door = piece("DrawerDoor", 0, h * 0.44, -d / 2 - 0.031, w * 0.88, h * 0.54, 0.039, ENAMEL, MATTE)
		stencil(door, true)
		piece("Intake", 0, h * 0.81, -d / 2 - 0.033, w * 0.79, h * 0.17, 0.039, GASKET, MATTE)
		piece("IntakeJaw", 0, h * 0.714, -d / 2 - 0.054, w * 0.81, 0.046, 0.071, GRAPHITE, METAL)
		piece("DoorPull", 0, h * 0.62, -d / 2 - 0.056, w * 0.30, 0.083, 0.058, GRAPHITE, METAL)
		piece("Cap", 0, h + 0.072, 0, w + 0.084, 0.115, d + 0.085, ENAMEL, MATTE)
		local headW = math.min(w * 0.89, 3.34)
		local headH = headW * 0.40
		local hingeY = h + headH * 0.52 + 0.12
		local head = origin * CFrame.new(0, hingeY, d * 0.03) * CFrame.Angles(math.rad(23), 0, 0)
		for _, side in { -1, 1 } do
			piece(
				if side == -1 then "CradleL" else "CradleR",
				side * headW * 0.44,
				h + headH * 0.34,
				d * 0.134,
				headW * 0.11,
				headH * 0.64,
				d * 0.30,
				GRAPHITE,
				METAL
			)
		end
		capsule(model, "ReaderBack", head, headW, headH * 0.99, 0.22, GRAPHITE)
		local screen = solid(
			model,
			"StorageScreen",
			head * CFrame.new(0, 0, -0.124),
			Vector3.new(headW * 0.79, headH * 0.85, 0.034),
			SCREEN,
			MATTE
		)
		textScreen(screen, title, TEAL, false)
		piece("StorageBeacon", w * 0.29, h * 0.81, -d / 2 - 0.059, w * 0.10, 0.071, 0.032, TEAL, Enum.Material.Neon)
	end
end

-- OFF unless explicitly enabled by an approved local-external-map caller. The only parented
-- result is under its runtime owner; destroying that owner removes all art. Duplicate calls
-- never duplicate art, adopt a foreign child or silently rebind to another player's station.
function Skins.mount(owner: Model, anchor: BasePart, kind: Kind, title: string, enabled: boolean?): (Model?, string?)
	if enabled ~= true then
		return nil, "disabled"
	end
	if kind ~= "order" and kind ~= "storage" then
		return nil, "unknown kind"
	end
	if title == "" or not anchor:IsA("Part") or not anchor.Anchored or anchor.Shape ~= Enum.PartType.Block then
		return nil, "expected titled anchored block marker"
	end
	local s = anchor.Size
	if s.X < 1.5 or s.X > 5 or s.Y < 1 or s.Y > 4 or s.Z < 1 or s.Z > 4 or anchor.CFrame.UpVector.Y < 0.995 then
		return nil, "marker outside supported kiosk envelope"
	end
	local name = if kind == "order" then "OrderStationSkin" else "StorageStationSkin"
	local old = owner:FindFirstChild(name)
	if old then
		local link = old:FindFirstChild("StationMarker")
		if
			old:IsA("Model")
			and old:GetAttribute("TerminalSkinRevision") == REVISION
			and link
			and link:IsA("ObjectValue")
			and link.Value == anchor
		then
			return old, nil
		end
		return nil, "station skin already occupied"
	end
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("TerminalSkinRevision", REVISION)
	local link = Instance.new("ObjectValue")
	link.Name = "StationMarker"
	link.Value = anchor
	link.Parent = model
	dress(model, anchor, kind, title)
	model.Parent = owner
	return model, nil
end

return Skins
