--!strict
-- Playtime rewards and passive gallery income.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyRewards = require(ReplicatedStorage.Shared.Config.DailyRewards)
local Types = require(ReplicatedStorage.Shared.Types)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.Notices)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Data = require(script.Parent.Parent.Services.PlayerDataService)
local Audio = require(script.Parent.Parent.Network.Audio)
local Economy = require(script.Parent.Parent.Economy.Economy)
local Balance = require(script.Parent.Parent.Config.Balance)
local Rules = require(script.Parent.Parent.Config.Rules)
local DailyLogic = require(script.Parent.DailyLogic)
local State = require(script.Parent.State)
local View = require(script.Parent.View)

local Rewards = {}

-- Pays every reached and unclaimed step of the day at once.
function Rewards.claimDaily(player: Player, data: Types.PlayerData, now: number): boolean
	local updated = false
	DailyLogic.roll(data.Daily, DailyLogic.day(now))
	local first, last = DailyLogic.claimable(data.Daily, DailyRewards.Steps)
	if first > #DailyRewards.Steps then
		State.tell(player, Texts.dailyAlreadyClaimed)
	elseif last < first then
		State.tell(player, Texts.dailyNotReady)
	else
		local reward = 0
		for index = first, last do
			reward += Economy.dailyReward(data, Balance.DailyRewardOrders[index])
		end
		data.Daily.Claimed = last
		Economy.credit(data, reward)
		updated = true
		State.tell(player, Format(Texts.dailyReward, { reward = reward }))
		Audio.to(player, "claim")
	end
	return updated
end

-- Marks the player as active (for the playtime of the daily reward) after an action that changed the game.
function Rewards.touch(player: Player, now: number): ()
	local track = State.playtime[player]
	if track then
		track.ActiveAt = now
	end
end

-- Called every tick: adds the seconds of active play to the day's progress and publishes the view when
-- a step is reached, the day resets or the counting stops or starts. Idle players do not accumulate time.
function Rewards.trackPlaytime(player: Player, session: State.Session, now: number): ()
	if not session.Initialized then
		return
	end
	local rules = Rules.Playtime
	local track = State.playtime[player]
	if not track then
		State.playtime[player] = { ActiveAt = -math.huge, Position = nil, TickAt = now, Pending = 0, Counting = false }
		return
	end
	local step = math.min(now - track.TickAt, rules.MaxTickSeconds)
	track.TickAt = now
	if step <= 0 then
		return
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		if not track.Position or (root.Position - track.Position).Magnitude >= rules.MoveDistance then
			track.ActiveAt, track.Position = now, root.Position
		end
	end
	local counting = root ~= nil and now - track.ActiveAt <= rules.ActiveWindow
	if counting then
		track.Pending += step
	end
	local whole = math.floor(track.Pending)
	local day = DailyLogic.day(now)
	local changed = counting ~= track.Counting
	track.Counting = counting
	local current = Data:Get(player)
	if current and (whole >= 1 or current.Daily.Day ~= day) then
		track.Pending -= whole
		Data:Update(player, function(data)
			local before = DailyLogic.reached(data.Daily.Seconds, DailyRewards.Steps)
			local rolled = DailyLogic.roll(data.Daily, day)
			DailyLogic.add(data.Daily, whole, DailyRewards.Steps)
			if rolled or DailyLogic.reached(data.Daily.Seconds, DailyRewards.Steps) ~= before then
				changed = true
			end
		end)
	end
	if changed then
		View.publish(player)
	end
end

-- «Галерея»: раз в несколько секунд начисляет доход от выставленных на витринах предметов.
function Rewards.payGallery(player: Player, session: State.Session, now: number): ()
	if not session.Initialized or now - (State.galleryAt[player] or now) < Rules.GalleryInterval then
		State.galleryAt[player] = State.galleryAt[player] or now
		return
	end
	State.galleryAt[player] = now
	local data = Data:Get(player)
	if not data then
		return
	end
	local amount = math.round(Economy.galleryIncome(data) * Rules.GalleryInterval / 60)
	if amount <= 0 then
		return
	end
	Data:Update(player, function(current)
		Economy.credit(current, amount)
	end)
	View.publish(player)
end

return Rewards
