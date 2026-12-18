--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local LocalScenePreview = require(ReplicatedStorage.Shared.Config.LocalScenePreview)
local ItemModels = require(ReplicatedStorage.Shared.Models.ItemModels)
local Types = require(ReplicatedStorage.Shared.Types)
local Rules = require(script.Parent.Parent.Config.Rules)
local ExternalScene = require(script.Parent.ExternalScene)
local Props = require(script.Parent.Props)
local Slots = require(script.Parent.ExternalVitrineSlots)
local WorldTexts = require(ReplicatedStorage.Shared.Config.Texts.World)

export type Layout = {
	RoomPath: { string },
	PadName: string,
	PanelName: string,
	Platforms: { Slots.Geometry },
	Panels: { Slots.Geometry },
	Clearance: Vector3,
	Approaches: { Vector3 },
	Front: Vector3,
}

type GeometrySnapshot = { Frame: CFrame, Size: Vector3, Name: string, CanCollide: boolean }
type Stand = {
	Surface: CFrame,
	Fit: Vector3,
	Prompt: Part,
	Preview: Model?,
	ItemId: string?,
}
type Owner = {
	Room: Instance,
	Layout: Layout,
	Pads: { Part },
	Root: Model,
	Folder: Folder,
	Stands: { Stand },
	Parts: { [BasePart]: GeometrySnapshot },
}

local SUPPORT_GAP = 0.035
local owners: { [Model]: Owner } = setmetatable({}, { __mode = "k" }) :: any
local ExternalVitrines = {}

local function localScene(): boolean
	local cloud = Workspace:GetAttribute("UseCloudDataInStudio")
	return LocalScenePreview.Enabled
		and RunService:IsStudio()
		and RunService:IsServer()
		and game.PlaceId == 0
		and (cloud == nil or cloud == false)
end

local function uniqueRoom(path: { string }): Instance?
	if #path == 0 then
		return nil
	end
	local node: Instance = Workspace
	for _, name in path do
		local found: Instance? = nil
		for _, child in node:GetChildren() do
			if child.Name == name then
				if found then
					return nil
				end
				found = child
			end
		end
		if not found then
			return nil
		end
		node = found
	end
	return if node:IsA("Model") then node else nil
end

local function intact(owner: Owner): boolean
	if not localScene() or owner.Folder.Parent ~= owner.Root or not owner.Root:IsDescendantOf(Workspace) then
		return false
	end
	if uniqueRoom(owner.Layout.RoomPath) ~= owner.Room then
		return false
	end
	for part, snapshot in owner.Parts do
		if
			part.Parent ~= owner.Room
			or part.Name ~= snapshot.Name
			or not part.Anchored
			or not part.CanQuery
			or part.CanCollide ~= snapshot.CanCollide
			or part.CFrame ~= snapshot.Frame
			or part.Size ~= snapshot.Size
		then
			return false
		end
	end
	return true
end

local function floorFrame(pad: Part, front: Vector3): CFrame
	local top = pad.Position + Vector3.yAxis * (pad.Size.Y / 2 + SUPPORT_GAP)
	return CFrame.lookAt(top, top + front)
end

local function geometryOf(part: BasePart): Slots.Geometry
	local p, s = part.Position, part.Size
	return { X = p.X, Y = p.Y, Z = p.Z, W = s.X, H = s.Y, D = s.Z }
end

local function snapshot(part: BasePart): GeometrySnapshot
	return { Frame = part.CFrame, Size = part.Size, Name = part.Name, CanCollide = part.CanCollide }
end

local function makeStand(
	root: Folder,
	pad: Part,
	slot: number,
	layout: Layout,
	use: (Player, string, string?) -> ()
): Stand
	local frame = floorFrame(pad, layout.Front)
	local anchor = Instance.new("Part")
	anchor.Name = `VitrinePrompt{slot}`
	anchor.Size = Vector3.one * 0.15
	anchor.Anchored = true
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Position = layout.Approaches[slot]
	anchor.Parent = root
	local key = tostring(slot)
	Props.prompt(anchor, WorldTexts.open, `{WorldTexts.displayCaseTitle} {slot}`, use, "menu", key, Rules.Range.Stand)
	return { Surface = frame, Fit = layout.Clearance, Prompt = anchor }
end

