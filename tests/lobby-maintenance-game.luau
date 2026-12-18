--!strict
local r = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local h = require("./harness")
local function shared(name)
	return h.require("ReplicatedStorage.Shared." .. name)
end
local function server(name)
	return h.require("ServerScriptService.Server." .. name)
end
local function signal()
	local s = {}
	function s:Connect(cb)
		self.fire = cb
	end
	return s
end
local events = {}
local alive = {}
local signals = {}
local now = 100
local nextSeed = 17
local players = { PlayerRemoving = signal() }
local step = { Heartbeat = signal() }
local world = {
	GetServerTimeNow = function()
		return now
	end,
}
local remote = {
	FireClient = function(_, p, key, arg)
		events[p] = events[p] or {}
		events[p][key] = arg
	end,
}
local function tree()
	return setmetatable({}, {
		__index = function(_, k)
			return k
		end,
	})
end
local function pm(class)
	local o = {
		Name = class,
		SetAttribute = function(self, k, v)
			self[k] = v
		end,
		Triggered = signal(),
		IsA = function(_, s)
			return s == "BasePart"
		end,
		Destroy = function(self)
			self.Gone = true
		end,
	}
	table.insert(signals, o)
	return o
end
local profiles = {}
local site = { Root = {}, Tools = pm("Tools"), Ports = { { Anchor = pm("v1") }, { Anchor = pm("v2") } } }
site.Tools.Position = r.Vector3.zero
site.Ports[1].Anchor.Position = r.Vector3.new(12, 3, 0)
site.Ports[2].Anchor.Position = r.Vector3.new(25, 3, 0)
site.Leases = require("../src/server/World/LobbyAssignments").new(2, function(i, active)
	alive[i] = active
end)
local bind
local deps = {
	PipeJob = shared("Config.PipeJob"),
	PipePuzzle = shared("Util.PipePuzzle"),
	MopLogic = server("Gameplay.MopLogic"),
	PipeLogic = server("Gameplay.PipeLogic"),
	Rules = luau.load(
		fs.readFile("src/server/Config/Rules.luau"),
		{ environment = { Vector2 = r.Vector2, Vector3 = r.Vector3 } }
	)(),
	ExternalMaintenance = {
		near = function(p, part, d)
			return not p.Blocked and (p.Root.Position - part.Position).Magnitude <= d
		end,
		bind = function(_, _, cb)
			bind = cb
		end,
	},
	Maintenance = shared("Config.Texts.Maintenance"),
	Types = {},
	Format = function(k)
		return k
	end,
	Notices = tree(),
	Remotes = {
		event = function()
			return remote
		end,
		Events = { Interface = "event" },
	},
	Economy = {
		orderPrice = function()
			return 2500
		end,
	},
	PlayerDataService = {
		Get = function(_, p)
			return profiles[p]
		end,
	},
	Audio = { to = function() end, at = function() end },
	Hall = {
		isFree = function()
			error("random-floor path called")
		end,
	},
	Pipes = {
		equip = function(c)
			local o = pm("Wrench")
			o.Parent = c
			return o
		end,
		station = function()
			error("legacy station")
		end,
		leak = function()
			error("legacy floor leak")
		end,
	},
}
local paths = {
	Parent = {
		MopLogic = "MopLogic",
		PipeLogic = "PipeLogic",
		Parent = {
			Services = tree(),
			Economy = tree(),
			Config = tree(),
			World = tree(),
			Visuals = tree(),
			Network = tree(),
		},
	},
}
local rep = {
	Shared = {
		Config = {
			MopJob = "MopJob",
			PipeJob = "PipeJob",
			Texts = { Notices = "Notices", Maintenance = "Maintenance" },
		},
		Network = tree(),
		Types = "Types",
		Catalog = "Catalog",
		Util = tree(),
	},
}
local services = { Players = players, RunService = step, Workspace = world, ReplicatedStorage = rep }
local function load(src)
	return luau.load(fs.readFile(src), {
		debugName = src,
		environment = {
			Color3 = r.Color3,
			Vector3 = r.Vector3,
			Vector2 = r.Vector2,
			Enum = r.Enum,
			CFrame = r.CFrame,
			Instance = { new = pm },
			game = {
				GetService = function(_, k)
					return services[k]
				end,
			},
			require = function(key)
				return assert(deps[key], key)
			end,
			script = paths,
			Random = {
				new = function()
					return {
						NextNumber = function()
							return 99
						end,
						NextInteger = function()
							nextSeed += 1
							return nextSeed
						end,
					}
				end,
			},
		},
	})()
end
local pipe = load("src/server/Gameplay/Pipes.luau")
local notices = {}
pipe.Start(r.Vector3.zero, 0, function(p, msg)
	notices[p] = msg
end, site)
local toggle
for _, s in signals do
	if s.Name == "PipeStation" then
		toggle = s.Triggered.fire
		assert(s.RequiresLineOfSight)
	end
