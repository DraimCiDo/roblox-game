--!strict
local SectorOneSpawn = {}

export type Layout = {
	MarkerParent: { string },
	MarkerName: string,
	MarkerCenters: { Vector3 },
	MarkerSize: Vector3,
	Inward: Vector3,
	FloorPath: { string },
	FloorY: number,
}
local MARKER_TOLERANCE = 0.04
local FLOOR_TOLERANCE = 0.08
local RUNTIME_NAME = "CorpaLocalPreviewSpawn"
local SUPPORT_OFFSET = 1.35
local CLEARANCE_WIDTH, CLEARANCE_HEIGHT = 3, 5

type Record = {
	Added: RBXScriptConnection?,
	Died: RBXScriptConnection?,
	Watched: Model?,
	Busy: boolean,
	Pending: Model?,
	Temporary: SpawnLocation?,
}
type Context = {
	Players: Players,
	Original: SpawnLocation,
	Allowed: () -> boolean,
	OriginalUsable: (Player?) -> boolean,
	Prepare: () -> (CFrame?, string?),
	MakeSpawn: (CFrame) -> SpawnLocation,
	After: (number, () -> ()) -> (),
	Warn: (string) -> (),
}

function SectorOneSpawn.allowed(
	enabled: boolean,
	studio: boolean,
	server: boolean,
	placeId: number,
	cloud: unknown
): boolean
	return enabled and studio and server and placeId == 0 and (cloud == nil or cloud == false)
end

local function resolvePath(world: Instance, path: { string }): Instance?
	if #path == 0 then
		return nil
	end
	local node = world
	for _, name in path do
		local match: Instance? = nil
		for _, child in node:GetChildren() do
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
		node = match
	end
	return node
end

function SectorOneSpawn.findFloor(world: Instance, layout: Layout): BasePart?
	local node = resolvePath(world, layout.FloorPath)
	return if node and node:IsA("BasePart") and node.Anchored and node.CanCollide then node else nil
end

export type Target = { X: number, Z: number, LookX: number, LookZ: number }

function SectorOneSpawn.midpoint(a: Vector3, b: Vector3, inwardX: number, inwardZ: number): Target?
	local x, z = b.X - a.X, b.Z - a.Z
	local across = math.sqrt(x * x + z * z)
	local inward = math.sqrt(inwardX * inwardX + inwardZ * inwardZ)
	if
		not (
			across >= 1
			and across <= 40
			and inward > 0
			and inward < math.huge
			and math.abs(a.Y - b.Y) <= MARKER_TOLERANCE
		)
	then
		return nil
	end
	local lx, lz = -z / across, x / across
	local dot = (lx * inwardX + lz * inwardZ) / inward
	if math.abs(dot) < 0.98 then
		return nil
	end
	return { X = (a.X + b.X) / 2, Z = (a.Z + b.Z) / 2, LookX = inwardX / inward, LookZ = inwardZ / inward }
end

local function matches(v: Vector3, expected: Vector3): boolean
	return math.abs(v.X - expected.X) <= MARKER_TOLERANCE
		and math.abs(v.Y - expected.Y) <= MARKER_TOLERANCE
		and math.abs(v.Z - expected.Z) <= MARKER_TOLERANCE
end

function SectorOneSpawn.target(world: Instance, layout: Layout): Target?
	if #layout.MarkerCenters ~= 2 then
		return nil
	end
	local parent = resolvePath(world, layout.MarkerParent)
	if not parent then
		return nil
	end
	local markers: { Part } = {}
	for index, at in layout.MarkerCenters do
		local match: Part? = nil
		for _, child in parent:GetChildren() do
			if
				child.Name == layout.MarkerName
				and child:IsA("Part")
				and child.Anchored
				and child.CFrame.UpVector.Y >= 0.98
				and matches(child.Position, at)
				and matches(child.Size, layout.MarkerSize)
			then
				if match then
					return nil
				end
				match = child
			end
		end
		if not match then
			return nil
		end
		markers[index] = match
	end
	if markers[1] == markers[2] then
		return nil
	end
	return SectorOneSpawn.midpoint(markers[1].Position, markers[2].Position, layout.Inward.X, layout.Inward.Z)
