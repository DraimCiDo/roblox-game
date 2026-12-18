--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Plan = require(script.Plan)
local Marks = require(script.Marks)
local Copy = require(ReplicatedStorage.Shared.Config.Texts.Exhibit)

local Exhibit = {}

type Item = { Kind: string, Id: string, Quality: number }
type Loose = { frame: CFrame, entry: CFrame, sector: number, groups: { Plan.Group } }
export type Mount = {
	runtime: Model,
	floor: BasePart,
	marker: BasePart,
	entryBacking: BasePart,
	enabled: boolean,
	ownsSlot: (number, Model, BasePart) -> boolean,
}
export type Handle = {
	model: Model,
	refresh: (number?, { [string]: Item }, ((Item) -> Model)?) -> boolean,
	mount: (Mount) -> (boolean, string?),
	destroy: () -> (),
}

local function assignedTitle(id: number): string
	local player = Players:GetPlayerByUserId(id)
	return if player then player.DisplayName else Copy.assigned
end

local function color(tone: string): Color3
	local c = (Plan.palette :: { [string]: { number } })[tone]
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function buildParts(root: Instance, frame: CFrame, blocks: { Plan.Block }, labels: { [string]: TextLabel })
	for _, b in blocks do
		local p = Instance.new("Part")
		p.Name = b.id
		p.Size = Vector3.new(b.w, b.h, b.d)
		p.CFrame = frame * CFrame.new(b.x, b.y, b.z)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = b.finish ~= "glow"
		p.Material = if b.finish == "glow"
			then Enum.Material.Neon
			elseif b.finish == "iron" or b.finish == "rail" then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		p.Color = color(b.finish)
		p.Parent = root
		if b.label then
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Print"
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 70
			gui.AlwaysOnTop = false
			gui.LightInfluence = 0.15
			gui.MaxDistance = if string.sub(b.id, 1, 5) == "Entry" then 96 else 52
			gui.Parent = p
			local word = Instance.new("TextLabel")
			word.Name = "Caption"
			word.BackgroundTransparency = 1
			word.Position = UDim2.fromScale(0.035, 0.06)
			word.Size = UDim2.fromScale(0.93, 0.88)
			word.FontFace = Font.fromEnum(Enum.Font.GothamBold)
			word.TextColor3 = color(b.ink or "enamel")
			word.TextScaled = true
			word.TextWrapped = false
			word.RichText = false
			word.Text = b.label
			word.Parent = gui
			labels[b.id] = word
		end
	end
end

local function diagrams(root: Model, cfg: Loose, layout: Plan.Layout): { [string]: Frame }
	local art: { [string]: Frame } = {}
	for _, seat in layout.seats do
		local surface = root:FindFirstChild("Liner" .. seat.bay) :: Part
		local gui = surface:FindFirstChild("CatalogMarks") :: SurfaceGui?
		if not gui then
			gui = Instance.new("SurfaceGui")
			gui.Name = "CatalogMarks"
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 45
			gui.Face = Enum.NormalId.Front
			gui.LightInfluence = 0.25
			gui.AlwaysOnTop = false
			gui.MaxDistance = 36
			gui.Parent = surface
		end
		local pos =
			surface.CFrame:PointToObjectSpace(cfg.frame:PointToWorldSpace(Vector3.new(seat.x, seat.y + 0.80, seat.z)))
		local size = 1.48
		local symbol = Instance.new("Frame")
		symbol.Name = seat.kind
		symbol.AnchorPoint = Vector2.new(0.5, 0.5)
		symbol.Position = UDim2.fromScale(0.5 - pos.X / surface.Size.X, 0.5 - pos.Y / surface.Size.Y)
		symbol.Size = UDim2.fromScale(size / surface.Size.X, size / surface.Size.Y)
		symbol.BorderSizePixel = 0
		symbol.BackgroundTransparency = 1
		symbol.Parent = gui
		for _, path in Marks.get(seat.kind) do
			for idx = 1, #path - 2, 2 do
				local x, y = path[idx], path[idx + 1]
				local dx, dy = path[idx + 2] - x, path[idx + 3] - y
				local line = Instance.new("Frame")
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.Position = UDim2.fromScale((x + dx / 2) / 100, (y + dy / 2) / 100)
				line.Size = UDim2.fromScale(math.sqrt(dx * dx + dy * dy) / 100, 0.028)
				line.Rotation = math.deg(math.atan2(dy, dx))
				line.BorderSizePixel = 0
				line.BackgroundColor3 = color("soft")
				line.BackgroundTransparency = 0.28
				line.Parent = symbol
			end
		end
		art[seat.kind] = symbol
	end
	return art
