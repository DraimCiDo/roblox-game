--!strict
-- Rules of the perk tree shown to the player: which perks of a branch are visible and where they stand.
-- One node per perk; its levels are shown on the node. Purely a view: buying rules are in Catalog.
local Catalog = require(script.Parent.Catalog)

-- owned: every level bought; available: the parent level is reached, levels remain;
-- hidden: the parent is open but its required level is not reached yet, shown as "?".
export type State = "owned" | "available" | "hidden"
-- Column grows with the distance from the branch root, Row separates side chains.
export type Cell = { Column: number, Row: number }

local PerkTree = {}

local function opened(levels: { [string]: number }, perk: Catalog.Perk): boolean
	return not perk.Parent or (levels[perk.Parent] or 0) >= (perk.Required or 1)
end

local function branchPerks(branch: string): { Catalog.Perk }
	local list = {}
	for _, perk in Catalog.Perks do
		if perk.Branch == branch then
			table.insert(list, perk)
		end
	end
	return list
end

-- Visible perks of a branch. Empty when the whole branch is still locked.
function PerkTree.states(branch: string, levels: { [string]: number }): { [string]: State }
	local perks = branchPerks(branch)
	local result: { [string]: State } = {}
	for _, perk in perks do
		if opened(levels, perk) then
			result[perk.Key] = if (levels[perk.Key] or 0) >= #perk.Costs then "owned" else "available"
		end
	end
	if next(result) == nil then
		return {}
	end
	for _, perk in perks do
		local parent = if perk.Parent then Catalog.perk(perk.Parent) else nil
		if not result[perk.Key] and parent then
			-- A root waiting for another branch, or a direct child of an open perk.
			local shown = result[parent.Key]
			if parent.Branch ~= branch or shown == "available" or shown == "owned" then
				result[perk.Key] = "hidden"
			end
		end
	end
	return result
end

-- The perk of another branch, and its level, that opens a locked branch.
function PerkTree.unlockedBy(branch: string): (Catalog.Perk?, number)
	for _, perk in branchPerks(branch) do
		local parent = if perk.Parent then Catalog.perk(perk.Parent) else nil
		if parent and parent.Branch ~= branch then
			return parent, perk.Required or 1
		end
	end
	return nil, 0
end

-- Grid positions of the visible perks: the child needing the lowest parent level continues
-- the row, every other child starts a new row below.
function PerkTree.layout(branch: string, states: { [string]: State }): ({ [string]: Cell }, number, number)
	local children: { [string]: { Catalog.Perk } } = {}
	local roots: { Catalog.Perk } = {}
	for _, perk in branchPerks(branch) do
		if not states[perk.Key] then
			continue
		end
		local parent = perk.Parent
		if parent and states[parent] then
			children[parent] = children[parent] or {}
			table.insert(children[parent], perk)
		else
			table.insert(roots, perk)
		end
	end
	for _, list in children do
		-- Insertion sort keeps config order among equal requirements.
		for index = 2, #list do
			local perk = list[index]
			local at = index
			while at > 1 and (list[at - 1].Required or 1) > (perk.Required or 1) do
				list[at] = list[at - 1]
				at -= 1
			end
			list[at] = perk
		end
	end
	local cells: { [string]: Cell } = {}
	local columns, rows = 0, 0
	local function place(perk: Catalog.Perk, column: number, row: number): ()
		cells[perk.Key] = { Column = column, Row = row }
		columns = math.max(columns, column + 1)
		for index, child in children[perk.Key] or {} do
			if index > 1 then
				rows += 1
			end
			place(child, column + 1, if index == 1 then row else rows)
		end
	end
	for index, root in roots do
		if index > 1 then
			rows += 1
		end
		place(root, 0, rows)
	end
	return cells, columns, if #roots > 0 then rows + 1 else 0
end

return PerkTree
