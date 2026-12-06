--!strict
-- Robux purchases: game passes (ownership is checked on join) and developer products (ProcessReceipt).
-- A receipt is confirmed only after the grant reached the data store, and a repeated delivery of the same
-- PurchaseId is never granted twice.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Monetization = require(ReplicatedStorage.Shared.Config.Monetization)
local Types = require(ReplicatedStorage.Shared.Types)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Economy = require(script.Parent.Parent.Economy.Economy)
local State = require(script.Parent.Parent.Gameplay.State)
local View = require(script.Parent.Parent.Gameplay.View)
local Data = require(script.Parent.PlayerDataService)

local MonetizationService = {}

local passByKey: { [string]: Monetization.Offer } = {}
local productByKey: { [number]: Monetization.Offer } = {}
for _, offer in Monetization.Offers do
	if offer.Id > 0 then
		if offer.Kind == "pass" then
			passByKey[tostring(offer.Id)] = offer
		else
			productByKey[offer.Id] = offer
		end
	end
end

local function notify(player: Player, text: string, warning: boolean?): ()
	if State.interface then
		if warning then
			State.warn(player, text)
		else
			State.tell(player, text)
		end
	end
end

local function refresh(player: Player): ()
	local session = State.sessions[player]
	if session and session.Initialized then
		View.sync(player, session)
	end
end

local function owned(data: Types.PlayerData, offer: Monetization.Offer): boolean
	if offer.Kind == "pass" then
		return data.Passes[offer.Key] == true
	elseif offer.Kind == "effect" and offer.Effect then
		return data.Effects[offer.Effect] == true
	end
	return false
end

-- Applies the reward of a developer product to the data. Runs without yielding.
local function grant(player: Player, data: Types.PlayerData, offer: Monetization.Offer): ()
	if offer.Kind == "coins" then
		-- Coins are not "earned": they must not count towards the lifetime ranking.
		local coins = Economy.orderPrice(data) * (offer.Orders or 0)
		data.Coins += coins
		notify(player, Format(Texts.shopCoins, { name = offer.Name, coins = coins }))
	elseif offer.Kind == "effect" and offer.Effect then
		local effect = Catalog.dropEffect(offer.Effect)
		if effect then
			data.Effects[effect.Key] = true
			data.Effect = effect.Key
			notify(player, Format(Texts.shopEffect, { name = effect.Name }))
		end
	end
end

local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = Data:Get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local purchaseId = tostring(info.PurchaseId)
	-- Grant and receipt are written together, with no yield between them.
	if not table.find(data.Receipts, purchaseId) then
		local offer = productByKey[info.ProductId]
		if not offer then
			warn(`[MonetizationService] Unknown product {info.ProductId} bought by {player.UserId}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		Data:Update(player, function(current)
			grant(player, current, offer)
			table.insert(current.Receipts, purchaseId)
			while #current.Receipts > Monetization.ReceiptHistory do
				table.remove(current.Receipts, 1)
			end
		end)
		refresh(player)
	end
	-- Also reached by a retried receipt whose first save failed, so the grant is saved again before confirming.
	if Data:Flush(player) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	warn(`[MonetizationService] Receipt {purchaseId} of {player.UserId} is granted but not saved yet`)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function ownsPass(player: Player, id: number): boolean?
	for attempt = 1, 3 do
		local ok, result = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, id)
		end)
		if ok then
			return result
		end
		warn(`[MonetizationService] Pass {id} check failed for {player.UserId} ({attempt}/3): {result}`)
		task.wait(2 ^ attempt)
	end
	return nil
end

-- A pass found owned is remembered in the save; a failed check never takes a pass away.
local function checkPasses(player: Player): ()
	local waited = 0
	while not Data:Get(player) and player.Parent == Players and waited < 60 do
		task.wait(1)
		waited += 1
	end
	for _, offer in Monetization.Offers do
		if offer.Kind == "pass" and Monetization.available(offer) and player.Parent == Players then
			local data = Data:Get(player)
			if data and not data.Passes[offer.Key] and ownsPass(player, offer.Id) == true then
				Data:Update(player, function(current)
					current.Passes[offer.Key] = true
				end)
				refresh(player)
			end
		end
	end
end

local function passBought(player: Player, passId: number, purchased: boolean): ()
	local offer = passByKey[tostring(passId)]
	if not offer or not purchased then
		return
	end
	local data = Data:Get(player)
	if not data then
		return
	end
	Data:Update(player, function(current)
		current.Passes[offer.Key] = true
	end)
	notify(player, Format(Texts.shopPass, { name = offer.Name }))
	refresh(player)
	Data:Flush(player)
end

-- Opens the Roblox purchase window for an offer chosen in the shop. The key comes from the client, so it is checked.
function MonetizationService.prompt(player: Player, key: string?): ()
	local offer = if key then Monetization.find(key) else nil
	local data = Data:Get(player)
	if not offer or not data or not Monetization.available(offer) then
		notify(player, Texts.shopUnavailable, true)
	elseif owned(data, offer) then
		notify(player, Texts.shopOwned, true)
	elseif offer.Kind == "pass" then
		MarketplaceService:PromptGamePassPurchase(player, offer.Id)
	else
		MarketplaceService:PromptProductPurchase(player, offer.Id)
	end
end

function MonetizationService:Init(): ()
	MarketplaceService.ProcessReceipt = processReceipt
end

function MonetizationService:Start(): ()
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(passBought)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkPasses, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPasses, player)
	end
end

return MonetizationService