end

local function clear(world: Workspace, frame: CFrame, size: Vector3, ignore: { Instance }): boolean
	local p = OverlapParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = ignore
	p.MaxParts = 1
	return #world:GetPartBoundsInBox(frame, size, p) == 0
end

local function preflight(cfg: Loose, layout: Plan.Layout, m: Mount): (boolean, string?)
	if
		not m.enabled
		or not RunService:IsServer()
		or not RunService:IsStudio()
		or game.PlaceId ~= 0
		or game.GameId ~= 0
	then
		return false, "Only an unpublished local Studio rehearsal is allowed"
	end
	if
		not m.runtime:IsDescendantOf(Workspace)
		or not m.floor:IsDescendantOf(Workspace)
		or not m.entryBacking:IsDescendantOf(Workspace)
	then
		return false, "Scene evidence is absent"
	end
	if
		not m.floor.Anchored
		or not m.floor.CanCollide
		or not m.entryBacking.Anchored
		or not m.marker:IsDescendantOf(m.runtime)
		or not m.marker.Anchored
		or not m.ownsSlot(cfg.sector, m.runtime, m.marker)
	then
		return false, "Wrong sector or unverified marker"
	end
	if m.runtime:FindFirstChild("CollectionExhibit") then
		return false, "Sector already has an exhibit"
	end
	if cfg.frame.UpVector.Y < 0.999 or cfg.entry.UpVector.Y < 0.999 then
		return false, "Tilted reference frames"
	end
	local drawerCenter = layout.readerX
	local pos = cfg.frame:PointToObjectSpace(m.marker.Position)
	if
		(pos - Vector3.new(drawerCenter, Plan.eyeLine, -Plan.readerDepth)).Magnitude > 0.25
		or cfg.frame.LookVector:Dot(m.marker.CFrame.LookVector) < 0.99
	then
		return false, "Existing album marker does not line up with the index"
	end
	local prompts = 0
	for _, child in m.marker:GetDescendants() do
		if child:IsA("ProximityPrompt") and child.Enabled then
			prompts += 1
		end
	end
	if prompts ~= 1 then
		return false, "Exactly one existing album prompt is required"
	end
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Exclude
	rays.FilterDescendantsInstances = { m.marker }
	local fullDepth = Plan.depth + Plan.walkway
	for _, x in { -layout.width / 2, 0, layout.width / 2 } do
		for _, z in { -0.03, -Plan.depth, -fullDepth } do
			local sample = cfg.frame:PointToWorldSpace(Vector3.new(x, 0, z))
			local hit = Workspace:Raycast(sample + Vector3.yAxis * 1.25, Vector3.yAxis * -1.45, rays)
			if not hit or hit.Instance ~= m.floor or (hit.Position - sample).Magnitude > 0.10 then
				return false, "Exhibit and approach need one level verified strip"
			end
		end
	end
	if
		not clear(
			Workspace,
			cfg.frame * CFrame.new(0, (Plan.height + 0.12) / 2, -Plan.depth / 2),
			Vector3.new(layout.width, Plan.height - 0.12, Plan.depth),
			{ m.floor, m.marker }
		)
	then
		return false, "Exhibit body is obstructed"
	end
	if
		not clear(
			Workspace,
			cfg.frame * CFrame.new(0, 2.52, -(Plan.depth + Plan.walkway / 2)),
			Vector3.new(layout.width, 4.9, Plan.walkway),
			{ m.floor, m.marker }
		)
	then
		return false, "Four-stud gallery aisle is obstructed"
	end
	local cs = Plan.entrySize
	for _, x in { -3.35, 0, 3.35 } do
		for _, y in { -0.85, 0.85 } do
			local start = cfg.entry:PointToWorldSpace(Vector3.new(x, y, -0.28))
			local hit = Workspace:Raycast(start, -cfg.entry.LookVector * 0.55, rays)
			if
				not hit
				or hit.Instance ~= m.entryBacking
				or hit.Normal:Dot(cfg.entry.LookVector) < 0.98
				or math.abs(cfg.entry:PointToObjectSpace(hit.Position).Z - 0.07) > 0.08
			then
				return false, "Entrance plate lacks a flat verified backing"
			end
		end
	end
	if
		not clear(Workspace, cfg.entry * CFrame.new(0, 0, -0.10), Vector3.new(cs[1], cs[2], cs[3]), { m.entryBacking })
	then
		return false, "Entrance sign overlaps geometry"
	end
	return true, nil
