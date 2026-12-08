--!strict
-- Cargo container: model, locks and doors.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(script.Parent.Parent.Parent.Network.Audio)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.World)
local Assets = require(script.Parent.Assets)
local Common = require(script.Parent.Common)
type Build = Common.Build
type Ctx = Common.Ctx
local STEEL = Common.STEEL
local ICE = Common.ICE
local AMBER = Common.AMBER
local IRON = Common.IRON
local drive = Common.drive
local swingAll = Common.swingAll
local sparks = Common.sparks
local launch = Common.launch
local sign = Common.sign
local add = Common.add
local addCylinder = Common.addCylinder
local join = Common.join
local hinge = Common.hinge
local light = Common.light
local skin = Common.skin
local TEXTURES = Common.TEXTURES

local Cargo = {}

local HAZARD = Color3.fromRGB(255, 205, 40)

-- ============ Грузовой контейнер ============

local CARGO_FRONT_STORE = -7.8
local CARGO_HINGE_X = 6.9
local CARGO_FRONT = -7.8

-- Builds the container from the free store model (one mesh per container; the yellow one is used and its other
-- three siblings are dropped). It has doors only as a picture, so the doors do not swing: two lock plates are
-- shot off, then the handle flips and the opening burst plays. Returns false while the model is not loaded.
local STORE_SCALE = 0.52
-- Long axis X; turned a quarter turn so its +X end becomes our front (-Z).
local STORE_LENGTH = 30

local function buildStoreCargo(b: Build, openParts: { Part }): boolean
	local scale = STORE_SCALE
	local parts = Assets.place(b, "cargo", {
		Center = Vector3.new(0, 4.98 * scale, 0),
		Rotation = CFrame.Angles(0, math.pi / 2, 0),
		Scale = scale,
		Reference = function(model: Model): CFrame
			local yellow = model:FindFirstChild("ContainerYellow", true)
			return if yellow and yellow:IsA("BasePart") then yellow.CFrame else (model:GetBoundingBox())
		end,
		Keep = function(piece: BasePart): boolean
			return piece.Name == "ContainerYellow"
		end,
	})
	if not parts or #parts == 0 then
		return false
	end
	local front = -STORE_LENGTH * scale / 2
	local mesh = parts[1]
	b.Layout.Named.Roof = mesh :: any
	local glow = light(mesh :: any, Color3.fromRGB(255, 230, 190), 22)
	glow.Brightness = 0.5
	b.Layout.Groups.Solid = { mesh :: any }
	b.Layout.Groups["Door-1"] = {}
	b.Layout.Groups["Door1"] = {}
	b.Kit.Click(mesh :: any, b.Use)
	-- Lock plates over the door end, then the handle; their order in openParts is part of the contract.
	for _, side in { -1, 1 } do
		local lock = add(
			b,
			"Фиксатор",
			CFrame.new(1.0 * side, 2.3, front - 0.05),
			Vector3.new(0.4, 2.2, 0.3),
			AMBER,
			Enum.Material.Metal
		)
		table.insert(openParts, mesh :: any)
		table.insert(openParts, lock)
		b.Kit.Prompt(lock, Texts.cargoUnlock, b.Model.Name, b.Use, "open", tostring(if side == -1 then 1 else 2), nil)
	end
	local handle = add(
		b,
		"Открыть створки",
		CFrame.new(0, 2.6, front - 0.1),
		Vector3.new(0.6, 0.9, 0.3),
		ICE,
		Enum.Material.Neon
	)
	table.insert(openParts, handle)
	b.Kit.Prompt(handle, Texts.cargoOpen, b.Model.Name, b.Use, "open", "doors", nil)
	return true
end

