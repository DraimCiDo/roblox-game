--!strict
local Survey = {}
export type Area = { Frame: CFrame, Width: number, Depth: number }
export type Bay = { Foot: CFrame, Width: number, Compact: boolean? }
export type Layout = {
	Tools: CFrame,
	Cleaning: CFrame,
	Bays: { Bay },
	Pads: { CFrame },
	Core: Area,
	Approaches: { Area },
}
local function finite(n: number): boolean
	return n == n and math.abs(n) < 100000
end
local function flatFrame(value: any): boolean
	if typeof(value) ~= "CFrame" then
		return false
	end
	for _, n in { value:GetComponents() } do
		if not finite(n) then
			return false
		end
	end
	local r, u, b = value.RightVector, value.UpVector, -value.LookVector
	return math.abs(r.Magnitude - 1) < 0.001
		and math.abs(b.Magnitude - 1) < 0.001
		and (u - Vector3.yAxis).Magnitude < 0.001
		and (r:Cross(u) - b).Magnitude < 0.001
end
local function size(value: any, min: number, max: number): boolean
	return type(value) == "number" and value >= min and value <= max
end
local function array(items: any, min: number, max: number): boolean
	if type(items) ~= "table" or #items < min or #items > max then
		return false
	end
	local count = 0
	for i in items do
		if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > #items then
			return false
		end
		count += 1
	end
	return count == #items
end
local function rect(f: CFrame, w: number, d: number, z: number): Area
	return { Frame = f * CFrame.new(0, 0, z), Width = w, Depth = d }
end
local function validArea(a: any): boolean
	return typeof(a) == "table" and flatFrame(a.Frame) and size(a.Width, 3, 200) and size(a.Depth, 3, 220)
end
function Survey.intersects(a: Area, b: Area): boolean
	local off = b.Frame.Position - a.Frame.Position
	for _, axis in { a.Frame.RightVector, a.Frame.LookVector, b.Frame.RightVector, b.Frame.LookVector } do
		local ar = 0.5
			* (math.abs(axis:Dot(a.Frame.RightVector)) * a.Width + math.abs(axis:Dot(a.Frame.LookVector)) * a.Depth)
		local br = 0.5
			* (math.abs(axis:Dot(b.Frame.RightVector)) * b.Width + math.abs(axis:Dot(b.Frame.LookVector)) * b.Depth)
		if math.abs(off:Dot(axis)) > ar + br + 0.25 then
			return false
		end
	end
	return true
end
function Survey.validate(l: any, wall: (CFrame, number) -> boolean, clear: (Area) -> boolean): (boolean, string?)
	if
		type(l) ~= "table"
		or not flatFrame(l.Tools)
		or not flatFrame(l.Cleaning)
		or not array(l.Bays, 2, 12)
		or not array(l.Pads, 2, 12)
		or not validArea(l.Core)
		or not array(l.Approaches, 8, 8)
	then
		return false, "incomplete private floor, wall or keepout survey"
	end
	local occupied = {}
	local protected = { l.Core }
	for _, a in l.Approaches do
		if not validArea(a) then
			return false, "invalid arch approach"
		end
		for _, prior in protected do
			if (a.Frame.Position - prior.Frame.Position).Magnitude < 2 then
				return false, "duplicate approach"
			end
		end
		table.insert(protected, a)
	end
	local function place(f: CFrame, w: number, d: number, z: number, isWall: boolean): boolean
		-- A shorter appliance does not buy a narrower access route.
		local routeWidth = if isWall and w == 6 then 16 else w
		local box = rect(f, routeWidth, d, z)
		if math.abs(f.Position.Y - l.Tools.Position.Y) > 0.35 then
			return false
		end
		for _, k in protected do
			if Survey.intersects(box, k) then
				return false
			end
		end
		for _, k in occupied do
			if Survey.intersects(box, k) then
				return false
			end
		end
		local walk = if isWall then rect(f, routeWidth, 3.70, -3.80) else box
		if not clear(walk) or (isWall and not wall(f, w)) then
			return false
		end
		table.insert(occupied, box)
		return true
	end
	if not place(l.Tools, 5.5, 6.6, -3.45, false) or not place(l.Cleaning, 4.6, 7.3, -3.8, false) then
		return false, "station or its approach is blocked, unsupported or intersects a protected route"
	end
	for _, b in l.Bays do
		if
			type(b) ~= "table"
			or not flatFrame(b.Foot)
			or not ((b.Compact == true and b.Width == 6) or (b.Compact == nil and size(b.Width, 10, 26)))
			or (b.Foot.Position - l.Tools.Position).Magnitude > 48
			or not place(b.Foot, b.Width, 5.3, -2.80, true)
		then
			return false, "invalid pipe bay or blocked route"
		end
	end
	for _, p in l.Pads do
		if not flatFrame(p) or (p.Position - l.Cleaning.Position).Magnitude > 46 or not place(p, 10, 10, 0, false) then
			return false, "invalid cleaning pad"
		end
	end
	return true, nil
end
function Survey.checkWorld(world: Workspace, l: any): (boolean, string?)
	local rays = RaycastParams.new()
	rays.RespectCanCollide = true
	local overlaps = OverlapParams.new()
	overlaps.RespectCanCollide = true
	local function wall(f: CFrame, w: number): boolean
		local lowBox = f * CFrame.new(0, 5.25, -0.78)
		if #world:GetPartBoundsInBox(lowBox, Vector3.new(w, 6.4, 1.50), overlaps) > 0 then
			return false
		end
		local highBox = f * CFrame.new(0, 10.1, -0.95)
		if #world:GetPartBoundsInBox(highBox, Vector3.new(w, 8.3, 1.55), overlaps) > 0 then
			return false
		end
		local steps = math.ceil(w / 1.5)
		for i = 0, steps do
			for _, y in { 2.35, 3.15, 5.4, 8.2, 10.6, 12.2, 13.33 } do
				local point = f:PointToWorldSpace(Vector3.new(-w / 2 + i * w / steps, y, 0))
				local hit = world:Raycast(point + f.LookVector * 0.55, -f.LookVector * 1.1, rays)
				if
					not hit
					or not hit.Instance:IsA("BasePart")
					or not hit.Instance.Anchored
					or (hit.Position - point).Magnitude > 0.22
					or hit.Normal:Dot(f.LookVector) < 0.88
				then
					return false
				end
			end
		end
		return true
	end
	local function clear(a: Area): boolean
		local f = a.Frame
		for _, x in { -0.47, 0, 0.47 } do
			for _, z in { -0.47, 0, 0.47 } do
				local p = f:PointToWorldSpace(Vector3.new(a.Width * x, 0, a.Depth * z))
				local hit = world:Raycast(p + Vector3.yAxis * 1.4, -Vector3.yAxis * 2, rays)
				if
					not hit
					or not hit.Instance:IsA("BasePart")
					or not hit.Instance.Anchored
					or hit.Normal.Y < 0.97
					or math.abs(hit.Position.Y - p.Y) > 0.2
				then
					return false
				end
			end
		end
		return #world:GetPartBoundsInBox(f * CFrame.new(0, 3.25, 0), Vector3.new(a.Width, 6, a.Depth), overlaps) == 0
	end
	return Survey.validate(l, wall, clear)
end
return Survey