end

local function extents(parts: { BasePart }, frame: CFrame): (Vector3, Vector3)
	local low = Vector3.new(math.huge, math.huge, math.huge)
	local high = -low
	for _, p in parts do
		local relative = frame:ToObjectSpace(p.CFrame)
		local h = p.Size / 2
		for _, x in { -h.X, h.X } do
			for _, y in { -h.Y, h.Y } do
				for _, z in { -h.Z, h.Z } do
					local q = relative:PointToWorldSpace(Vector3.new(x, y, z))
					low = low:Min(q)
					high = high:Max(q)
				end
			end
		end
	end
	return low, high
end

local function fit(mini: Model, target: CFrame): boolean
	if mini.Parent ~= nil or not mini:FindFirstChildWhichIsA("BasePart", true) then
		return false
	end
	local parts: { BasePart } = {}
	for _, v in mini:GetDescendants() do
		if v:IsA("LuaSourceContainer") or v:IsA("ProximityPrompt") or v:IsA("ClickDetector") then
			return false
		end
		if v:IsA("BasePart") then
			v.Anchored = true
			v.CanCollide = false
			v.CanTouch = false
			v.CanQuery = false
			table.insert(parts, v)
		end
	end
	mini:SetAttribute("ItemId", nil)
	mini:SetAttribute("Quality", nil)
	mini:PivotTo(target)
	local low, high = extents(parts, target)
	local size = high - low
	local factor = math.min(1.70 / math.max(size.X, 0.01), 1.68 / math.max(size.Y, 0.01), 1.18 / math.max(size.Z, 0.01))
	mini:ScaleTo(mini:GetScale() * factor)
	low, high = extents(parts, target)
	local offset = Vector3.new((high.X + low.X) / 2, low.Y, (high.Z + low.Z) / 2)
	mini:PivotTo(mini:GetPivot() - target:VectorToWorldSpace(offset))
	return true
end

