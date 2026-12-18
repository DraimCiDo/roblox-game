--!strict
local Assignments = {}
export type Pool = {
	take: (Player) -> number,
	current: (Player) -> number?,
	drop: (Player) -> (),
	load: (number) -> number,
}
function Assignments.new(count: number, change: (number, boolean) -> ()): Pool
	assert(count >= 2)
	local owners: { [Player]: number } = {}
	local loads = table.create(count, 0)
	local cursor = 0
	local function drop(player: Player): ()
		local n = owners[player]
		if not n then
			return
		end
		owners[player] = nil
		loads[n] -= 1
		if loads[n] == 0 then
			change(n, false)
		end
	end
	local function take(player: Player): number
		local previous = owners[player]
		drop(player)
		local pick = 0
		for step = 1, count do
			local n = (cursor + step - 1) % count + 1
			if n ~= previous and (pick == 0 or loads[n] < loads[pick]) then
				pick = n
			end
		end
		cursor = pick
		owners[player] = pick
		loads[pick] += 1
		if loads[pick] == 1 then
			change(pick, true)
		end
		return pick
	end
	return {
		current = function(p)
			return owners[p]
		end,
		load = function(n)
			return loads[n]
		end,
		take = take,
		drop = drop,
	}
end
return Assignments
