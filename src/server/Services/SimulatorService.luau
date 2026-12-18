--!strict
-- Composition root of the game loop: wires remotes and the world, dispatches player actions to
-- Gameplay modules and ticks every sector.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Rules = require(script.Parent.Parent.Config.Rules)
local Inventory = require(script.Parent.Parent.Gameplay.Inventory)
local Loot = require(script.Parent.Parent.Gameplay.Loot)
local Mop = require(script.Parent.Parent.Gameplay.Mop)
local Pipes = require(script.Parent.Parent.Gameplay.Pipes)
local Opening = require(script.Parent.Parent.Gameplay.Opening)
local Orders = require(script.Parent.Parent.Gameplay.Orders)
local Perks = require(script.Parent.Parent.Gameplay.Perks)
local Plots = require(script.Parent.Parent.Gameplay.Plots)
local Rankings = require(script.Parent.Parent.Gameplay.Rankings)
local Rewards = require(script.Parent.Parent.Gameplay.Rewards)
local Settings = require(script.Parent.Parent.Gameplay.Settings)
local State = require(script.Parent.Parent.Gameplay.State)
local View = require(script.Parent.Parent.Gameplay.View)
local Hall = require(script.Parent.Parent.World.Hall)
local ContainerAssets = require(script.Parent.Parent.Visuals.Containers.Assets)
local ItemAssets = require(script.Parent.Parent.World.ItemAssets)
local World = require(script.Parent.Parent.World.World)
local ExternalScene = require(script.Parent.Parent.World.ExternalScene)
local ExternalStorage = require(script.Parent.Parent.World.ExternalStorage)
local ExternalCollections = require(script.Parent.Parent.World.ExternalCollections)
local StorageProfile = require(script.Parent.Parent.Config.LocalPreviewStorage)
local CollectionsProfile = require(script.Parent.Parent.Config.LocalPreviewCollections)
local Data = require(script.Parent.PlayerDataService)
local MonetizationService = require(script.Parent.MonetizationService)

local REMOTE_ACTIONS: { [string]: boolean } = {
	buy = true,
	open = true,
	perk = true,
	daily = true,
	sell = true,
	collection = true,
	display = true,
	removeDisplay = true,
	quickSell = true,
	quickCollect = true,
	skipTutorial = true,
	setVolume = true,
	effect = true,
	buyEffect = true,
	mopUpgrade = true,
	pipeDone = true,
	pipeCancel = true,
	pipeUpgrade = true,
	shopBuy = true,
}

local Maintenance = require(script.Parent.Parent.World.ExternalMaintenance)
local maintenanceActive = false
local maintenanceActions: { [string]: boolean } =
	{ pipeDone = true, pipeCancel = true, pipeUpgrade = true, mopUpgrade = true }
local SimulatorService = {}

function SimulatorService:Use(player: Player, action: string, argument: string?, physical: boolean, extra: string?): ()
	local session = State.sessions[player]
	if not session or not session.Initialized or not Data:Get(player) or player.Parent ~= Players then
		return
	end
	local now = Workspace:GetServerTimeNow()
	if physical then
		if now - (session.PhysicalAt[action] or -math.huge) < Rules.ActionInterval then
			return
		end
		session.PhysicalAt[action] = now
	else
		if not REMOTE_ACTIONS[action] or now - session.RemoteAt < Rules.ActionInterval then
			return
		end
		session.RemoteAt = now
	end
	local plot = session.Plot
	if
		plot.Mode == "External"
		and action ~= "menu"
		and action ~= "buy"
		and action ~= "open"
		and action ~= "pickup"
		and action ~= "setVolume"
		and action ~= "sell"
		and action ~= "collection"
		and action ~= "display"
		and action ~= "removeDisplay"
		and not (maintenanceActive and not physical and maintenanceActions[action])
	then
		return
	end
	if plot.Mode == "External" and (action == "sell" or (action == "menu" and argument == "inventory")) then
		if
			not ExternalStorage.authorized(
				Workspace,
				StorageProfile.Layout,
				plot.Stations.inventory,
				action,
				argument,
				physical
			)
		then
			return
		end
	end
	if plot.Mode == "External" and (action == "collection" or (action == "menu" and argument == "collections")) then
		if
			not ExternalCollections.authorized(
				Workspace,
				plot.Model,
				CollectionsProfile.Layout,
				plot.Stations.collections,
				action,
				argument,
				physical
			)
		then
			return
		end
	end
	if plot.Mode == "External" and (action == "display" or action == "removeDisplay") then
		if physical or not Plots.standPart(plot, extra) then
			return
		end
	end
	if action == "menu" then
		if not physical or not argument then
			return
		end
		local station = Plots.menuPart(plot, argument)
		local range = if plot.Mode == "External" and Plots.standPart(plot, argument)
			then Rules.Range.Stand
			else Rules.Range.Station
		if station and World.Near(player, station, range) then
			State.interface:FireClient(player, "menu", argument)
		end
		return
	end
	if action == "shopBuy" then
		if not physical then
			MonetizationService.prompt(player, argument)
		end
		return
	end
	if action == "pipeCancel" then
		Pipes.cancel(player)
		return
	end
	local updated, scatter = false, false
	Data:Update(player, function(data: Types.PlayerData)
		local order = data.Orders[1]
		if action == "buy" then
			updated = Orders.buy(player, plot, data)
		elseif action == "open" and order then
			updated, scatter = Opening.open(player, plot, data, order, argument, physical)
			if scatter then
				data.Opened += 1
			end
		elseif action == "perk" and argument then
			updated = Perks.buy(player, data, argument)
		elseif action == "setVolume" then
			updated = Settings.setVolume(data, argument, extra)
		elseif action == "effect" or action == "buyEffect" then
			updated = Settings.effect(player, data, action, argument)
		elseif action == "mopUpgrade" then
			updated = Mop.upgrade(player, data, argument)
		elseif action == "pipeDone" then
			updated = Pipes.submit(player, data, argument)
		elseif action == "pipeUpgrade" then
			updated = Pipes.upgrade(player, data, argument)
		elseif action == "skipTutorial" then
			updated = Settings.skipTutorial(player, data)
		elseif action == "daily" then
			updated = Rewards.claimDaily(player, data, now)
		elseif action == "sell" or action == "collection" or action == "display" or action == "removeDisplay" then
			updated = Inventory.act(player, plot, data, action, argument, extra)
		elseif order and (action == "pickup" or action == "quickSell" or action == "quickCollect") then
			updated = Loot.act(player, plot, data, order, action, argument, physical)
		end
	end)
	if updated then
		if action ~= "daily" and action ~= "setVolume" then
			Rewards.touch(player, now)
		end
		View.sync(player, session, scatter)
	end
