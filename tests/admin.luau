--!nocheck
-- Test admin commands: rights and the data changes of every command.
--   lune run tests/admin.luau

local Harness = require("./harness")

local Catalog = Harness.require("ReplicatedStorage.Shared.Catalog")
local GameConfig = Harness.require("ReplicatedStorage.Shared.Config.GameConfig")
local AdminLogic = Harness.require("ServerScriptService.Server.Gameplay.AdminLogic")

local checks = 0
local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local function fresh()
	local data =
		{ Coins = 10, Earned = 0, Opened = 0, Perks = {}, Orders = {}, Collections = {}, Displays = {}, Passes = {} }
	return data
end

-- Rights: Studio or a listed UserId; an empty list means nobody in a live server.
expect(AdminLogic.isAdmin(5, true, {}), "everyone is admin in Studio")
expect(AdminLogic.isAdmin(5, false, { 1, 5 }), "listed UserId is admin")
expect(not AdminLogic.isAdmin(6, false, { 1, 5 }), "unlisted UserId is not admin")
expect(not AdminLogic.isAdmin(5, false, {}), "empty list gives nobody rights")

-- coins
local data = fresh()
local ok = AdminLogic.apply(data, "coins", "500")
expect(ok and data.Coins == 510, "coins are added")
for _, bad in { "0", "-5", "1.5", "nan", "inf", "abc", "1e12" } do
	local before = data.Coins
	expect(not AdminLogic.apply(data, "coins", bad) and data.Coins == before, `coins rejects {bad}`)
end
expect(not AdminLogic.apply(data, "coins", nil), "coins needs an argument")
AdminLogic.apply(data, "coins", "1000000000")
expect(data.Coins == 1_000_000_000, "coins are capped")

-- level sets Opened to the level threshold
data = fresh()
ok = AdminLogic.apply(data, "level", "8")
expect(ok and Catalog.level(data.Opened) == 8, "level 8 reached")
expect(not AdminLogic.apply(data, "level", "0"), "level 0 rejected")
expect(not AdminLogic.apply(data, "level", tostring(#Catalog.Levels + 1)), "level above the last rejected")

-- order queues the requested kind
data = fresh()
for _, kind in Catalog.Kinds do
	ok = AdminLogic.apply(data, "order", kind)
	expect(ok and data.Orders[#data.Orders].Kind == kind, `order {kind}`)
end
expect(not AdminLogic.apply(data, "order", "bogus") and #data.Orders == #Catalog.Kinds, "unknown kind rejected")

-- perks
data = fresh()
AdminLogic.apply(data, "perks", "max")
for _, perk in Catalog.Perks do
	expect(data.Perks[perk.Key] == #perk.Costs, `perk {perk.Key} maxed`)
end
AdminLogic.apply(data, "perks", "none")
expect(next(data.Perks) == nil, "perks cleared")
expect(not AdminLogic.apply(data, "perks", "all"), "unknown perks argument rejected")

expect(not AdminLogic.apply(fresh(), "reset", nil), "unknown command rejected")
expect(GameConfig.DefaultData.Coins ~= nil, "default data loaded")

print(`admin OK: {checks} checks`)
