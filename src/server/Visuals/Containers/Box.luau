--!strict
-- Cardboard box: model and opening steps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(script.Parent.Parent.Parent.Network.Audio)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.World)
local Assets = require(script.Parent.Assets)
local Common = require(script.Parent.Common)
type Build = Common.Build
type Ctx = Common.Ctx
local ICE = Common.ICE
local INK = Common.INK
local PAPER = Common.PAPER
local drive = Common.drive
local swingAll = Common.swingAll
local fade = Common.fade
local sparks = Common.sparks
local flash = Common.flash
local setPrompt = Common.setPrompt
local sign = Common.sign
local add = Common.add
local join = Common.join
local hinge = Common.hinge
local light = Common.light
local skin = Common.skin
local outerFace = Common.outerFace
local TEXTURES = Common.TEXTURES

local Box = {}

local KRAFT = Color3.fromRGB(212, 156, 96)
local KRAFT_DARK = Color3.fromRGB(150, 102, 58)
local KRAFT_LIGHT = Color3.fromRGB(238, 188, 126)
local KRAFT_SLAT = Color3.fromRGB(184, 128, 74)
local HANDLE = Color3.fromRGB(88, 58, 34)
local TAPE = Color3.fromRGB(255, 204, 64)
local CONFETTI = {
	Color3.fromRGB(255, 204, 64),
	Color3.fromRGB(255, 110, 130),
	Color3.fromRGB(110, 210, 255),
	Color3.fromRGB(150, 235, 130),
}

-- ============ Картонная коробка ============

local BOX_WIDTH = 4.6
local BOX_HEIGHT = 2.7
local BOX_FLOOR = 0.14
local BOX_PROMPTS = {
	Texts.boxOpenLeft,
	Texts.boxOpenRight,
	Texts.boxUnfold,
}

-- Builds the box from the free store model: a pixel-cardboard box with two lid flaps and four loose walls, so the
-- opening steps work as before (tape, left flap, right flap, walls unfold). Returns false while it is not loaded.
local STORE_SCALE = 1.15
-- Measured on the model (studs, bounding box centre; the model faces -Z like ours).
local STORE_FLAP_X = 1.79
local STORE_FLAP_Y = 1.41
local STORE_WALL_X = 1.9
local STORE_WALL_Z = 2.37

local function buildStoreBox(b: Build): boolean
	local scale = STORE_SCALE
	local f = BOX_FLOOR
	local center = Vector3.new(0, f + 1.425 * scale, 0)
	local parts = Assets.place(b, "box", {
		Center = center,
		Scale = scale,
		Keep = function(piece: BasePart): boolean
			return piece.Name ~= "Main"
		end,
	})
	if not parts then
		return false
	end
	-- Invisible floor plate: it carries the prompt and the light and is the box's "Корпус" for the opening check.
	local body = add(
		b,
		"Корпус",
		CFrame.new(0, f / 2, 0),
		Vector3.new(4.8 * scale, f, 5.1 * scale),
		KRAFT_DARK,
		Enum.Material.Fabric
	)
	body.Transparency = 1
	b.Layout.Named.Body = body
	light(body, Color3.fromRGB(255, 214, 150), 14)
	local floorY = center.Y - 1.425 * scale
	local topY = center.Y + STORE_FLAP_Y * scale
	for _, piece in parts do
		local name = piece.Name
		local rest = piece :: any
		if name == "Right" or name == "Left" then
			local side = if name == "Right" then 1 else -1
			hinge(b, rest, Vector3.new(side * STORE_FLAP_X * scale, topY, 0), Vector3.zAxis, -side * 2)
			join(b, "Flaps", rest)
			join(b, if side == -1 then "FlapsLeft" else "FlapsRight", rest)
			b.Layout.Named[if side == -1 then "FlapLeft" else "FlapRight"] = rest
		elseif name == "Right Side" then
			hinge(b, rest, Vector3.new(STORE_WALL_X * scale, floorY, 0), Vector3.zAxis, -math.pi / 2)
			join(b, "Walls", rest)
		elseif name == "Left SideSide" then
			hinge(b, rest, Vector3.new(-STORE_WALL_X * scale, floorY, 0), Vector3.zAxis, math.pi / 2)
			join(b, "Walls", rest)
		elseif name == "Back Side" then
			hinge(b, rest, Vector3.new(0, floorY, STORE_WALL_Z * scale), Vector3.xAxis, math.pi / 2)
			join(b, "Walls", rest)
		elseif name == "Front Side" then
			hinge(b, rest, Vector3.new(0, floorY, -STORE_WALL_Z * scale), Vector3.xAxis, -math.pi / 2)
			join(b, "Walls", rest)
			b.Layout.Named.Front = rest
		end
		b.Kit.Click(rest, b.Use)
	end
	-- The model has no tape: a strip across the flaps is the first thing to pull off.
	local tapeColor = if b.Variant then ICE else TAPE
	local strip = add(
		b,
		"Лента",
		CFrame.new(0, topY + 0.04, 0),
		Vector3.new(0.7, 0.05, 4.5 * scale),
		tapeColor,
		Enum.Material.SmoothPlastic
	)
	b.Layout.Named.Tape = strip
	join(b, "Tape", strip)
	b.Kit.Prompt(body, Texts.boxTape, b.Model.Name, b.Use, "open", nil, 10)
	return true
