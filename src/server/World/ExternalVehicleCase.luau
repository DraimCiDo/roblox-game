--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local LocalScenePreview = require(ReplicatedStorage.Shared.Config.LocalScenePreview)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.World)
local UITexts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local ItemModels = require(ReplicatedStorage.Shared.Models.ItemModels)
local Types = require(ReplicatedStorage.Shared.Types)
local Rules = require(script.Parent.Parent.Config.Rules)
local ExternalScene = require(script.Parent.ExternalScene)
local Props = require(script.Parent.Props)

export type CircularSupport = { Name: string, Center: Vector3, Size: Vector3 }
export type Layout = {
	CasePath: { string },
	PlatformPath: { string },
	PlatformClass: string,
	PlatformFrame: CFrame,
	PlatformSize: Vector3,
	Clearance: Vector3, -- measured unobstructed box above the platform
	SurfaceOffset: Vector3?, -- measured horizontal offset, in platform-local studs
	CircularSupport: CircularSupport?, -- intentional measured pedestal atop the platform
	PromptPosition: Vector3, -- measured clear approach outside the case
}
type Exhibit = {
	Layout: Layout,
	Excluded: { Part },
	Platform: BasePart,
	Support: BasePart,
	SupportFrame: CFrame,
	SupportSize: Vector3,
	PlatformFrame: CFrame,
	PlatformSize: Vector3,
	Floor: CFrame,
	Folder: Folder,
	Anchor: Part,
	Prompt: ProximityPrompt,
	ItemId: string?,
	Preview: Model?,
}

local KEY = "8"
local NAME = "VehicleCase"
local TOLERANCE = 0.08
local FLOOR_GAP = 0.035
local FIT_PADDING = 0.9
local exhibits: { [Model]: Exhibit } = setmetatable({}, { __mode = "k" }) :: any
local Vehicle = {
	Key = KEY,
}

local function localScene(): boolean
	local cloud = Workspace:GetAttribute("UseCloudDataInStudio")
	return LocalScenePreview.Enabled
		and RunService:IsStudio()
		and RunService:IsServer()
		and game.PlaceId == 0
		and (cloud == nil or cloud == false)
end

local function finite(n: number): boolean
	return n == n and math.abs(n) < math.huge
end

local function dimensions(v: Vector3, lower: number, upper: number): boolean
	return finite(v.X)
		and finite(v.Y)
		and finite(v.Z)
		and math.min(v.X, v.Y, v.Z) >= lower
		and math.max(v.X, v.Y, v.Z) <= upper
end

local function unique(root: Instance, path: { string }): Instance?
	if #path == 0 or #path > 8 then
		return nil
	end
	for _, name in path do
		if name == "" or #name > 128 then
			return nil
		end
		local match: Instance? = nil
		for _, child in root:GetChildren() do
			if child.Name == name then
				if match then
					return nil
				end
				match = child
			end
		end
		if not match then
			return nil
		end
		root = match
	end
	return root
end

local function pedestal(case: Instance, proof: CircularSupport): Part?
	local match: Part? = nil
	for _, child in case:GetChildren() do
		if
			child.Name == proof.Name
			and child:IsA("Part")
			and child.Shape == Enum.PartType.Cylinder
			and (child.Position - proof.Center).Magnitude <= TOLERANCE
			and (child.Size - proof.Size).Magnitude <= TOLERANCE
			and child.CFrame.RightVector.Y >= 0.9995
		then
			if match or not child.Anchored or not child.CanCollide or not child.CanQuery then
				return nil
			end
			match = child
		end
	end
	return match
end

