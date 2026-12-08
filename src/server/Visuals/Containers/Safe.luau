--!strict
-- Safe: model and door opening.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent.Parent.Parent.Network.Audio)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.World)
local Assets = require(script.Parent.Assets)
local Common = require(script.Parent.Common)
type Build = Common.Build
type Ctx = Common.Ctx
local STEEL = Common.STEEL
local IRON = Common.IRON
local RED = Common.RED
local GREEN = Common.GREEN
local swingAll = Common.swingAll
local sparks = Common.sparks
local add = Common.add
local addCylinder = Common.addCylinder
local join = Common.join
local hinge = Common.hinge
local light = Common.light
local skin = Common.skin
local TEXTURES = Common.TEXTURES

local Safe = {}

local SAFE_BODY = Color3.fromRGB(48, 104, 148)
local SAFE_DOOR = Color3.fromRGB(70, 138, 186)
local BRASS = Color3.fromRGB(255, 200, 70)
local YELLOW = Color3.fromRGB(255, 214, 80)

-- ============ Сейф ============

local SAFE_FLOOR = 0.3
local SAFE_DOOR_PIVOT = Vector3.new(-2.5, 0, -3.25)

-- Builds the safe from the Creator Store model: its body and door are separate meshes, so the door swings on the
-- real hinge edge. The dial hardware (turning handle and marker) is drawn over the door; lamps and bolts are
-- not used. Returns false when the model is not loaded or has an unexpected shape.
local STORE_SCALE = 1.25
-- The model is plain grey; bright cartoon colours make it readable in the dim hall.
local STORE_BODY = Color3.fromRGB(52, 132, 232)
local STORE_DOOR = Color3.fromRGB(255, 190, 60)
local DIAL_DARK = Color3.fromRGB(34, 44, 62)
local DIAL_LIGHT = Color3.fromRGB(250, 250, 250)
-- Measured on the model (studs, relative to its bounding box centre): hinge edge and door front centre.
local STORE_HINGE = Vector3.new(-1.41, 0, -1.54)
local STORE_DOOR_FRONT = Vector3.new(-0.072, 0.004, -1.772)

local function buildStoreSafe(b: Build, openParts: { Part }): boolean
	local loaded = Assets.clone("safe")
	if not loaded then
		return false
	end
	local door: MeshPart? = nil
	local casing: MeshPart? = nil
	for _, object in loaded:GetDescendants() do
		if object:IsA("MeshPart") then
			if object.Name == "Door" then
				door = object
			elseif object.Name == "Safe" then
				casing = object
			end
		end
	end
	if not door or not casing then
		loaded:Destroy()
		return false
	end
	local scale = STORE_SCALE
	local box = loaded:GetBoundingBox()
	local center = Vector3.new(0, SAFE_FLOOR + 2 * scale, 0)
	for _, piece in { casing, door } do
		local relative = box:ToObjectSpace(piece.CFrame)
		local frame = CFrame.new(center) * (relative.Rotation + relative.Position * scale)
		piece.Size = piece.Size * scale
		piece.CFrame = frame
		piece.Anchored = true
		piece.CanQuery = true
		piece.Color = if piece == door then STORE_DOOR else STORE_BODY
		piece.Parent = b.Model
		b.Layout.Rest[piece] = frame
	end
	loaded:Destroy()
	add(
		b,
		"Цоколь",
		CFrame.new(0, SAFE_FLOOR / 2, 0),
		Vector3.new(6.4, SAFE_FLOOR, 6.4),
		STEEL,
		Enum.Material.DiamondPlate
	)
	join(b, "Door", door :: any)
	local pivot = center + STORE_HINGE * scale
	hinge(b, door :: any, pivot, Vector3.yAxis, 1.85)

	local front = center + STORE_DOOR_FRONT * scale
	b.Layout.Center = front + Vector3.new(0, 0, -0.1)
	-- Invisible light holder just behind the door: the interior glows when it opens.
	local cavity = add(
		b,
		"Проём",
		CFrame.new(center + Vector3.new(0, 0, STORE_HINGE.Z * scale + 0.1)),
		Vector3.new(2, 2, 0.1),
		Color3.fromRGB(14, 18, 24),
		Enum.Material.SmoothPlastic
	)
	cavity.Transparency = 1
	cavity.CanCollide = false
	b.Layout.Named.Cavity = cavity
	light(cavity, Color3.fromRGB(255, 226, 170), 14)
	b.Layout.Groups.Lamps = {}
	b.Layout.Groups.Bolts = {}

	local dialCenter = b.Layout.Center
	local marker = add(
		b,
		"Метка ручки",
		CFrame.new(dialCenter + Vector3.new(0, 0.55, -0.12)),
		Vector3.new(0.16, 0.34, 0.08),
		RED,
		Enum.Material.Neon
	)
	marker.CanCollide = false
	join(b, "Door", marker)
	join(b, "Spin", marker)
	local dial = addCylinder(b, "Ручка", dialCenter, "z", 0.3, 1.6, DIAL_DARK, Enum.Material.Metal)
	join(b, "Door", dial)
	for index = 0, 2 do
		local spoke = add(
			b,
			"Спица",
			CFrame.new(dialCenter + Vector3.new(0, 0, -0.25)) * CFrame.Angles(0, 0, index * math.pi / 3),
			Vector3.new(0.14, 1.5, 0.12),
			DIAL_LIGHT,
			Enum.Material.Metal
		)
		join(b, "Door", spoke)
		join(b, "Spin", spoke)
	end
	local hub = addCylinder(
		b,
		"Втулка",
		dialCenter + Vector3.new(0, 0, -0.32),
		"z",
		0.2,
		0.42,
		STEEL,
		Enum.Material.Metal
	)
	join(b, "Door", hub)
	for _, piece in b.Layout.Groups.Door do
		if piece ~= (door :: any) then
			hinge(b, piece, pivot, Vector3.yAxis, 1.85)
		end
	end
	-- Order matters: Opening uses openParts[3] (the dial) as the interaction point.
	table.insert(openParts, door :: any)
	table.insert(openParts, marker)
	table.insert(openParts, dial)
	b.Kit.Prompt(dial, Texts.safeTurn, b.Model.Name, b.Use, "open", nil, 9)
	return true
