--!strict
-- Test admin panel backend. Only Studio sessions and the UserIds in Rules.Admins are served;
-- everyone else is ignored without a reply.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local SceneProfile = require(ReplicatedStorage.Shared.Config.LocalScenePreview)
local AdminProfile = require(ReplicatedStorage.Shared.Config.LocalPreviewAdmin)
local LocalAdminPolicy = require(ReplicatedStorage.Shared.Util.LocalAdminPolicy)
local AdminLogic = require(script.Parent.Parent.Gameplay.AdminLogic)
local State = require(script.Parent.Parent.Gameplay.State)
local View = require(script.Parent.Parent.Gameplay.View)
local Rules = require(script.Parent.Parent.Config.Rules)
local Data = require(script.Parent.PlayerDataService)

local COMMAND_INTERVAL = 0.3

local AdminService = {}

local lastCommandAt: { [Player]: number } = {}

local function allowed(player: Player): boolean
	if SceneProfile.Enabled or AdminProfile.Enabled then
		local session = State.sessions[player]
		return LocalAdminPolicy.available(
			SceneProfile.Enabled,
			AdminProfile.Enabled,
			RunService:IsStudio(),
			game.PlaceId,
			Workspace:GetAttribute("UseCloudDataInStudio")
		) and player.Parent == Players and player.UserId > 0 and AdminLogic.isAdmin(
			player.UserId,
			false,
			Rules.Admins
		) and session ~= nil and session.Initialized and session.Plot.Mode == "External" and Data:Get(player) ~= nil
	end
	return AdminLogic.isAdmin(player.UserId, RunService:IsStudio(), Rules.Admins)
end

function AdminService:Start(): ()
	local remote = Remotes.event(Remotes.Events.Admin)
	remote.OnServerEvent:Connect(function(player: Player, command: unknown, argument: unknown)
		if typeof(command) ~= "string" or #command > 16 then
			return
		end
		if argument ~= nil and (typeof(argument) ~= "string" or #argument > 16) then
			return
		end
		if (SceneProfile.Enabled or AdminProfile.Enabled) and not LocalAdminPolicy.approvedCommand(command) then
			return
		end
		if not allowed(player) then
			return
		end
		if command == "hello" then
			remote:FireClient(player, "enabled")
			return
		end
		local now = Workspace:GetServerTimeNow()
		if now - (lastCommandAt[player] or -math.huge) < COMMAND_INTERVAL then
			return
		end
		lastCommandAt[player] = now
		local session = State.sessions[player]
		if not session or not session.Initialized or not Data:Get(player) or player.Parent ~= Players then
			return
		end
		local changed, message = false, ""
		Data:Update(player, function(data: Types.PlayerData)
			changed, message = AdminLogic.apply(data, command, argument :: string?)
		end)
		if changed then
			View.sync(player, session)
		end
		remote:FireClient(player, "result", message)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastCommandAt[player] = nil
	end)
end

return AdminService