function Exhibit.build(cfg: Loose): Handle
	local layout = Plan.make(cfg.sector, cfg.groups, Copy)
	local root = Instance.new("Model")
	root.Name = "CollectionExhibit"
	local labels: { [string]: TextLabel } = {}
	buildParts(root, cfg.frame, layout.blocks, labels)
	buildParts(root, cfg.entry, layout.entry, labels)
	local outlines = diagrams(root, cfg, layout)
	local barrier = Instance.new("Part")
	barrier.Name = "BodyCollider"
	barrier.Anchored = true
	barrier.CanCollide = true
	barrier.CanQuery = true
	barrier.CanTouch = false
	barrier.CastShadow = false
	barrier.Transparency = 1
	barrier.Size = Vector3.new(layout.width - 0.18, 6.54, 1.66)
	barrier.CFrame = cfg.frame * CFrame.new(0, 3.35, -0.91)
	barrier.Parent = root
	local art: { [string]: Model } = {}
	local signatures: { [string]: string } = {}
	local mounted: Mount? = nil
	local owner: number? = nil
	local closed = false
	local connection: RBXScriptConnection? = nil
	local function wipe()
		for _, v in art do
			v:Destroy()
		end
		for _, outline in outlines do
			outline.Visible = true
		end
		table.clear(art)
		table.clear(signatures)
		for i, g in cfg.groups do
			labels["CatalogIndex" .. i].Text = string.format("%s  %02d   ·   0/%d", Copy.registry, i, #g.Items)
		end
		labels.State.Text = string.format("00 / %02d", #layout.seats)
		labels.EntryState.Text = Copy.available
		owner = nil
	end
	wipe()
	return {
		model = root,
		refresh = function(who: number?, data: { [string]: Item }, makeMini: ((Item) -> Model)?): boolean
			if closed then
				return false
			end
			local m = mounted
			if m then
				if root.Parent ~= m.runtime or not m.ownsSlot(cfg.sector, m.runtime, m.marker) then
					wipe()
					return false
				end
				local expected = m.runtime:GetAttribute("OwnerId")
				if expected ~= owner then
					wipe()
				end
				if who ~= expected then
					return false
				end
			end
			if who == nil then
				wipe()
				return true
			end
			if who == 0 or who ~= math.floor(who) then
				return false
			end
			if owner ~= who then
				wipe()
				owner = who
			end
			labels.EntryState.Text = assignedTitle(who)
			local total, counts = 0, table.create(#cfg.groups, 0)
			for _, seat in layout.seats do
				local item = data[seat.kind]
				local sig = if item and item.Kind == seat.kind then item.Id .. ":" .. tostring(item.Quality) else nil
				if sig then
					counts[seat.bay] += 1
					total += 1
				end
				if sig ~= signatures[seat.kind] then
					local old = art[seat.kind]
					if old then
						old:Destroy()
						art[seat.kind] = nil
					end
					signatures[seat.kind] = nil
					if sig and item and makeMini then
						local mini = makeMini(item)
						if fit(mini, cfg.frame * CFrame.new(seat.x, seat.y, seat.z)) then
							mini.Parent = root
							art[seat.kind] = mini
							signatures[seat.kind] = sig
						elseif mini.Parent == nil then
							mini:Destroy()
						end
					end
				end
				outlines[seat.kind].Visible = art[seat.kind] == nil
			end
			labels.State.Text = string.format("%02d / %02d", total, #layout.seats)
			for i, g in cfg.groups do
				labels["CatalogIndex" .. i].Text =
					string.format("%s  %02d   ·   %d/%d", Copy.registry, i, counts[i], #g.Items)
			end
			return true
		end,
		mount = function(m: Mount): (boolean, string?)
			if closed or mounted or root.Parent then
				return false, "Exhibit is no longer detached"
			end
			local ok, why = preflight(cfg, layout, m)
			if not ok then
				return false, why
			end
			wipe()
			mounted = m
			root.Parent = m.runtime
			local function observe()
				local nextOwner = m.runtime:GetAttribute("OwnerId")
				if nextOwner ~= owner then
					wipe()
					if typeof(nextOwner) == "number" then
						owner = nextOwner
						labels.EntryState.Text = assignedTitle(nextOwner)
					end
				end
			end
			observe()
			connection = m.runtime:GetAttributeChangedSignal("OwnerId"):Connect(observe)
			return true, nil
		end,
		destroy = function()
			if connection then
				connection:Disconnect()
			end
			closed = true
			root:Destroy()
			table.clear(art)
			table.clear(signatures)
		end,
	}
end
return Exhibit
