--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ExternalAnchors = require(script.Parent.ExternalAnchors)
local ExternalContainerFacing = require(script.Parent.ExternalContainerFacing)
local Profile = require(ReplicatedStorage.Shared.Config.LocalScenePreview)
local Site = require(script.Parent.Parent.Config.LocalPreviewSite)

export type Scene = { Spawn: SpawnLocation, Terminal: Part, Floor: CFrame }

local ExternalScene = {}
ExternalScene.Enabled = Profile.Enabled
ExternalScene.RuntimeName = "CorpaLocalPreviewRuntime"

function ExternalScene.validate(): (Scene?, string?)
	local cloud = Workspace:GetAttribute("UseCloudDataInStudio")
	if
		not Profile.Enabled
		or not RunService:IsStudio()
		or not RunService:IsServer()
		or game.PlaceId ~= 0
		or (cloud ~= nil and cloud ~= false)
	then
		return nil, "only unpublished local Studio places with cloud data disabled are allowed"
	end
	if Workspace:FindFirstChild(ExternalScene.RuntimeName) then
		return nil, "runtime folder name is already in use"
	end
	local layout = Site.Scene
	if not layout then
		return nil, "no local scene layout"
	end
	local anchors, reason = ExternalAnchors.resolve(Workspace, layout)
	if not anchors then
		return nil, reason
	end
	if
		(anchors.Terminal.Position - layout.TerminalCenter).Magnitude > 0.1
		or (anchors.Spawn.Position - layout.SpawnCenter).Magnitude > 0.1
	then
		return nil, "terminal or spawn differs from the verified local map"
	end
	local floor = layout.DeliveryFloor
	local rayParams = RaycastParams.new()
	rayParams.RespectCanCollide = true
	local overlapParams = OverlapParams.new()
	overlapParams.RespectCanCollide = true
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { anchors.Pad }
	local half = 6.8
	for _, offset in
		{
			Vector3.zero,
			Vector3.new(half, 0, half),
			Vector3.new(-half, 0, half),
			Vector3.new(half, 0, -half),
			Vector3.new(-half, 0, -half),
		}
	do
		local contact = Workspace:Raycast(floor + offset + Vector3.new(0, 3, 0), Vector3.new(0, -3.2, 0), rayParams)
		if
			not contact
			or math.abs(contact.Position.Y - floor.Y) > 0.19
			or contact.Normal.Y < 0.98
			or (offset == Vector3.zero and contact.Instance ~= anchors.Pad)
		then
			return nil, "expected clear, level and supported delivery footprint"
		end
	end
	local box = CFrame.new(floor + Vector3.new(0, 1.625, 0))
	if #Workspace:GetPartBoundsInBox(box, Vector3.new(13.6, 3, 13.6), overlapParams) > 0 then
		return nil, "obstruction above the delivery footprint"
	end
	local facing = ExternalContainerFacing.ring(floor, layout.DeliveryHallAxis)
	if not facing then
		return nil, "delivery hall direction is invalid"
	end
	return { Spawn = anchors.Spawn, Terminal = anchors.Terminal, Floor = facing }, nil
end

return ExternalScene
