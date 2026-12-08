--!strict
-- Wooden crate: model, breaking clamps and collapse.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(script.Parent.Parent.Parent.Network.Audio)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.World)
local Assets = require(script.Parent.Assets)
local Common = require(script.Parent.Common)
type Build = Common.Build
type Ctx = Common.Ctx
local ICE = Common.ICE
local AMBER = Common.AMBER
local IRON = Common.IRON
local rand = Common.rand
local drive = Common.drive
local swingAll = Common.swingAll
local fade = Common.fade
local sparks = Common.sparks
local launch = Common.launch
local shards = Common.shards
local add = Common.add
local join = Common.join
local hinge = Common.hinge
local outerFace = Common.outerFace

local Crate = {}

local WOOD = { Color3.fromRGB(196, 140, 82), Color3.fromRGB(178, 124, 72), Color3.fromRGB(214, 158, 96) }
local WOOD_DARK = Color3.fromRGB(122, 82, 50)

-- ============ Деревянный ящик ============

local CRATE_WIDTH = 6
local CRATE_HEIGHT = 4
local CRATE_FLOOR = 0.14

local PICTURE = "rbxassetid://2603095995"

-- Stretches the crate face picture over one whole face of a slab.
local function picture(piece: Part, face: Enum.NormalId, tint: Color3): ()
	local decal = Instance.new("Decal")
	decal.Name = "Текстура"
	decal.Texture = PICTURE
	decal.Face = face
	decal.Color3 = tint
	decal.Parent = piece
end

-- Four breakable clamps over the crate faces: each is a prompt part plus a lock plate that flies off.
local function addClamps(b: Build, openParts: { Part }, w: number, h: number, f: number): ()
	local metal = if b.Variant then ICE else IRON
	local spots = { { -1.5, -1 }, { 1.5, -1 }, { -1.5, 1 }, { 1.5, 1 } }
	for index, spot in spots do
		local z = spot[2] * (w / 2 + 0.06)
		local band = add(
			b,
			"Крепление",
			CFrame.new(spot[1], f + h / 2, z),
			Vector3.new(0.5, h - 0.5, 0.1),
			metal,
			Enum.Material.Metal
		)
		table.insert(openParts, band)
		local plate = add(
			b,
			"Замок",
			CFrame.new(spot[1], f + h * 0.62, z + spot[2] * 0.05),
			Vector3.new(0.8, 0.55, 0.16),
			AMBER,
			Enum.Material.Metal
		)
		join(b, `Lock{index}`, plate)
		local interaction = b.Kit.Prompt(band, Texts.crateBreak, b.Model.Name, b.Use, "open", tostring(index), 7)
		-- One key for every clamp: with default exclusivity only the nearest prompt is shown, and a second key could show a prompt whose key did nothing.
		interaction.KeyboardKeyCode = Enum.KeyCode.E
		interaction.GamepadKeyCode = Enum.KeyCode.ButtonX
	end
end

-- Builds the crate from the free store model (four meshes: planks, frame, corner brackets, inside). It has no
-- separate lid, so the clamps rattle the whole crate and the final break scatters it. Returns false while the
-- model is not loaded.
local STORE_SCALE = 1.7

local function buildStoreCrate(b: Build, openParts: { Part }): boolean
	local scale = STORE_SCALE
	local f = CRATE_FLOOR
	local size = 3.05 * scale
	local parts = Assets.place(b, "crate", {
		Center = Vector3.new(0, f + size / 2, 0),
		Scale = scale,
	})
	if not parts then
		return false
	end
	add(
		b,
		"Корпус",
		CFrame.new(0, f / 2, 0),
		Vector3.new(size + 0.3, f, size + 0.3),
		WOOD_DARK,
		Enum.Material.WoodPlanks
	)
	local planks = if b.Variant then ICE:Lerp(Color3.new(1, 1, 1), 0.4) else Color3.fromRGB(236, 164, 98)
	for _, piece in parts do
		if piece.Name == "Main" then
			piece.Color = planks
		elseif piece.Name == "Metal" then
			piece.Color = Color3.fromRGB(56, 132, 232)
		elseif piece.Name == "Borders" then
			piece.Color = Color3.fromRGB(190, 108, 52)
		end
		join(b, "Solid", piece :: any)
		b.Kit.Click(piece :: any, b.Use)
	end
	b.Layout.Groups.Lid = {}
	b.Layout.Groups.Posts = {}
	addClamps(b, openParts, size, size, f)
	return true
end

