--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local R = require("@lune/roblox")
local v, cf = R.Vector3.new, R.CFrame.new
local function run(path, vars)
	local env = table.clone(R)
	for k, w in (vars or {}) do
		env[k] = w
	end
	return luau.load(fs.readFile(path), { environment = env, debugName = path })()
end
local survey = run("src/server/World/LobbySurvey.luau")
local pool = run("src/server/World/LobbyAssignments.luau")
local texts = run("src/shared/Config/Texts/Maintenance.luau")
local function yes()
	return true
end
local function layout()
	local l = {
		Tools = cf(-6, 0, 0),
		Cleaning = cf(6, 0, 0),
		Bays = { { Foot = cf(-21, 0, 0), Width = 15 }, { Foot = cf(21, 0, 0), Width = 15 } },
		Pads = { cf(-6, 0, -18), cf(7, 0, -18) },
		Core = { Frame = cf(0, 0, -62), Width = 12, Depth = 12 },
		Approaches = {},
	}
	for i = 1, 8 do
		l.Approaches[i] = { Frame = cf(i * 12, 0, -44), Width = 6, Depth = 9 }
	end
	return l
end
assert(survey.validate(layout(), yes, yes))
local n = 0
local function reject(fn)
	local l = layout()
	fn(l)
	assert(not survey.validate(l, yes, yes))
	n += 1
end
reject(function(l)
	l.Core.Frame = l.Pads[1]
end)
reject(function(l)
	l.Approaches[3].Frame = l.Bays[1].Foot * cf(0, 0, -1.7) * R.CFrame.Angles(0, 1.37, 0)
end)
reject(function(l)
	l.Approaches[8] = nil
end)
reject(function(l)
	l.Bays[1].Foot = cf(-400, 0, 0)
end)
reject(function(l)
	l.Cleaning = l.Tools
end)
reject(function(l)
	l.Pads[2] = l.Pads[1]
end)
reject(function(l)
	l.Bays[2].Foot *= R.CFrame.Angles(0.1, 0, 0)
end)
reject(function(l)
	l.Bays[1].Foot = cf(0 / 0, 0, 0)
end)
reject(function(l)
	l.Bays[1].Width = math.huge
end)
reject(function(l)
	l.Tools = cf(-6, 4, 0)
end)
assert(not survey.validate(layout(), function()
	return false
end, yes))
assert(not survey.validate(layout(), yes, function()
	return false
end))
local ground = {
	Anchored = true,
	IsA = function(_, s)
		return s == "BasePart"
	end,
}
local obstruct, gap = false, false
local world = {
	GetPartBoundsInBox = function()
		return if obstruct then { ground } else {}
	end,
	Raycast = function(_, p, delta)
		if delta.Y < 0 then
			return { Normal = R.Vector3.yAxis, Instance = ground, Position = v(p.X, 0, p.Z) }
		end
		if gap and p.X > 20 then
			return nil
		end
		return { Normal = v(0, 0, -1), Instance = ground, Position = v(p.X, p.Y, 0) }
	end,
}
local params = {
	new = function()
		return {}
	end,
}
local physical = run("src/server/World/LobbySurvey.luau", { RaycastParams = params, OverlapParams = params })
assert(physical.checkWorld(world, layout()))
obstruct = true
assert(not physical.checkWorld(world, layout()))
obstruct = false
gap = true
assert(not physical.checkWorld(world, layout()))
local compactLayout = layout()
compactLayout.Bays[1].Width = 6
assert(not survey.validate(compactLayout, yes, yes), "6-stud fixture must be explicitly opted in")
compactLayout.Bays[1].Compact = true
assert(survey.validate(compactLayout, yes, yes))
compactLayout.Bays[1].Width = 8
assert(not survey.validate(compactLayout, yes, yes), "do not accept arbitrary widths")
compactLayout.Bays[1].Width = 6
local compactQueries = {}
local compactWorld = table.clone(world)
compactWorld.GetPartBoundsInBox = function(_, frame, sz)
	if frame.X < -20 then
		if math.abs(sz.Z - 1.50) < 0.001 then
			compactQueries.lower = sz.X
		end
		if math.abs(sz.Z - 1.55) < 0.001 then
			compactQueries.upper = sz.X
		end
		if math.abs(sz.Z - 3.70) < 0.001 then
			compactQueries.walk = sz.X
		end
	end
	return {}
