--!strict
local ExternalStorage = {}
local MAX_POSITION_DRIFT = 0.1
export type Layout = { Path: { string }, Center: Vector3 }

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
	if not match then
		return nil, `missing direct child: {name}`
	end
	return match, nil
end

function ExternalStorage.resolve(root: Instance, layout: Layout?): (Part?, string?)
	if not layout or #layout.Path < 1 then
		return nil, "no approved warehouse location"
	end
	local node = root
	for _, name in layout.Path do
		local child, issue = uniqueChild(node, name)
		if not child then
			return nil, issue
		end
		node = child
	end
	local marker = node
	if not marker or not marker:IsA("Part") or not marker.Anchored then
		return nil, "warehouse marker must be an anchored Part"
	end
	if (marker.Position - layout.Center).Magnitude > MAX_POSITION_DRIFT then
		return nil, "warehouse marker differs from its approved position"
	end
	return marker, nil
end

function ExternalStorage.authorized(
	root: Instance,
	layout: Layout?,
	boundMarker: Part?,
	action: string,
	key: string?,
	physical: boolean
): boolean
	if
		not boundMarker
		or not ((action == "menu" and key == "inventory" and physical) or (action == "sell" and not physical))
	then
		return false
	end
	return ExternalStorage.resolve(root, layout) == boundMarker
end

return ExternalStorage