end

local function buildSafe(b: Build, openParts: { Part }): ()
	if buildStoreSafe(b, openParts) then
		return
	end
	local center = Vector3.new(0.8, 2.3, -3.62)
	b.Layout.Center = center
	add(
		b,
		"Цоколь",
		CFrame.new(0, SAFE_FLOOR / 2, 0),
		Vector3.new(6.4, SAFE_FLOOR, 6.4),
		STEEL,
		Enum.Material.DiamondPlate
	)
	local casing =
		add(b, "Корпус", CFrame.new(0, 2.25, 0), Vector3.new(6, 3.9, 6), SAFE_BODY, Enum.Material.Metal)
	skin(
		casing,
		TEXTURES.steel,
		{ Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Back, Enum.NormalId.Top },
		3,
		SAFE_BODY:Lerp(Color3.new(1, 1, 1), 0.35)
	)
	for _, rib in { 0.9, 1.5, 2.1 } do
		add(b, "Ребро", CFrame.new(0, 4.22, rib - 0.4), Vector3.new(5.4, 0.1, 0.3), STEEL, Enum.Material.Metal)
	end
	local cavity = add(
		b,
		"Проём",
		CFrame.new(0, 2.25, -3.02),
		Vector3.new(4.9, 3.3, 0.1),
		Color3.fromRGB(14, 18, 24),
		Enum.Material.SmoothPlastic
	)
	b.Layout.Named.Cavity = cavity
	light(cavity, Color3.fromRGB(255, 226, 170), 14)
	add(b, "Обрамление", CFrame.new(0, 4.0, -3.1), Vector3.new(5.5, 0.25, 0.22), STEEL, Enum.Material.Metal)
	add(b, "Обрамление", CFrame.new(0, 0.5, -3.1), Vector3.new(5.5, 0.25, 0.22), STEEL, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		add(
			b,
			"Обрамление",
			CFrame.new(side * 2.675, 2.25, -3.1),
			Vector3.new(0.25, 3.8, 0.22),
			STEEL,
			Enum.Material.Metal
		)
	end
	-- Chunky feet and corner studs give the body a toy-like silhouette.
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			addCylinder(
				b,
				"Ножка",
				Vector3.new(x * 2.7, -0.05, z * 2.7),
				"y",
				0.5,
				0.9,
				BRASS,
				Enum.Material.Metal
			)
			local stud = add(
				b,
				"Заклёпка",
				CFrame.new(x * 2.9, 4.1, z * 2.9),
				Vector3.new(0.4, 0.4, 0.4),
				BRASS,
				Enum.Material.Metal
			)
			stud.Shape = Enum.PartType.Ball
		end
	end
	for _, y in { 1.0, 3.5 } do
		addCylinder(b, "Петля", Vector3.new(-2.55, y, -3.3), "y", 0.7, 0.3, IRON, Enum.Material.Metal)
	end

	local door = add(
		b,
		"Дверца сейфа",
		CFrame.new(0, 2.25, -3.25),
		Vector3.new(4.9, 3.3, 0.4),
		SAFE_DOOR,
		Enum.Material.Metal
	)
	skin(door, TEXTURES.steel, { Enum.NormalId.Front }, 3, SAFE_DOOR:Lerp(Color3.new(1, 1, 1), 0.35))
	table.insert(openParts, door)
	join(b, "Door", door)
	local panel = add(
		b,
		"Панель двери",
		CFrame.new(0, 2.25, -3.47),
		Vector3.new(4.2, 2.7, 0.06),
		SAFE_BODY,
		Enum.Material.DiamondPlate
	)
	skin(panel, TEXTURES.plate, { Enum.NormalId.Front }, 2.7)
	join(b, "Door", panel)

	local marker = add(
		b,
		"Метка ручки",
		CFrame.new(center + Vector3.new(0, 0.55, -0.3)),
		Vector3.new(0.16, 0.34, 0.08),
		RED,
		Enum.Material.Neon
	)
	marker.CanCollide = false
	table.insert(openParts, marker)
	join(b, "Door", marker)
	join(b, "Spin", marker)

	local dial = addCylinder(b, "Ручка", center, "z", 0.3, 1.6, BRASS, Enum.Material.Metal)
	table.insert(openParts, dial)
	join(b, "Door", dial)
	for index = 0, 2 do
		local spoke = add(
			b,
			"Спица",
			CFrame.new(center + Vector3.new(0, 0, -0.25)) * CFrame.Angles(0, 0, index * math.pi / 3),
			Vector3.new(0.14, 1.5, 0.12),
			BRASS,
			Enum.Material.Metal
		)
		join(b, "Door", spoke)
		join(b, "Spin", spoke)
	end
	local hub =
		addCylinder(b, "Втулка", center + Vector3.new(0, 0, -0.32), "z", 0.2, 0.42, STEEL, Enum.Material.Metal)
	join(b, "Door", hub)

	for index, y in { 1.0, 1.9, 2.8 } do
		for _, side in { -1, 1 } do
			local bolt = addCylinder(
				b,
				"Засов",
				Vector3.new(side * 2.5, y + 0.3 * (index - 2), -3.25),
				"x",
				0.4,
				0.28,
				IRON,
				Enum.Material.Metal
			)
			join(b, "Bolts", bolt)
			join(b, "Door", bolt)
		end
	end
	for index = 1, 3 do
		local lamp = add(
			b,
			"Индикатор",
			CFrame.new(-1.6 + index * 0.4, 3.65, -3.48),
			Vector3.new(0.22, 0.22, 0.08),
			RED,
			Enum.Material.Neon
		)
		join(b, "Lamps", lamp)
		join(b, "Door", lamp)
	end
	-- Rivets around the door panel and a brass trim strip.
	for index = 0, 7 do
		for _, row in { 0, 1 } do
			local rivet = addCylinder(
				b,
				"Заклёпка",
				Vector3.new(-1.9 + index * 0.55, if row == 0 then 0.85 else 3.65, -3.5),
				"z",
				0.1,
				0.2,
				BRASS,
				Enum.Material.Metal
			)
			join(b, "Door", rivet)
		end
	end
	local trim =
		add(b, "Накладка", CFrame.new(0, 3.2, -3.5), Vector3.new(4.2, 0.12, 0.06), BRASS, Enum.Material.Metal)
	join(b, "Door", trim)
	for _, piece in b.Layout.Groups.Door do
		hinge(b, piece, SAFE_DOOR_PIVOT, Vector3.yAxis, 1.85)
	end
	b.Kit.Prompt(dial, Texts.safeTurn, b.Model.Name, b.Use, "open", nil, 9)
end

local function safeOpen(ctx: Ctx, instant: boolean): ()
	local layout = ctx.Layout
	-- Lamps turn red, yellow, green one after another, like a lock accepting the code.
	for index, lamp in layout.Groups.Lamps do
		if instant then
			lamp.Color = GREEN
		else
			lamp.Color = YELLOW
			task.delay(0.1 * index, function()
				if lamp.Parent then
					lamp.Color = GREEN
				end
			end)
		end
	end
	-- Засовы уходят в дверь; новое положение запоминаем, чтобы дверь повернулась вместе с ними.
	for _, bolt in layout.Groups.Bolts do
		local rest = layout.Rest[bolt]
		local inward = if rest.Position.X < 0 then 0.45 else -0.45
		layout.Rest[bolt] = rest * CFrame.new(inward, 0, 0)
		if instant then
			bolt.CFrame = ctx.Base * layout.Rest[bolt]
		else
			TweenService:Create(bolt, TweenInfo.new(0.25), { CFrame = ctx.Base * layout.Rest[bolt] }):Play()
		end
	end
	for _, piece in layout.Groups.Door do
		piece.CanCollide = false
	end
	if not instant then
		Audio.at(ctx.Model, "clunk")
	end
	local cavity = layout.Named.Cavity
	local glow = cavity:FindFirstChildWhichIsA("PointLight")
	local function swing()
		swingAll(ctx, layout.Groups.Door, if instant then 0 else 1.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		if glow then
			if instant then
				glow.Brightness = 2.5
			else
				TweenService:Create(glow, TweenInfo.new(0.6), { Brightness = 2.5 }):Play()
				sparks(ctx.Model, cavity.CFrame * CFrame.new(0, 0, -0.4), 26, BRASS, 18, 10)
				sparks(ctx.Model, cavity.CFrame * CFrame.new(0, 0, -0.4), 12, YELLOW, 8, -2)
				Audio.at(ctx.Model, "scrape")
			end
		end
	end
	if instant then
		swing()
	else
		task.delay(0.3, function()
			if ctx.Model.Parent then
				swing()
			end
		end)
	end
end

Safe.buildSafe = buildSafe
Safe.safeOpen = safeOpen

return Safe
