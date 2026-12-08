--!strict
-- Test admin commands as pure data changes (no remotes, no world). Rights are checked by AdminService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Types = require(ReplicatedStorage.Shared.Types)
local Economy = require(script.Parent.Parent.Economy.Economy)

local MAX_COINS = 1_000_000_000

local AdminLogic = {}

function AdminLogic.isAdmin(userId: number, isStudio: boolean, admins: { number }): boolean
	return isStudio or table.find(admins, userId) ~= nil
end

-- Parses a whole number in 0..max, rejecting NaN, infinity and fractions.
local function whole(argument: string?, max: number): number?
	local value = if argument then tonumber(argument) else nil
	if value and value == value and value >= 0 and value <= max and value == math.floor(value) then
		return value
	end
	return nil
end

-- Applies a command to the data. Returns whether the data changed and the text to show to the admin.
function AdminLogic.apply(data: Types.PlayerData, command: string, argument: string?): (boolean, string)
	if command == "coins" then
		local amount = whole(argument, MAX_COINS)
		if not amount or amount == 0 then
			return false, `coins: expected 1..{MAX_COINS}`
		end
		data.Coins = math.min(data.Coins + amount, MAX_COINS)
		return true, `+{amount} coins`
	elseif command == "level" then
		local level = whole(argument, #Catalog.Levels)
		if not level or level < 1 then
			return false, `level: expected 1..{#Catalog.Levels}`
		end
		data.Opened = Catalog.Levels[level]
		return true, `laboratory level {level} ({data.Opened} opened)`
	elseif command == "order" then
		local kind = argument
		if not kind or not table.find(Catalog.Kinds, kind) then
			return false, `order: expected one of {table.concat(Catalog.Kinds, ", ")}`
		end
		local order = Economy.newOrder(data, false)
		order.Kind = kind
		table.insert(data.Orders, order)
		return true, `queued {kind}`
	elseif command == "perks" then
		if argument == "max" then
			for _, perk in Catalog.Perks do
				data.Perks[perk.Key] = #perk.Costs
			end
			return true, "all perks maxed"
		elseif argument == "none" then
			table.clear(data.Perks)
			return true, "perks cleared"
		end
		return false, "perks: expected max or none"
	end
	return false, "unknown command"
end

return AdminLogic
