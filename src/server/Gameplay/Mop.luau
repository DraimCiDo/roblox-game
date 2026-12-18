--!strict
-- Mopping job in the hall, a side income. The player takes a mop at the stand, steps into the hologram
-- marker over a dirty spot and scrubs every piece of mud away with several passes of the mop head.
-- The server decides everything: it watches where the mop head is, checks that the character moves no
-- faster than it can walk, pays for spots and keeps the progress. The client only presses prompts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MopJob = require(ReplicatedStorage.Shared.Config.MopJob)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Data = require(script.Parent.Parent.Services.PlayerDataService)
local Economy = require(script.Parent.Parent.Economy.Economy)
local Rules = require(script.Parent.Parent.Config.Rules)
local Hall = require(script.Parent.Parent.World.Hall)
local Maintenance = require(script.Parent.Parent.World.ExternalMaintenance)
local MaintenanceTexts = require(ReplicatedStorage.Shared.Config.Texts.Maintenance)
local Dirt = require(script.Parent.Parent.Visuals.Dirt)
local MopLooks = require(script.Parent.Parent.Visuals.Mop)
local Audio = require(script.Parent.Parent.Network.Audio)
local MopLogic = require(script.Parent.MopLogic)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local Mop = {}

type Worker = {
	Mop: Model,
	Head: Part,
	Colors: { [BasePart]: Color3 },
	LastHead: Vector3,
	LastRoot: Vector3,
	LastAt: number,
	Spot: Dirt.Spot?,
	Kind: MopJob.SpotKind,
	-- Server time when a rush spot stops paying its bonus.
	Deadline: number?,
	-- Per piece of mud: separate passes of the head and whether the head is over it now.
	Passes: { number },
	Inside: { boolean },
	-- Set when the player has stepped into the marker of the current spot.
	StartedAt: number?,
	Count: number,
	-- Spots cleaned since the last rinse.
	Used: number,
	Strikes: { number },
	Stats: MopLogic.Stats,
}

local TICK = 0.1
local P = Rules.Mop
local DIRTY = Color3.fromRGB(122, 96, 62)
local MARKERS: { [string]: string } = {
	normal = Texts.mopMarker,
	big = Texts.mopMarkerBig,
	stubborn = Texts.mopMarkerStubborn,
	rush = Texts.mopMarkerRush,
}

local workers: { [Player]: Worker } = {}
local station: Part
local bucket: BasePart?
local folder: Folder
local floorY = 0
local site: Maintenance.Site?
local padIndex = 0
local rng = Random.new()
local notify: (Player, string) -> ()
local refresh: (Player) -> ()
local interface: RemoteEvent

local function flat(offset: Vector3): number
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function dirty(worker: Worker): boolean
	return worker.Used >= worker.Stats.DirtyEvery
end

-- Coins for the n-th spot of a shift, taking the saved hourly window into account.
local function rewardFor(data: Types.PlayerData, count: number, kindReward: number): number
	return MopLogic.reward(count, kindReward, Economy.orderPrice(data), MopLogic.hourEarned(data.Mop, os.time()))
end

-- nil hides the progress bar of the client.
local function showProgress(player: Player, share: number?): ()
	interface:FireClient(player, "mop", share)
end

-- Shift panel of the client: streak, next reward, spot kind, rush timer and where to go.
local function publishState(player: Player): ()
	local worker = workers[player]
	local data = Data:Get(player)
	if not worker or not data then
		interface:FireClient(player, "mopState", nil)
		return
	end
	interface:FireClient(player, "mopState", {
		Count = worker.Count,
		Reward = rewardFor(data, worker.Count + 1, worker.Kind.Reward),
		NextIn = MopLogic.nextBonusIn(worker.Count),
		Dirty = dirty(worker),
		Kind = worker.Kind.Key,
		Deadline = worker.Deadline,
		Station = station.Position,
		Bucket = if bucket then bucket.Position else station.Position,
		Spot = if worker.Spot then worker.Spot.Center else nil,
		Warn = P.WarnDistance,
		Max = P.MaxDistance,
	})
end

local function tint(worker: Worker, soiled: boolean): ()
	for part, color in worker.Colors do
		part.Color = if soiled then color:Lerp(DIRTY, 0.75) else color
	end
end

