--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyRewards = require(ReplicatedStorage.Shared.Config.DailyRewards)
local Types = require(ReplicatedStorage.Shared.Types)
local Components = require(script.Parent.Parent.Components)
local Style = require(script.Parent.Parent.Style)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local Daily = {}

local STEPS = DailyRewards.Steps

local function stepName(seconds: number): string
	if seconds % 3600 == 0 then
		return Format(Texts.dailyHours, { count = seconds // 3600 })
	end
	return Format(Texts.dailyMinutes, { count = seconds // 60 })
end

function Daily.render(data: Types.View): ()
	local summary = Components.card(204, Style.Track)
	local played = Components.text(summary, "", 52, Style.Amber, true)
	Components.place(played, 14, 14, UDim.new(1, -28), 76)
	played.TextXAlignment = Enum.TextXAlignment.Center
	local caption = Components.text(summary, "", 15, Style.Text)
	Components.place(caption, 14, 94, UDim.new(1, -28), 26)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	local track, fill = Style.meter(summary, 0, Style.Amber)
	Components.place(track, 24, 132, UDim.new(1, -48), 14)
	local hint = Components.text(summary, "", 14, Style.Muted)
	Components.place(hint, 14, 156, UDim.new(1, -28), 36)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	local control = Components.command(Texts.claimReward, function()
		Components.send("daily")
	end, false, "reward")

	local rows: { Components.DailyRow } = {}
	for index, seconds in STEPS do
		local card = Components.card(52)
		local name = Components.text(card, stepName(seconds), 20, Style.Text, true)
		Components.place(name, 14, 12, UDim.new(0.3, 0), 28)
		local state = Components.text(card, "", 15, Style.Muted)
		state.AnchorPoint = Vector2.new(0.5, 0)
		state.Position = UDim2.new(0.55, 0, 0, 14)
		state.Size = UDim2.new(0.3, 0, 0, 24)
		state.TextXAlignment = Enum.TextXAlignment.Center
		local reward = Components.text(
			card,
			Format(Texts.dailyStep, { reward = Components.coin(data.Daily.Rewards[index]) }),
			18,
			Style.Amber,
			true
		)
		reward.AnchorPoint = Vector2.new(1, 0)
		reward.Position = UDim2.new(1, -14, 0, 12)
		reward.Size = UDim2.fromOffset(110, 28)
		reward.TextXAlignment = Enum.TextXAlignment.Right
		rows[index] = { Card = card, State = state }
	end
	Components.Live.Daily =
		{ Time = played, Caption = caption, Hint = hint, Fill = fill, Button = control, Rows = rows }
end

-- Refreshes the timers and step states without redrawing the screen.
function Daily.tick(data: Types.View, now: number): ()
	local widgets = Components.Live.Daily
	if not widgets then
		return
	end
	local seconds, reached, canClaim = Components.dailyState(data, now)
	local claimed = data.Daily.Claimed
	local last = STEPS[#STEPS]
	widgets.Time.Text = Components.longClock(math.floor(seconds))
	widgets.Fill.Size = UDim2.fromScale(math.clamp(seconds / last, 0, 1), 1)
	if canClaim then
		widgets.Caption.Text = Texts.dailyReady
	elseif reached >= #STEPS then
		widgets.Caption.Text = Texts.dailyDone
	else
		widgets.Caption.Text = Format(Texts.dailyNext, {
			time = Components.clock(math.ceil(STEPS[reached + 1] - seconds)),
			reward = Components.coin(data.Daily.Rewards[reached + 1]),
		})
	end
	local reset = Format(Texts.dailyReset, { time = Components.longClock(math.floor(86400 - now % 86400)) })
	widgets.Hint.Text = if data.Daily.Counting or reached >= #STEPS then reset else `{Texts.dailyIdle}\n{reset}`
	for index, row in widgets.Rows do
		if index <= claimed then
			row.State.Text, row.State.TextColor3 = Texts.claimed, Style.Signal
		elseif index <= reached then
			row.State.Text, row.State.TextColor3 = Texts.ready, Style.Amber
		else
			row.State.Text, row.State.TextColor3 = Components.clock(math.ceil(STEPS[index] - seconds)), Style.Muted
		end
	end
	Style.setButton(widgets.Button, canClaim, "reward")
	Components.prefer(widgets.Button)
end

return Daily
