--!strict
-- Mop stand menu: progress of the mopping job, upgrade levels and the next milestone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MopJob = require(ReplicatedStorage.Shared.Config.MopJob)
local Types = require(ReplicatedStorage.Shared.Types)
local Components = require(script.Parent.Parent.Components)
local Icons = require(script.Parent.Parent.Icons)
local Style = require(script.Parent.Parent.Style)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local Mop = {}

local ICONS: { [string]: Icons.IconName } = { head = "target", fiber = "sparkle", soak = "cycle" }

local function effectText(upgrade: MopJob.Upgrade): string
	local value = if upgrade.Key == "fiber" then math.round(upgrade.Step * 100) else upgrade.Step
	return Format(upgrade.Details, { value = value })
end

function Mop.render(data: Types.View): ()
	local spots = data.Mop.Spots
	local nextMilestone: MopJob.Milestone? = nil
	for _, milestone in MopJob.Milestones do
		if spots < milestone.Spots then
			nextMilestone = milestone
			break
		end
	end
	local summary = Components.card(96, Style.Track)
	local total = Components.text(summary, Format(Texts.mopTotal, { spots = spots }), 20, Style.Text, true)
	Components.place(total, 14, 10, UDim.new(1, -28), 26)
	local goalText = Texts.mopAllMilestones
	if nextMilestone then
		local reward = Components.coin(nextMilestone.Coins)
		goalText = Format(Texts.mopNextMilestone, { spots = nextMilestone.Spots, reward = reward })
	end
	local goal = Components.text(summary, goalText, 15, Style.Muted)
	Components.place(goal, 14, 38, UDim.new(1, -28), 22)
	local floor = 0
	for _, milestone in MopJob.Milestones do
		if spots >= milestone.Spots then
			floor = milestone.Spots
		end
	end
	local ratio = if nextMilestone then (spots - floor) / (nextMilestone.Spots - floor) else 1
	local track = Style.meter(summary, ratio, Style.Cyan)
	Components.place(track, 14, 70, UDim.new(1, -28), 12)

	Components.heading(Texts.mopUpgradesHeading)
	Components.paragraph(Texts.mopUpgradesHelp)
	for _, upgrade in MopJob.Upgrades do
		local level = data.Mop.Upgrades[upgrade.Key] or 0
		local cost = upgrade.Costs[level + 1]
		local levelText = Format(Texts.mopUpgradeLevel, { level = level, max = #upgrade.Costs })
		local details = `{levelText} · {effectText(upgrade)}`
		Components.row({
			Name = upgrade.Name,
			Details = details,
			Icon = ICONS[upgrade.Key] or "star",
			Tint = Style.Cyan,
			Caption = if cost then Components.coin(cost) else Texts.mopUpgradeMaxed,
			Enabled = cost ~= nil and data.Coins >= cost,
			Tone = if cost then "reward" else "neutral",
			FocusKey = `Швабра {upgrade.Key}`,
			Callback = function()
				if cost then
					Components.send("mopUpgrade", upgrade.Key)
				end
			end,
		})
	end
end

return Mop