local function floorAt(origin: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	-- The ray starts below the hall ceiling, otherwise it hits the roof.
	local hit = Workspace:Raycast(origin + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else origin.Y
end

local function stop(player: Player, silent: boolean?, reason: string?): ()
	local worker = workers[player]
	if not worker then
		return
	end
	workers[player] = nil
	if worker.Spot then
		worker.Spot.Model:Destroy()
	end
	worker.Mop:Destroy()
	if player.Character then
		player.Character:SetAttribute("Mopping", nil)
	end
	if player.Parent then
		showProgress(player, nil)
		interface:FireClient(player, "mopState", nil)
		if reason then
			notify(player, reason)
		elseif not silent then
			notify(player, Format(Texts.mopStopped, { count = worker.Count }))
		end
	end
end

-- A free place for a spot: level floor without walls or decor. Falls back to a place next to the stand.
local function pickSpotCenter(): Vector3
	if site then
		padIndex = padIndex % #site.Pads + 1
		return site.Pads[padIndex].Position
	end
	local center = station.Position
	for _ = 1, 30 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(P.SpotMinRadius, P.SpotMaxRadius)
		local candidate = center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if Hall.isFree(candidate, floorY, 6) then
			return Vector3.new(candidate.X, floorY, candidate.Z)
		end
	end
	return Vector3.new(center.X, floorY, center.Z + P.SpotMinRadius)
end

local function spawnSpot(player: Player, worker: Worker): ()
	local kind = MopLogic.pickKind(rng:NextNumber(0, 100))
	local caption = Format(MARKERS[kind.Key] or Texts.mopMarker, { name = player.DisplayName })
	local spot = Dirt.spawn(folder, pickSpotCenter(), kind.Chunks, P.MarkerRadius, caption, kind.Tint)
	worker.Spot = spot
	worker.Kind = kind
	worker.Deadline = if kind.Seconds then now() + kind.Seconds else nil
	worker.Passes = table.create(#spot.Chunks, 0)
	worker.Inside = table.create(#spot.Chunks, false)
	worker.StartedAt = nil
	showProgress(player, nil)
	if kind.Seconds then
		Audio.to(player, "notice")
	end
	publishState(player)
end

local function payMilestones(player: Player, data: Types.PlayerData, before: number): ()
	for _, milestone in MopLogic.milestones(before, data.Mop.Spots) do
		data.Coins += milestone.Coins
		notify(player, Format(Texts.mopMilestone, { spots = milestone.Spots, reward = milestone.Coins }))
		local effect = if milestone.Effect then Catalog.dropEffect(milestone.Effect) else nil
		if effect and not data.Effects[effect.Key] then
			data.Effects[effect.Key] = true
			notify(player, Format(Texts.mopEffect, { name = effect.Name }))
		end
		Audio.to(player, "levelup")
	end
end

local function finish(player: Player, worker: Worker): ()
	local spot = worker.Spot
	if not spot then
		return
	end
	local center = spot.Center
	spot.Model:Destroy()
	worker.Spot = nil
	worker.Count += 1
	worker.Used += 1
	local reward = 0
	Data:Update(player, function(data: Types.PlayerData)
		reward = rewardFor(data, worker.Count, worker.Kind.Reward)
		-- Only the balance: the job does not count towards the ranking (Earned).
		data.Coins += reward
		MopLogic.recordEarned(data.Mop, reward, os.time())
		local before = data.Mop.Spots
		data.Mop.Spots += 1
		payMilestones(player, data, before)
	end)
	refresh(player)
	notify(player, Format(Texts.mopReward, { reward = reward, count = worker.Count }))
	interface:FireClient(player, "mopFx", "coin", center, reward)
	Audio.to(player, "coin")
	if worker.Used == worker.Stats.DirtyEvery then
		tint(worker, true)
		notify(player, Texts.mopDirty)
	end
	spawnSpot(player, worker)
end

-- A step faster than walking: not counted; a few of them in a row end the shift.
local function strike(player: Player, worker: Worker, at: number): boolean
	table.insert(worker.Strikes, at)
	while worker.Strikes[1] and worker.Strikes[1] < at - P.StrikeWindow do
		table.remove(worker.Strikes, 1)
	end
	if #worker.Strikes >= P.StrikeLimit then
		stop(player, false, Texts.mopSuspicious)
		return true
	end
	return false
end

local function scrub(player: Player, worker: Worker, root: BasePart): ()
	local clock = os.clock()
	local seconds = clock - worker.LastAt
	local head = worker.Head.Position
	local headMoved = flat(head - worker.LastHead)
	local rootMoved = flat(root.Position - worker.LastRoot)
	worker.LastHead, worker.LastRoot, worker.LastAt = head, root.Position, clock

	local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	local walkSpeed = if humanoid then humanoid.WalkSpeed else 16
	if not MopLogic.plausibleStep(rootMoved, seconds, walkSpeed, P.StepTolerance, P.StepSlack) then
		strike(player, worker, clock)
		return
	end

	local spot = worker.Spot
	if not spot or (site and math.abs(head.Y - spot.Center.Y) > 2) then
		return
	end
	if worker.Deadline and now() > worker.Deadline then
		worker.Deadline = nil
		worker.Kind = MopJob.Spots[1]
		notify(player, Texts.mopRushMissed)
		publishState(player)
	end

	if not worker.StartedAt then
		if flat(root.Position - spot.Center) > P.MarkerRadius then
			return
		end
		worker.StartedAt = clock
		spot.Marker:Destroy()
		showProgress(player, 0)
		return
	end

	-- Turning on the spot sweeps the head as well; faster than MaxHeadSpeed is not counted.
	local moved = math.min(headMoved, P.MaxHeadSpeed * seconds)
	if dirty(worker) then
		moved *= MopJob.DirtyFactor
	end
	local stats = worker.Stats
	local need = worker.Kind.Passes
	local changed = false
	local alive, done = 0, 0
	local ready: { number } = {}
	for index, chunk in spot.Chunks do
		if not chunk.Model.Parent then
			done += 1
			continue
		end
		local over = flat(head - chunk.Position) <= stats.Radius
		local touched = false
		if over and not worker.Inside[index] then
			worker.Passes[index] += 1
			touched = true
		end
		worker.Inside[index] = over
		if over and moved > 0.05 then
			chunk.Progress = math.min(chunk.Progress + moved, stats.Work)
			touched = true
		end
		local share = math.min(chunk.Progress / stats.Work, worker.Passes[index] / need)
		if touched then
			Dirt.fade(chunk, share)
			changed = true
		end
		alive += 1
		if share >= 1 then
			table.insert(ready, index)
		else
			done += share
		end
	end
	-- The last piece stays until the minimum time has passed.
	local early = clock - (worker.StartedAt :: number) < P.MinCleanTime
	if early and #ready > 0 and #ready == alive then
		table.remove(ready)
	end
	for _, index in ready do
		local chunk = spot.Chunks[index]
		chunk.Model:Destroy()
		interface:FireClient(player, "mopFx", "chunk", chunk.Position)
		Audio.to(player, "pickup", 1.25 + rng:NextNumber(0, 0.2))
		done += 1
	end
	local left = alive - #ready
	if left == 0 and not early then
		finish(player, worker)
	elseif changed then
		showProgress(player, done / #spot.Chunks)
	end
end

local function rinse(player: Player, worker: Worker, root: BasePart): ()
	if
		not dirty(worker)
		or not bucket
		or flat(root.Position - bucket.Position) > P.RinseRadius
		or (site and not Maintenance.near(player, site.Bucket, P.RinseRadius))
	then
		return
	end
	worker.Used = 0
	tint(worker, false)
	Audio.at(bucket, "hiss", 1.7)
	interface:FireClient(player, "mopFx", "rinse", bucket.Position)
	notify(player, Texts.mopRinsed)
	publishState(player)
end

local function statsFor(data: Types.PlayerData): MopLogic.Stats
	return MopLogic.stats(P.ScrubRadius, P.ChunkWork, data.Mop.Upgrades)
end

local function toggle(player: Player): ()
	if site and not Maintenance.near(player, station, 9) then
		return
	end
	if workers[player] then
		stop(player)
		return
	end
	local character = player.Character
	local data = Data:Get(player)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not data or not root or not root:IsA("BasePart") then
		return
	end
	if character:GetAttribute("Repairing") then
		notify(player, Texts.mopBusyWrench)
		return
	end
	local mop, head = MopLooks.equip(character, site ~= nil)
	if not mop or not head then
		return
	end
	local colors: { [BasePart]: Color3 } = {}
	for _, piece in mop:GetChildren() do
		if piece:IsA("BasePart") and (piece == head or piece.Name == "Ворс") then
			colors[piece] = piece.Color
		end
	end
	character:SetAttribute("Mopping", true)
	local worker: Worker = {
		Mop = mop,
		Head = head,
		Colors = colors,
		LastHead = head.Position,
		LastRoot = root.Position,
		LastAt = os.clock(),
		Spot = nil,
		Kind = MopJob.Spots[1],
		Deadline = nil,
		Passes = {},
		Inside = {},
		StartedAt = nil,
		Count = 0,
		Used = 0,
		Strikes = {},
		Stats = statsFor(data),
	}
	workers[player] = worker
	local first = rewardFor(data, 1, 1)
	notify(player, Format(Texts.mopStarted, { reward = first }))
	spawnSpot(player, worker)
end

-- Buys the next level of a mop upgrade at the stand; called inside Data:Update by SimulatorService.
function Mop.upgrade(player: Player, data: Types.PlayerData, key: string?): boolean
	local upgrade = if key then MopLogic.upgrade(key) else nil
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not upgrade or not station or not root or not root:IsA("BasePart") then
		return false
	end
	if
		(root.Position - station.Position).Magnitude > P.ShopRange
		or (site and not Maintenance.near(player, station, P.ShopRange))
	then
		notify(player, Texts.mopTooFar)
		return false
	end
	local level = data.Mop.Upgrades[upgrade.Key] or 0
	local cost = MopLogic.upgradeCost(upgrade.Key, level)
	if not cost then
		notify(player, Texts.mopUpgradeMax)
		return false
	end
	if data.Coins < cost then
		notify(player, Texts.mopNotEnough)
		Audio.to(player, "error")
		return false
	end
	data.Coins -= cost
	data.Mop.Upgrades[upgrade.Key] = level + 1
	notify(player, Format(Texts.mopUpgradeBought, { name = upgrade.Name, level = level + 1 }))
	Audio.to(player, "perk")
	local worker = workers[player]
	if worker then
		worker.Stats = statsFor(data)
		tint(worker, dirty(worker))
		task.defer(publishState, player)
	end
	return true
end

-- center: middle of the work area; notice and update are callbacks of the main service.
function Mop.Start(
	center: Vector3,
	notice: (Player, string) -> (),
	update: (Player) -> (),
	external: Maintenance.Site?
): number
	site = external
	notify = notice
	refresh = update
	interface = Remotes.event(Remotes.Events.Interface)
	floorY = if external then external.Pads[1].Position.Y else floorAt(center)
	folder = Instance.new("Folder")
	folder.Name = "Мытьё полов"
	folder.Parent = if external then external.Root else Workspace
	if external then
		station, bucket = external.Broom, external.Bucket
	else
		station = MopLooks.station(folder, CFrame.new(center.X, floorY, center.Z))
		local pail = folder:FindFirstChild("Ведро")
		bucket = if pail and pail:IsA("BasePart") then pail else nil
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MopStation"
	prompt.ObjectText = Texts.mopStationObject
	prompt.ActionText = if external then MaintenanceTexts.takeBroom else Texts.mopTake
	if external then
		prompt:SetAttribute("LobbyBroom", true)
	end
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = external ~= nil
	prompt.Parent = station
	prompt.Triggered:Connect(toggle)

	local shop = Instance.new("ProximityPrompt")
	shop.Name = "MopUpgrades"
	shop.ObjectText = Texts.mopStationObject
	shop.ActionText = Texts.mopUpgrades
	shop.KeyboardKeyCode = Enum.KeyCode.F
	shop.GamepadKeyCode = Enum.KeyCode.ButtonY
	shop.UIOffset = Vector2.new(0, 80)
	shop.MaxActivationDistance = 9
	shop.RequiresLineOfSight = external ~= nil
	shop.Parent = station
	shop.Triggered:Connect(function(player)
		if not site or Maintenance.near(player, station, 9) then
			interface:FireClient(player, "menu", "mop")
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		stop(player, true)
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(delta)
		elapsed += delta
		if elapsed < TICK then
			return
		end
		elapsed = 0
		for player, worker in workers do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local gone = worker.Mop.Parent ~= player.Character or not root or not root:IsA("BasePart")
			if gone or ((root :: BasePart).Position - station.Position).Magnitude > P.MaxDistance then
				stop(player)
			else
				rinse(player, worker, root :: BasePart)
				scrub(player, worker, root :: BasePart)
			end
		end
	end)
	return floorY
end

return Mop
