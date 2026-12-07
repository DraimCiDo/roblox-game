--!nocheck
-- Beginner protection: early containers rarely lose money, later ones keep the plain odds.
--   lune run tests/startprotection.luau

local Harness = require("./harness")

local Balance = Harness.require("ServerScriptService.Server.Config.Balance")
local Economy = Harness.require("ServerScriptService.Server.Economy.Economy")

local checks = 0

local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local TRIALS = 4000

-- Share of opened boxes whose items sell for less than the order price.
local function lossRate(opened: number): number
	local losses = 0
	for _ = 1, TRIALS do
		local data = { Coins = 0, Earned = 0, Opened = opened, Perks = {}, Collections = {}, Displays = {}, Passes = {} }
		local order = Economy.newOrder(data, true)
		Economy.open(order, data)
		local value = 0
		for _, drop in order.Loot do
			value += Economy.price(data, drop.Item)
		end
		if value < Economy.orderPrice(data) then
			losses += 1
		end
	end
	return losses / TRIALS
end

local last = Balance.StartProtection.Opens
expect(Economy.protected({ Opened = 0 }), "a new player is protected")
expect(Economy.protected({ Opened = last - 1 }), "the last protected container")
expect(not Economy.protected({ Opened = last }), "protection ends after the configured count")

local early = lossRate(0)
local plain = lossRate(last)
expect(plain > 0.15, `without protection about a quarter of boxes lose ({plain})`)
expect(early < plain / 2, `protection at least halves the losses ({early} vs {plain})`)

print(`startprotection OK: {checks} checks (loss {early} vs {plain})`)