end

local function buildBox(b: Build): ()
	if buildStoreBox(b) then
		return
	end
	local w, h, f = BOX_WIDTH, BOX_HEIGHT, BOX_FLOOR
	local body = add(b, "Корпус", CFrame.new(0, f / 2, 0), Vector3.new(w, f, w), KRAFT_DARK, Enum.Material.Fabric)
	b.Layout.Named.Body = body
	light(body, Color3.fromRGB(255, 214, 150), 14)

	type Deco = (string, CFrame, Vector3, Color3, Enum.Material?, Enum.PartType?) -> Part
	-- Returns the wall and a helper that adds decoration parts hinged together with it.
	local function wall(
		x: number,
		z: number,
		sx: number,
		sz: number,
		pivot: Vector3,
		axis: Vector3,
		angle: number
	): (Part, Deco)
		local piece =
			add(b, "Стенка", CFrame.new(x, f + h / 2, z), Vector3.new(sx, h, sz), KRAFT, Enum.Material.Fabric)
		hinge(b, piece, pivot, axis, angle)
		join(b, "Walls", piece)
		b.Kit.Click(piece, b.Use)
		local function deco(name, frame, size, color, material, shape)
			local extra = add(b, name, frame, size, color, material)
			if shape then
				extra.Shape = shape
			end
			hinge(b, extra, pivot, axis, angle)
			join(b, "Walls", extra)
			b.Kit.Click(extra, b.Use)
			return extra
		end
		-- Corrugation slats and a dark bottom rim give the flat wall a cartoon cardboard read.
		local nx = if sx < sz then math.sign(x) else 0
		local nz = if sx < sz then 0 else math.sign(z)
		skin(piece, TEXTURES.kraft, { outerFace(nx, nz) }, 2.5)
		local fractions = if nz == -1 then { 0.04, 0.12, 0.88 } else { 0.04, 0.22, 0.5, 0.78 }
		for _, fraction in fractions do
			local size = if nx ~= 0 then Vector3.new(0.04, 0.16, sz - 0.5) else Vector3.new(sx - 0.5, 0.16, 0.04)
			deco(
				"Гофра",
				CFrame.new(x + nx * 0.08, f + h * fraction, z + nz * 0.08),
				size,
				if fraction == 0.04 then KRAFT_DARK else KRAFT_SLAT,
				Enum.Material.Fabric
			)
		end
		-- Carry handle slot on the side walls.
		if nx ~= 0 then
			local hy = f + h * 0.66
			local hx = x + nx * 0.075
			deco("Ручка", CFrame.new(hx, hy, z), Vector3.new(0.05, 0.5, 0.8), HANDLE, Enum.Material.SmoothPlastic)
			for _, end_ in { -1, 1 } do
				deco(
					"Ручка",
					CFrame.new(hx, hy, z + end_ * 0.4),
					Vector3.new(0.05, 0.5, 0.5),
					HANDLE,
					Enum.Material.SmoothPlastic,
					Enum.PartType.Cylinder
				)
			end
		end
		return piece, deco
	end
	local edge = w / 2 - 0.06
	wall(edge, 0, 0.12, w, Vector3.new(w / 2, f, 0), Vector3.zAxis, -math.pi / 2)
	wall(-edge, 0, 0.12, w, Vector3.new(-w / 2, f, 0), Vector3.zAxis, math.pi / 2)
	wall(0, edge, w - 0.24, 0.12, Vector3.new(0, f, w / 2), Vector3.xAxis, math.pi / 2)
	local front = wall(0, -edge, w - 0.24, 0.12, Vector3.new(0, f, -w / 2), Vector3.xAxis, -math.pi / 2)

	-- Этикетка на передней стенке разворачивается вместе с ней.
	local label = add(
		b,
		"Этикетка",
		CFrame.new(-0.9, f + 1.3, -(w / 2 + 0.02)),
		Vector3.new(1.7, 1, 0.04),
		PAPER,
		Enum.Material.SmoothPlastic
	)
	hinge(b, label, Vector3.new(0, f, -w / 2), Vector3.xAxis, -math.pi / 2)
	join(b, "Walls", label)
	sign(label, Enum.NormalId.Front, Texts.boxLabel, INK)
	b.Layout.Named.Front = front

	for _, side in { -1, 1 } do
		local flap = add(
			b,
			"Створка",
			CFrame.new(side * w / 4, f + h + 0.05, 0),
			Vector3.new(w / 2, 0.1, w),
			KRAFT_LIGHT,
			Enum.Material.Fabric
		)
		hinge(b, flap, Vector3.new(side * w / 2, f + h, 0), Vector3.zAxis, -side * 2)
		skin(flap, TEXTURES.kraft, { Enum.NormalId.Top }, 2.5)
		b.Layout.Named[if side == -1 then "FlapLeft" else "FlapRight"] = flap
		join(b, "Flaps", flap)
		b.Kit.Click(flap, b.Use)
		local lip = add(
			b,
			"Кромка",
			CFrame.new(side * 0.14, f + h + 0.11, 0),
			Vector3.new(0.28, 0.12, w),
			KRAFT_SLAT,
			Enum.Material.Fabric
		)
		hinge(b, lip, Vector3.new(side * w / 2, f + h, 0), Vector3.zAxis, -side * 2)
		join(b, "Flaps", lip)
		join(b, if side == -1 then "FlapsLeft" else "FlapsRight", flap)
		join(b, if side == -1 then "FlapsLeft" else "FlapsRight", lip)
	end

	local tapeColor = if b.Variant then ICE else TAPE
	local strip = add(
		b,
		"Лента",
		CFrame.new(0, f + h + 0.12, 0),
		Vector3.new(0.7, 0.05, w + 0.1),
		tapeColor,
		Enum.Material.SmoothPlastic
	)
	b.Layout.Named.Tape = strip
	join(b, "Tape", strip)
	for _, side in { -1, 1 } do
		local piece = add(
			b,
			"Лента",
			CFrame.new(0, f + h - 0.45, side * (w / 2 + 0.03)),
			Vector3.new(0.7, 0.9, 0.05),
			tapeColor,
			Enum.Material.SmoothPlastic
		)
		join(b, "Tape", piece)
	end
	b.Kit.Prompt(body, Texts.boxTape, b.Model.Name, b.Use, "open", nil, 10)
