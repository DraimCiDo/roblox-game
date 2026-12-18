--!strict
-- Client side of the mopping job: arms holding the mop, wet traces behind it, spinning markers, the shift
-- panel (spot progress, streak, hints), a beam to the next spot and splashes. Visual only: the server
-- counts the cleaning and sends the state.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local MaintenanceTexts = require(ReplicatedStorage.Shared.Config.Texts.Maintenance)
local Notices = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Style = require(script.Parent.Parent.UI.Style)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local MopController = {}

local TRACE_STEP = 0.9
local TRACE_SECONDS = 7
local MAX_TRACES = 90
local WATER = Color3.fromRGB(150, 200, 255)

-- Arm angles holding the handle in front of the body.
local R15_POSE: { [string]: CFrame } = {
	RightShoulder = CFrame.Angles(math.rad(48), 0, math.rad(-14)),
	LeftShoulder = CFrame.Angles(math.rad(62), 0, math.rad(34)),
	RightElbow = CFrame.Angles(math.rad(22), 0, 0),
	LeftElbow = CFrame.Angles(math.rad(26), 0, 0),
}
local R6_POSE: { [string]: CFrame } = {
	["Right Shoulder"] = CFrame.Angles(0, math.rad(-18), math.rad(50)),
	["Left Shoulder"] = CFrame.Angles(0, math.rad(34), math.rad(-64)),
}

type ShiftState = {
	Count: number,
	Reward: number,
	NextIn: number?,
	Dirty: boolean,
	Kind: string,
	Deadline: number?,
	Station: Vector3,
	Bucket: Vector3,
	Spot: Vector3?,
	Warn: number,
	Max: number,
}

local traces: { BasePart } = {}
local lastTrace: { [Model]: Vector3 } = {}
local bar: Frame
local fill: Frame
local caption: TextLabel
local streakLine: TextLabel
local hintLine: TextLabel
local shift: ShiftState? = nil
local scrubbing = false
local beam: Beam
local beamEnd: Attachment
local beamStart: Attachment?

local function pose(character: Model): ()
	for _, joint in character:GetDescendants() do
		-- Newer avatars use AnimationConstraint joints instead of Motor6D; both have Transform.
		if joint:IsA("Motor6D") or joint.ClassName == "AnimationConstraint" then
			local angle = R15_POSE[joint.Name] or R6_POSE[joint.Name]
			if angle then
				(joint :: any).Transform = angle
			end
		end
	end
end

-- A wet mark under the mop head that dries out.
local function trace(character: Model): ()
	local mop = character:FindFirstChild("Швабра в руках")
	local head = mop and mop:FindFirstChild("Насадка")
	if not head or not head:IsA("BasePart") then
		return
	end
	local floor = head.Position.Y - 0.4
	local at = Vector3.new(head.Position.X, floor, head.Position.Z)
	local previous = lastTrace[character]
	if previous and (at - previous).Magnitude < TRACE_STEP then
		return
	end
	lastTrace[character] = at
	-- Not after a teleport or a respawn: only a continuous movement leaves a trace.
	if not previous or (at - previous).Magnitude > TRACE_STEP * 5 then
		return
	end
	local mark = Instance.new("Part")
	mark.Name = "Мокрый след"
	mark.Size = Vector3.new(1.9, 0.02, (at - previous).Magnitude)
	-- Slightly different heights keep crossing marks from flickering.
	local lift = Vector3.yAxis * (0.025 + math.random() * 0.012)
	mark.CFrame = CFrame.lookAt((at + previous) / 2 + lift, at + lift)
	mark.Color = WATER
	mark.Material = Enum.Material.SmoothPlastic
	mark.Transparency = 0.72
	mark.Reflectance = 0.2
	mark.Anchored = true
	mark.CanCollide = false
	mark.CanQuery = false
	mark.CanTouch = false
	mark.CastShadow = false
	mark.Parent = Workspace
	TweenService:Create(mark, TweenInfo.new(TRACE_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Reflectance = 0,
	}):Play()
	table.insert(traces, mark)
	if #traces > MAX_TRACES then
		(table.remove(traces, 1) :: BasePart):Destroy()
	end
	task.delay(TRACE_SECONDS, function()
		local index = table.find(traces, mark)
		if index then
			table.remove(traces, index)
			mark:Destroy()
		end
	end)
