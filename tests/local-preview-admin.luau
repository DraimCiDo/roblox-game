--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Policy = require("../src/shared/Util/LocalAdminPolicy")
local AdminProfile = require("../src/shared/Config/LocalPreviewAdmin")

assert(AdminProfile.Enabled == false)
assert(Policy.available(true, true, true, 0, nil))
assert(Policy.available(true, true, true, 0, false))
assert(not Policy.available(false, true, true, 0, nil))
assert(not Policy.available(true, false, true, 0, nil))
assert(not Policy.available(true, true, false, 0, nil))
assert(not Policy.available(true, true, true, 123, nil))
assert(not Policy.available(true, true, true, 0, true))
assert(not Policy.available(true, true, true, 0, "false"))
for _, command in { "hello", "coins", "level", "order", "perks" } do
	assert(Policy.approvedCommand(command))
end
for _, command in { "buy", "shopBuy", "save", "teleport", "grantAdmin", "kick" } do
	assert(not Policy.approvedCommand(command))
end

local function signal()
	local callbacks = {}
	return {
		Connect = function(_, callback)
			table.insert(callbacks, callback)
		end,
		Fire = function(_, ...)
			for _, callback in callbacks do
				callback(...)
			end
		end,
	}
end

local flags = { Scene = { Enabled = true }, Admin = { Enabled = true }, Studio = true, Cloud = nil }
local players = { PlayerRemoving = signal() }
local approved = { UserId = 987654321, Parent = players }
local rejected = { UserId = 111222333, Parent = players }
local studioGuest = { UserId = -1, Parent = players }
local testRules = { Admins = { approved.UserId } }
local sessions = {
	[approved] = { Initialized = true, Plot = { Mode = "External" } },
	[rejected] = { Initialized = true, Plot = { Mode = "External" } },
	[studioGuest] = { Initialized = true, Plot = { Mode = "External" } },
}
local profile = {}
local loaded = true
local worldTime = 0
local nextTimeStep = 1
local applied, replies, studioOverrides, viewSyncs = {}, {}, {}, 0
local outbound = {
	OnServerEvent = signal(),
	FireClient = function(_, who, flag, detail)
		table.insert(replies, { who, flag, detail })
	end,
}
local storage = {
	Shared = {
		Network = { Remotes = "Remotes" },
		Types = "Types",
		Config = { LocalScenePreview = "Scene", LocalPreviewAdmin = "Admin" },
		Util = { LocalAdminPolicy = "Policy" },
	},
}
function storage:FindFirstChild()
	return nil
end
local world = {
	GetAttribute = function(_, name)
		assert(name == "UseCloudDataInStudio")
		return flags.Cloud
	end,
	GetServerTimeNow = function()
		worldTime += nextTimeStep
		return worldTime
	end,
}
local fixtureGame = {
	PlaceId = 0,
	GetService = function(_, name)
		if name == "Workspace" then
			return world
		end
		if name == "Players" then
			return players
		end
		if name == "RunService" then
			return {
				IsStudio = function()
					return flags.Studio
				end,
			}
		end
		assert(name == "ReplicatedStorage")
		return storage
	end,
}
local remotes = {
	Events = { Admin = "Admin" },
	event = function(event)
		assert(event == "Admin")
		return outbound
	end,
}
local deps = {
	Remotes = remotes,
	Types = {},
	Scene = flags.Scene,
	Admin = flags.Admin,
	Policy = Policy,
	AdminLogic = {
		isAdmin = function(id, inStudio, ids)
			table.insert(studioOverrides, inStudio)
			return inStudio or table.find(ids, id) ~= nil
		end,
		apply = function(data, command, argument)
			assert(data == profile)
			table.insert(applied, { command, argument })
			return true, command
		end,
	},
	State = { sessions = sessions },
	View = {
		sync = function(who, session)
			assert(who == approved and session == sessions[approved])
			viewSyncs += 1
		end,
	},
	Rules = testRules,
	Data = {
		Get = function()
			return if loaded then profile else nil
		end,
		Update = function(_, who, mutate)
			assert(who == approved)
			mutate(profile)
		end,
	},
}
local serverEnv = {
	game = fixtureGame,
	script = {
		Parent = {
			PlayerDataService = "Data",
			Parent = {
				Config = { Rules = "Rules" },
				Gameplay = { AdminLogic = "AdminLogic", State = "State", View = "View" },
			},
		},
	},
	require = function(key)
		return assert(deps[key], tostring(key))
	end,
}
local backend = luau.load(fs.readFile("src/server/Services/AdminService.luau"), { environment = serverEnv })()
backend:Start()
local function send(who, name, arg)
	outbound.OnServerEvent:Fire(who, name, arg)