function ExternalVitrines.attach(
	runtimeModel: Model,
	layout: Layout?,
	use: (Player, string, string?) -> ()
): (boolean, string?)
	if
		not layout
		or #layout.Approaches ~= 6
		or math.abs(layout.Front.Y) > 0.001
		or not (layout.Front.Magnitude > 0.99 and layout.Front.Magnitude < 1.01)
		or not (layout.Clearance.X > 0 and layout.Clearance.Y > 0 and layout.Clearance.Z > 0 and layout.Clearance.Magnitude < 12)
		or layout.PadName == layout.PanelName
	then
		return false, "no verified display layout"
	end
	local runtimeFolder = runtimeModel.Parent
	if
		not localScene()
		or not runtimeFolder
		or not runtimeFolder:IsA("Folder")
		or runtimeFolder.Name ~= ExternalScene.RuntimeName
		or runtimeFolder.Parent ~= nil
		or runtimeModel.Name ~= "Gameplay"
		or runtimeModel:FindFirstChild("Vitrines")
		or owners[runtimeModel]
	then
		return false, "unexpected local runtime owner"
	end
	local room = uniqueRoom(layout.RoomPath)
	if not room then
		return false, "missing or ambiguous display room"
	end
	for index in layout.Platforms do
		if Catalog.DisplaySizes[index] ~= "small" then
			return false, "vitrine slots must correspond to the existing small displays"
		end
	end

	local pads: { Part } = {}
	local found: { Slots.Candidate } = {}
	local snapshots: { [BasePart]: GeometrySnapshot } = {}
	local panes: { Slots.Geometry } = {}
	for _, child in room:GetChildren() do
		if child.Name == layout.PadName then
			if
				not child:IsA("Part")
				or child.Shape ~= Enum.PartType.Block
				or not child.Anchored
				or not child.CanQuery
			then
				return false, "unexpected display platform class or anchoring"
			end
			local g = geometryOf(child)
			table.insert(pads, child)
			table.insert(found, {
				X = g.X,
				Y = g.Y,
				Z = g.Z,
				W = g.W,
				H = g.H,
				D = g.D,
				Upright = math.min(1, child.CFrame.UpVector.Y),
			})
			snapshots[child] = snapshot(child)
		elseif child.Name == layout.PanelName then
			if not child:IsA("Part") or not child.Anchored or not child.CanQuery or not child.CanCollide then
				return false, "unexpected glass pane class or anchoring"
			end
			table.insert(panes, geometryOf(child))
			snapshots[child] = snapshot(child)
		end
	end
	local matched, reason = Slots.match(layout.Platforms, found)
	if not matched then
		return false, reason
	end

	if not Slots.panelsMatch(layout.Panels, panes) then
		return false, "glass panel layout differs from the verified vitrines"
	end

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.MaxParts = 1
	for slot, index in matched do
		local pad = pads[index]
		local distance = (layout.Approaches[slot] - pad.Position).Magnitude
		if not (distance > 0.8 and distance < 10) then
			return false, "invalid display approach"
		end
		overlap.FilterDescendantsInstances = { pad }
		local clearanceFrame = floorFrame(pad, layout.Front) * CFrame.new(0, layout.Clearance.Y / 2, 0)
		if #Workspace:GetPartBoundsInBox(clearanceFrame, layout.Clearance, overlap) > 0 then
			return false, "obstructed measured vitrine volume"
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "Vitrines"
	local stands = {}
	for slot, index in matched do
		stands[slot] = makeStand(folder, pads[index], slot, layout, use)
	end
	owners[runtimeModel] = {
		Room = room,
		Layout = layout,
		Pads = pads,
		Root = runtimeModel,
		Folder = folder,
		Stands = stands,
		Parts = snapshots,
	}
	folder.Parent = runtimeModel
	return true, nil
end

function ExternalVitrines.platforms(runtimeModel: Model): { Part }
	local owner = owners[runtimeModel]
	return if owner then table.clone(owner.Pads) else {}
end

function ExternalVitrines.stand(runtimeModel: Model, key: string?): Part?
	local index, owner = Slots.index(key), owners[runtimeModel]
	if not index or not owner or not intact(owner) then
		return nil
	end
	local stand = owner.Stands[index]
	return if stand and stand.Prompt.Parent == owner.Folder then stand.Prompt else nil
end

local function render(owner: Owner, stand: Stand, item: Types.Item): Model?
	local definition = Catalog.Items[item.Kind]
	if not definition or definition.Size ~= "small" then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "DisplayedItem"
	ItemModels.build(item.Kind, model, { Full = false })
	model.WorldPivot = CFrame.identity
	if not model:FindFirstChildWhichIsA("BasePart", true) then
		model:Destroy()
		return nil
	end
	local _, raw = model:GetBoundingBox()
	local fit = stand.Fit * 0.9
	local scale =
		math.min(1, fit.X / math.max(raw.X, 0.001), fit.Y / math.max(raw.Y, 0.001), fit.Z / math.max(raw.Z, 0.001))
	model:ScaleTo(scale)
	local center, size = model:GetBoundingBox()
	local offset = Vector3.new(-center.X, size.Y / 2 - center.Y, -center.Z)
	model:PivotTo(stand.Surface * CFrame.new(offset))
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			child.Anchored = true
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			child.CastShadow = false
		end
	end
	model.Parent = owner.Folder
	return model
end

function ExternalVitrines.sync(runtimeModel: Model, items: { [string]: Types.Item }): ()
	local owner = owners[runtimeModel]
	if not owner then
		return
	end
	local enabled = intact(owner)
	for index, stand in owner.Stands do
		local item = if enabled then items[tostring(index)] else nil
		if stand.Preview and (not item or stand.ItemId ~= item.Id) then
			stand.Preview:Destroy()
			stand.Preview, stand.ItemId = nil, nil
		end
		if item and not stand.Preview then
			stand.Preview = render(owner, stand, item)
			stand.ItemId = if stand.Preview then item.Id else nil
		end
	end
end

return ExternalVitrines