end

local function buildBar(): ()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MopProgress"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 11
	bar = Style.frame(gui, Style.Ink, 14)
	bar.AnchorPoint = Vector2.new(0.5, 1)
	-- Above the tutorial panel at the bottom and below the balance on low screens.
	bar.Position = UDim2.fromScale(0.5, 0.7)
	bar.Size = UDim2.fromOffset(300, 96)
	bar.Visible = false
	Style.outline(bar, Style.Edge, 3)
	caption = Style.label(bar, Texts.mopProgress, 16, Style.Text, Style.Display)
	caption.Position = UDim2.fromOffset(0, 4)
	caption.Size = UDim2.new(1, 0, 0, 20)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	local track = Style.frame(bar, Style.Track, 8)
	track.Position = UDim2.fromOffset(12, 28)
	track.Size = UDim2.new(1, -24, 0, 14)
	fill = Style.frame(track, Style.Signal, 8)
	fill.Size = UDim2.fromScale(0, 1)
	streakLine = Style.label(bar, "", 14, Style.Amber, Style.Bold)
	streakLine.Position = UDim2.fromOffset(8, 48)
	streakLine.Size = UDim2.new(1, -16, 0, 18)
	streakLine.TextXAlignment = Enum.TextXAlignment.Center
	hintLine = Style.label(bar, "", 14, Style.Muted, Style.Body)
	hintLine.Position = UDim2.fromOffset(8, 70)
	hintLine.Size = UDim2.new(1, -16, 0, 18)
	hintLine.TextXAlignment = Enum.TextXAlignment.Center
	-- The same shrinking on low screens as the HUD layer.
	local scale = Instance.new("UIScale")
	local camera = Workspace.CurrentCamera
	if camera then
		scale.Scale = math.clamp(camera.ViewportSize.Y / 760, 0.68, 1)
	end
	scale.Parent = bar
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- A guide beam from the character to the next spot, hidden while scrubbing.
local function buildBeam(): ()
	local anchor = Instance.new("Part")
	anchor.Name = "Луч к пятну"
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
	if not current or not current.Spot or scrubbing or not root then
		beam.Enabled = false
		return
	end
	if not beamStart or beamStart.Parent ~= root then
		local attachment = Instance.new("Attachment")
		attachment.Name = "MopBeam"
		attachment.Position = Vector3.new(0, -2, 0)
		attachment.Parent = root
		beamStart = attachment
		beam.Attachment0 = attachment
	end
	beamEnd.WorldPosition = current.Spot + Vector3.yAxis * 0.4
	beam.Enabled = true
end

local function updatePanel(): ()
	local current = shift
	bar.Visible = current ~= nil
	if not current then
		return
	end
	local remaining = if current.Deadline then current.Deadline - Workspace:GetServerTimeNow() else nil
	caption.Text = if remaining and remaining > 0
		then Format(Texts.mopProgressRush, { time = math.ceil(remaining) })
		else Texts.mopProgress
	caption.TextColor3 = if remaining and remaining > 0 then Style.Warning else Style.Text
	local streak = Format(Texts.mopStreak, { count = current.Count, reward = current.Reward })
	local bonus = if current.NextIn then Format(Texts.mopNextBonus, { left = current.NextIn }) else Texts.mopMaxBonus
	streakLine.Text = `{streak} · {bonus}`
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local far = false
	if root and root:IsA("BasePart") then
		far = (root.Position - current.Station).Magnitude > current.Warn
	end
	if far then
		hintLine.Text, hintLine.TextColor3 = Texts.mopFarHint, Style.Warning
	elseif current.Dirty then
		hintLine.Text, hintLine.TextColor3 = Texts.mopDirtyHint, Style.Amber
	elseif not scrubbing then
		hintLine.Text, hintLine.TextColor3 = Texts.mopSpotHint, Style.Muted
	else
		hintLine.Text = ""
	end
