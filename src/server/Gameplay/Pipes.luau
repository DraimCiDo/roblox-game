--!strict
-- Pipe repair job in the hall, a side income. The player takes a wrench at the tool stand, walks to a
-- leaking pipe and solves a puzzle on screen: turn the pieces until the water flows from the inlet to
-- the outlet. The client only plays the puzzle; the server makes it from a seed, checks the answer
-- (it must connect the pipes and cannot come sooner than the taps allow), pays and keeps the progress.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PipeJob = require(ReplicatedStorage.Shared.Config.PipeJob)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local PipePuzzle = require(ReplicatedStorage.Shared.Util.PipePuzzle)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Data = require(script.Parent.Parent.Services.PlayerDataService)
local Economy = require(script.Parent.Parent.Economy.Economy)
local Rules = require(script.Parent.Parent.Config.Rules)
local Hall = require(script.Parent.Parent.World.Hall)
local Maintenance = require(script.Parent.Parent.World.ExternalMaintenance)
local MaintenanceTexts = require(ReplicatedStorage.Shared.Config.Texts.Maintenance)
local Looks = require(script.Parent.Parent.Visuals.Pipes)
local Audio = require(script.Parent.Parent.Network.Audio)
local MopLogic = require(script.Parent.MopLogic)
local PipeLogic = require(script.Parent.PipeLogic)

local Pipes = {}

type Worker = {
	Wrench: Model,
	Leak: { Model: Model?, Anchor: Part }?,
	Center: Vector3,
	Kind: PipeJob.LeakKind,
	Puzzle: PipePuzzle.Puzzle,
	-- Server time when the player first opened the puzzle of this leak; nil while it is closed for good.
	OpenedAt: number?,
	Count: number,
	Strikes: { number },
	Stats: PipeLogic.Stats,
}

local TICK = 0.5
local P = Rules.Pipes
local MARKERS: { [string]: string } = {
	normal = Texts.pipeMarker,
	big = Texts.pipeMarkerBig,
	rusty = Texts.pipeMarkerRusty,
	rush = Texts.pipeMarkerRush,
}

local workers: { [Player]: Worker } = {}
local station: Part
local folder: Folder
local floorY = 0
local site: Maintenance.Site?
local rng = Random.new()
local notify: (Player, string) -> ()
local interface: RemoteEvent

local function flat(offset: Vector3): number
	return Vector3.new(offset.X, 0, offset.Z).Magnitude
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Coins for the n-th leak of a shift, taking the saved hourly window (shared with the mopping job) into account.
local function rewardFor(data: Types.PlayerData, count: number, kindReward: number): number
	return PipeLogic.reward(count, kindReward, Economy.orderPrice(data), MopLogic.hourEarned(data.Mop, os.time()))
end

-- The puzzle window of the client; nil closes it.
local function closePuzzle(player: Player, worker: Worker?): ()
	if worker then
		worker.OpenedAt = nil
	end
	interface:FireClient(player, "pipeOpen", nil)
end

-- Shift panel of the client: streak, next reward, where the leak is.
local function publishState(player: Player): ()
	local worker = workers[player]
	local data = Data:Get(player)
	if not worker or not data then
		interface:FireClient(player, "pipeState", nil)
		return
	end
	interface:FireClient(player, "pipeState", {
		Count = worker.Count,
		Reward = rewardFor(data, worker.Count + 1, worker.Kind.Reward),
		NextIn = PipeLogic.nextBonusIn(worker.Count),
		Kind = worker.Kind.Key,
		Station = station.Position,
		Leak = if worker.Leak then worker.Center else nil,
		Warn = P.WarnDistance,
		Max = P.MaxDistance,
	})
end