end
send(rejected, "hello")
send(studioGuest, "hello")
send(rejected, "coins", "100")
assert(#replies == 0 and #applied == 0 and studioOverrides[1] == false)
fixtureGame.PlaceId = 3377777
send(approved, "hello")
send(approved, "coins", "100")
assert(#replies == 0 and #applied == 0)
fixtureGame.PlaceId = 0
flags.Studio = false
send(approved, "hello")
assert(#replies == 0)
flags.Studio = true
flags.Cloud = true
send(approved, "hello")
assert(#replies == 0)
flags.Cloud = nil
flags.Admin.Enabled = false
send(approved, "hello")
assert(#replies == 0)
flags.Admin.Enabled = true
flags.Scene.Enabled = false
send(approved, "hello")
assert(#replies == 0)
flags.Scene.Enabled = true
loaded = false
send(approved, "hello")
assert(#replies == 0)
loaded = true
sessions[approved].Plot.Mode = "Legacy"
send(approved, "hello")
assert(#replies == 0)
sessions[approved].Plot.Mode = "External"
sessions[approved].Initialized = false
send(approved, "hello")
assert(#replies == 0)
sessions[approved].Initialized = true
send(approved, "hello")
assert(#replies == 1 and replies[1][1] == approved and replies[1][2] == "enabled")
send(approved, "shopBuy", "example")
send(approved, "save")
send(approved, "coins", { 5 })
assert(#replies == 1 and #applied == 0)
for _, command in { "coins", "level", "order", "perks" } do
	send(approved, command, "ok")
end
assert(#applied == 4 and #replies == 5 and viewSyncs == 4)
nextTimeStep = 0.1
send(approved, "coins", "again")
assert(#replies == 5 and #applied == 4)
flags.Admin.Enabled = false
send(approved, "coins", "no-longer-eligible")
assert(#replies == 5 and #applied == 4)
print(
	"AdminService fixture: exact positive ID allowlist, local+cloud-off+session gating, command whitelist and rate limit"
)

local function clientFixture(aliases)
	local clientRemote = {
		OnClientEvent = signal(),
		hello = 0,
		FireServer = function(self, command)
			if command == "hello" then
				self.hello += 1
			end
		end,
	}
	local created = {}
	local instances = {
		new = function(class)
			local object = { Class = class, Activated = signal(), Triggered = signal() }
			table.insert(created, object)
			return object
		end,
	}
	local chat = {
		GetChildren = function()
			return aliases or {}
		end,
	}
	local env = setmetatable({
		game = {
			GetService = function(_, name)
				if name == "Players" then
					return { LocalPlayer = {
						WaitForChild = function()
							return {}
						end,
					} }
				end
				if name == "UserInputService" then
					return { InputBegan = signal() }
				end
				if name == "TextChatService" then
					return chat
				end
				assert(name == "ReplicatedStorage")
				return {
					Shared = {
						Catalog = "Catalog",
						Network = { Remotes = "Remotes" },
						Config = {
							LocalScenePreview = "Scene",
							LocalPreviewAdmin = "Admin",
						},
					},
				}
			end,
		},
		Instance = instances,
		UDim2 = {
			new = function()
				return {}
			end,
		},
		UDim = {
			new = function()
				return {}
			end,
		},
		Color3 = {
			new = function()
				return {}
			end,
			fromRGB = function()
				return {}
			end,
		},
		Enum = setmetatable({}, {
			__index = function()
				return setmetatable({}, {
					__index = function(_, key)
						return key
					end,
				})
			end,
		}),
		task = {
			spawn = function(fn)
				fn()
			end,
			wait = function() end,
		},
		require = function(name)
			if name == "Catalog" then
				return { Kinds = { "box" } }
			end
			if name == "Remotes" then
				return {
					Events = { Admin = "Admin" },
					event = function()
						return clientRemote
					end,
				}
			end
			assert(name == "Scene" or name == "Admin")
			return { Enabled = true }
		end,
	}, { __index = _G })
	local controller = luau.load(fs.readFile("src/client/Controllers/AdminController.luau"), { environment = env })()
	controller:Start()
	assert(clientRemote.hello > 0 and #created == 0)
	local function find(class, name)
		for _, object in created do
			if object.Class == class and (name == nil or object.Name == name) then
				return object
			end
		end
		return nil
	end
	return clientRemote, find
end
local remote, find = clientFixture()
assert(not find("TextChatCommand") and not find("TextButton", "AdminToggle"))
remote.OnClientEvent:Fire("result", "not a handshake")
assert(not find("TextChatCommand") and not find("TextButton", "AdminToggle"))
remote.OnClientEvent:Fire("enabled")
local frame = assert(find("Frame"))
local button = assert(find("TextButton", "AdminToggle"))
local chat = assert(find("TextChatCommand", "AdminCommand"))
assert(chat.PrimaryAlias == "/admin" and chat.Parent ~= nil and frame.Visible == false)
button.Activated:Fire()
assert(frame.Visible == true)
chat.Triggered:Fire()
assert(frame.Visible == false)
local old = {
	Name = "Existing",
	PrimaryAlias = "/help",
	SecondaryAlias = "/ADMIN",
	IsA = function()
		return true
	end,
}
local collisionRemote, collisionFind = clientFixture({ old })
collisionRemote.OnClientEvent:Fire("enabled")
assert(collisionFind("TextButton", "AdminToggle") and not collisionFind("TextChatCommand"))
print(
	"AdminController fixture: no unauthorized button or alias, authorized button+chat toggle, existing alias preserved"
)

local calls = {}
storage.Shared.Loader = "Loader"
local authoredSpawn = {}
deps.ExternalScene = {
	Enabled = true,
	validate = function()
		return if fixtureGame.PlaceId == 0 then { Spawn = authoredSpawn } else nil
	end,
}
deps.Site = {}
deps.SectorOneSpawn = {
	start = function(enabled, spawn)
		assert(enabled and spawn == authoredSpawn)
		table.insert(calls, { "west", spawn })
	end,
}
deps.Loader = {
	load = function(_, allow)
		table.insert(calls, { "load", allow.AdminService })
	end,
}
remotes.init = function(isPreview, allowAdmin)
	assert(isPreview)
	table.insert(calls, { "remotes", allowAdmin })
end
local mainEnv = {
	game = fixtureGame,
	script = {
		Parent = {
			World = { ExternalScene = "ExternalScene", SectorOneSpawn = "SectorOneSpawn" },
			Config = { LocalPreviewSite = "Site" },
			Services = {},
		},
	},
	require = serverEnv.require,
	warn = function() end,
}
local runMain = luau.load(fs.readFile("src/server/Main.server.luau"), { environment = mainEnv })
flags.Admin.Enabled = false
runMain()
assert(
	#calls == 3 and calls[1][1] == "west" and calls[2][1] == "remotes" and calls[2][2] == false and calls[3][2] == false
)
flags.Admin.Enabled = true
runMain()
assert(
	#calls == 6 and calls[4][1] == "west" and calls[5][1] == "remotes" and calls[5][2] == true and calls[6][2] == true
)
fixtureGame.PlaceId = 23
runMain()
assert(#calls == 6, "published target cannot start local spawn, remotes or admin")
fixtureGame.PlaceId = 0
deps.ExternalScene.validate = function()
	return nil, "invalid scene"
end
runMain()
assert(#calls == 6)
print(
	"Integrated Main fixture: west starts first; false admin opt-in stays false, explicit local admin works, invalid/published scene abstains"
)
