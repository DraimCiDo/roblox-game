--!nocheck
-- Robux offers: config consistency and the effect of paid offers on the economy.
--   lune run tests/monetization.luau

local Harness = require("./harness")

local Catalog = Harness.require("ReplicatedStorage.Shared.Catalog")
local Monetization = Harness.require("ReplicatedStorage.Shared.Config.Monetization")
local Economy = Harness.require("ServerScriptService.Server.Economy.Economy")

local checks = 0

local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local kinds = { pass = true, coins = true, effect = true }
local keys: { [string]: boolean } = {}
local ids: { [number]: boolean } = {}
for _, offer in Monetization.Offers do
	expect(not keys[offer.Key], `offer key {offer.Key} is unique`)
	keys[offer.Key] = true
	expect(kinds[offer.Kind], `offer {offer.Key} has a known kind`)
	expect(offer.Id >= 0 and offer.Id == math.floor(offer.Id), `offer {offer.Key} has a whole non-negative id`)
	if offer.Id > 0 then
		expect(not ids[offer.Id], `offer {offer.Key} does not share an id`)
		ids[offer.Id] = true
	end
	expect(offer.Robux > 0, `offer {offer.Key} has a price`)
	expect(Monetization.find(offer.Key) == offer, `offer {offer.Key} is found by key`)
	if offer.Kind == "coins" then
		expect((offer.Orders or 0) > 0, `coin pack {offer.Key} grants orders`)
	elseif offer.Kind == "effect" then
		local effect = offer.Effect and Catalog.dropEffect(offer.Effect)
		expect(effect ~= nil, `offer {offer.Key} unlocks an existing drop effect`)
		expect(effect.Spots == nil, `offer {offer.Key} does not sell a milestone reward`)
	end
end
expect(Monetization.find("missing") == nil, "an unknown key finds nothing")
for _, offer in Monetization.Offers do
	expect(Monetization.available(offer) == (offer.Id > 0), `offer {offer.Key} is for sale only with an id`)
end

-- Passes change the economy by exactly the configured amounts.
local function player(passes)
	return { Coins = 0, Earned = 0, Opened = 0, Perks = {}, Collections = {}, Displays = {}, Passes = passes }
end
local item = { Id = "a", Kind = next(Catalog.Items), Quality = 60 }
local plain = Economy.price(player({}), item)
local vip = Economy.price(player({ vip = true }), item)
expect(vip > plain, "VIP raises the sale price")
expect(Economy.orderSlots(player({})) == 1, "one order slot without perks")
expect(Economy.orderSlots(player({ orderSlot = true })) == 1 + Monetization.OrderSlots, "the pass adds slots")
local perks = player({ orderSlot = true })
perks.Perks.orders = 2
expect(Economy.orderSlots(perks) == 3 + Monetization.OrderSlots, "pass slots add to perk slots")

-- A coin pack follows the player level instead of a fixed amount.
local early, late = player({}), player({})
late.Opened = 3000
expect(Economy.orderPrice(late) > Economy.orderPrice(early), "order price grows with the level")

print(`monetization OK: {checks} checks`)
