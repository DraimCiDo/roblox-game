--!strict
local fs = require("@lune/fs")
local native = require("@lune/roblox")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local function load(path, extra)
	local env = table.clone(native)
	env.require = require
	for k, v in extra or {} do
		env[k] = v
	end
	return luau.load(fs.readFile(path), { environment = env, debugName = path })()
end
local base = "src/server/World/CollectionExhibit/"
local copy = load("src/shared/Config/Texts/Exhibit.luau")
local plan = load(base .. "Plan.luau")
local marks = load(base .. "Marks.luau")
local C, V = native.CFrame, native.Vector3
local clock = { server = true, studio = true }
function clock:IsServer()
	return self.server
end
function clock:IsStudio()
	return self.studio
end
local world = native.Instance.new("Workspace")
local fakeGame = { PlaceId = 0, GameId = 0 }
local clear, backingRays = true, 0
local floorOk, signOk, aisleOk = true, true, true
local shelfFrame = C.new(20, 8, 64) * C.Angles(0, math.rad(38), 0)
local signFrame = C.new(40, 18, 16) * C.Angles(0, math.rad(-60), 0)
local m = {}
local function workspaceCall(_, method)
	return function(_, a, b, c)
		if method == "GetPartBoundsInBox" then
			return if clear and (aisleOk or math.abs(b.Z - plan.walkway) > 0.01) then {} else { m.entryBacking }
		end
		if method == "Raycast" then
			if b.Y < -1.0 then
				return {
					Instance = if floorOk then m.floor else m.entryBacking,
					Position = a - V.yAxis * 1.25,
					Normal = V.yAxis,
				}
			end
			backingRays += 1
			return {
				Instance = if signOk then m.entryBacking else m.floor,
				Position = a - signFrame.LookVector * 0.35,
				Normal = signFrame.LookVector,
			}
		end
		error(method)
	end
end
local worldMock = world
for _, method in { "GetPartBoundsInBox", "Raycast" } do
	native.implementMethod("Workspace", method, workspaceCall(nil, method))
end
function fakeGame:GetService(n)
	if n == "Players" then
		return {
			GetPlayerByUserId = function(_, id)
				return if id == 77 then { DisplayName = "Archive Reader" } else nil
			end,
		}
	end
	if n == "RunService" then
		return clock
	end
	if n == "Workspace" then
		return worldMock
	end
	return { Shared = { Config = { Texts = { Exhibit = "Copy" } } } }