end

function SectorOneSpawn.support(hit: RaycastResult?, expected: BasePart?, floorY: number): boolean
	return hit ~= nil
		and hit.Instance:IsA("BasePart")
		and hit.Instance.Anchored
		and hit.Instance.CanCollide
		and (expected == nil or hit.Instance == expected)
		and math.abs(hit.Position.Y - floorY) <= FLOOR_TOLERANCE
		and hit.Normal.Y >= 0.98
end

function SectorOneSpawn.preflight(world: Workspace, layout: Layout): (CFrame?, string?)
	if world:FindFirstChild(RUNTIME_NAME) then
		return nil, "runtime spawn name already in use"
	end
	local floor = SectorOneSpawn.findFloor(world, layout)
	local target = SectorOneSpawn.target(world, layout)
	if not target then
		return nil, "exact local marker pair missing or ambiguous"
	end
	if not floor then
		return nil, "exact local support missing or unsafe"
	end

	local rays = RaycastParams.new()
	rays.RespectCanCollide = true
	for _, x in { -SUPPORT_OFFSET, 0, SUPPORT_OFFSET } do
		for _, z in { -SUPPORT_OFFSET, 0, SUPPORT_OFFSET } do
			local origin = Vector3.new(target.X + x, layout.FloorY + 0.25, target.Z + z)
			if
				not SectorOneSpawn.support(world:Raycast(origin, Vector3.new(0, -0.5, 0), rays), floor, layout.FloorY)
			then
				return nil, "local spawn support is no longer level and continuous"
			end
		end
	end

	local center = CFrame.new(target.X, layout.FloorY + 0.1 + CLEARANCE_HEIGHT / 2, target.Z)
	local size = Vector3.new(CLEARANCE_WIDTH, CLEARANCE_HEIGHT, CLEARANCE_WIDTH)
	local overlap = OverlapParams.new()
	overlap.RespectCanCollide = true
	overlap.MaxParts = 1
	if
		#world:GetPartBoundsInBox(center, size, overlap) > 0
		or world:Blockcast(center + Vector3.new(0, 0.06, 0), size, Vector3.new(0, -0.06, 0), rays)
	then
		return nil, "local spawn avatar clearance is obstructed"
	end

	local centerAtFloor = Vector3.new(target.X, layout.FloorY, target.Z)
	return CFrame.lookAt(centerAtFloor, centerAtFloor + Vector3.new(target.LookX, 0, target.LookZ)), nil
end