local function buildCargo(b: Build, openParts: { Part }): ()
	if buildStoreCargo(b, openParts) then
		return
	end
	local tint = if b.Variant then Color3.fromRGB(200, 190, 255) else Color3.new(1, 1, 1)
	local blue = if b.Variant then Color3.fromRGB(112, 124, 206) else Color3.fromRGB(44, 132, 190)
	add(
		b,
		"Пол контейнера",
		CFrame.new(0, 0.15, 0),
		Vector3.new(14, 0.3, 15.9),
		blue,
		Enum.Material.DiamondPlate
	)
	local roof = add(b, "Крыша", CFrame.new(0, 7.1, 0), Vector3.new(14, 0.4, 16), blue, Enum.Material.Metal)
	skin(roof, TEXTURES.cargo, { Enum.NormalId.Top }, 4, tint)
	b.Layout.Named.Roof = roof
	light(roof, Color3.fromRGB(255, 230, 190), 22).Brightness = 0.5
	local back =
		add(b, "Задняя стенка", CFrame.new(0, 3.6, 7.8), Vector3.new(14, 7, 0.4), blue, Enum.Material.Metal)
	skin(back, TEXTURES.cargo, { Enum.NormalId.Back }, 4, tint)
	for _, x in { -6.85, 6.85 } do
		for _, y in { 0.35, 6.95 } do
			for _, z in { -7.75, 7.75 } do
				add(
					b,
					"Угловой элемент",
					CFrame.new(x, y, z),
					Vector3.new(0.75, 0.75, 0.75),
					STEEL,
					Enum.Material.Metal
				)
			end
		end
	end
	for _, side in { -1, 1 } do
		local flank =
			add(b, "Борт", CFrame.new(6.8 * side, 3.6, 0), Vector3.new(0.4, 7, 16), blue, Enum.Material.Metal)
		skin(flank, TEXTURES.cargo, { if side == 1 then Enum.NormalId.Right else Enum.NormalId.Left }, 4, tint)
		for z = -6, 6, 2 do
			add(b, "Ребро", CFrame.new(7 * side, 3.6, z), Vector3.new(0.34, 6.6, 0.32), STEEL, Enum.Material.Metal)
		end
		local door = add(
			b,
			"Створка",
			CFrame.new(3.45 * side, 3.6, CARGO_FRONT),
			Vector3.new(6.85, 6.9, 0.35),
			blue,
			Enum.Material.Metal
		)
		skin(door, TEXTURES.cargo, { Enum.NormalId.Front }, 4, tint)
		table.insert(openParts, door)
		join(b, `Door{side}`, door)
		for rib = -2.5, 2.5, 1.25 do
			local piece = add(
				b,
				"Ребро створки",
				CFrame.new(3.45 * side + rib, 3.6, CARGO_FRONT - 0.22),
				Vector3.new(0.3, 6.5, 0.1),
				STEEL,
				Enum.Material.Metal
			)
			join(b, `Door{side}`, piece)
		end
		local rod = addCylinder(
			b,
			"Штанга",
			Vector3.new(0.9 * side, 3.6, CARGO_FRONT - 0.34),
			"y",
			6.5,
			0.2,
			IRON,
			Enum.Material.Metal
		)
		join(b, `Door{side}`, rod)
		-- Hazard stripes along the lower edge of each door leaf.
		for stripe = 0, 5 do
			local mark = add(
				b,
				"Полоса",
				CFrame.new(3.45 * side - 2.75 + stripe * 1.1, 0.9, CARGO_FRONT - 0.2),
				Vector3.new(0.55, 1.2, 0.08),
				if stripe % 2 == 0 then HAZARD else STEEL,
				Enum.Material.SmoothPlastic
			)
			join(b, `Door{side}`, mark)
		end
		for _, piece in b.Layout.Groups[`Door{side}`] do
			hinge(b, piece, Vector3.new(CARGO_HINGE_X * side, 0, CARGO_FRONT), Vector3.yAxis, -1.75 * side)
		end
		if side == -1 then
			sign(door, Enum.NormalId.Front, "CORPA", Color3.fromRGB(235, 245, 250))
		end
		local lock = add(
			b,
			"Фиксатор",
			CFrame.new(2.2 * side, 3.3, CARGO_FRONT - 0.36),
			Vector3.new(0.42, 2.7, 0.36),
			AMBER,
			Enum.Material.Metal
		)
		table.insert(openParts, lock)
		b.Kit.Prompt(lock, Texts.cargoUnlock, b.Model.Name, b.Use, "open", tostring(if side == -1 then 1 else 2), nil)
	end
	for _, side in { -1, 1 } do
		for z = -6.5, 6.5, 2.6 do
			add(
				b,
				"Полоса",
				CFrame.new(side * 7.05, 0.55, z),
				Vector3.new(0.08, 0.7, 1.3),
				if (z + 6.5) % 5.2 < 2.6 then HAZARD else STEEL,
				Enum.Material.SmoothPlastic
			)
		end
	end
	local handle = add(
		b,
		"Открыть створки",
		CFrame.new(0, 3.5, CARGO_FRONT - 0.36),
		Vector3.new(0.65, 1, 0.35),
		ICE,
		Enum.Material.Neon
	)
	table.insert(openParts, handle)
	b.Kit.Prompt(handle, Texts.cargoOpen, b.Model.Name, b.Use, "open", "doors", nil)
