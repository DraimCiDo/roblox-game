--!strict
-- Pure rules of the pipe puzzle: a grid of tiles with pipes that the player turns until water flows from
-- the inlet on the left edge to the outlet on the right edge. The same seed gives the same puzzle on the
-- server and on the client, so the server only needs the final rotations to check the answer.
local PipePuzzle = {}

export type Tile = {
	-- "I" straight, "L" corner, "X" empty.
	Kind: string,
	-- Start rotation, quarter turns clockwise, 0..3.
	Rot: number,
	-- Rusty tiles need an extra tap to scrape the rust before they turn.
	Rusty: boolean,
	-- Belongs to the route the puzzle was built from.
	Path: boolean,
	-- A rotation that fits the route; meaningful only when Path is true.
	Solved: number,
}

export type Puzzle = {
	Seed: number,
	Size: number,
	RustyPercent: number,
	Inlet: number,
	Outlet: number,
	Tiles: { Tile },
	Route: { number },
}

-- Sides as bit indices, clockwise from the top.
local NORTH, EAST, SOUTH, WEST = 0, 1, 2, 3
local DR = { [NORTH] = -1, [EAST] = 0, [SOUTH] = 1, [WEST] = 0 }
local DC = { [NORTH] = 0, [EAST] = 1, [SOUTH] = 0, [WEST] = -1 }
-- Sides open at rotation 0: straight N+S, corner N+E.
local BASE: { [string]: number } = { I = 5, L = 3, X = 0 }
local PERIOD: { [string]: number } = { I = 2, L = 4, X = 1 }
local MODULUS = 2147483647

PipePuzzle.Directions = table.freeze({ North = NORTH, East = EAST, South = SOUTH, West = WEST })

-- Park-Miller generator: identical everywhere, unlike Random.
local function stream(seed: number): (number) -> number
	local state = math.floor(seed) % MODULUS
	if state == 0 then
		state = 1
	end
	return function(count: number): number
		state = (state * 48271) % MODULUS
		return 1 + state % count
	end
end

-- Open sides of a tile as a bit mask.
function PipePuzzle.mask(kind: string, rot: number): number
	local base = BASE[kind] or 0
	local result = 0
	for bit = 0, 3 do
		if bit32.band(base, bit32.lshift(1, bit)) ~= 0 then
			result = bit32.bor(result, bit32.lshift(1, (bit + rot) % 4))
		end
	end
	return result
end

local function opens(kind: string, rot: number, side: number): boolean
	return bit32.band(PipePuzzle.mask(kind, rot), bit32.lshift(1, side)) ~= 0
end

-- Turns that give the same shape: straight pipes repeat after two.
function PipePuzzle.period(kind: string): number
	return PERIOD[kind] or 1
end

-- Start rotations of all tiles.
function PipePuzzle.startRots(puzzle: Puzzle): { number }
	local rots = {}
	for index, tile in puzzle.Tiles do
		rots[index] = tile.Rot
	end
	return rots
end

-- Tiles that water reaches from the inlet, and whether it gets out of the outlet.
function PipePuzzle.flow(puzzle: Puzzle, rots: { number }): ({ [number]: boolean }, boolean)
	local size = puzzle.Size
	local tiles = puzzle.Tiles
	local reached: { [number]: boolean } = {}
	local first = (puzzle.Inlet - 1) * size + 1
	local queue: { number } = {}
	if opens(tiles[first].Kind, rots[first], WEST) then
		reached[first] = true
		table.insert(queue, first)
	end
	local head = 1
	while head <= #queue do
		local index = queue[head]
		head += 1
		local row = (index - 1) // size + 1
		local column = (index - 1) % size + 1
		for side = 0, 3 do
			if opens(tiles[index].Kind, rots[index], side) then
				local nextRow, nextColumn = row + DR[side], column + DC[side]
				if nextRow >= 1 and nextRow <= size and nextColumn >= 1 and nextColumn <= size then
					local other = (nextRow - 1) * size + nextColumn
					if not reached[other] and opens(tiles[other].Kind, rots[other], (side + 2) % 4) then
						reached[other] = true
						table.insert(queue, other)
					end
				end
			end
		end
	end
	local last = puzzle.Outlet * size
	return reached, reached[last] == true and opens(tiles[last].Kind, rots[last], EAST)
end

function PipePuzzle.isSolved(puzzle: Puzzle, rots: { number }): boolean
	local _, solved = PipePuzzle.flow(puzzle, rots)
	return solved
end

