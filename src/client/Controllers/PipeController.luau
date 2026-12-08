--!strict
-- Client side of the pipe repair job: the shift panel with a beam to the leak and the puzzle window.
-- The puzzle is made from the seed of the server; the player taps tiles to turn them until the water
-- flows from the left edge to the right edge. Visual only: the server checks the answer and pays.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local PipePuzzle = require(ReplicatedStorage.Shared.Util.PipePuzzle)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local Notices = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Sfx = require(script.Parent.Parent.Audio.Sfx)
local Style = require(script.Parent.Parent.UI.Style)

local PipeController = {}

local WET = Color3.fromRGB(86, 204, 255)
local DRY = Color3.fromRGB(150, 160, 214)
local RUST = Color3.fromRGB(176, 104, 54)
local DEAD = Color3.fromRGB(46, 50, 92)
local WATER = Color3.fromRGB(150, 200, 255)
-- Thickness of a pipe relative to its tile.
local ARM = 0.34
local GUTTER = 0.09
local ANSWER_WAIT = 3

type Shift = {
	Count: number,
	Reward: number,
	NextIn: number?,
	Kind: string,
	Station: Vector3,
	Leak: Vector3?,
	Warn: number,
	Max: number,
}

type Payload = {
	Seed: number,
	Size: number,
	Rusty: number,
	Kind: string,
	Hints: number,
	Deadline: number?,
}

type Session = {
	Gui: ScreenGui,
	Puzzle: PipePuzzle.Puzzle,
	Rots: { number },
	Rusty: { boolean },
	Turned: { number },
	Arms: { { Frame } },
	Pipes: { Frame },
	Overlays: { Frame },
	Hints: number,
	Deadline: number?,
	Locked: boolean,
	Title: TextLabel,
	Timer: TextLabel,
	HintButton: TextButton,
	Loop: RBXScriptConnection,
}

local action: RemoteEvent
local session: Session? = nil
local shift: Shift? = nil
local panel: Frame
local streakLine: TextLabel
local hintLine: TextLabel
local beam: Beam
local beamEnd: Attachment
local beamStart: Attachment?

local function buildPanel(): ()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PipeShift"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 11
	panel = Style.frame(gui, Style.Ink, 14)
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.fromScale(0.5, 0.7)
	panel.Size = UDim2.fromOffset(320, 64)
	panel.Visible = false
	Style.outline(panel, Style.Edge, 3)
	streakLine = Style.label(panel, "", 14, Style.Amber, Style.Bold)
	streakLine.Position = UDim2.fromOffset(8, 8)
	streakLine.Size = UDim2.new(1, -16, 0, 22)
	streakLine.TextXAlignment = Enum.TextXAlignment.Center
	hintLine = Style.label(panel, "", 14, Style.Muted, Style.Body)
	hintLine.Position = UDim2.fromOffset(8, 34)
	hintLine.Size = UDim2.new(1, -16, 0, 22)
	hintLine.TextXAlignment = Enum.TextXAlignment.Center
	local scale = Instance.new("UIScale")
	local camera = Workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.68, 1)
	end
	scale.Parent = panel
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- A guide beam from the character to the leak, hidden while the puzzle is open.
local function buildBeam(): ()
	local anchor = Instance.new("Part")
	anchor.Name = "Луч к протечке"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Parent = Workspace
	beamEnd = Instance.new("Attachment")
	beamEnd.Parent = anchor
	beam = Instance.new("Beam")
	beam.Attachment1 = beamEnd
	beam.Color = ColorSequence.new(Color3.fromRGB(90, 230, 255))
	beam.Transparency = NumberSequence.new(0.2, 0.75)
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.Width0 = 0.35
	beam.Width1 = 0.35
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = anchor
end

local function updateBeam(): ()
	local current = shift
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not current or not current.Leak or session or not root then
		beam.Enabled = false
		return
	end
	if not beamStart or beamStart.Parent ~= root then
		local attachment = Instance.new("Attachment")
		attachment.Name = "PipeBeam"
		attachment.Position = Vector3.new(0, -2, 0)
		attachment.Parent = root
		beamStart = attachment
		beam.Attachment0 = attachment
	end
	beamEnd.WorldPosition = current.Leak + Vector3.yAxis * 0.4
	beam.Enabled = true
end