end

local function cargoUnlock(ctx: Ctx, lock: Part, side: number, instant: boolean): ()
	if not instant then
		launch(ctx.Model, lock, Vector3.new(side * 6, 8, -14))
		sparks(ctx.Model, lock.CFrame, 20, AMBER, 18)
		sparks(ctx.Model, lock.CFrame, 8, Color3.fromRGB(190, 200, 210), 8, 2)
		Audio.at(lock, "latch")
	end
	lock.Transparency = 1
	lock.CanCollide = false
end

local function cargoOpen(ctx: Ctx, handle: Part, instant: boolean): ()
	local layout = ctx.Layout
	handle.CanCollide = false
	if instant then
		handle.Transparency = 1
	else
		local rest = layout.Rest[handle]
		drive(ctx.Model, 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function(alpha)
			handle.CFrame = ctx.Base * rest * CFrame.Angles(0, 0, math.pi / 2 * alpha)
		end, function()
			handle.Transparency = 1
		end)
	end
	if not instant then
		Audio.at(ctx.Model, "clunk")
	end
	local doors: { Part } = {}
	if layout.Groups.Solid then
		-- No swinging doors on the store model: a flash and a burst of light from the door end instead.
		if not instant then
			local front = ctx.Base * CFrame.new(0, 2.3, CARGO_FRONT_STORE - 0.5)
			sparks(ctx.Model, front, 34, ICE, 24, 8)
			sparks(ctx.Model, front, 18, AMBER, 16, 4)
			Audio.at(ctx.Model, "scrape")
		end
		local glow = layout.Named.Roof:FindFirstChildWhichIsA("PointLight")
		if glow then
			glow.Brightness = 2
		end
		return
	end
	for _, side in { -1, 1 } do
		for _, piece in layout.Groups[`Door{side}`] do
			piece.CanCollide = false
			table.insert(doors, piece)
		end
	end
	local function swing()
		if ctx.Model:GetAttribute("Releasing") then
			return
		end
		swingAll(ctx, doors, if instant then 0 else 1.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local glow = layout.Named.Roof:FindFirstChildWhichIsA("PointLight")
		if glow then
			glow.Brightness = 2
		end
		if not instant then
			sparks(ctx.Model, ctx.Base * CFrame.new(0, 3.4, CARGO_FRONT - 0.5), 30, ICE, 22, 8)
			sparks(ctx.Model, ctx.Base * CFrame.new(0, 0.5, CARGO_FRONT - 1), 30, Color3.fromRGB(190, 200, 210), 12, 2)
			Audio.at(ctx.Model, "scrape")
		end
	end
	if instant then
		swing()
	else
		task.delay(0.22, function()
			if ctx.Model.Parent then
				swing()
			end
		end)
	end
end

Cargo.buildCargo = buildCargo
Cargo.cargoUnlock = cargoUnlock
Cargo.cargoOpen = cargoOpen

return Cargo