-- A random route from the left edge to the right edge: one vertical run per column, with the open sides of each cell.
local function buildRoute(size: number, roll: (number) -> number): ({ { Index: number, Mask: number } }, number, number)
	local rows = {}
	for column = 1, size do
		rows[column] = roll(size)
	end
	local cells = {}
	for column = 1, size do
		local entry = rows[column]
		local exit = if column < size then rows[column + 1] else rows[size]
		local step = if exit >= entry then 1 else -1
		local row = entry
		while true do
			local mask = 0
			if row == entry then
				mask = bit32.bor(mask, bit32.lshift(1, WEST))
			else
				mask = bit32.bor(mask, bit32.lshift(1, if step == 1 then NORTH else SOUTH))
			end
			if row == exit then
				mask = bit32.bor(mask, bit32.lshift(1, EAST))
			else
				mask = bit32.bor(mask, bit32.lshift(1, if step == 1 then SOUTH else NORTH))
			end
			table.insert(cells, { Index = (row - 1) * size + column, Mask = mask })
			if row == exit then
				break
			end
			row += step
		end
	end
	return cells, rows[1], rows[size]
end

-- Rotations of a tile kind that differ from `solved` in shape.
local function wrongRots(kind: string, solved: number): { number }
	local target = PipePuzzle.mask(kind, solved)
	local options = {}
	for rot = 0, 3 do
		if PipePuzzle.mask(kind, rot) ~= target then
			table.insert(options, rot)
		end
	end
	return options
end

-- rustyPercent: chance in percent that a tile that has to be turned is rusty.
function PipePuzzle.generate(seed: number, size: number, rustyPercent: number): Puzzle
	local roll = stream(seed)
	local cells, inlet, outlet = buildRoute(size, roll)
	local tiles: { Tile } = {}
	for index = 1, size * size do
		tiles[index] = { Kind = "X", Rot = 0, Rusty = false, Path = false, Solved = 0 }
	end
	local route = {}
	for _, cell in cells do
		local kind = if cell.Mask == 5 or cell.Mask == 10 then "I" else "L"
		local solved = 0
		for rot = 0, 3 do
			if PipePuzzle.mask(kind, rot) == cell.Mask then
				solved = rot
				break
			end
		end
		tiles[cell.Index] = { Kind = kind, Rot = solved, Rusty = false, Path = true, Solved = solved }
		table.insert(route, cell.Index)
	end
	local decoys = { "I", "L", "L", "X" }
	for _, tile in tiles do
		if not tile.Path then
			tile.Kind = decoys[roll(#decoys)]
			tile.Rot = roll(4) - 1
		end
	end
	local function scramble(tile: Tile): ()
		local options = wrongRots(tile.Kind, tile.Solved)
		tile.Rot = options[roll(#options)]
		tile.Rusty = roll(100) <= rustyPercent
	end
	for _, index in route do
		if roll(4) ~= 1 then
			scramble(tiles[index])
		end
	end
	local puzzle: Puzzle = {
		Seed = seed,
		Size = size,
		RustyPercent = rustyPercent,
		Inlet = inlet,
		Outlet = outlet,
		Tiles = tiles,
		Route = route,
	}
	-- A puzzle that is solved from the start would pay for nothing.
	for _ = 1, 40 do
		if not PipePuzzle.isSolved(puzzle, PipePuzzle.startRots(puzzle)) then
			break
		end
		scramble(tiles[route[roll(#route)]])
	end
	return puzzle
end

-- Whether the tile of the route already has the shape that the route needs.
function PipePuzzle.fits(puzzle: Puzzle, rots: { number }, index: number): boolean
	local tile = puzzle.Tiles[index]
	return PipePuzzle.mask(tile.Kind, rots[index]) == PipePuzzle.mask(tile.Kind, tile.Solved)
end

-- The first tile of the route that is turned wrong, nil when the whole route fits.
function PipePuzzle.hint(puzzle: Puzzle, rots: { number }): number?
	for _, index in puzzle.Route do
		if not PipePuzzle.fits(puzzle, rots, index) then
			return index
		end
	end
	return nil
end

-- Fewest taps that lead from the start rotations to `rots`: quarter turns plus one scrape per rusty tile.
function PipePuzzle.taps(puzzle: Puzzle, rots: { number }): number
	local total = 0
	for index, tile in puzzle.Tiles do
		local turns = (rots[index] - tile.Rot) % PipePuzzle.period(tile.Kind)
		total += turns
		if tile.Rusty and turns > 0 then
			total += 1
		end
	end
	return total
end

function PipePuzzle.encode(rots: { number }): string
	return table.concat(rots, "")
end

-- Rotations from a text of digits, nil when it does not fit the puzzle.
function PipePuzzle.decode(puzzle: Puzzle, text: string): { number }?
	local count = puzzle.Size * puzzle.Size
	if #text ~= count or string.find(text, "^[0-3]+$") == nil then
		return nil
	end
	local rots = {}
	for index = 1, count do
		rots[index] = tonumber(string.sub(text, index, index)) :: number
	end
	return rots
end

return PipePuzzle
