--!strict
local Roblox = require("@lune/roblox")
local Vector3, CFrame = Roblox.Vector3, Roblox.CFrame
local fs, luau = require("@lune/fs"), require("@lune/luau")
local function params()
	return {}
end
local Spawn = luau.load(
	fs.readFile("src/server/World/SectorOneSpawn.luau"),
	{
		environment = {
			Vector3 = Vector3,
			CFrame = CFrame,
			RaycastParams = { new = params },
			OverlapParams = { new = params },
		},
	}
)()

local count = 0
local function check(fn)
	fn()
	count += 1
end
local function near(a, b)
	assert(math.abs(a - b) < 0.00002, tostring(a) .. " differs from " .. tostring(b))
end
local function instance(name, class, children)
	local object = { Name = name, Class = class, Children = children or {}, Anchored = true, CanCollide = true }
	function object:IsA(checkName)
		return self.Class == checkName or (self.Class == "Part" and checkName == "BasePart")
	end
	function object:GetChildren()
		return self.Children
	end
	return object
end
local function marker(position)
	local object = instance("FixtureGuide", "Part")
	object.Position = position
	object.Size = Vector3.new(1.7, 0.05, 3)
	object.CFrame = CFrame.new(position)
	return object
end
local layout = {
	MarkerCenters = { Vector3.new(20, 1.6, 22), Vector3.new(20, 1.6, 38) },
	MarkerName = "FixtureGuide",
	MarkerParent = { "FixtureHub", "FixtureGuides" },
	MarkerSize = Vector3.new(1.7, 0.05, 3),
	Inward = Vector3.xAxis,
	FloorPath = { "FixtureHub", "FixtureFloor", "FixtureSupport" },
	FloorY = 1.5,
}
local function fixture()
	local one = marker(layout.MarkerCenters[1])
	local two = marker(layout.MarkerCenters[2])
	local decoy = marker(Vector3.new(60, 1.6, 22))
	local hub = instance("FixtureGuides", "Folder", { decoy, two, one })
	local floor = instance("FixtureSupport", "Part")
	local source = instance("FixtureFloor", "Folder", { floor })
	local chamber = instance("FixtureHub", "Model", { hub, source })
	return instance("Workspace", "Workspace", { chamber }), hub, source, floor, one, two
end

check(function()
	assert(Spawn.allowed(true, true, true, 0, nil))
	assert(Spawn.allowed(true, true, true, 0, false))
	assert(not Spawn.allowed(false, true, true, 0, false))
	assert(not Spawn.allowed(true, false, true, 0, false))
	assert(not Spawn.allowed(true, true, false, 0, false))
	assert(not Spawn.allowed(true, true, true, 42, false))
	assert(not Spawn.allowed(true, true, true, 0, true))
	assert(not Spawn.allowed(true, true, true, 0, "false"))
end)
check(function()
	local world, _, _, floor = fixture()
	local target = assert(Spawn.target(world, layout))
	near(target.X, 20)
	near(target.Z, 30)
	near(target.LookX, 1)
	near(target.LookZ, 0)
	assert(Spawn.findFloor(world, layout) == floor)
end)
check(function()
	local world, hub, _, _, one = fixture()
	table.insert(hub.Children, marker(one.Position))
	assert(not Spawn.target(world, layout), "ambiguous same-name same-position part should fail closed")
end)
check(function()
	local world, _, _, _, _, two = fixture()
	two.Size = Vector3.new(2, 0.05, 3)
	assert(not Spawn.target(world, layout), "changed marker geometry")
end)
check(function()
	local world, _, _, _, one = fixture()
	one.Position += Vector3.new(0.15, 0, 0)
	assert(not Spawn.target(world, layout), "moving marker cannot change spawn")
end)
check(function()
	local world, hub, _, _, one = fixture()
	one.Anchored = false
	table.insert(hub.Children, instance("Nested", "Model", { marker(one.Position) }))
	assert(not Spawn.target(world, layout), "nested marker or unanchored original cannot qualify")
end)
check(function()
	local world, _, source, floor = fixture()
	floor.CanCollide = false
	assert(not Spawn.findFloor(world, layout))
	floor.CanCollide = true
	table.insert(source.Children, instance(floor.Name, "Part"))
	assert(not Spawn.findFloor(world, layout))
end)
check(function()
	local _, _, _, floor = fixture()
	local hit = {
		Instance = floor,
		Position = Vector3.new(20, 1.5, 30),
		Normal = Vector3.yAxis,
	}
	assert(Spawn.support(hit, floor, layout.FloorY))
	assert(not Spawn.support(hit, instance("NotTheSupport", "Part"), layout.FloorY))
	hit.Normal = Vector3.xAxis
	assert(not Spawn.support(hit, floor, layout.FloorY))
	hit.Normal = Vector3.yAxis
	hit.Position += Vector3.new(0, 0.2, 0)
	assert(not Spawn.support(hit, floor, layout.FloorY))
end)
check(function()
	local _, _, _, _, one, two = fixture()
	assert(not Spawn.midpoint(one.Position, two.Position, 0, 1))
	assert(not Spawn.midpoint(one.Position, one.Position, -1, 0))
	local reversed = assert(Spawn.midpoint(two.Position, one.Position, -1, 0))
	near(reversed.LookX, -1)
end)
local function physicalWorld()
	local world, _, _, floor = fixture()
	world.rays = 0
	function world:FindFirstChild()
		return self.conflict and {} or nil
	end
	function world:Raycast(origin, direction, rayParams)
		assert(direction == Vector3.new(0, -0.5, 0) and rayParams.RespectCanCollide == true)
		self.rays += 1
		return if self.badRay == self.rays
			then nil
			else {
				Instance = floor,
				Position = Vector3.new(origin.X, 1.5, origin.Z),
				Normal = Vector3.yAxis,
			}
	end
	function world:GetPartBoundsInBox(center, size, overlapParams)
		assert(
			center.Position.Y - size.Y / 2 >= 1.59 and size == Vector3.new(3, 5, 3) and overlapParams.RespectCanCollide
		)
		return if self.blocked then { {} } else {}
	end
	function world:Blockcast(_, size, direction, rayParams)
		assert(size == Vector3.new(3, 5, 3) and direction == Vector3.new(0, -0.06, 0) and rayParams.RespectCanCollide)
		return self.blockcast and {} or nil
	end
	return world
