--!nocheck
-- Studio command-bar snippet: lays out every item model in a grid at the origin of Workspace, with its key
-- as a label, so the models can be reviewed side by side. Run with Rojo connected; delete the folder
-- "ItemGallery" afterwards. It only reads shared modules and creates unanchored-free preview parts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local ItemModels = require(ReplicatedStorage.Shared.Models.ItemModels)

local old = Workspace:FindFirstChild("ItemGallery")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name = "ItemGallery"
folder.Parent = Workspace

local keys = {}
for key in Catalog.Items do
	table.insert(keys, key)
end
table.sort(keys)

local columns = 8
local spacing = 9
for index, key in keys do
	local column = (index - 1) % columns
	local row = (index - 1) // columns
	local model = Instance.new("Model")
	model.Name = key
	model.Parent = folder
	ItemModels.build(key, model, { Full = true })
	model:PivotTo(CFrame.new(column * spacing, 0, -row * spacing))
	local label = Instance.new("Part")
	label.Anchored = true
	label.CanCollide = false
	label.Transparency = 1
	label.Size = Vector3.new(4, 0.2, 1)
	label.Position = Vector3.new(column * spacing, 0.1, -row * spacing + 3.5)
	label.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 24)
	gui.StudsOffset = Vector3.new(0, 0.5, 0)
	gui.Parent = label
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = key
	text.Parent = gui
end
print(`[ItemGallery] {#keys} items placed`)