function Vehicle.resolve(root: Instance, layout: Layout?, excluded: { Part }?): (BasePart?, string?, BasePart?)
	if not layout then
		return nil, "no verified vehicle case"
	end
	if not dimensions(layout.Clearance, 0.25, 16) or not dimensions(layout.PlatformSize, 0.02, 32) then
		return nil, "invalid measured case dimensions"
	end
	local case = unique(root, layout.CasePath)
	if not case or not (case:IsA("Model") or case:IsA("Folder")) then
		return nil, "missing or ambiguous vehicle case root"
	end
	local platform = unique(case, layout.PlatformPath)
	if
		not platform
		or not platform:IsA("BasePart")
		or platform.ClassName ~= layout.PlatformClass
		or not platform.Anchored
		or not platform.CanQuery
	then
		return nil, "missing or invalid measured vehicle support"
	end
	if excluded and table.find(excluded, platform) then
		return nil, "ordinary displays cannot become the vehicle case"
	end
	local frame, actualSize, expectedFrame = platform.CFrame, platform.Size, layout.PlatformFrame
	local offset = layout.SurfaceOffset or Vector3.zero
	if
		not (
			finite(offset.Magnitude)
			and math.abs(offset.Y) <= 0.001
			and math.abs(offset.X) + layout.Clearance.X / 2 <= actualSize.X / 2
			and math.abs(offset.Z) + layout.Clearance.Z / 2 <= actualSize.Z / 2
		)
	then
		return nil, "vehicle display volume is outside the measured platform"
	end
	if
		not (
			(frame.Position - expectedFrame.Position).Magnitude <= TOLERANCE
			and (actualSize - layout.PlatformSize).Magnitude <= TOLERANCE
			and frame.UpVector.Y >= 0.9995
			and frame.LookVector:Dot(expectedFrame.LookVector) >= 0.9995
			and frame.RightVector:Dot(expectedFrame.RightVector) >= 0.9995
		)
	then
		return nil, "the current vehicle support differs from the measured case"
	end
	local prompt = frame:PointToObjectSpace(layout.PromptPosition)
	if
		not (
			finite(prompt.Magnitude)
			and prompt.Magnitude <= 15
			and prompt.Y >= actualSize.Y / 2 - 3
			and prompt.Y <= actualSize.Y / 2 + 5
			and (math.abs(prompt.X) >= actualSize.X / 2 + 0.5 or math.abs(prompt.Z) >= actualSize.Z / 2 + 0.5)
		)
	then
		return nil, "vehicle prompt must be at the measured outside approach"
	end
	local proof = layout.CircularSupport
	if not proof then
		return platform, nil, platform
	end
	local support = pedestal(case, proof)
	if not support then
		return nil, "missing or ambiguous measured vehicle pedestal"
	end
	local localCenter = frame:PointToObjectSpace(support.Position)
	local width, depth = layout.Clearance.X, layout.Clearance.Z
	local rim = math.min(support.Size.Y, support.Size.Z) / 2
	local cornerRadius = math.sqrt((width / 2) ^ 2 + (depth / 2) ^ 2)
	if
		not (
			offset.Magnitude <= 0.001
			and localCenter.Y > actualSize.Y / 2
			and math.abs(localCenter.X) + rim <= actualSize.X / 2
			and math.abs(localCenter.Z) + rim <= actualSize.Z / 2
			and cornerRadius <= rim - 0.1
		)
	then
		return nil, "the vehicle footprint is not fully supported by the measured pedestal"
	end
	return platform, nil, support
end

function Vehicle.fitScale(raw: Vector3, clearance: Vector3): number?
	if not dimensions(raw, 0.001, 100) or not dimensions(clearance, 0.25, 16) then
		return nil
	end
	return math.min(
		1,
		clearance.X * FIT_PADDING / raw.X,
		clearance.Y * FIT_PADDING / raw.Y,
		clearance.Z * FIT_PADDING / raw.Z
	)
end

local function interiorFree(platform: BasePart, floor: CFrame, size: Vector3): boolean
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { platform }
	overlap.MaxParts = 1
	return #Workspace:GetPartBoundsInBox(floor * CFrame.new(0, size.Y / 2, 0), size, overlap) == 0
end

local function footprintSupported(support: BasePart, floor: CFrame, size: Vector3): boolean
	local rays = RaycastParams.new()
	rays.RespectCanCollide = true
	for _, x in { -size.X / 2, 0, size.X / 2 } do
		for _, z in { -size.Z / 2, 0, size.Z / 2 } do
			local origin = floor:PointToWorldSpace(Vector3.new(x, 0.25, z))
			local hit = Workspace:Raycast(origin, Vector3.new(0, -0.5, 0), rays)
			if
				not hit
				or hit.Instance ~= support
				or hit.Normal.Y < 0.98
				or math.abs(hit.Position.Y - (floor.Position.Y - FLOOR_GAP)) > TOLERANCE
			then
				return false
			end
		end
	end
	return true
end

local function visible(runtimeModel: Model, exhibit: Exhibit): boolean
	if
		not localScene()
		or not runtimeModel:IsDescendantOf(Workspace)
		or exhibit.Folder.Parent ~= runtimeModel
		or exhibit.Anchor.Parent ~= exhibit.Folder
	then
		return false
	end
	local platform, _, support = Vehicle.resolve(Workspace, exhibit.Layout, exhibit.Excluded)
	return platform == exhibit.Platform
		and support == exhibit.Support
		and exhibit.Support.CFrame == exhibit.SupportFrame
		and exhibit.Support.Size == exhibit.SupportSize
		and exhibit.Platform.CFrame == exhibit.PlatformFrame
		and exhibit.Platform.Size == exhibit.PlatformSize
		and interiorFree(exhibit.Support, exhibit.Floor, exhibit.Layout.Clearance)