end
local function player()
	local p = { Parent = players, DisplayName = "QA", Root = pm("Root"), Character = {} }
	p.Root.Position = r.Vector3.zero
	function p.Character:FindFirstChild(n)
		return if n == "HumanoidRootPart" then p.Root else nil
	end
	function p.Character:GetAttribute(k)
		return self[k]
	end
	function p.Character:SetAttribute(k, val)
		self[k] = val
	end
	profiles[p] = { Mop = { HourStart = 0, HourEarned = 0 }, Pipes = { Fixed = 0, Upgrades = {} }, Coins = 0 }
	return p
end
local a, b, c = player(), player(), player()
a.Root.Position = r.Vector3.new(0, 30, 0)
toggle(a)
assert(not site.Leases.current(a))
a.Root.Position = r.Vector3.zero
a.Blocked = true
toggle(a)
assert(not site.Leases.current(a))
a.Blocked = false
toggle(a)
toggle(b)
toggle(c)
assert(site.Leases.current(a) == 1 and site.Leases.current(b) == 2 and site.Leases.current(c) == 1)
a.Root.Position = site.Ports[2].Anchor.Position
bind(a, 2)
assert(not events[a].pipeOpen)
a.Root.Position = site.Ports[1].Anchor.Position
bind(a, 1)
local payload = assert(events[a].pipeOpen)
local puzzle = deps.PipePuzzle.generate(payload.Seed, payload.Size, payload.Rusty)
local answer = deps.PipePuzzle.startRots(puzzle)
for _, i in puzzle.Route do
	answer[i] = puzzle.Tiles[i].Solved
end
answer = deps.PipePuzzle.encode(answer)
assert(not pipe.submit(a, profiles[a], answer) and profiles[a].Coins == 0)
bind(a, 1)
now += 30
a.Blocked = true
assert(not pipe.submit(a, profiles[a], answer) and profiles[a].Coins == 0)
a.Blocked = false
bind(a, 1)
now += 30
assert(pipe.submit(a, profiles[a], answer))
assert(profiles[a].Pipes.Fixed == 1 and profiles[a].Coins == 40)
assert(not pipe.submit(a, profiles[a], answer))
assert(profiles[a].Coins == 40 and profiles[b].Coins == 0 and profiles[c].Coins == 0)
assert(alive[1] and site.Leases.current(c) == 1)
b.Root.Position = site.Ports[2].Anchor.Position
bind(b, 2)
assert(events[b].pipeOpen)
pipe.cancel(b)
assert(not events[b].pipeOpen and site.Leases.current(b) == 2)
players.PlayerRemoving.fire(a)
players.PlayerRemoving.fire(b)
assert(not alive[2] and alive[1] and site.Leases.current(c) == 1)
c.Root.Position = r.Vector3.zero
toggle(c)
assert(not alive[1] and not site.Leases.current(c))
print(
	"External Pipes.Start fixture OK: three players/two wall valves, denied remote/replay/through-wall, one native payout, cancel, leave, return tool."
)

local mopSpots = {}
local mopHead = pm("Насадка")
mopHead.Position = r.Vector3.new(0, 0.4, 0)
deps.MopJob = shared("Config.MopJob")
deps.Catalog = {}
deps.Dirt = {
	spawn = function(_parent, at)
		table.insert(mopSpots, at)
		local model = pm("Spot")
		model.Parent = site.Root
		return { Model = model, Center = at, Marker = pm("Halo"), Chunks = { { Model = pm("dirt"), Position = at } } }
	end,
}
deps.Mop = {
	equip = function(character, brush)
		assert(brush == true)
		local tool = pm("Broom")
		tool.Parent = character
		tool.GetChildren = function()
			return { mopHead }
		end
		mopHead.Color = r.Color3.new(1, 1, 1)
		return tool, mopHead
	end,
}
site.Broom = pm("Pail")
site.Bucket = site.Broom
site.Broom.Position = r.Vector3.new(4, 1.3, 1)
site.Pads = { r.CFrame.new(12, 0, 8), r.CFrame.new(14, 0, 12) }
local mop = load("src/server/Gameplay/Mop.luau")
assert(mop.Start(site.Broom.Position, function() end, function() end, site) == 0)
local mopToggle
for _, s in signals do
	if s.Name == "MopStation" then
		assert(s.LobbyBroom and s.RequiresLineOfSight)
		mopToggle = s.Triggered.fire
	end
end
local m = player()
profiles[m].Mop.Upgrades = {}
profiles[m].Mop.Spots = 0
m.Root.Position = site.Broom.Position
m.Character.Repairing = true
mopToggle(m)
assert(#mopSpots == 0)
m.Character.Repairing = nil
m.Blocked = true
mopToggle(m)
assert(#mopSpots == 0)
m.Blocked = false
mopToggle(m)
assert(
	m.Character.Mopping and mopSpots[1] == site.Pads[1].Position and events[m].mopState.Bucket == site.Bucket.Position
)
mopToggle(m)
assert(not m.Character.Mopping and not events[m].mopState)
mopToggle(m)
assert(mopSpots[2] == site.Pads[2].Position)
players.PlayerRemoving.fire(m)
assert(not m.Character.Mopping and not events[m].mopState and profiles[m].Coins == 0)
print(
	"External Mop.Start fixture OK: bucket pickup, mutual exclusion, blocked use, surveyed pads only, return and player cleanup."
)
