--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Skins = require(script.Parent.ExternalTerminalSkins)
local Profile = require(script.Parent.Parent.Config.LocalPreviewTerminalSkins)
local WorldTexts = require(ReplicatedStorage.Shared.Config.Texts.World)
local UITexts = require(ReplicatedStorage.Shared.Config.Texts.UI)

local Presentation = {}

-- Called only for an externally validated local plot, after final placement/assignment.
-- A copy without a bound warehouse gets no decorative warehouse (even if enabled).
function Presentation.decorate(owner: Model, rank: number, stations: { [string]: Part }): ()
	local kinds = Profile.ByRank[rank]
	if not kinds then
		return
	end
	local function mount(marker: Part?, kind: Skins.Kind, title: string, allowed: boolean?)
		if marker and allowed == true then
			local visual, issue = Skins.mount(owner, marker, kind, title, true)
			if not visual then
				warn(`[CorpaLocalPreview] Plot {rank} {kind} art skipped: {issue or "unavailable"}`)
			end
		end
	end
	mount(stations.terminal, "order", WorldTexts.orderTerminalTitle, kinds.order)
	mount(stations.inventory, "storage", UITexts.titleInventory, kinds.storage)
end

return table.freeze(Presentation)