end

function Vehicle.attach(
	runtimeModel: Model,
	layout: Layout?,
	excluded: { Part },
	use: (Player, string, string?) -> ()
): (boolean, string?)
	if not layout then
		return false, "no verified vehicle case"
	end
	local folder = runtimeModel.Parent
	if
		not localScene()
		or not folder
		or not folder:IsA("Folder")
		or folder.Name ~= ExternalScene.RuntimeName
		or folder.Parent ~= nil
		or runtimeModel.Name ~= "Gameplay"
		or runtimeModel:FindFirstChild(NAME)
		or exhibits[runtimeModel]
		or Catalog.DisplaySizes[tonumber(KEY) or 0] ~= "car"
	then
		return false, "unexpected local vehicle-case runtime"
	end
	local platform, issue, support = Vehicle.resolve(Workspace, layout, excluded)
	if not platform or not support then
		return false, issue
	end
	local offset = layout.SurfaceOffset or Vector3.zero
	local floor = platform.CFrame * CFrame.new(offset.X, platform.Size.Y / 2 + FLOOR_GAP, offset.Z)
	if layout.CircularSupport then
		local p = support.Position
		floor = CFrame.new(p.X, p.Y + support.Size.X / 2 + FLOOR_GAP, p.Z) * platform.CFrame.Rotation
		if not footprintSupported(support, floor, layout.Clearance) then
			return false, "vehicle pedestal support is obstructed or discontinuous"
		end
	end
	if not interiorFree(support, floor, layout.Clearance) then
		return false, "the vehicle display volume is obstructed"
	end
	local owner = Instance.new("Folder")
	owner.Name = NAME
	local anchor = Instance.new("Part")
	anchor.Name = "VehicleCasePrompt"
	anchor.Size = Vector3.one * 0.15
	anchor.Anchored, anchor.Transparency, anchor.CastShadow = true, 1, false
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
	anchor.Position = layout.PromptPosition
	anchor.Parent = owner
	local prompt = Props.prompt(anchor, Texts.open, UITexts.sizeCar, use, "menu", KEY, Rules.Range.Stand)
	exhibits[runtimeModel] = {
		Layout = layout,
		Excluded = excluded,
		Platform = platform,
		Support = support,
		Floor = floor,
		Folder = owner,
		Anchor = anchor,
		Prompt = prompt,
		SupportFrame = support.CFrame,
		SupportSize = support.Size,
		PlatformFrame = platform.CFrame,
		PlatformSize = platform.Size,
	}
	owner.Parent = runtimeModel
	return true, nil
end

function Vehicle.stand(runtimeModel: Model): Part?
	local exhibit = exhibits[runtimeModel]
	return if exhibit and visible(runtimeModel, exhibit) then exhibit.Anchor else nil
end

local function render(exhibit: Exhibit, item: Types.Item): Model?
	local definition = Catalog.Items[item.Kind]
	if not definition or definition.Size ~= "car" then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "DisplayedVehicle"
	ItemModels.build(item.Kind, model, { Full = false })
	model.WorldPivot = CFrame.identity
	if not model:FindFirstChildWhichIsA("BasePart", true) then
		model:Destroy()
		return nil
	end
	local _, raw = model:GetBoundingBox()
	local scale = Vehicle.fitScale(raw, exhibit.Layout.Clearance)
	if not scale then
		model:Destroy()
		return nil
	end
	model:ScaleTo(scale)
	local center, size = model:GetBoundingBox()
	local clearance = exhibit.Layout.Clearance
	if size.X > clearance.X or size.Y > clearance.Y or size.Z > clearance.Z then
		model:Destroy()
		return nil
	end
	model:PivotTo(exhibit.Floor * CFrame.new(-center.X, size.Y / 2 - center.Y, -center.Z))
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			child.Anchored, child.CastShadow = true, false
			child.CanCollide, child.CanTouch, child.CanQuery = false, false, false
		end
	end
	model.Parent = exhibit.Folder
	return model
end

function Vehicle.sync(runtimeModel: Model, item: Types.Item?): ()
	local exhibit = exhibits[runtimeModel]
	if not exhibit then
		return
	end
	local live = visible(runtimeModel, exhibit)
	exhibit.Prompt.Enabled = live
	local wanted = if live then item else nil
	if exhibit.Preview and (not wanted or wanted.Id ~= exhibit.ItemId) then
		exhibit.Preview:Destroy()
		exhibit.Preview, exhibit.ItemId = nil, nil
	end
	if wanted and not exhibit.Preview then
		exhibit.Preview = render(exhibit, wanted)
		exhibit.ItemId = if exhibit.Preview then wanted.Id else nil
	end
end

return Vehicle
