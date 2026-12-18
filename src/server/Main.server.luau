--!strict
-- Точка входа сервера. Логику сюда не добавлять — только в Services/.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Loader = require(ReplicatedStorage.Shared.Loader)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local AdminProfile = require(ReplicatedStorage.Shared.Config.LocalPreviewAdmin)
local LocalAdminPolicy = require(ReplicatedStorage.Shared.Util.LocalAdminPolicy)

local ExternalScene = require(script.Parent.World.ExternalScene)
local Site = require(script.Parent.Config.LocalPreviewSite)

if ExternalScene.Enabled then
	local anchors, issue = ExternalScene.validate()
	if not anchors or ReplicatedStorage:FindFirstChild("Remotes") then
		warn(`[CorpaLocalPreview] {issue or "ReplicatedStorage.Remotes already exists"}`)
		return
	end
	local SectorOneSpawn = require(script.Parent.World.SectorOneSpawn)
	SectorOneSpawn.start(ExternalScene.Enabled, anchors.Spawn, Site.Spawn)
	local allowAdmin = LocalAdminPolicy.available(
		ExternalScene.Enabled,
		AdminProfile.Enabled,
		RunService:IsStudio(),
		game.PlaceId,
		Workspace:GetAttribute("UseCloudDataInStudio")
	)
	Remotes.init(true, allowAdmin)
	Loader.load(
		script.Parent.Services,
		{ PlayerDataService = true, SimulatorService = true, AdminService = allowAdmin }
	)
else
	Remotes.init()
	Loader.load(script.Parent.Services)
end