end
check(function()
	local world = physicalWorld()
	local pose, reason = Spawn.preflight(world, layout)
	assert(pose and not reason and world.rays == 9)
	near(pose.Position.X, 20)
	near(pose.Position.Y, 1.5)
	near(pose.Position.Z, 30)
	near(pose.LookVector.X, 1)
	near(pose.LookVector.Z, 0)
end)
check(function()
	local world = physicalWorld()
	world.badRay = 9
	assert(not Spawn.preflight(world, layout))
end)
check(function()
	for _, hazard in { "blocked", "blockcast", "conflict" } do
		local world = physicalWorld()
		world[hazard] = true
		local result, issue = Spawn.preflight(world, layout)
		assert(not result and issue)
	end
end)

local function signal()
	local callbacks = {}
	local object = {}
	function object:Connect(callback)
		callbacks[callback] = true
		return {
			Disconnect = function()
				callbacks[callback] = nil
			end,
		}
	end
	function object:Once(callback)
		local link
		link = self:Connect(function(...)
			link:Disconnect()
			callback(...)
		end)
		return link
	end
	function object:fire(...)
		for callback in table.clone(callbacks) do
			if callbacks[callback] then
				callback(...)
			end
		end
	end
	return object
end
local function harness()
	local fake = { Queue = {}, Warnings = {}, Info = {}, Spawns = {}, Valid = true, OriginalUsable = true }
	fake.Original = { Name = "authored global spawn" }
	local players =
		{ CharacterAutoLoads = true, RespawnTime = 5, PlayerAdded = signal(), PlayerRemoving = signal(), Present = {} }
	function players:GetPlayers()
		return table.clone(self.Present)
	end
	fake.Players = players
	function fake:next()
		local item = assert(table.remove(self.Queue, 1), "expected a queued task")
		item.Run()
		return item.Delay
	end
	function fake:add(alreadyLoaded)
		local player = { Parent = players, CharacterAdded = signal(), Loads = {} }
		function player:makeCharacter()
			local humanoid = { Died = signal() }
			local character = {
				FindFirstChildOfClass = function(_, class)
					assert(class == "Humanoid")
					return humanoid
				end,
				Humanoid = humanoid,
			}
			self.Character = character
			self.CharacterAdded:fire(character)
		end
		function player:LoadCharacterAsync()
			assert(not players.CharacterAutoLoads, "must hold engine auto spawn before load")
			table.insert(self.Loads, self.RespawnLocation)
			if self.Fail then
				self.Fail = false
				error("simulated failure")
			end
			self:makeCharacter()
		end
		if alreadyLoaded then
			player:makeCharacter()
		end
		table.insert(players.Present, player)
		players.PlayerAdded:fire(player)
		return player
	end
	function fake:remove(player)
		table.remove(players.Present, table.find(players.Present, player))
		player.Parent = nil
		players.PlayerRemoving:fire(player)
	end
	function fake:start(allowed)
		return Spawn.startController({
			Players = players,
			Original = self.Original,
			Allowed = function()
				return allowed
			end,
			OriginalUsable = function()
				return self.OriginalUsable
			end,
			Prepare = function()
				if not self.Valid then
					return nil, "bad fixture floor"
				end
				return CFrame.new()
			end,
			MakeSpawn = function()
				local instance = {
					Name = "west",
					Destroy = function(object)
						object.Destroyed = true
					end,
				}
				table.insert(self.Spawns, instance)
				return instance
			end,
			After = function(time, f)
				table.insert(self.Queue, { Delay = time, Run = f })
			end,
			Warn = function(msg)
				table.insert(self.Warnings, msg)
			end,
			Info = function(msg)
				table.insert(self.Info, msg)
			end,
		})
	end
	return fake