local function updatePanel(): ()
	local current = shift
	panel.Visible = current ~= nil and session == nil
	if not current then
		return
	end
	local streak = Format(Texts.pipeStreak, { count = current.Count, reward = current.Reward })
	local bonus = if current.NextIn then Format(Texts.pipeNextBonus, { left = current.NextIn }) else Texts.pipeMaxBonus
	streakLine.Text = `{streak} · {bonus}`
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local far = root and root:IsA("BasePart") and (root.Position - current.Station).Magnitude > current.Warn
	if far then
		hintLine.Text, hintLine.TextColor3 = Texts.pipeFarHint, Style.Warning
	else
		hintLine.Text, hintLine.TextColor3 = Texts.pipeLeakHint, Style.Muted
	end
end

-- Water drops bursting from a mended pipe.
local function splash(at: Vector3, reward: number): ()
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Position = at + Vector3.yAxis * 3
	local drops = Instance.new("ParticleEmitter")
	drops.Color = ColorSequence.new(WATER)
	drops.LightEmission = 0.4
	drops.Size = NumberSequence.new(0.3, 0)
	drops.Transparency = NumberSequence.new(0.1, 0.8)
	drops.Lifetime = NumberRange.new(0.4, 0.8)
	drops.Speed = NumberRange.new(6, 12)
	drops.SpreadAngle = Vector2.new(80, 80)
	drops.Acceleration = Vector3.new(0, -35, 0)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 0
	drops.Parent = holder
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(140, 40)
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = true
	billboard.Parent = holder
	local label = Style.label(billboard, `+{reward}`, 30, Style.Amber, Style.Display)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	Style.textStroke(label, 2)
	holder.Parent = Workspace
	drops:Emit(26)
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, info, { Position = holder.Position + Vector3.yAxis * 3 }):Play()
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
	Debris:AddItem(holder, 1.4)
end

local function close(): ()
	local current = session
	if not current then
		return
	end
	session = nil
	current.Loop:Disconnect()
	current.Gui:Destroy()
end

local function colorOf(open: boolean): Color3
	return if open then WET else DRY
end

-- Recolors the pipes that water reaches and reports whether the puzzle is solved.
local function paint(current: Session): boolean
	local reached, solved = PipePuzzle.flow(current.Puzzle, current.Rots)
	for index, arms in current.Arms do
		local color = colorOf(reached[index] == true)
		for _, arm in arms do
			Style.tween(arm, { BackgroundColor3 = color }, 0.15)
		end
	end
	return solved
end

local function turnTo(current: Session, index: number, rot: number): ()
	local turns = (rot - current.Rots[index]) % 4
	current.Rots[index] = rot
	current.Turned[index] += turns * 90
	Style.tween(current.Pipes[index], { Rotation = current.Turned[index] }, 0.14, Enum.EasingStyle.Back)
end

local function scrape(current: Session, index: number): ()
	current.Rusty[index] = false
	local overlay = current.Overlays[index]
	Style.tween(overlay, { BackgroundTransparency = 1 }, 0.25)
	for _, child in overlay:GetChildren() do
		if child:IsA("TextLabel") then
			Style.tween(child, { TextTransparency = 1 }, 0.25)
		end
	end
end

local function finish(current: Session): ()
	current.Locked = true
	current.Title.Text = Texts.pipePuzzleTitle
	Sfx.play("levelup")
	task.delay(0.5, function()
		if session ~= current then
			return
		end
		action:FireServer("pipeDone", PipePuzzle.encode(current.Rots))
		-- When the server does not close the window, the player may go on.
		task.delay(ANSWER_WAIT, function()
			if session == current then
				current.Locked = false
			end
		end)
	end)
end

local function tap(current: Session, index: number): ()
	if current.Locked then
		return
	end
	local tile = current.Puzzle.Tiles[index]
	if tile.Kind == "X" then
		Sfx.play("error", 1.4)
		return
	end
	if current.Rusty[index] then
		scrape(current, index)
		Sfx.play("scrape")
		return
	end
	Sfx.play("tick", 0.9 + 0.1 * (current.Rots[index] % 4))
	turnTo(current, index, (current.Rots[index] + 1) % 4)
	if paint(current) then
		finish(current)
	end
end

local function hint(current: Session): ()
	if current.Locked or current.Hints <= 0 then
		return
	end
	local index = PipePuzzle.hint(current.Puzzle, current.Rots)
	if not index then
		return
	end
	current.Hints -= 1
	if current.Rusty[index] then
		scrape(current, index)
	end
	turnTo(current, index, current.Puzzle.Tiles[index].Solved)
	Sfx.play("perk")
	current.HintButton.Text = if current.Hints > 0
		then Format(Texts.pipePuzzleHint, { count = current.Hints })
		else Texts.pipePuzzleNoHint
	Style.setButton(current.HintButton, current.Hints > 0, "neutral")
	if paint(current) then
		finish(current)
	end
end

