--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Types = require(ReplicatedStorage.Shared.Types)
local Items = require(script.Parent.Parent.Items)
local Exhibit = require(script.Parent)

export type PlotRef = { Mode: string, Rank: number, Model: Model, Stations: { [string]: BasePart } }
export type Survey = { floor: BasePart, backing: BasePart, wallFloor: CFrame, entrySurface: CFrame }
local Binding = {}
local mounted: { [Model]: { handle: Exhibit.Handle, teardown: RBXScriptConnection } } = {}

function Binding.detach(runtime: Model)
	local old = mounted[runtime]
	if not old then
		return
	end
	mounted[runtime] = nil
	old.teardown:Disconnect()
	old.handle.destroy()
end

function Binding.attach(
	plot: PlotRef,
	survey: Survey?,
	enabled: boolean,
	lookup: (number) -> PlotRef?
): (boolean, string?)
	if not enabled or not survey or plot.Mode ~= "External" or lookup(plot.Rank) ~= plot then
		return false, "No enabled, surveyed matching sector"
	end
	local marker = plot.Stations.collections
	if not marker or mounted[plot.Model] then
		return false, "No unique available album marker"
	end
	local handle = Exhibit.build({
		sector = plot.Rank,
		groups = Catalog.Collections,
		frame = survey.wallFloor,
		entry = survey.entrySurface,
	})
	local success, why = handle.mount({
		runtime = plot.Model,
		floor = survey.floor,
		entryBacking = survey.backing,
		marker = marker,
		enabled = enabled,
		ownsSlot = function(rank, runtime, anchor)
			local selected = lookup(rank)
			return selected == plot
				and selected.Rank == rank
				and selected.Model == runtime
				and selected.Stations.collections == anchor
		end,
	})
	if not success then
		handle.destroy()
		return false, why
	end
	local runtime = plot.Model
	mounted[runtime] =
		{ handle = handle, teardown = runtime.Destroying:Connect(function()
			Binding.detach(runtime)
		end) }
	return true, nil
end

function Binding.sync(plot: PlotRef, profileOwner: Player, collections: { [string]: Types.Item }): boolean
	local state = mounted[plot.Model]
	if not state then
		return false
	end
	return state.handle.refresh(profileOwner.UserId, collections, function(saved)
		return Items.makeItem(saved, false)
	end)
end

return Binding
