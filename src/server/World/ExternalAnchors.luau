--!strict
export type Paths = {
	PadPath: { string },
	SpawnPath: { string },
	TerminalPath: { string },
}
export type Anchors = { Pad: Part, Spawn: SpawnLocation, Terminal: Part }

local ExternalAnchors = {}

local function resolvePath(root: Instance, path: { string }): (Instance?, string?)
	if #path == 0 then
		return nil, "no exact path configured"
	end
	local node = root
	for _, name in path do
		if name == "" then
			return nil, "empty path component"
		end
		local match: Instance? = nil
		for _, child in node:GetChildren() do
			if child.Name == name then
				if match then
					return nil, `duplicate name: {name}`
				end
				match = child
			end
		end
		if not match then
			return nil, `missing direct child: {name}`
		end
		node = match
	end
	return node, nil
end

function ExternalAnchors.resolve(root: Instance, paths: Paths): (Anchors?, string?)
	local pad, padError = resolvePath(root, paths.PadPath)
	if not pad or not pad:IsA("Part") or not pad.Anchored or not pad.CanCollide then
		return nil, `pad: {padError or "expected an anchored, collidable Part"}`
	end
	local spawn, spawnError = resolvePath(root, paths.SpawnPath)
	if not spawn or not spawn:IsA("SpawnLocation") or not spawn.Enabled then
		return nil, `spawn: {spawnError or "expected an enabled SpawnLocation"}`
	end
	local terminal, terminalError = resolvePath(root, paths.TerminalPath)
	if not terminal or not terminal:IsA("Part") or not terminal.Anchored then
		return nil, `terminal: {terminalError or "expected a unique anchored terminal Part"}`
	end
	if terminal == pad or terminal == spawn or pad == spawn then
		return nil, "anchors must be distinct"
	end
	return { Pad = pad, Spawn = spawn, Terminal = terminal }, nil
end

return ExternalAnchors
