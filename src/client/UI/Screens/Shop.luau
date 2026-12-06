--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
local Types = require(ReplicatedStorage.Shared.Types)
local Components = require(script.Parent.Parent.Components)
local Icons = require(script.Parent.Parent.Icons)
local Style = require(script.Parent.Parent.Style)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local Format = require(ReplicatedStorage.Shared.Util.Format)

-- Robux shop: lists the offers that have an id in Config/Monetization. The server opens the purchase window.
local Shop = {}

local GROUPS = {
	{ Kind = "pass", Heading = Texts.shopPasses },
	{ Kind = "coins", Heading = Texts.shopCoins },
	{ Kind = "effect", Heading = Texts.shopEffects },
}

local function owned(data: Types.View, offer: Monetization.Offer): boolean
	if offer.Kind == "pass" then
		return data.Passes[offer.Key] == true
	elseif offer.Kind == "effect" and offer.Effect then
		return data.Effects[offer.Effect] == true
	end
	return false
end

function Shop.render(data: Types.View): ()
	local shown = 0
	for _, group in GROUPS do
		local first = true
		for _, offer in Monetization.Offers do
			if offer.Kind == group.Kind and Monetization.available(offer) then
				if first then
					Components.heading(group.Heading)
					first = false
				end
				shown += 1
				local have = owned(data, offer)
				local icon: Icons.IconName = if offer.Kind == "coins"
					then "coin"
					elseif offer.Kind == "effect" then "sparkle"
					else "star"
				Components.row({
					Name = offer.Name,
					Icon = icon,
					Details = offer.Details,
					Tint = if offer.Kind == "coins" then Style.Amber else Style.Cyan,
					Caption = if have then Texts.shopOwned else Format(Texts.shopPrice, { price = offer.Robux }),
					Enabled = not have,
					Tone = "reward",
					FocusKey = offer.Key,
					Callback = function()
						Components.send("shopBuy", offer.Key)
					end,
				})
			end
		end
	end
	if shown == 0 then
		Components.paragraph(Texts.shopEmpty)
	end
end

return Shop