end
gap = false
assert(physical.checkWorld(compactWorld, compactLayout))
assert(compactQueries.lower == 6 and compactQueries.upper == 6 and compactQueries.walk == 16)
local status = {}
local leases = pool.new(2, function(i, s)
	status[i] = s
end)
local a, b, c = {}, {}, {}
assert(leases.take(a) == 1 and leases.take(b) == 2 and leases.take(c) == 1)
leases.drop(a)
assert(leases.current(c) == 1 and leases.load(1) == 1 and status[1])
leases.drop(a)
assert(leases.load(1) == 1)
assert(leases.take(c) == 2 and not status[1] and status[2])
leases.drop(b)
assert(status[2])
leases.drop(c)
assert(not status[2])
local sawLow, sawHigh, sawWalk = false, false, false
local lowBlocked, highBlocked = false, false
local guarded = table.clone(world)
guarded.GetPartBoundsInBox = function(_, f, s)
	if math.abs(s.Z - 1.50) < 0.002 then
		sawLow = true
		return if lowBlocked then { ground } else {}
	end
	if math.abs(s.Z - 1.55) < 0.002 then
		sawHigh = true
		return if highBlocked then { ground } else {}
	end
	if math.abs(s.Z - 3.70) < 0.002 then
		sawWalk = true
		assert(math.abs(f.Position.Z + 3.80) < 0.001 and f.Position.Z + s.Z / 2 < -1.9)
	end
	return {}
