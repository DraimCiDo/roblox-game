--!strict
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Scene = require(script.Parent.ExternalScene)
local Profile = require(script.Parent.Parent.Config.LocalPreviewMaintenance)
local Art = require(script.Parent.Parent.Visuals.LobbyFixtures)
local Survey = require(script.Parent.LobbySurvey)
local Assignments = require(script.Parent.LobbyAssignments)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Module = {}
export type Site = {
	Root: Folder,
	Tools: Part,
	Broom: Part,
	Bucket: Part,
	Ports: { Art.Port },
	Pads: { CFrame },
	Leases: Assignments.Pool,
}
function Module.attach(): (Site?, string?)
	if not Profile.Layout then
		return nil, nil
	end
	local cloud = Workspace:GetAttribute("UseCloudDataInStudio")
	local runtime = Workspace:FindFirstChild(Scene.RuntimeName)
	if
		not Scene.Enabled
		or not RunService:IsServer()
		or not RunService:IsStudio()
		or game.PlaceId ~= 0
		or (cloud ~= nil and cloud ~= false)
		or not runtime
		or not runtime:IsA("Folder")
		or runtime:FindFirstChild("LobbyMaintenance")
	then
		return nil, "an isolated unpublished runtime is required"
	end
	local ok, reason = Survey.checkWorld(Workspace, Profile.Layout)
	if not ok then
		return nil, reason
	end
	local layout = Profile.Layout
	local root = Instance.new("Folder")
	root.Name = "LobbyMaintenance"
	local tools = Art.tools(root, layout.Tools)
	local broom, bucket = Art.cleaning(root, layout.Cleaning)
	local ports = {}
	for i, b in layout.Bays do
		table.insert(ports, Art.pipe(root, b.Foot, b.Width, i))
	end
	local leases = Assignments.new(#ports, function(n, active)
		Art.signal(ports[n], active)
	end)
	root.Parent = runtime
	return {
		Root = root,
		Tools = tools,
		Broom = broom,
		Bucket = bucket,
		Ports = ports,
		Pads = layout.Pads,
		Leases = leases,
	},
		nil
end
function Module.near(player: Player, target: Part, range: number): boolean
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if
		not ch
		or not hum
		or hum.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or not target:IsDescendantOf(Workspace)
	then
		return false
	end
	local v = target.Position - root.Position
	if v.Magnitude > range then
		return false
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { ch }
	ray.RespectCanCollide = true
	return v.Magnitude < 0.01 or Workspace:Raycast(root.Position, v, ray) == nil
end
function Module.bind(site: Site, range: number, use: (Player, number) -> ()): ()
	for i, port in site.Ports do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Enabled = false
		prompt.Name = "PipeLeak"
		prompt.ObjectText = Texts.pipeStationObject
		prompt.ActionText = Texts.pipeFix
		prompt.MaxActivationDistance = range
		prompt.RequiresLineOfSight = true
		prompt.Triggered:Connect(function(player)
			if Module.near(player, port.Anchor, range) then
				use(player, i)
			end
		end)
		prompt.Parent = port.Anchor
	end
end
return Module