function SectorOneSpawn.startController(context: Context): boolean
	local players = context.Players
	if not context.Allowed() or not context.OriginalUsable(nil) then
		return false
	end
	if not players.CharacterAutoLoads then
		context.Warn("another controller already owns character loading; local spawn not changed")
		return false
	end
	local initial, why = context.Prepare()
	if not initial then
		context.Warn(`local spawn disabled; using normal engine spawn: {why or "preflight failed"}`)
		return false
	end

	local records: { [Player]: Record } = {}
	local sharedSession = #players:GetPlayers() > 1
	local function present(player: Player, record: Record): boolean
		return records[player] == record and player.Parent == players
	end

	local load: (Player, Record, Model?, boolean) -> ()
	load = function(player, record, priorCharacter, fallbackOnly)
		if not present(player, record) or (player.Character ~= nil and player.Character ~= priorCharacter) then
			return
		end
		if record.Busy then
			record.Pending = priorCharacter
			return
		end
		record.Busy = true
		local originalRespawn = player.RespawnLocation
		local selected: SpawnLocation? = nil
		local ok, issue = pcall(function()
			local currentPlayers = players:GetPlayers()
			if #currentPlayers > 1 then
				sharedSession = true
			end
			if
				not fallbackOnly
				and not sharedSession
				and #currentPlayers == 1
				and currentPlayers[1] == player
				and context.Allowed()
				and context.OriginalUsable(player)
			then
				local candidate, reason = context.Prepare()
				if candidate then
					selected = context.MakeSpawn(candidate)
					record.Temporary = selected
				else
					context.Warn(`local spawn refused; using authored spawn: {reason or "preflight failed"}`)
				end
			end
			if not selected then
				selected = if context.OriginalUsable(player) then context.Original else originalRespawn
			end
			player.RespawnLocation = selected
			player:LoadCharacterAsync()
		end)
		if selected and player.RespawnLocation == selected then
			player.RespawnLocation = originalRespawn
		end
		if record.Temporary then
			record.Temporary:Destroy()
			record.Temporary = nil
		end
		record.Busy = false
		local pending = record.Pending
		record.Pending = nil
		if not ok then
			context.Warn(`native load failed: {tostring(issue)}`)
		end
		if pending and present(player, record) then
			context.After(0, function()
				load(player, record, pending, false)
			end)
		elseif not ok then
			if not fallbackOnly and present(player, record) then
				context.After(0.25, function()
					load(player, record, priorCharacter, true)
				end)
			end
		end
	end

	local function addPlayer(player: Player): ()
		if records[player] or player.Parent ~= players then
			return
		end
		if #players:GetPlayers() > 1 then
			sharedSession = true
		end
		local record: Record = { Busy = false }
		records[player] = record
		local function watch(character: Model): ()
			if not present(player, record) or record.Watched == character then
				return
			end
			record.Watched = character
			if record.Died then
				record.Died:Disconnect()
				record.Died = nil
			end
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				record.Died = humanoid.Died:Once(function()
					context.After(players.RespawnTime, function()
						load(player, record, character, false)
					end)
				end)
			end
		end
		record.Added = player.CharacterAdded:Connect(watch)
		if player.Character then
			context.Warn("character already loaded before preview startup; leaving it in place until the next respawn")
			watch(player.Character)
		else
			context.After(0, function()
				load(player, record, nil, false)
			end)
		end
	end

	players.CharacterAutoLoads = false
	players.PlayerAdded:Connect(addPlayer)
	players.PlayerRemoving:Connect(function(player)
		local record = records[player]
		if not record then
			return
		end
		records[player] = nil
		if record.Added then
			record.Added:Disconnect()
		end
		if record.Died then
			record.Died:Disconnect()
		end
		if record.Temporary then
			record.Temporary:Destroy()
			record.Temporary = nil
		end
	end)
	for _, player in players:GetPlayers() do
		addPlayer(player)
	end
	return true
end

function SectorOneSpawn.start(enabled: boolean, original: SpawnLocation, layout: Layout?): boolean
	if not layout then
		return false
	end
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")
	local StarterPlayer = game:GetService("StarterPlayer")
	return SectorOneSpawn.startController({
		Players = Players,
		Original = original,
		Allowed = function()
			return SectorOneSpawn.allowed(
				enabled,
				RunService:IsStudio(),
				RunService:IsServer(),
				game.PlaceId,
				Workspace:GetAttribute("UseCloudDataInStudio")
			) and StarterPlayer:FindFirstChild("StarterCharacter") == nil
		end,
		OriginalUsable = function(player)
			return original.Parent == Workspace
				and original.Enabled
				and (player == nil or original.Neutral or original.TeamColor == player.TeamColor)
		end,
		Prepare = function()
			return SectorOneSpawn.preflight(Workspace, layout)
		end,
		MakeSpawn = function(floorFrame)
			local part = Instance.new("SpawnLocation")
			part.Name = RUNTIME_NAME
			part.Size = Vector3.new(0.1, 0.1, 0.1)
			part.CFrame = floorFrame * CFrame.new(0, -part.Size.Y / 2, 0)
			part.Anchored = true
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Neutral = true
			part.AllowTeamChangeOnTouch = false
			part.Enabled = true
			part.Duration = 0
			part.Parent = Workspace
			return part
		end,
		After = function(seconds, callback)
			if seconds == 0 then
				task.defer(callback)
			else
				task.delay(seconds, callback)
			end
		end,
		Warn = function(message)
			warn(`[CorpaLocalPreview] {message}`)
		end,
	})
end

return SectorOneSpawn
