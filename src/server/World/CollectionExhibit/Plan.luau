--!strict
local Plan = {}

export type Group = { Name: string, Items: { string } }
export type Copy = {
	heading: string,
	sector: string,
	spine: string,
	read: string,
	available: string,
	assigned: string,
	registry: string,
}
export type Block = {
	id: string,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	d: number,
	finish: string,
	label: string?,
	ink: string?,
}
export type Seat = { kind: string, x: number, y: number, z: number, bay: number, slot: number }
export type Layout = {
	blocks: { Block },
	entry: { Block },
	seats: { Seat },
	width: number,
	sector: number,
	groups: { Group },
	readerX: number,
}

Plan.height = 6.95
Plan.depth = 1.94
Plan.walkway = 4.0
Plan.eyeLine = 1.6
Plan.readerDepth = 3.45
Plan.entrySize = { 7.00, 2.00, 0.30 }

Plan.palette = table.freeze({
	enamel = { 214, 224, 222 },
	iron = { 46, 63, 70 },
	cavity = { 25, 41, 47 },
	rail = { 103, 128, 132 },
	teal = { 81, 212, 193 },
	glow = { 197, 250, 239 },
	amber = { 255, 188, 74 },
	soft = { 167, 193, 191 },
	ink = { 15, 36, 41 },
})

local function plate(
	list: { Block },
	id: string,
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	d: number,
	finish: string,
	label: string?,
	ink: string?
)
	table.insert(list, { id = id, x = x, y = y, z = z, w = w, h = h, d = d, finish = finish, label = label, ink = ink })
end

function Plan.make(sector: number, groups: { Group }, copy: Copy): Layout
	assert(sector == math.floor(sector) and sector >= 1 and sector <= 99, "Invalid sector number")
	assert(#groups > 0 and #groups <= 8, "Unsupported archive width")
	local seen: { [string]: boolean } = {}
	local blocks: { Block }, entry: { Block }, seats: { Seat } = {}, {}, {}
	local pitch, spine = 5.3, 4.4
	local width = #groups * pitch + spine
	local left = -width / 2
	local half = math.floor(#groups / 2)
	local sx = left + half * pitch + spine / 2
	plate(blocks, "Base", 0, 0.16, -0.91, width, 0.32, 1.82, "iron")
	plate(blocks, "Rail", 0, 0.4, -0.80, width - 0.18, 0.16, 1.5, "rail")
	plate(blocks, "Spine", sx, 3.65, -0.45, spine - 0.10, 6.46, 0.90, "enamel")
	plate(blocks, "Field", sx, 4.28, -0.96, spine - 0.54, 4.46, 0.18, "cavity")
	plate(blocks, "SpineHeading", sx, 5.70, -1.08, 3.50, 0.53, 0.08, "cavity", copy.heading, "soft")
	plate(blocks, "Index", sx, 4.30, -1.09, 3.50, 1.72, 0.08, "cavity", string.format("%02d", sector), "glow")
	plate(blocks, "State", sx, 2.82, -1.08, 3.35, 0.53, 0.08, "cavity", "00 / 00", "enamel")
	plate(blocks, "Album", sx, 1.65, -0.99, 3.64, 0.63, 0.30, "iron", copy.read, "amber")
	plate(blocks, "CabinetTop", 0, 6.78, -0.91, width - 0.12, 0.28, 1.8, "enamel")
	for i, group in groups do
		assert(#group.Name > 0 and #group.Items >= 1 and #group.Items <= 4, "Unsupported archive group")
		local px = left + (if i > half then spine else 0) + (i - 0.5) * pitch
		local suffix = tostring(i)
		plate(blocks, "Shell" .. suffix, px, 3.53, -0.23, pitch - 0.12, 6.25, 0.46, "enamel")
		plate(blocks, "Liner" .. suffix, px, 3.32, -0.50, 4.78, 4.52, 0.19, "cavity")
		plate(blocks, "BayTop" .. suffix, px, 5.72, -0.86, 4.9, 0.18, 1.45, "iron")
		plate(blocks, "Light" .. suffix, px, 5.60, -1.51, 4.32, 0.05, 0.12, "glow")
		plate(blocks, "Title" .. suffix, px, 6.18, -0.57, 4.73, 0.77, 0.14, "enamel", group.Name, "ink")
		plate(
			blocks,
			"CatalogIndex" .. suffix,
			px,
			0.74,
			-1.13,
			4.74,
			0.55,
			0.22,
			"iron",
			string.format("%s  %02d   ·   0/%d", copy.registry, i, #group.Items),
			"soft"
		)
		for tier = 1, 2 do
			local sy = 1.20 + (2 - tier) * 2.12
			plate(blocks, "Shelf" .. i .. "_" .. tier, px, sy, -1.02, 4.77, 0.16, 1.74, "iron")
			plate(blocks, "Lip" .. i .. "_" .. tier, px, sy - 0.03, -1.90, 4.77, 0.09, 0.05, "rail")
		end
		for slot, kind in group.Items do
			assert(#kind > 0 and not seen[kind], "Duplicate or empty archive item key")
			seen[kind] = true
			local x = px + (if slot % 2 == 1 then -1.12 else 1.12)
			local sy = if slot <= 2 then 3.32 else 1.20
			plate(blocks, "Plinth_" .. kind, x, sy + 0.12, -1.01, 1.85, 0.08, 1.32, "rail")
			plate(
				blocks,
				"Mark_" .. kind,
				x,
				sy + 0.18,
				-1.68,
				0.75,
				0.12,
				0.04,
				"cavity",
				string.format("%02d.%02d", i, slot),
				"enamel"
			)
			table.insert(seats, { kind = kind, x = x, y = sy + 0.16, z = -1.01, bay = i, slot = slot })
		end
	end
	plate(entry, "EntryBack", 0, 0, 0, 7, 2, 0.12, "iron")
	plate(entry, "EntryIndex", -2.52, 0, -0.10, 1.70, 1.78, 0.08, "enamel", string.format("%02d", sector), "ink")
	plate(entry, "EntryName", 0.85, 0.34, -0.10, 4.70, 0.88, 0.08, "iron", copy.sector, "enamel")
	plate(entry, "EntryState", 0.85, -0.48, -0.10, 4.70, 0.53, 0.08, "iron", copy.available, "soft")
	plate(entry, "EntryLamp", -3.39, 0, -0.11, 0.10, 1.78, 0.10, "teal")
	for _, part in blocks do
		part.x = -part.x
		if part.id == "State" then
			part.label = string.format("00 / %02d", #seats)
		end
	end
	for _, part in entry do
		part.x = -part.x
	end
	for _, seat in seats do
		seat.x = -seat.x
	end
	return {
		blocks = blocks,
		entry = entry,
		seats = seats,
		width = width,
		sector = sector,
		groups = groups,
		readerX = -sx,
	}
end

return Plan
