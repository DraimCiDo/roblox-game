--!strict
-- Robux offers. Id is the Roblox asset id from Creator Hub (game pass id or developer product id).
-- An offer with Id = 0 is not created yet: it is hidden in the shop and can never be bought.
-- Robux is the price shown to the player; the real price is the one set in Creator Hub.
-- Kind "pass": owned forever, effect is applied by the server (see Perks of the pass below).
-- Kind "coins": developer product that grants Orders current container order prices.
-- Kind "effect": developer product that unlocks the drop effect with the key Effect.
export type Offer = {
	Key: string,
	Kind: "pass" | "coins" | "effect",
	Id: number,
	Robux: number,
	Name: string,
	Details: string,
	Orders: number?,
	Effect: string?,
}

local Monetization = {}

-- "VIP": added to the sale price bonus, like a perk (+0.15 = +15% of the base price).
Monetization.VipSaleBonus = 0.15
-- "Order slot": extra active order slots.
Monetization.OrderSlots = 1
-- Receipts and purchase ids kept in a save to detect a repeated delivery.
Monetization.ReceiptHistory = 50

Monetization.Offers = {
	{
		Key = "vip",
		Kind = "pass",
		Id = 3740805015,
		Robux = 399,
		Name = "VIP",
		Details = "+15% к цене продажи всех находок.",
	},
	{
		Key = "orderSlot",
		Kind = "pass",
		Id = 3740805079,
		Robux = 249,
		Name = "Доп. слот заказа",
		Details = "Ещё один активный заказ одновременно.",
	},
	{
		Key = "autoCollect",
		Kind = "pass",
		Id = 3740805125,
		Robux = 199,
		Name = "Авто-сбор",
		Details = "Быстрый сбор добычи доступен сразу и из любой точки мира.",
	},
	{
		Key = "coinsSmall",
		Kind = "coins",
		Id = 3740804620,
		Robux = 49,
		Name = "Пакет монет: малый",
		Details = "Монеты на 5 заказов по текущей цене.",
		Orders = 5,
	},
	{
		Key = "coinsMedium",
		Kind = "coins",
		Id = 3740804716,
		Robux = 199,
		Name = "Пакет монет: средний",
		Details = "Монеты на 25 заказов по текущей цене.",
		Orders = 25,
	},
	{
		Key = "coinsLarge",
		Kind = "coins",
		Id = 3740804780,
		Robux = 699,
		Name = "Пакет монет: большой",
		Details = "Монеты на 100 заказов по текущей цене.",
		Orders = 100,
	},
	{
		Key = "effectConfetti",
		Kind = "effect",
		Id = 3740804823,
		Robux = 99,
		Name = "Эффект: Конфетти",
		Details = "Открывает эффект выпадения «Конфетти».",
		Effect = "confetti",
	},
	{
		Key = "effectFrost",
		Kind = "effect",
		Id = 3740804888,
		Robux = 129,
		Name = "Эффект: Ледяная пыль",
		Details = "Открывает эффект выпадения «Ледяная пыль».",
		Effect = "frost",
	},
	{
		Key = "effectGold",
		Kind = "effect",
		Id = 3740804951,
		Robux = 149,
		Name = "Эффект: Золотой дождь",
		Details = "Открывает эффект выпадения «Золотой дождь».",
		Effect = "gold",
	},
} :: { Offer }

local byKey: { [string]: Offer } = {}
for _, offer in Monetization.Offers do
	byKey[offer.Key] = offer
end

function Monetization.find(key: string): Offer?
	return byKey[key]
end

-- Extra order slots given by owned passes.
function Monetization.extraOrderSlots(passes: { [string]: boolean }): number
	return if passes.orderSlot then Monetization.OrderSlots else 0
end

-- Whether the offer was created in Creator Hub and can be sold.
function Monetization.available(offer: Offer): boolean
	return offer.Id > 0
end

return Monetization