end

check(function()
	local fake = harness()
	assert(not fake:start(false) and fake.Players.CharacterAutoLoads)
	fake.Valid = false
	assert(not fake:start(true) and fake.Players.CharacterAutoLoads and #fake.Warnings == 1)
end)
check(function()
	local fake = harness()
	fake.Players.CharacterAutoLoads = false
	assert(not fake:start(true) and #fake.Queue == 0 and #fake.Warnings == 1)
end)
check(function()
	local fake = harness()
	assert(fake:start(true))
	local player = fake:add()
	assert(fake:next() == 0)
	assert(player.Loads[1] == fake.Spawns[1] and fake.Spawns[1].Destroyed)
	assert(player.RespawnLocation == nil)
	player.Character.Humanoid.Died:fire()
	assert(fake:next() == 5)
	assert(player.Loads[2] == fake.Spawns[2] and fake.Spawns[2].Destroyed)
end)
check(function()
	local fake = harness()
	local player = fake:add(true)
	assert(fake:start(true) and #player.Loads == 0 and #fake.Queue == 0 and #fake.Warnings == 1)
	player.Character.Humanoid.Died:fire()
	fake:next()
	assert(player.Loads[1] == fake.Spawns[1])
end)
check(function()
	local fake = harness()
	assert(fake:start(true))
	local player = fake:add()
	fake.Valid = false
	fake:next()
	assert(
		player.Loads[1] == fake.Original and player.RespawnLocation == nil and #fake.Spawns == 0 and #fake.Warnings == 1
	)
end)
check(function()
	local fake = harness()
	assert(fake:start(true))
	local first, second = fake:add(), fake:add()
	fake:next()
	fake:next()
	assert(first.Loads[1] == fake.Original and second.Loads[1] == fake.Original and #fake.Spawns == 0)
	fake:remove(second)
	first.Character.Humanoid.Died:fire()
	fake:next()
	assert(first.Loads[2] == fake.Original and #fake.Spawns == 0)
end)
check(function()
	local fake = harness()
	assert(fake:start(true))
	local player = fake:add()
	player.Fail = true
	fake:next()
	assert(fake.Spawns[1].Destroyed and player.RespawnLocation == nil and #fake.Queue == 1)
	assert(fake:next() == 0.25)
	assert(player.Loads[2] == fake.Original and #fake.Spawns == 1 and #fake.Queue == 0)
end)
check(function()
	local fake = harness()
	assert(fake:start(true))
	local player = fake:add()
	fake:remove(player)
	fake:next()
	assert(#player.Loads == 0 and #fake.Spawns == 0)
end)
check(function()
	local fake = harness()
	assert(fake:start(true))
	local player = fake:add()
	player:makeCharacter() -- A late engine spawn must not be overwritten with a second character.
	fake:next()
	assert(#player.Loads == 0 and #fake.Spawns == 0)
end)
check(function()
	local main = fs.readFile("src/server/Main.server.luau")
	local branch = assert(main:find("if ExternalScene.Enabled then", 1, true))
	local launch = assert(main:find("SectorOneSpawn.start(ExternalScene.Enabled, anchors.Spawn, Site.Spawn)", 1, true))
	local remotes = assert(main:find("Remotes.init(true, allowAdmin)", 1, true))
	assert(branch < launch and launch < remotes)
	assert(not fs.readFile("src/server/World/SectorOneSpawn.luau"):find("PivotTo", 1, true))
end)

print(`sector-one native spawn: {count} cases passed`)