local function stop(player: Player, silent: boolean?, reason: string?): ()
	local worker = workers[player]
	if not worker then
		return
	end
	workers[player] = nil
	if site then
		site.Leases.drop(player)
	end
	if worker.Leak and worker.Leak.Model then
		worker.Leak.Model:Destroy()
	end
	worker.Wrench:Destroy()
	if player.Character then
		player.Character:SetAttribute("Repairing", nil)
	end
	if player.Parent then
		closePuzzle(player, nil)
		interface:FireClient(player, "pipeState", nil)
		if reason then
			notify(player, reason)
		elseif not silent then
			notify(player, Format(Texts.pipeStopped, { count = worker.Count }))
		end
	end
end

-- A free place for a leak: level floor without walls or decor. Falls back to a place next to the stand.
local function pickCenter(): Vector3
	local origin = station.Position
	for _ = 1, 30 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(P.SpotMinRadius, P.SpotMaxRadius)
		local candidate = origin + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if Hall.isFree(candidate, floorY, 6) then
			return Vector3.new(candidate.X, floorY, candidate.Z)
		end
	end
	return Vector3.new(origin.X, floorY, origin.Z + P.SpotMinRadius)
end

-- What the client needs to build the same puzzle; the first opening starts the clock of the leak.
local function openPuzzle(player: Player, worker: Worker): ()
	local root = rootOf(player)
	if
		not root
		or flat(root.Position - worker.Center) > P.UseRange
		or (site and (not worker.Leak or not Maintenance.near(player, worker.Leak.Anchor, P.UseRange)))
	then
		notify(player, Texts.pipeTooFar)
		return
	end
	local opened = worker.OpenedAt or now()
	worker.OpenedAt = opened
	local limit = worker.Kind.Seconds
	interface:FireClient(player, "pipeOpen", {
		Seed = worker.Puzzle.Seed,
		Size = worker.Puzzle.Size,
		Rusty = worker.Puzzle.RustyPercent,
		Kind = worker.Kind.Key,
		Hints = worker.Stats.Hints,
		Deadline = if limit then opened + limit + worker.Stats.ExtraSeconds else nil,
	})
end

local function spawnLeak(player: Player, worker: Worker, fixed: number): ()
	local kind = PipeLogic.pickKind(rng:NextNumber(0, 100))
	local plan = PipeLogic.plan(kind, fixed, worker.Stats)
	local seed = rng:NextInteger(1, 2000000000)
	local ext = site
	if ext then
		local port = ext.Ports[ext.Leases.take(player)]
		worker.Leak = { Anchor = port.Anchor, Model = nil }
		worker.Center = port.Anchor.Position
	else
		local center = pickCenter()
		local caption = Format(MARKERS[kind.Key] or Texts.pipeMarker, { name = player.DisplayName })
		local leak = Looks.leak(folder, center, kind.Key, caption)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "PipeLeak"
		prompt.ObjectText = Texts.pipeStationObject
		prompt.ActionText = Texts.pipeFix
		prompt.MaxActivationDistance = P.UseRange - 2
		prompt.RequiresLineOfSight = false
		prompt.Parent = leak.Anchor
		prompt.Triggered:Connect(function(who)
			local current = workers[player]
			if who ~= player then
				notify(who, Texts.pipeNotYours)
			elseif current and current.Leak and current.Leak.Model == leak.Model then
				openPuzzle(player, current)
			end
		end)
		worker.Leak = { Anchor = leak.Anchor, Model = leak.Model }
		worker.Center = center
	end
	worker.Kind = kind
	worker.OpenedAt = nil
	worker.Puzzle = PipePuzzle.generate(seed, plan.Size, plan.RustyPercent)
	if kind.Seconds then
		Audio.to(player, "notice")
	end
	publishState(player)
end

local function payMilestones(player: Player, data: Types.PlayerData, before: number): ()
	for _, milestone in PipeLogic.milestones(before, data.Pipes.Fixed) do
		data.Coins += milestone.Coins
		notify(player, Format(Texts.pipeMilestone, { fixed = milestone.Fixed, reward = milestone.Coins }))
		Audio.to(player, "levelup")
	end
end