end

local function dust(ctx: Ctx, at: CFrame, count: number): ()
	sparks(ctx.Model, at, count, KRAFT_LIGHT, 9, 3)
end

local function confetti(ctx: Ctx, at: CFrame): ()
	for _, color in CONFETTI do
		sparks(ctx.Model, at, 14, color, 24, 16)
	end
end

local function boxStep(ctx: Ctx, step: number, instant: boolean): ()
	local layout = ctx.Layout
	local top = ctx.Base * CFrame.new(0, BOX_FLOOR + BOX_HEIGHT + 0.2, 0)
	if step == 1 then
		local strip = layout.Named.Tape
		local rest = layout.Rest[strip]
		local ends = layout.Groups.Tape
		if instant then
			fade(ends, 0)
		else
			fade(ends, 0.12)
			Audio.at(ctx.Model, "tape")
			-- The strip is pulled up and curls away, wobbling as it goes.
			drive(ctx.Model, 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, function(alpha)
				local wobble = math.sin(alpha * 18) * 0.25 * (1 - alpha)
				strip.CFrame = ctx.Base
					* CFrame.new(rest.Position + Vector3.new(0.6 * alpha, 3.4 * alpha, -4.2 * alpha))
					* CFrame.Angles(2.6 * alpha + wobble, 0.4 * alpha, 0.9 * alpha)
				strip.Transparency = math.clamp((alpha - 0.55) / 0.45, 0, 1)
			end)
			sparks(ctx.Model, top, 10, TAPE, 14)
			dust(ctx, top, 8)
		end
	elseif step == 2 or step == 3 then
		local moving = layout.Groups[if step == 2 then "FlapsLeft" else "FlapsRight"]
		-- Back easing: the flap springs open slightly past its final angle and settles.
		swingAll(ctx, moving, if instant then 0 else 0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		if not instant then
			Audio.at(ctx.Model, "flap")
			local side = if step == 2 then -BOX_WIDTH / 2 else BOX_WIDTH / 2
			local edge = ctx.Base * CFrame.new(side, BOX_FLOOR + BOX_HEIGHT, 0)
			dust(ctx, edge, 10)
			sparks(ctx.Model, edge, 6, KRAFT_LIGHT, 12)
		end
	else
		fade(layout.Groups.Flaps, if instant then 0 else 0.3)
		swingAll(
			ctx,
			layout.Groups.Walls,
			if instant then 0 else 0.9,
			Enum.EasingStyle.Bounce,
			Enum.EasingDirection.Out
		)
		if not instant then
			local center = ctx.Base * CFrame.new(0, 1.6, 0)
			Audio.at(ctx.Model, "confetti")
			task.delay(0.35, function()
				if ctx.Model.Parent then
					Audio.at(ctx.Model, "thud")
					dust(ctx, ctx.Base * CFrame.new(0, 0.3, 0), 22)
				end
			end)
			confetti(ctx, center)
			local glow = layout.Named.Body:FindFirstChildWhichIsA("PointLight")
			if glow then
				flash(glow, 3, 0)
			end
		end
	end
	if step <= #BOX_PROMPTS then
		setPrompt(layout.Named.Body, BOX_PROMPTS[step])
	end
end

Box.buildBox = buildBox
Box.boxStep = boxStep

return Box