-- Draws the arms of one tile into `pipe` and returns them.
local function drawArms(pipe: Frame, kind: string): { Frame }
	local arms: { Frame } = {}
	local function arm(anchor: Vector2, position: UDim2, size: UDim2): ()
		local piece = Style.frame(pipe, DRY, 5)
		piece.AnchorPoint = anchor
		piece.Position = position
		piece.Size = size
		table.insert(arms, piece)
	end
	if kind == "I" then
		arm(Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(ARM, 1))
	elseif kind == "L" then
		arm(Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromScale(ARM, 0.5 + ARM / 2))
		arm(Vector2.new(0, 0.5), UDim2.fromScale(0.5 - ARM / 2, 0.5), UDim2.fromScale(0.5 + ARM / 2, ARM))
	end
	return arms
end

local function open(payload: Payload): ()
	close()
	local puzzle = PipePuzzle.generate(payload.Seed, payload.Size, payload.Rusty)
	local count = puzzle.Size * puzzle.Size
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(800, 600)
	-- A landscape phone keeps the controls in a column next to the board.
	local compact = view.Y < 520
	local board = if compact
		then math.max(math.min(view.Y - 24, view.X - 230), 160)
		else math.max(math.min(view.X - 24, view.Y - 210, 560), 200)
	local column = if compact then 190 else 0

	local gui = Instance.new("ScreenGui")
	gui.Name = "PipePuzzle"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = true
	local dim = Style.frame(gui, Color3.new(0, 0, 0))
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundTransparency = 0.45
	dim.Active = true
	local window = Style.frame(gui, Style.Panel, 16)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = if compact
		then UDim2.fromOffset(board + column + 24, board + 16)
		else UDim2.fromOffset(board + 16, 74 + board + 8 + 56 + 16)
	Style.outline(window, Style.Edge, 3)

	local boardFrame = Style.frame(window, Style.Ink, 12)
	boardFrame.Position = UDim2.fromOffset(8, if compact then 8 else 74)
	boardFrame.Size = UDim2.fromOffset(board, board)
	local gutter = board * GUTTER
	local grid = board - gutter * 2
	local cell = grid / puzzle.Size
	local field = Style.frame(boardFrame)
	field.Position = UDim2.fromOffset(gutter, gutter)
	field.Size = UDim2.fromOffset(grid, grid)
	for _, edge in { { 0, puzzle.Inlet }, { board - gutter, puzzle.Outlet } } do
		local stub = Style.frame(boardFrame, WET, 4)
		stub.Position = UDim2.fromOffset(edge[1], gutter + (edge[2] - 0.5) * cell - cell * ARM / 2)
		stub.Size = UDim2.fromOffset(gutter, cell * ARM)
	end

	local title = Style.label(window, Texts.pipePuzzleTitle, 24, Style.Text, Style.Display)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.TextWrapped = false
	Style.textStroke(title, 2)
	local rule = Style.label(window, Texts.pipePuzzleRule, 14, Style.Muted, Style.Body)
	rule.TextXAlignment = Enum.TextXAlignment.Center
	local timer = Style.label(window, "", 18, Style.Amber, Style.Bold)
	timer.TextXAlignment = Enum.TextXAlignment.Center

	local built: Session = {
		Gui = gui,
		Puzzle = puzzle,
		Rots = PipePuzzle.startRots(puzzle),
		Rusty = {},
		Turned = {},
		Arms = {},
		Pipes = {},
		Overlays = {},
		Hints = payload.Hints,
		Deadline = payload.Deadline,
		Locked = false,
		Title = title,
		Timer = timer,
		HintButton = nil :: any,
		Loop = nil :: any,
	}

	for index = 1, count do
		local tile = puzzle.Tiles[index]
		local row = (index - 1) // puzzle.Size
		local col = (index - 1) % puzzle.Size
		local button = Instance.new("TextButton")
		button.Name = "Tile"
		button.Text = ""
		button.AutoButtonColor = false
		button.BackgroundTransparency = 1
		button.Position = UDim2.fromOffset(col * cell, row * cell)
		button.Size = UDim2.fromOffset(cell, cell)
		button.Parent = field
		local plate = Style.frame(button, if tile.Kind == "X" then DEAD else Style.Track, 8)
		plate.Position = UDim2.fromScale(0.04, 0.04)
		plate.Size = UDim2.fromScale(0.92, 0.92)
		local pipe = Style.frame(plate)
		pipe.AnchorPoint = Vector2.new(0.5, 0.5)
		pipe.Position = UDim2.fromScale(0.5, 0.5)
		pipe.Size = UDim2.fromScale(1, 1)
		pipe.Rotation = tile.Rot * 90
		built.Turned[index] = tile.Rot * 90
		built.Pipes[index] = pipe
		built.Arms[index] = drawArms(pipe, tile.Kind)
		built.Rusty[index] = tile.Rusty
		local overlay = Style.frame(plate, RUST, 8)
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.ZIndex = 3
		overlay.BackgroundTransparency = if tile.Rusty then 0.3 else 1
		local mark = Style.label(overlay, Texts.pipePuzzleRust, 12, Style.Text, Style.Bold)
		mark.Size = UDim2.fromScale(1, 1)
		mark.TextXAlignment = Enum.TextXAlignment.Center
		mark.TextScaled = true
		mark.ZIndex = 4
		mark.TextTransparency = if tile.Rusty then 0.1 else 1
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 14
		limit.Parent = mark
		built.Overlays[index] = overlay
		button.Activated:Connect(function()
			tap(built, index)
		end)
	end

	local hintText = if payload.Hints > 0
		then Format(Texts.pipePuzzleHint, { count = payload.Hints })
		else Texts.pipePuzzleNoHint
	local hintButton = Style.button(window, hintText, function()
		hint(built)
	end, payload.Hints > 0, "neutral")
	built.HintButton = hintButton
	local cancel = Style.button(window, Texts.pipePuzzleCancel, function()
		action:FireServer("pipeCancel")
		close()
	end, true, "danger")

	if compact then
		local x = board + 16
		title.Position = UDim2.fromOffset(x, 12)
		title.Size = UDim2.fromOffset(column, 30)
		rule.Position = UDim2.fromOffset(x, 48)
		rule.Size = UDim2.fromOffset(column, 80)
		rule.TextXAlignment = Enum.TextXAlignment.Left
		timer.Position = UDim2.fromOffset(x, 134)
		timer.Size = UDim2.fromOffset(column, 28)
		hintButton.Position = UDim2.fromOffset(x, board - 112)
		hintButton.Size = UDim2.fromOffset(column, 48)
		cancel.Position = UDim2.fromOffset(x, board - 56)
		cancel.Size = UDim2.fromOffset(column, 48)
	else
		title.Position = UDim2.fromOffset(8, 8)
		title.Size = UDim2.new(1, -16, 0, 30)
		rule.Position = UDim2.fromOffset(8, 38)
		rule.Size = UDim2.new(1, -16, 0, 20)
		timer.Position = UDim2.fromOffset(8, 56)
		timer.Size = UDim2.new(1, -16, 0, 20)
		local y = 74 + board + 8
		hintButton.Position = UDim2.new(0, 8, 0, y)
		hintButton.Size = UDim2.new(0.5, -12, 0, 56)
		cancel.Position = UDim2.new(0.5, 4, 0, y)
		cancel.Size = UDim2.new(0.5, -12, 0, 56)
	end
	built.Loop = RunService.RenderStepped:Connect(function()
		local limit = built.Deadline
		if not limit then
			return
		end
		local left = limit - Workspace:GetServerTimeNow()
		if left > 0 then
			timer.Text = Format(Texts.pipePuzzleRush, { time = math.ceil(left) })
			timer.TextColor3 = if left < 6 then Style.Warning else Style.Amber
		else
			timer.Text = Texts.pipePuzzleLate
			timer.TextColor3 = Style.Muted
		end
	end)
	session = built
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Sfx.play("menuOpen")
	paint(built)
end

local function valid(value: any): boolean
	return type(value) == "table"
		and type(value.Seed) == "number"
		and type(value.Size) == "number"
		and value.Size >= 2
		and value.Size <= 8
		and type(value.Rusty) == "number"
		and type(value.Hints) == "number"
end

function PipeController:Start(): ()
	action = Remotes.event(Remotes.Events.Action)
	buildPanel()
	buildBeam()
	Remotes.event(Remotes.Events.Interface).OnClientEvent:Connect(function(mode, value, ...)
		if mode == "pipeState" then
			shift = value
		elseif mode == "pipeOpen" then
			if valid(value) then
				open(value)
			else
				close()
			end
		elseif mode == "pipeResult" then
			local at = ...
			if typeof(at) == "Vector3" and type(value) == "number" then
				splash(at, value)
			end
			close()
		end
	end)

	-- The stand offers to put the wrench back while this player holds it.
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name == "PipeStation" then
			local character = Players.LocalPlayer.Character
			local holding = character and character:GetAttribute("Repairing")
			prompt.ActionText = if holding then Notices.pipePut else Notices.pipeTake
		end
	end)

	RunService.RenderStepped:Connect(function()
		updatePanel()
		updateBeam()
	end)
end

return PipeController