-- A wrong or too fast answer; a few of them in a row end the shift.
local function strike(player: Player, worker: Worker, at: number): boolean
	table.insert(worker.Strikes, at)
	while worker.Strikes[1] and worker.Strikes[1] < at - P.StrikeWindow do
		table.remove(worker.Strikes, 1)
	end
	if #worker.Strikes >= P.StrikeLimit then
		stop(player, false, Texts.pipeSuspicious)
		return true
	end
	return false
end

-- The answer of the client: rotations of all tiles as digits. Called inside Data:Update.
function Pipes.submit(player: Player, data: Types.PlayerData, answer: string?): boolean
	local worker = workers[player]
	local opened = if worker then worker.OpenedAt else nil
	local leak = if worker then worker.Leak else nil
	local root = rootOf(player)
	if not worker or not opened or not leak or not answer or not root then
		return false
	end
	local puzzle = worker.Puzzle
	local clock = now()
	if
		flat(root.Position - worker.Center) > P.AnswerRange
		or (site and not Maintenance.near(player, leak.Anchor, P.AnswerRange))
	then
		closePuzzle(player, worker)
		notify(player, Texts.pipeTooFar)
		return false
	end
	local rots = PipePuzzle.decode(puzzle, answer)
	if not rots or not PipePuzzle.isSolved(puzzle, rots) then
		interface:FireClient(player, "notice", Texts.pipeWrong, "warning")
		strike(player, worker, clock)
		return false
	end
	local seconds = clock - opened
	local taps = PipePuzzle.taps(puzzle, rots)
	if seconds < PipeLogic.minSeconds(taps, worker.Stats.Hints, P.MinSeconds, P.TapSeconds) then
		closePuzzle(player, worker)
		if not strike(player, worker, clock) then
			interface:FireClient(player, "notice", Texts.pipeWrong, "warning")
		end
		return false
	end

	local kind = worker.Kind
	local multiplier = kind.Reward
	if kind.Seconds and not PipeLogic.inTime(kind, seconds, worker.Stats, P.RushSlack) then
		multiplier = 1
		notify(player, Texts.pipeRushMissed)
	end
	worker.Count += 1
	local reward = rewardFor(data, worker.Count, multiplier)
	-- Only the balance: the job does not count towards the ranking (Earned).
	data.Coins += reward
	MopLogic.recordEarned(data.Mop, reward, os.time())
	local before = data.Pipes.Fixed
	data.Pipes.Fixed += 1
	payMilestones(player, data, before)
	notify(player, Format(Texts.pipeReward, { reward = reward, count = worker.Count }))
	interface:FireClient(player, "pipeResult", reward, worker.Center)
	Audio.to(player, "coin")
	Audio.at(leak.Anchor, "hiss", 1.4)
	if leak.Model then
		leak.Model:Destroy()
	end
	worker.Leak = nil
	worker.OpenedAt = nil
	spawnLeak(player, worker, data.Pipes.Fixed)
	return true
end

-- The player left the puzzle; the leak stays.
function Pipes.cancel(player: Player): ()
	local worker = workers[player]
	if worker and worker.OpenedAt then
		closePuzzle(player, worker)
	end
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
	local root = rootOf(player)
	if not character or not data or not root then
		return
	end
	if character:GetAttribute("Mopping") then
		notify(player, Texts.pipeBusyMop)
		return
	end
	local wrench = Looks.equip(character)
	if not wrench then
		return
	end
	character:SetAttribute("Repairing", true)
	local worker = {
		Wrench = wrench,
		Leak = nil,
		Center = station.Position,
		Kind = PipeJob.Leaks[1],
		Puzzle = PipePuzzle.generate(1, PipeJob.Tiers[1].Size, 0),
		OpenedAt = nil,
		Count = 0,
		Strikes = {},
		Stats = PipeLogic.stats(data.Pipes.Upgrades),
	} :: Worker
	workers[player] = worker
	notify(player, Format(Texts.pipeStarted, { reward = rewardFor(data, 1, 1) }))
	spawnLeak(player, worker, data.Pipes.Fixed)