end

local function progress(share: number?): ()
	scrubbing = share ~= nil
	if not share then
		fill.Size = UDim2.fromScale(0, 1)
		return
	end
	Style.tween(fill, { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) }, 0.1)
end

-- Water drops bursting from a cleaned piece of mud or the bucket.
local function splash(at: Vector3, count: number): ()
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Position = at + Vector3.yAxis * 0.3
	local drops = Instance.new("ParticleEmitter")
	drops.Color = ColorSequence.new(WATER)
	drops.LightEmission = 0.4
	drops.Size = NumberSequence.new(0.28, 0)
	drops.Transparency = NumberSequence.new(0.1, 0.8)
	drops.Lifetime = NumberRange.new(0.35, 0.7)
	drops.Speed = NumberRange.new(5, 10)
	drops.SpreadAngle = Vector2.new(70, 70)
	drops.Acceleration = Vector3.new(0, -35, 0)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 0
	drops.Parent = holder
	holder.Parent = Workspace
	drops:Emit(count)
	Debris:AddItem(holder, 1.5)
end

-- "+N" floating up from a finished spot.
local function coinPop(at: Vector3, amount: number): ()
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Position = at + Vector3.yAxis * 1.5
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(140, 40)
	billboard.LightInfluence = 0
	billboard.AlwaysOnTop = true
	billboard.Parent = holder
	local label = Style.label(billboard, `+{amount}`, 30, Style.Amber, Style.Display)
	label.Size = UDim2.fromScale(1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	Style.textStroke(label, 2)
	holder.Parent = Workspace
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(holder, info, { Position = holder.Position + Vector3.yAxis * 3 }):Play()
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
	Debris:AddItem(holder, 1.3)
end

function MopController:Start(): ()
	buildBar()
	buildBeam()
	Remotes.event(Remotes.Events.Interface).OnClientEvent:Connect(function(mode, value, ...)
		if mode == "mop" then
			progress(value)
		elseif mode == "mopState" then
			shift = value
			if not value then
				scrubbing = false
				fill.Size = UDim2.fromScale(0, 1)
			end
		elseif mode == "mopFx" then
			local at, amount = ...
			if typeof(at) ~= "Vector3" then
				return
			end
			if value == "coin" then
				coinPop(at, amount or 0)
				splash(at, 18)
			elseif value == "rinse" then
				splash(at, 24)
			else
				splash(at, 10)
			end
		end
	end)

	-- The stand offers to put the mop back while this player holds it.
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name == "MopStation" then
			local character = Players.LocalPlayer.Character
			local holding = character and character:GetAttribute("Mopping")
			if prompt:GetAttribute("LobbyBroom") == true then
				prompt.ActionText = if holding then MaintenanceTexts.putBroom else MaintenanceTexts.takeBroom
			else
				prompt.ActionText = if holding then Notices.mopPut else Notices.mopTake
			end
		end
	end)

	-- After the animations of the frame, so that the arms keep the mop pose while walking.
	RunService.PreSimulation:Connect(function()
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character and character:GetAttribute("Mopping") then
				pose(character)
				trace(character)
			end
		end
		for character in lastTrace do
			if not character.Parent or not character:GetAttribute("Mopping") then
				lastTrace[character] = nil
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		updatePanel()
		updateBeam()
		local now = os.clock()
		for _, marker in CollectionService:GetTagged("MopMarker") do
			local gem = marker:FindFirstChild("Ромб")
			if gem and gem:IsA("BasePart") then
				local base = gem:GetAttribute("Base")
				if typeof(base) ~= "CFrame" then
					base = gem.CFrame
					gem:SetAttribute("Base", base)
				end
				local lift = Vector3.yAxis * math.sin(now * 3) * 0.35
				gem.CFrame = CFrame.Angles(0, now * 1.8, 0) * (base :: CFrame).Rotation
					+ (base :: CFrame).Position
					+ lift
			end
		end
	end)
end

return MopController