end
local mod = load(base .. "init.luau", {
	game = fakeGame,
	script = { Plan = "Plan", Marks = "Marks" },
	require = function(key)
		return ({ Plan = plan, Marks = marks, Copy = copy })[key]
	end,
	RaycastParams = {
		new = function()
			return {}
		end,
	},
	OverlapParams = {
		new = function()
			return {}
		end,
	},
})
local catalogPath = "src/shared/Config/Collections.luau"
local groups = load(catalogPath)
local layout = plan.make(7, groups, copy)
assert(#groups == 4 and #layout.seats == 15)
assert(layout.width <= 28 and plan.walkway >= 4)
local ids = {}
for _, b in layout.blocks do
	assert(not ids[b.id])
	ids[b.id] = true
	assert(
		math.abs(b.x) + b.w / 2 <= layout.width / 2 + 0.001
			and b.y - b.h / 2 >= -0.001
			and b.y + b.h / 2 <= plan.height
			and b.z + b.d / 2 <= 0.001
			and -b.z + b.d / 2 <= plan.depth + 0.001,
		b.id
	)
end
for _, seat in layout.seats do
	assert(#marks.get(seat.kind) > 1 and ids["Plinth_" .. seat.kind])
	for _, line in marks.get(seat.kind) do
		assert(#line >= 4 and #line % 2 == 0)
		for _, v in line do
			assert(v >= 0 and v <= 100)
		end
	end
end
assert(not pcall(plan.make, 0, groups, copy) and not pcall(plan.make, 1.3, groups, copy))
assert(not pcall(plan.make, 7, { { Name = "a", Items = { "r", "r" } } }, copy))
local h = mod.build({ sector = 7, groups = groups, frame = shelfFrame, entry = signFrame })
local root = h.model
assert(root.Parent == nil)
local modelOutput = require("@lune/process").env.EXHIBIT_RBXM
if modelOutput then
	fs.writeFile(modelOutput, native.serializeModel({ root }))
end
local function caption(id)
	return root[id].Print.Caption.Text
end
assert(caption("EntryName") == copy.sector and caption("EntryIndex") == "07" and caption("State") == "00 / 15")
assert(caption("EntryState") == copy.available)
local stats = {}
for _, obj in root:GetDescendants() do
	stats[obj.ClassName] = (stats[obj.ClassName] or 0) + 1
	assert(not obj:IsA("LuaSourceContainer") and not obj:IsA("ProximityPrompt"))
	if obj:IsA("BasePart") then
		local body = obj.Name == "BodyCollider"
		assert(obj.Anchored and obj.CanCollide == body and not obj.CanTouch and obj.CanQuery == body)
	end
end
local fakeData =
	{ radio = { Kind = "radio", Id = "alfa", Quality = 23 }, coupe = { Kind = "coupe", Id = "beta", Quality = 66 } }
assert(h.refresh(77, fakeData, nil))
assert(caption("State") == "02 / 15" and caption("CatalogIndex1") == "РЕЕСТР  01   ·   1/4")
assert(h.refresh(88, { radio = { Kind = "invalid", Id = "bad", Quality = 13 } }, nil) and caption("State") == "00 / 15")
assert(h.refresh(nil, {}, nil) and caption("EntryState") == copy.available)
local poses, scales = {}, {}
native.implementMethod("Model", "GetPivot", function(self)
	return poses[self] or C.identity
end)
native.implementMethod("Model", "PivotTo", function(self, target)
	local delta = target * (poses[self] or C.identity):Inverse()
	for _, p in self:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = delta * p.CFrame
		end
	end
	poses[self] = target
end)
native.implementMethod("Model", "GetScale", function(self)
	return scales[self] or 1
end)
native.implementMethod("Model", "ScaleTo", function(self, value)
	local ratio = value / (scales[self] or 1)
	local pivot = poses[self] or C.identity
	for _, p in self:GetDescendants() do
		if p:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(p.CFrame)
			p.CFrame = pivot * (rel.Rotation + rel.Position * ratio)
			p.Size *= ratio
		end
	end
	scales[self] = value
end)
local built
local function mini(item)
	local obj = native.Instance.new("Model")
	obj.Name = "DisplaySample"
	obj:SetAttribute("ItemId", item.Id)
	obj:SetAttribute("Quality", item.Quality)
	local piece = native.Instance.new("Part")
	piece.Name = "OffsetSample"
	piece.Size = V.new(6, 2, 3)
	piece.CFrame = C.new(8, 3, -6) * C.Angles(0.1, 0.52, 0)
	piece.Parent = obj
	built = obj
	return obj
end
assert(h.refresh(77, { radio = fakeData.radio }, mini))
assert(built.Parent == root and built:GetAttribute("ItemId") == nil and built:GetAttribute("Quality") == nil)
assert(not built.OffsetSample.CanCollide and not root.Liner1.CatalogMarks.radio.Visible)
local last = built
assert(h.refresh(77, { radio = fakeData.radio }, mini) and built == last)
local seat
for _, r in layout.seats do
	if r.kind == "radio" then
		seat = r
	end
end
local target = shelfFrame * C.new(seat.x, seat.y, seat.z)
local geom = built.OffsetSample
local min = V.new(100, 100, 100)
local max = -min
local v = geom.Size / 2
for _, x in { -v.X, v.X } do
	for _, y in { -v.Y, v.Y } do
		for _, z in { -v.Z, v.Z } do
			local corner = target:PointToObjectSpace(geom.CFrame:PointToWorldSpace(V.new(x, y, z)))
			min = min:Min(corner)
			max = max:Max(corner)
		end
	end
end
assert(
	math.abs(min.Y) < 0.001
		and math.abs(max.X + min.X) < 0.001
		and math.abs(max.Z + min.Z) < 0.001
		and max.X - min.X <= 1.701
		and max.Y - min.Y <= 1.681
		and max.Z - min.Z <= 1.181
)
assert(h.refresh(nil, {}, nil) and root.Liner1.CatalogMarks.radio.Visible)
local stubRoot = native.Instance.new("Model")
stubRoot.Parent = worldMock
stubRoot:SetAttribute("OwnerId", 77)
local observer
local disconnect = false
native.implementMethod("Model", "GetAttributeChangedSignal", function(self, _attr)
	assert(self == stubRoot)
	return {
		Connect = function(_, cb)
			observer = cb
			return {
				Disconnect = function()
					disconnect = true
				end,
			}
		end,
	}
end)
local function phy()
	return {
		Anchored = true,
		CanCollide = true,
		IsDescendantOf = function(_, ref)
			return ref == worldMock
		end,
	}
end
m.runtime = stubRoot
m.floor = phy()
m.entryBacking = phy()
m.marker = phy()
m.marker.IsDescendantOf = function(_, ref)
	return ref == stubRoot
end
m.marker.CFrame = shelfFrame
m.marker.Position = shelfFrame:PointToWorldSpace(V.new(layout.readerX, plan.eyeLine, -plan.readerDepth))
m.marker.GetDescendants = function()
	return { {
		Enabled = true,
		IsA = function(_, class)
			return class == "ProximityPrompt"
		end,
	} }
end
m.ownsSlot = function(rank, r, p)
	return rank == 7 and r == stubRoot and p == m.marker
end
local function rejects(match)
	local yes, why = h.mount(m)
	assert(not yes and string.find(why, match, 1, true), tostring(why))
end
m.enabled = false
rejects("unpublished")
m.enabled = true
clock.studio = false
rejects("unpublished")
clock.studio = true
fakeGame.PlaceId = 42
rejects("unpublished")
fakeGame.PlaceId = 0
m.floor.Anchored = false
rejects("Wrong sector")
m.floor.Anchored = true
local ok = m.ownsSlot
m.ownsSlot = function()
	return false
end
rejects("Wrong sector")
m.ownsSlot = ok
local markerPos = m.marker.Position
m.marker.Position += V.new(2, 0, 0)
rejects("line up")
m.marker.Position = markerPos
local get = m.marker.GetDescendants
m.marker.GetDescendants = function()
	return {}
end
rejects("one existing")
m.marker.GetDescendants = get
clear = false
rejects("obstructed")
clear = true
local fileList = { layout = layout, palette = plan.palette, marks = {}, stats = stats }
for _, s in layout.seats do
	fileList.marks[s.kind] = marks.get(s.kind)
end
local output = require("@lune/process").env.EXHIBIT_PLAN_JSON
if output then
	fs.writeFile(output, serde.encode("json", fileList, true))
end
floorOk = false
rejects("one level")
floorOk = true
signOk = false
rejects("flat verified")
signOk = true
aisleOk = false
rejects("aisle")
aisleOk = true
assert(not h.model.Parent)
local yes, why = h.mount(m)
assert(yes, tostring(why))
assert(h.model.Parent == stubRoot and backingRays >= 6 and caption("EntryState") == "Archive Reader")
assert(h.refresh(77, fakeData, nil) and caption("State") == "02 / 15")
assert(not h.refresh(88, {}, nil) and caption("State") == "02 / 15")
stubRoot:SetAttribute("OwnerId", 88)
observer()
assert(caption("State") == "00 / 15" and not h.refresh(77, fakeData, nil))
assert(h.refresh(88, { radio = fakeData.radio }, nil) and caption("State") == "01 / 15")
observer()
assert(caption("State") == "01 / 15")
local second = mod.build({ sector = 7, groups = groups, frame = shelfFrame, entry = signFrame })
local twice, why2 = second.mount(m)
assert(not twice and why2 == "Sector already has an exhibit")
second.destroy()
stubRoot:SetAttribute("OwnerId", nil)
observer()
assert(caption("State") == "00 / 15" and caption("EntryState") == copy.available)
h.destroy()
assert(disconnect and not h.refresh(77, {}, nil))
print(
	"Collection exhibit: native detached hierarchy; 4 groups, 15 slots and 15 original stencils; footprint, signs, empty/owner/reset/transfer state, positive mount and all preflight refusals passed. "
		.. serde.encode("json", stats)
)
