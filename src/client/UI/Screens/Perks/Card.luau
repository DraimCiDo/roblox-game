--!strict
-- Description of the selected perk with its current and next level and the buy button.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Components = require(script.Parent.Parent.Parent.Components)
local Style = require(script.Parent.Parent.Parent.Style)
local Texts = require(ReplicatedStorage.Shared.Config.Texts.UI)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Look = require(script.Parent.Look)
local Node = require(script.Parent.Node)

local Card = {}

local BUY_HEIGHT = 54

-- What the perk needs from other branches, written out instead of drawn as a line.
local function requirements(perk: Catalog.Perk): string?
	local lines = {}
	local parent = if perk.Parent then Catalog.perk(perk.Parent) else nil
	if parent and parent.Branch ~= perk.Branch then
		table.insert(lines, Format(Texts.perkAlso, { name = parent.Name, level = perk.Required or 1 }))
	end
	if perk.Needs then
		for _, need in perk.Needs do
			local other = Catalog.perk(need.Key)
			if other then
				table.insert(lines, Format(Texts.perkAlso, { name = other.Name, level = need.Level }))
			end
		end
	end
	return if #lines > 0 then table.concat(lines, "\n") else nil
end

local function paragraph(parent: Instance, text: string, size: number, color: Color3, order: number): TextLabel
	local label = Components.text(parent, text, size, color)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Size = UDim2.new(1, -4, 0, 0)
	label.LayoutOrder = order
	label.ZIndex = 5
	return label
end

function Card.render(panel: Frame, info: Node.Info, branchName: string): ()
	for _, child in panel:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local perk = info.Perk
	local color = Look.BranchColors[perk.Branch] or Style.Cyan
	local hidden = info.State == "hidden"

	local body = Instance.new("ScrollingFrame")
	body.Name = "Text"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 10)
	body.Size = UDim2.new(1, -20, 1, -(BUY_HEIGHT + 30))
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.ScrollBarThickness = 4
	body.Selectable = false
	body.ZIndex = 5
	body.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = body

	paragraph(body, branchName, 14, color, 1)
	local title = paragraph(body, if hidden then Texts.perkHiddenName else perk.Name, 22, Style.Text, 2)
	title.FontFace = Style.Display
	Style.textStroke(title, 2)

	if hidden then
		local parent = if perk.Parent then Catalog.perk(perk.Parent) else nil
		if parent then
			local hint = Format(Texts.perkHiddenHint, { name = parent.Name, level = perk.Required or 1 })
			paragraph(body, hint, 16, Style.Muted, 3)
		end
	else
		local level, steps = info.Level, #perk.Costs
		if steps > 1 then
			paragraph(body, Format(Texts.perkLevel, { level = level, steps = steps }), 14, Style.Muted, 3)
		end
		if steps == 1 then
			-- One-level perks swap their text once bought.
			paragraph(body, perk.Describe(level), 18, Style.Text, 4)
		elseif level == 0 or level >= steps then
			paragraph(body, perk.Describe(math.max(level, 1)), 18, Style.Text, 4)
		else
			paragraph(body, Format(Texts.perkNow, { text = perk.Describe(level) }), 16, Style.Muted, 4)
			paragraph(body, Format(Texts.perkNext, { text = perk.Describe(level + 1) }), 18, Style.Text, 5)
		end
		local extra = requirements(perk)
		if extra then
			paragraph(body, extra, 14, Style.Muted, 6)
		end
		if info.Reason then
			paragraph(body, info.Reason, 15, Style.Amber, 7)
		end
	end

	local caption = if info.State == "owned"
		then Texts.perkBought
		elseif hidden or not info.Cost then Texts.perkHiddenName
		else Format(
			if info.Level > 0 then Texts.perkUpgrade else Texts.perkBuy,
			{ cost = Components.coin(info.Cost) }
		)
	local buy = Style.button(panel, caption, function()
		-- The server buys tree steps: "perk#level".
		Components.send("perk", `{perk.Key}#{info.Level + 1}`)
	end, info.State == "available" and info.Reason == nil, "primary")
	buy.Name = "BuyPerk"
	buy.AnchorPoint = Vector2.new(0.5, 1)
	buy.Position = UDim2.new(0.5, 0, 1, -10)
	buy.Size = UDim2.new(1, -20, 0, BUY_HEIGHT)
	buy.TextSize = 20
	buy.ZIndex = 6
end

return Card
