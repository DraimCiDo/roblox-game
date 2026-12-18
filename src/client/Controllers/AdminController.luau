--!strict
-- Test admin panel (ADMIN button, Backquote or Insert key, or /admin in chat). It is built only after the server confirms the rights; the server re-checks
-- every command, so this file grants nothing by itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local Catalog = require(ReplicatedStorage.Shared.Catalog)
local Remotes = require(ReplicatedStorage.Shared.Network.Remotes)
local SceneProfile = require(ReplicatedStorage.Shared.Config.LocalScenePreview)
local AdminProfile = require(ReplicatedStorage.Shared.Config.LocalPreviewAdmin)

local AdminController = {}

local remote: RemoteEvent
local gui: ScreenGui? = nil
local panel: Frame? = nil
local status: TextLabel? = nil
local gameplayModalOpen = false

-- The admin ScreenGui sits above CORPA while playing. Yield its whole input
-- layer to the gameplay modal (including its close button), without discarding
-- the authorized panel's prior state, or changing the handshake or commands.
function AdminController:SetGameplayModalOpen(open: boolean): ()
	gameplayModalOpen = open
	local screen = gui
	if screen then
		screen.Enabled = not open
	end
end

local function label(parent: Instance, text: string, order: number): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.Size = UDim2.new(1, 0, 0, 20)
	item.Font = Enum.Font.GothamBold
	item.TextSize = 14
	item.TextColor3 = Color3.new(1, 1, 1)
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.Text = text
	item.LayoutOrder = order
	item.Parent = parent
	return item
end

local function button(parent: Instance, text: string, order: number, onClick: () -> ()): TextButton
	local item = Instance.new("TextButton")
	item.Size = UDim2.new(1, 0, 0, 28)
	item.BackgroundColor3 = Color3.fromRGB(60, 90, 140)
	item.Font = Enum.Font.GothamBold
	item.TextSize = 14
	item.TextColor3 = Color3.new(1, 1, 1)
	item.Text = text
	item.LayoutOrder = order
	item.Parent = parent
	item.Activated:Connect(onClick)
	return item
end

local function amountBox(parent: Instance, default: string, order: number): TextBox
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 26)
	box.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	box.Font = Enum.Font.Gotham
	box.TextSize = 14
	box.TextColor3 = Color3.new(1, 1, 1)
	box.ClearTextOnFocus = false
	box.Text = default
	box.LayoutOrder = order
	box.Parent = parent
	return box
end

local function build(): ()
	local screen = Instance.new("ScreenGui")
	screen.Name = "AdminPanel"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 100
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(0, 220, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Position = UDim2.new(1, -232, 0, 80)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	frame.Visible = false
	frame.Parent = screen
	panel = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = frame

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	label(frame, "Test admin", nextOrder())
	local coins = amountBox(frame, "100000", nextOrder())
	button(frame, "Add coins", nextOrder(), function()
		remote:FireServer("coins", coins.Text)
	end)
	local level = amountBox(frame, "5", nextOrder())
	button(frame, "Set lab level", nextOrder(), function()
		remote:FireServer("level", level.Text)
	end)
	for _, kind in Catalog.Kinds do
		button(frame, `Queue {kind}`, nextOrder(), function()
			remote:FireServer("order", kind)
		end)
	end
	button(frame, "Max all perks", nextOrder(), function()
		remote:FireServer("perks", "max")
	end)
	button(frame, "Clear perks", nextOrder(), function()
		remote:FireServer("perks", "none")
	end)
	status = label(frame, "", nextOrder())
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- Authorization can arrive after a gameplay modal already opened.
	screen.Enabled = not gameplayModalOpen
	gui = screen
	screen.Parent = playerGui
end

local function toggle(): ()
	if panel and not gameplayModalOpen then
		panel.Visible = not panel.Visible
	end
end

-- The gameplay button opens the panel without requiring keyboard or chat.
local function addToggleButton(screen: ScreenGui): ()
	local open = Instance.new("TextButton")
	open.Name = "AdminToggle"
	open.Size = UDim2.new(0, 64, 0, 24)
	open.Position = UDim2.new(1, -72, 0, 48)
	open.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	open.Font = Enum.Font.GothamBold
	open.TextSize = 12
	open.TextColor3 = Color3.new(1, 1, 1)
	open.Text = "ADMIN"
	open.Activated:Connect(toggle)
	open.Parent = screen
end

local function bindControls(protectExistingAlias: boolean): ()
	if not protectExistingAlias then
		-- Backquote or Insert (F9 is the Roblox developer console).
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and (input.KeyCode == Enum.KeyCode.Backquote or input.KeyCode == Enum.KeyCode.Insert) then
				toggle()
			end
		end)
	end
	if protectExistingAlias then
		for _, child in TextChatService:GetChildren() do
			if
				child.Name == "AdminCommand"
				or (
					child:IsA("TextChatCommand")
					and (string.lower(child.PrimaryAlias) == "/admin" or string.lower(child.SecondaryAlias) == "/admin")
				)
			then
				return
			end
		end
	end
	local command = Instance.new("TextChatCommand")
	command.Name = "AdminCommand"
	command.PrimaryAlias = "/admin"
	command.Triggered:Connect(toggle)
	command.Parent = TextChatService
end

function AdminController:Start(): ()
	local scoped = SceneProfile.Enabled or AdminProfile.Enabled
	remote = Remotes.event(Remotes.Events.Admin)
	remote.OnClientEvent:Connect(function(mode: unknown, text: unknown)
		if mode == "enabled" then
			if not gui then
				build()
				if gui then
					addToggleButton(gui)
					if scoped then
						bindControls(true)
					end
				end
			end
		elseif mode == "result" and status and typeof(text) == "string" then
			status.Text = text
		end
	end)
	if not scoped then
		bindControls(false)
	end
	-- The server may not be listening yet at the first try, so ask again until it answers.
	task.spawn(function()
		for _ = 1, 15 do
			if gui then
				return
			end
			remote:FireServer("hello")
			task.wait(2)
		end
	end)
end

return AdminController