end

function SimulatorService:Start(): ()
	State.changed = Remotes.event(Remotes.Events.DataChanged)
	State.interface = Remotes.event(Remotes.Events.Interface)
	local function use(index: number, player: Player, action: string, argument: string?)
		local session = State.sessions[player]
		if session and session.Plot.Rank == index then
			SimulatorService:Use(player, action, argument, true, nil)
		end
	end
	if ExternalScene.Enabled then
		local externalPlots = World.BuildExternal(use)
		if not externalPlots then
			return
		end
		State.plots = externalPlots
	else
		ItemAssets.preload()
		ContainerAssets.preload()
		State.plots = World.Build(use)
	end
	local plots = State.plots
	if ExternalScene.Enabled then
		local Presentation = require(script.Parent.Parent.World.ExternalTerminalPresentation)
		for _, plot in plots do
			if plot.Mode == "External" then
				Presentation.decorate(plot.Model, plot.Rank, plot.Stations)
			end
		end
	end
	if not ExternalScene.Enabled and #plots > 0 then
		local sum = Vector3.zero
		for _, plot in plots do
			sum += plot.Spawn.Position
		end
		local center = sum / #plots
		-- В центре зала стоит ядро CORPA, поэтому стойка со шваброй — у дорожки к сектору 02.
		local floorY = Mop.Start(center + Rules.Mop.StationOffset, State.tell, View.publish)
		Pipes.Start(center, floorY, State.tell)
		Hall.Decorate(center, floorY)
		Hall.Gate(floorY)
	end
	if ExternalScene.Enabled and #plots > 0 then
		local site, err = Maintenance.attach()
		if site then
			local floor = Mop.Start(site.Broom.Position, State.tell, View.publish, site)
			Pipes.Start(site.Tools.Position, floor, State.tell, site)
			maintenanceActive = true
		elseif err then
			warn("[ExternalMaintenance] " .. err)
		end
	end
	Remotes.func(Remotes.Functions.GetData).OnServerInvoke = function(player: Player): Types.View?
		local now = os.clock()
		if now - (State.lastProfileQuery[player] or -math.huge) < 0.5 then
			return nil
		end
		State.lastProfileQuery[player] = now
		return View.get(player)
	end
	Remotes.event(Remotes.Events.Action).OnServerEvent
		:Connect(function(player: Player, action: unknown, argument: unknown, extra: unknown)
			if typeof(action) ~= "string" or #action > 16 then
				return
			end
			if argument ~= nil and (typeof(argument) ~= "string" or #argument > 40) then
				return
			end
			if extra ~= nil and (typeof(extra) ~= "string" or #extra > 4) then
				return
			end
			SimulatorService:Use(player, action, argument :: string?, false, extra :: string?)
		end)
	local function occupy(player: Player): ()
		Plots.occupy(player, function(actingPlayer, action, argument)
			SimulatorService:Use(actingPlayer, action, argument, true, nil)
		end)
	end
	Players.PlayerAdded:Connect(occupy)
	Players.PlayerRemoving:Connect(Plots.release)
	for _, player in Players:GetPlayers() do
		task.spawn(occupy, player)
	end
	if not ExternalScene.Enabled then
		Rankings.start()
	end
	while true do
		local now = Workspace:GetServerTimeNow()
		for player, session in State.sessions do
			if not ExternalScene.Enabled then
				World.RecoverFromShaft(player, plots)
			end
			Orders.tick(player, session, now)
			if not ExternalScene.Enabled then
				Rewards.payGallery(player, session, now)
				Rewards.trackPlaytime(player, session, now)
			end
		end
		task.wait(Rules.TickInterval)
	end
end

return SimulatorService