local function buildCrate(b: Build, openParts: { Part }): ()
	if buildStoreCrate(b, openParts) then
		return
	end
	local w, h, f = CRATE_WIDTH, CRATE_HEIGHT, CRATE_FLOOR
	add(b, "Корпус", CFrame.new(0, f / 2, 0), Vector3.new(w, f, w), WOOD_DARK, Enum.Material.WoodPlanks)

	-- One slab per wall carrying the store crate's face picture (frame and diagonal board are part of the image).
	local function wall(
		x: number,
		z: number,
		long: number,
		alongZ: boolean,
		pivot: Vector3,
		axis: Vector3,
		angle: number
	)
		local size = if alongZ then Vector3.new(0.3, h, long) else Vector3.new(long, h, 0.3)
		local piece = add(b, "Доска", CFrame.new(x, f + h / 2, z), size, WOOD[2], Enum.Material.WoodPlanks)
		hinge(b, piece, pivot, axis, angle)
		join(b, "Walls", piece)
		local face = outerFace(if alongZ then math.sign(x) else 0, if alongZ then 0 else math.sign(z))
		picture(piece, face, if b.Variant then ICE:Lerp(Color3.new(1, 1, 1), 0.5) else Color3.new(1, 1, 1))
	end
	local edge = w / 2 - 0.15
	wall(edge, 0, w, true, Vector3.new(w / 2, f, 0), Vector3.zAxis, -math.pi / 2)
	wall(-edge, 0, w, true, Vector3.new(-w / 2, f, 0), Vector3.zAxis, math.pi / 2)
	wall(0, edge, w - 0.6, false, Vector3.new(0, f, w / 2), Vector3.xAxis, math.pi / 2)
	wall(0, -edge, w - 0.6, false, Vector3.new(0, f, -w / 2), Vector3.xAxis, -math.pi / 2)

	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local post = add(
				b,
				"Стойка",
				CFrame.new(x * (w / 2 - 0.3), f + h / 2, z * (w / 2 - 0.3)),
				Vector3.new(0.7, h + 0.04, 0.7),
				WOOD_DARK,
				Enum.Material.Wood
			)
			join(b, "Posts", post)
		end
	end

	local lid = add(
		b,
		"Крышка",
		CFrame.new(0, f + h + 0.08, 0),
		Vector3.new(w, 0.16, w),
		WOOD[2],
		Enum.Material.WoodPlanks
	)
	picture(lid, Enum.NormalId.Top, if b.Variant then ICE:Lerp(Color3.new(1, 1, 1), 0.5) else Color3.new(1, 1, 1))
	join(b, "Lid", lid)

	addClamps(b, openParts, w, h, f)
end

local function crateBreak(ctx: Ctx, band: Part, index: number, broken: number, instant: boolean): ()
	local lock = ctx.Layout.Groups[`Lock{index}`][1]
	local action = band:FindFirstChildWhichIsA("ProximityPrompt")
	if action then
		action.Enabled = false
		-- World.Sync re-enables prompts on every progress change; a broken clamp must stay off.
		action:SetAttribute("Spent", true)
	end
	if not instant then
		local outward = if band.Position.Z > ctx.Base.Position.Z then 1 else -1
		Audio.at(band, "snap")
		launch(ctx.Model, band, Vector3.new(rand(-6, 6), 18, outward * 16))
		launch(ctx.Model, lock, Vector3.new(rand(-6, 6), 14, outward * 12))
		sparks(ctx.Model, band.CFrame, 14, WOOD[1], 18)
		sparks(ctx.Model, band.CFrame, 8, Color3.fromRGB(214, 196, 166), 8, 3)
	end
	band.Transparency = 1
	band.CanCollide = false
	lock.Transparency = 1
	lock.CanCollide = false
	local solid = ctx.Layout.Groups.Solid
	if solid then
		-- A one-piece crate has no lid to lift: it rattles instead.
		drive(ctx.Model, if instant then 0 else 0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, function(alpha)
			local shake = math.sin(alpha * 36) * 0.1 * (1 - alpha)
			for _, piece in solid do
				piece.CFrame = ctx.Base * CFrame.new(shake, 0, 0) * ctx.Layout.Rest[piece]
			end
		end)
		return
	end
	-- Крышка приподнимается всё сильнее по мере ослабления креплений.
	local lift = 0.1 * broken
	drive(ctx.Model, if instant then 0 else 0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out, function(alpha)
		for number, piece in ctx.Layout.Groups.Lid do
			local tilt = (if number % 2 == 0 then 1 else -1) * 0.015 * broken * alpha
			piece.CFrame = ctx.Base
				* CFrame.new(0, lift * alpha, 0)
				* ctx.Layout.Rest[piece]
				* CFrame.Angles(0, 0, tilt)
		end
	end)
end

local function crateCollapse(ctx: Ctx, instant: boolean): ()
	local layout = ctx.Layout
	local solid = layout.Groups.Solid
	if solid then
		if not instant then
			Audio.at(ctx.Model, "woodCrash")
			sparks(ctx.Model, ctx.Base * CFrame.new(0, CRATE_HEIGHT, 0), 30, WOOD[2], 28)
			sparks(ctx.Model, ctx.Base * CFrame.new(0, 1.5, 0), 16, Color3.fromRGB(210, 190, 160), 16, 6)
			shards(ctx.Model, solid[1], 14, 18)
		end
		fade(solid, if instant then 0 else 0.5)
		return
	end
	if not instant then
		for _, piece in layout.Groups.Lid do
			launch(ctx.Model, piece, Vector3.new(rand(-9, 9), rand(16, 26), rand(-9, 9)))
		end
		Audio.at(ctx.Model, "woodCrash")
		sparks(ctx.Model, ctx.Base * CFrame.new(0, CRATE_HEIGHT, 0), 30, WOOD[2], 28)
		sparks(ctx.Model, ctx.Base * CFrame.new(0, 1.5, 0), 16, Color3.fromRGB(210, 190, 160), 16, 6)
		local first = layout.Groups.Walls[1]
		if first then
			shards(ctx.Model, first, 10, 16)
		end
		task.delay(0.45, function()
			if ctx.Model.Parent then
				Audio.at(ctx.Model, "thud")
				sparks(ctx.Model, ctx.Base * CFrame.new(0, 0.3, 0), 22, Color3.fromRGB(214, 196, 166), 10, 3)
			end
		end)
	end
	fade(layout.Groups.Lid, 0)
	fade(layout.Groups.Posts, if instant then 0 else 0.25)
	swingAll(ctx, layout.Groups.Walls, if instant then 0 else 0.85, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out)
end

Crate.buildCrate = buildCrate
Crate.crateBreak = crateBreak
Crate.crateCollapse = crateCollapse

return Crate