end
gap = false
assert(physical.checkWorld(guarded, layout()) and sawLow and sawHigh and sawWalk)
lowBlocked = true
assert(not physical.checkWorld(guarded, layout()))
lowBlocked = false
highBlocked = true
assert(not physical.checkWorld(guarded, layout()))
local art = run("src/server/Visuals/LobbyFixtures.luau", {
	game = {
		GetService = function()
			return { Shared = { Config = { Texts = { Maintenance = "captions" } } } }
		end,
	},
	require = function(key)
		assert(key == "captions")
		return texts
	end,
})
-- At multiple orientations every render primitive must be inside the actual six-stud fitting envelope.
for _, angle in { 0, math.pi / 4, math.pi / 2 } do
	local root = R.Instance.new("Folder")
	local foot = cf(120, 1.5, 82) * R.CFrame.Angles(0, angle, 0)
	local compact = art.pipe(root, foot, 6, 2)
	local tags = {}
	local count = 0
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			count += 1
			local f = foot:ToObjectSpace(p.CFrame)
			local h = p.Size / 2
			local ex = math.abs(f.XVector.X) * h.X + math.abs(f.YVector.X) * h.Y + math.abs(f.ZVector.X) * h.Z
			assert(math.abs(f.X) + ex < 3, p.Name .. " protrudes outside compact frame")
			if p.Name == "EnamelTag" then
				table.insert(tags, { f.Y, h.Y })
			end
		end
	end
	assert(count == 51 and #tags == 2 and math.abs(tags[1][1] - tags[2][1]) > tags[1][2] + tags[2][2] + 0.12)
	assert(math.abs(foot:PointToObjectSpace(compact.Anchor.CFrame.Position).Y - 3.15) < 0.001)
	root:Destroy()
end
local localProfile = { Layout = nil }
local runtimeRoot = R.Instance.new("Folder")
runtimeRoot.Name = "TestRuntime"
local phase = { studio = true, server = true, cloud = false, valid = true, blocked = false }
local fakeWorld = {
	GetAttribute = function()
		return phase.cloud
	end,
	FindFirstChild = function(_, name)
		return if name == "TestRuntime" then runtimeRoot else nil
	end,
	Raycast = function()
		return if phase.blocked then {} else nil
	end,
}
local fakeGame = { PlaceId = 0 }
function fakeGame:GetService(name)
	if name == "Workspace" then
		return fakeWorld
	elseif name == "RunService" then
		return {
			IsStudio = function()
				return phase.studio
			end,
			IsServer = function()
				return phase.server
			end,
		}
	end
	return { Shared = { Config = { Texts = { Notices = "notices" } } } }
end
local keys = {
	ExternalScene = "scene",
	LobbySurvey = "survey",
	LobbyAssignments = "lease",
	Parent = { Config = { LocalPreviewMaintenance = "config" }, Visuals = { LobbyFixtures = "art" } },
}
local dep = {
	scene = { RuntimeName = "TestRuntime", Enabled = true },
	survey = {
		checkWorld = function()
			return phase.valid, "fixture"
		end,
	},
	lease = pool,
	config = localProfile,
	art = art,
	notices = {},
}
local ext = run("src/server/World/ExternalMaintenance.luau", {
	game = fakeGame,
	script = { Parent = keys },
	require = function(key)
		return dep[key]
	end,
	RaycastParams = params,
})
assert(not ext.attach())
localProfile.Layout = layout()
fakeGame.PlaceId = 1
assert(not ext.attach())
fakeGame.PlaceId = 0
phase.server = false
assert(not ext.attach())
phase.server = true
phase.studio = false
assert(not ext.attach())
phase.studio = true
phase.cloud = true
assert(not ext.attach())
phase.cloud = false
phase.valid = false
assert(not ext.attach())
assert(#runtimeRoot:GetChildren() == 0)
phase.valid = true
local site = assert(ext.attach())
assert(site.Root.Parent == runtimeRoot and #site.Ports == 2 and #site.Pads == 2)
assert(not ext.attach())
local player = {
	Character = {
		FindFirstChild = function()
			return {
				IsA = function()
					return true
				end,
				Position = v(1, 3, 2),
			}
		end,
		FindFirstChildOfClass = function()
			return { Health = 100 }
		end,
	},
}
local target = {
	Position = v(1, 3, 4),
	IsDescendantOf = function(_, w)
		return w == fakeWorld
	end,
}
assert(ext.near(player, target, 3))
phase.blocked = true
assert(not ext.near(player, target, 3))
phase.blocked = false
target.Position = v(1, 10, 2)
assert(not ext.near(player, target, 3))
local runtime = R.Instance.new("Folder")
local tools = art.tools(runtime, layout().Tools)
local broom, bucket = art.cleaning(runtime, layout().Cleaning)
local port = art.pipe(runtime, layout().Bays[1].Foot, layout().Bays[1].Width, 1)
assert(broom == bucket and bucket.Name == "PailShell" and tools.Name == "ToolPanel")
assert(port.Anchor.Name == "WheelBoss" and port.Status.Text == texts.healthy and not port.Spray.Enabled)
assert(port.Status.Parent.Parent.CFrame.Position.Y >= 4.6 and port.Lamp.CFrame.Position.Y >= 4.6)
local prompt = R.Instance.new("ProximityPrompt")
prompt.Name = "PipeLeak"
prompt.Parent = port.Anchor
art.signal(port, true)
assert(port.Spray.Enabled and prompt.Enabled and port.Status.Text == texts.fault)
art.signal(port, false)
assert(not port.Spray.Enabled and not prompt.Enabled and port.Status.Text == texts.healthy)
local parts = 0
for _, p in runtime:GetDescendants() do
	if p:IsA("BasePart") then
		assert(p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch)
		for _, n in { p.CFrame:GetComponents() } do
			assert(n == n and math.abs(n) < 1000, p.Name .. " has invalid placement")
		end
		parts += 1
	end
	assert(not p:IsA("LuaSourceContainer"))
end
assert(parts > 65 and parts < 135)
if require("@lune/process").env.CORPA_EXPORT_SYNTHETIC_KIT == "1" then
	prompt:Destroy()
	fs.writeDir("build")
	fs.writeFile("build/lobby-maintenance-fixture.rbxm", R.serializeModel({ runtime }))
end
print(
	"Maintenance fixture OK: eight protected approaches; "
		.. n
		.. " rejected surveys; real native Parts="
		.. parts
		.. "; shared indicators, cleanup, no collision, no scripts."
)
