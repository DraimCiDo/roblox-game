--!strict
local ExternalCollections = {}

export type Layout = { Path: { string }, Center: Vector3, Size: Vector3, FloorPoint: Vector3 }
local SAME_TOLERANCE = 0.1
local EDGE_BUFFER = 1.25
local PROMPT_HEIGHT = 1.6
local PROMPT_NAME = "CollectionsPrompt"

local function uniqueChild(parent: Instance, name: string): (Instance?, string?)
	local match: Instance? = nil
	for _, child in parent:GetChildren() do
		if child.Name == name then
			if match then
				return nil, `duplicate direct child: {name}`
			end
			match = child
		end
	end
	return match, if match then nil else `missing direct child: {name}`
end

function ExternalCollections.resolve(root: Instance, layout: Layout?): (Part?, string?)
	if not layout or #layout.Path < 1 then
		return nil, "no verified collections prompt location"
	end
	local node = root
	for _, name in layout.Path do
		local child, issue = uniqueChild(node, name)
		if not child then
			return nil, issue
		end
		node = child
	end
	local floorPoint, strip = layout.FloorPoint, node
	if not strip or not strip:IsA("Part") or not strip.Anchored or not strip.CanCollide then
		return nil, "collections strip must be an anchored, collidable Part"
	end
	if
		(strip.Position - layout.Center).Magnitude > SAME_TOLERANCE
		or (strip.Size - layout.Size).Magnitude > SAME_TOLERANCE
		or strip.CFrame.UpVector.Y < 0.999
	then
		return nil, "collections strip geometry differs from the verified map"
	end
	local inside = strip.CFrame:PointToObjectSpace(floorPoint)
	if
		math.abs(inside.Y - strip.Size.Y / 2) > SAME_TOLERANCE
		or math.abs(inside.X) > strip.Size.X / 2 - EDGE_BUFFER
		or math.abs(inside.Z) > strip.Size.Z / 2 - EDGE_BUFFER
	then
		return nil, "collections prompt is outside the verified strip surface"
	end
	return strip, nil
end

function ExternalCollections.promptPosition(floorPoint: Vector3): Vector3
	return floorPoint + Vector3.new(0, PROMPT_HEIGHT, 0)
end

function ExternalCollections.attach(root: Workspace, runtime: Model, layout: Layout?): (Part?, string?)
	if not layout then
		return nil, "no verified collections prompt location"
	end
	local floorPoint = layout.FloorPoint
	local strip, issue = ExternalCollections.resolve(root, layout)
	if not strip then
		return nil, issue
	end
	local rayParams = RaycastParams.new()
	rayParams.RespectCanCollide = true
	for _, x in { -1.05, 0, 1.05 } do
		for _, z in { -1.05, 0, 1.05 } do
			local sample = floorPoint + Vector3.new(x, 0, z)
			local contact = root:Raycast(sample + Vector3.new(0, 4.3, 0), Vector3.new(0, -4.55, 0), rayParams)
			if not contact or contact.Instance ~= strip or (contact.Position - sample).Magnitude > SAME_TOLERANCE then
				return nil, "collections floor could not be verified"
			end
		end
	end
	local position = ExternalCollections.promptPosition(floorPoint)
	local overlapParams = OverlapParams.new()
	overlapParams.RespectCanCollide = true
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { strip, runtime }
	if
		#root:GetPartBoundsInBox(
			CFrame.new(floorPoint + Vector3.new(0, 2.2, 0)),
			Vector3.new(2.4, 4.2, 2.4),
			overlapParams
		) > 0
	then
		return nil, "collections prompt footprint is blocked"
	end
	local marker = Instance.new("Part")
	marker.Name = PROMPT_NAME
	marker.Size = Vector3.new(0.8, 0.8, 0.8)
	marker.CFrame = CFrame.lookAt(position, position + Vector3.xAxis)
	marker.Anchored = true
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	marker.Parent = runtime
	return marker, nil
end

function ExternalCollections.authorized(
	root: Instance,
	runtime: Model,
	layout: Layout?,
	boundMarker: Part?,
	action: string,
	key: string?,
	physical: boolean
): boolean
	if not ((action == "menu" and key == "collections" and physical) or (action == "collection" and not physical)) then
		return false
	end
	if not layout or not boundMarker or boundMarker.Parent ~= runtime or boundMarker.Name ~= PROMPT_NAME then
		return false
	end
	return (boundMarker.Position - ExternalCollections.promptPosition(layout.FloorPoint)).Magnitude <= SAME_TOLERANCE
		and ExternalCollections.resolve(root, layout) ~= nil
end

return ExternalCollections
