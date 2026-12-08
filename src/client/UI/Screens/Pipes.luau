--!strict
-- Tool stand menu: progress of the pipe repair job, upgrade levels and the next milestone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PipeJob = require(ReplicatedStorage.Shared.Config.PipeJob)
local Types = require(ReplicatedStorage.Shared.Types)
local Components = require(script.Parent.Parent.Components)
local Icons = require(script.Parent.Parent.Icons)
local Style = require(script.Parent.Parent.Style)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local Format = require(ReplicatedStorage.Shared.Util.Format)

local Pipes = {}

local ICONS: { [string]: Icons.IconName } = { gauge = "eye", oil = "sparkle", timer = "clock" }

local function effectText(upgrade: PipeJob.Upgrade): string
	local value = if upgrade.Key == "oil" then math.round(upgrade.Step * 100) else upgrade.Step
	return Format(upgrade.Details, { value = value })
end

function Pipes.render(data: Types.View): ()
	local spots = data.Pipes.Fixed
	local nextMilestone: PipeJob.Milestone? = nil
	for _, milestone in PipeJob.Milestones do
		if spots < milestone.Fixed then
			nextMilestone = milestone
			break
		end
	end
	local summary = Components.card(96, Style.Track)
	local total = Components.text(summary, Format(Texts.pipeTotal, { fixed = spots }), 20, Style.Text, true)
	Components.place(total, 14, 10, UDim.new(1, -28), 26)
	local goalText = Texts.pipeAllMilestones
	if nextMilestone then
		local reward = Components.coin(nextMilestone.Coins)
		goalText = Format(Texts.pipeNextMilestone, { fixed = nextMilestone.Fixed, reward = reward })
	end
	local goal = Components.text(summary, goalText, 15, Style.Muted)
	Components.place(goal, 14, 38, UDim.new(1, -28), 22)
	local floor = 0
	for _, milestone in PipeJob.Milestones do
		if spots >= milestone.Fixed then
			floor = milestone.Fixed
		end
	end
	local ratio = if nextMilestone then (spots - floor) / (nextMilestone.Fixed - floor) else 1
	local track = Style.meter(summary, ratio, Style.Cyan)
	Components.place(track, 14, 70, UDim.new(1, -28), 12)

	Components.heading(Texts.pipeUpgradesHeading)
	Components.paragraph(Texts.pipeUpgradesHelp)
	for _, upgrade in PipeJob.Upgrades do
		local level = data.Pipes.Upgrades[upgrade.Key] or 0
		local cost = upgrade.Costs[level + 1]
		local levelText = Format(Texts.pipeUpgradeLevel, { level = level, max = #upgrade.Costs })
		local details = `{levelText} · {effectText(upgrade)}`
		Components.row({
			Name = upgrade.Name,
			Details = details,
			Icon = ICONS[upgrade.Key] or "star",
			Tint = Style.Cyan,
			Caption = if cost then Components.coin(cost) else Texts.pipeUpgradeMaxed,
			Enabled = cost ~= nil and data.Coins >= cost,
			Tone = if cost then "reward" else "neutral",
			FocusKey = `Ключ {upgrade.Key}`,
			Callback = function()
				if cost then
					Components.send("pipeUpgrade", upgrade.Key)
				end
			end,
		})
	end
end

return Pipes