end

-- Buys the next level of a wrench upgrade at the stand; called inside Data:Update by SimulatorService.
function Pipes.upgrade(player: Player, data: Types.PlayerData, key: string?): boolean
	local upgrade = if key then PipeLogic.upgrade(key) else nil
	local root = rootOf(player)
	if not upgrade or not station or not root then
		return false
	end
	if
		(root.Position - station.Position).Magnitude > P.ShopRange
		or (site and not Maintenance.near(player, station, P.ShopRange))
	then
		notify(player, Texts.pipeTooFarStation)
		return false
	end
	local level = data.Pipes.Upgrades[upgrade.Key] or 0
	local cost = PipeLogic.upgradeCost(upgrade.Key, level)
	if not cost then
		notify(player, Texts.pipeUpgradeMax)
		return false
	end
	if data.Coins < cost then
		notify(player, Texts.pipeNotEnough)
		Audio.to(player, "error")
		return false
	end
	data.Coins -= cost
	data.Pipes.Upgrades[upgrade.Key] = level + 1
	notify(player, Format(Texts.pipeUpgradeBought, { name = upgrade.Name, level = level + 1 }))
	Audio.to(player, "perk")
	local worker = workers[player]
	if worker then
		worker.Stats = PipeLogic.stats(data.Pipes.Upgrades)
		task.defer(publishState, player)
	end
	return true
end

-- hall: middle of the hall; the stand is set aside from it and faces it.
function Pipes.Start(hall: Vector3, floor: number, notice: (Player, string) -> (), external: Maintenance.Site?): ()
	site = external
	notify = notice
	interface = Remotes.event(Remotes.Events.Interface)
	floorY = floor
	folder = Instance.new("Folder")
	folder.Name = "Починка труб"
	folder.Parent = if external then external.Root else Workspace
	if external then
		station = external.Tools
		Maintenance.bind(external, P.UseRange - 2, function(player, index)
			local worker = workers[player]
			if
				worker
				and external.Leases.current(player) == index
				and worker.Leak
				and worker.Leak.Anchor == external.Ports[index].Anchor
			then
				openPuzzle(player, worker)
			else
				notify(player, MaintenanceTexts.wrong)
			end
		end)
	else
		local at = Vector3.new(hall.X + P.StationOffset.X, floor, hall.Z + P.StationOffset.Z)
		-- The board is on the -Z side of the stand, so it looks away from the hall.
		station = Looks.station(folder, CFrame.lookAt(at, at + Vector3.new(at.X - hall.X, 0, at.Z - hall.Z)))
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PipeStation"
	prompt.ObjectText = Texts.pipeStationObject
	prompt.ActionText = Texts.pipeTake
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = external ~= nil
	prompt.Parent = station
	prompt.Triggered:Connect(toggle)

	local shop = Instance.new("ProximityPrompt")
	shop.Name = "PipeUpgrades"
	shop.ObjectText = Texts.pipeStationObject
	shop.ActionText = Texts.pipeUpgrades
	shop.KeyboardKeyCode = Enum.KeyCode.F
	shop.GamepadKeyCode = Enum.KeyCode.ButtonY
	shop.UIOffset = Vector2.new(0, 80)
	shop.MaxActivationDistance = 9
	shop.RequiresLineOfSight = external ~= nil
	shop.Parent = station
	shop.Triggered:Connect(function(player)
		if not site or Maintenance.near(player, station, 9) then
			interface:FireClient(player, "menu", "pipes")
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
			local root = rootOf(player)
			if
				worker.Wrench.Parent ~= player.Character
				or not root
				or (root.Position - station.Position).Magnitude > P.MaxDistance
			then
				stop(player)
			elseif worker.OpenedAt then
				if now() - worker.OpenedAt > P.TaskSeconds or flat(root.Position - worker.Center) > P.AnswerRange then
					closePuzzle(player, worker)
				end
			end
		end
	end)
end

return Pipes
