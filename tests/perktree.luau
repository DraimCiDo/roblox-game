--!nocheck
-- Visibility and layout rules of the perk tree.
--   lune run tests/perktree.luau

local Harness = require("./harness")

local Catalog = Harness.require("ReplicatedStorage.Shared.Catalog")
local PerkTree = Harness.require("ReplicatedStorage.Shared.PerkTree")

local checks = 0

local function expect(condition: any, message: string)
	checks += 1
	assert(condition, message)
end

local function count(map): number
	local total = 0
	for _ in map do
		total += 1
	end
	return total
end

-- A new player: open branches show their roots and a "?" for each direct child.
local trade = PerkTree.states("trade", {})
expect(trade["sale"] == "available", "sale is available")
expect(trade["junk"] == "hidden", "a child of an open perk is a ?")
expect(trade["quickSell"] == "hidden", "every direct child is a ?")
expect(trade["jackpot"] == nil, "grandchildren are not shown")

for _, branch in { "mastery", "collections", "lockpick" } do
	expect(count(PerkTree.states(branch, {})) == 0, `{branch} starts locked`)
	local perk, level = PerkTree.unlockedBy(branch)
	expect(perk ~= nil and level >= 1, `{branch} names what opens it`)
end

-- Buying levels opens children at their required level; a maxed perk is owned.
local later = PerkTree.states("trade", { sale = 2 })
expect(later["sale"] == "available", "a perk with levels left stays available")
expect(later["junk"] == "available", "junk opens at sale 2")
expect(later["haggle"] == "hidden", "haggle needs sale 4")
expect(later["bulk"] == nil, "a child of a hidden perk is not shown")
local done = PerkTree.states("storage", { storage = 7, quickCollect = 1 })
expect(done["storage"] == "owned" and done["quickCollect"] == "owned", "every level bought is owned")
expect(done["recycler"] == "available", "child of an owned perk")

-- Another branch opens a locked one; a root still waiting is a "?".
local mastery = PerkTree.states("mastery", { sale = 2 })
expect(mastery["boxMaster"] == "available", "sale 2 opens mastery")
expect(mastery["crateLuck"] == "hidden", "root waiting for another branch")

-- Layout: no two visible perks share a cell, children stand right of their parent, and a
-- completed tree shows every perk exactly once.
local maxed = {}
for _, perk in Catalog.Perks do
	maxed[perk.Key] = #perk.Costs
end
local shown = 0
for _, levels in { {}, { sale = 4, odds = 3 }, maxed } do
	for _, branch in Catalog.Branches do
		local states = PerkTree.states(branch.Key, levels)
		local cells, columns, rows = PerkTree.layout(branch.Key, states)
		expect(count(cells) == count(states), `{branch.Key}: every visible node is placed`)
		local taken = {}
		for key, cell in cells do
			local at = `{cell.Column}:{cell.Row}`
			expect(not taken[at], `{branch.Key}: {key} overlaps {taken[at]}`)
			taken[at] = key
			expect(cell.Column < columns and cell.Row < rows, `{branch.Key}: {key} inside the grid`)
			local parent = Catalog.perk(key).Parent
			if parent and cells[parent] then
				expect(cells[parent].Column + 1 == cell.Column, `{key} is right of its parent`)
				expect(cells[parent].Row <= cell.Row, `{key} is not above its parent`)
			end
		end
		if levels == maxed then
			shown += count(states)
		end
	end
end
expect(shown == #Catalog.Perks, "a completed tree shows every perk")

print(`perktree OK: {checks} checks`)
