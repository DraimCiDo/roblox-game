--!nocheck
-- Runs the real UI builders/presenter. Synthetic insets/viewport sizes are not device playtests.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2, UDim, UDim2, Enum = roblox.Vector2, roblox.UDim, roblox.UDim2, roblox.Enum

local function event()
	local callbacks = {}
	return {
		Connect = function(_, callback)
			local slot = {callback = callback, connected = true}
			table.insert(callbacks, slot)
			return { Disconnect = function() slot.connected = false end }
		end,
		Fire = function(_, ...)
			for _, slot in table.clone(callbacks) do
				if slot.connected then slot.callback(...) end
			end
		end,
	}
end

local function make(class)
	local values = { ClassName = class, Name = class, Scale = 1, ZIndex = 1, Visible = true, Enabled = true, Size = UDim2.new(), AbsoluteSize = Vector2.new(), AbsolutePosition = Vector2.new(), Position = UDim2.new(), AnchorPoint = Vector2.new() }
	local children, attributes = {}, {}
	for _, name in {
		"Changed", "Triggered", "InputBegan", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost", "MouseButton1Down", "MouseButton1Up", "Activated",
	} do
		values[name] = event()
	end
	local signals = {}
	values.GetPropertyChangedSignal = function(_, property)
		if not signals[property] then signals[property] = event() end
		return signals[property]
	end
	values.GetChildren = function()
		return table.clone(children)
	end
	values.IsA = function(_, requested)
		return requested == class
			or (requested == "GuiObject" and (class == "Frame" or class == "TextButton" or class == "TextLabel" or class == "ScrollingFrame" or class == "TextBox"))
	end
	values.FindFirstChild = function(_, name)
		for _, child in children do
			if child.Name == name then
				return child
			end
		end
	end
	values.FindFirstChildOfClass = function(_, name)
		for _, child in children do
			if child.ClassName == name then
				return child
			end
		end
	end
	values.WaitForChild = function(self, name)
		return assert(self:FindFirstChild(name), name)
	end
	values.FindFirstAncestorOfClass = function(self, name)
		local ancestor = self.Parent
		while ancestor and not ancestor:IsA(name) do ancestor = ancestor.Parent end
		return ancestor
	end
	values.GetDescendants = function(self)
		local results = {}
		local function visit(root)
			for _, child in root:GetChildren() do
				table.insert(results, child)
				visit(child)
			end
		end
		visit(self)
		return results
	end
	values.Destroy = function(self)
		self.Parent = nil
	end
	values.ClearAllChildren = function()
		for _, child in table.clone(children) do
			child:Destroy()
		end
	end
	values.SetAttribute = function(_, key, value)
		attributes[key] = value
	end
	values.add = function(_, child)
		table.insert(children, child)
	end
	values.remove = function(_, child)
		table.remove(children, assert(table.find(children, child)))
	end
	return setmetatable({}, {
		__index = values,
		__newindex = function(self, key, value)
			if key == "Parent" then
				if values.Parent then
					values.Parent:remove(self)
				end
				if value then
					value:add(self)
				end
			end
			local previous = values[key]
			values[key] = value
			if class == "NumberValue" and key == "Value" and previous ~= value then values.Changed:Fire(value) end
		end,
	})
end

local sfxHistory = {}
local shared = {
	Catalog = "Catalog",
	Types = "Types",
	Config = { Monetization = "Monetization", DailyRewards = "DailyRewards", UiTheme = "Theme", Texts = { UI = "Texts" } },
	Util = { Format = "Format" },
}
local workspace = { CurrentCamera = { ViewportSize = Vector2.new(800, 634) } }
local services = {
	UserInputService = { KeyboardEnabled = true },
	GuiService = { IsTenFootInterface = function() return false end, GetGuiInset = function() return Vector2.new(0, 36), Vector2.new(0, 0) end },
	ReplicatedStorage = { Shared = shared },
	Workspace = workspace,
	TweenService = {
		Create = function(_, target, _, goal)
			return { Cancel = function() end, Play = function()
				for key, value in goal do
					target[key] = value
				end
			end }
		end,
	},
}
local modules = {
	Catalog = {},
	Types = {},
	ContainerPreview = {},
	ItemPreview = {},
	Icons = {},
	Formatting = {},
	Sfx = { play = function(name) table.insert(sfxHistory, name) end },
}
local ui = {
	Style = "Style",
	Components = "Components",
	Icons = "Icons",
	Format = "Formatting",
	StatusStrip = "StatusStrip",
}
ui.Parent = { Audio = { Sfx = "Sfx" }, Visuals = { ContainerPreview = "ContainerPreview", ItemPreview = "ItemPreview" } }
local env = {
	game = { GetService = function(_, name) return assert(services[name], name) end },
	require = function(name) return assert(modules[name], tostring(name)) end,
	Instance = { new = make },
	task = { delay = function() end },
	TweenInfo = { new = function(...) return { ... } end },
	Enum = Enum,
	Color3 = roblox.Color3,
	Font = roblox.Font,
	UDim = UDim,
	UDim2 = UDim2,
	Vector2 = Vector2,
	ColorSequence = roblox.ColorSequence,
	ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
}
local function loadFile(path, parent)
	local options = table.clone(env)
	options.script = { Parent = parent }
	return luau.load(fs.readFile(path), { environment = options, debugName = path })()
end
local directory = "src/client/UI/"
modules.Theme = loadFile("src/shared/Config/UiTheme.luau")
modules.Texts = loadFile("src/shared/Config/Texts/UI.luau")
modules.Format = loadFile("src/shared/Util/Format.luau")
modules.Style = loadFile(directory .. "Style.luau", ui)
local Harness = require("./harness")
modules.Catalog = Harness.require("ReplicatedStorage.Shared.Catalog")
modules.Monetization = Harness.require("ReplicatedStorage.Shared.Config.Monetization")
modules.DailyRewards = Harness.require("ReplicatedStorage.Shared.Config.DailyRewards")
modules.Formatting = loadFile(directory .. "Format.luau", ui)
modules.Icons = loadFile(directory .. "Icons.luau", ui)
modules.Components = loadFile(directory .. "Components.luau", ui)
modules.StatusStrip = loadFile(directory .. "StatusStrip.luau", ui)
local Hud = loadFile(directory .. "Hud.luau", ui)

local overlay = make("ScreenGui")
local layer = make("Frame")
layer.Name, layer.Parent = "HUD", overlay
local keys = {"Perks","Reward","Shop","Settings"}
local counters, callbacks = {}, {}
for _,k in keys do
	counters[k] = 0
	callbacks[k] = function() counters[k] += 1 end
end
overlay.AbsoluteSize = Vector2.new(0,0)
Hud.build(layer,callbacks,overlay)
local card = assert(overlay:FindFirstChild("PlayerStatus"), "status must not inherit landscape UIScale")
local menu = assert(layer:FindFirstChild("Menus"), "menu shortcuts must stay inside legacy HUD")
local notices = assert(overlay:FindFirstChild("Notices"))
local screenMenu = make("Frame")
screenMenu.Name, screenMenu.Parent, screenMenu.Visible = "Menu", overlay, false
for _,entry in {{"Perks","perksButton","P"},{"Reward","rewardButton","G"},{"Shop","shopButton","B"},{"Settings","settingsButton","O"}} do
	local button = assert(menu:FindFirstChild(modules.Texts[entry[2]]))
	assert(button:FindFirstChild("Клавиша") and button.Interactable)
	button.Activated:Fire()
	assert(counters[entry[1]] == 1, "shortcut callback changed")
end
local profiles = {
	-- width, height, already-consumed leading/right/top/bottom CoreUI + notch margins
	{"small-portrait",320,568,0,0,36,0},
	{"portrait",360,640,0,0,36,18},
	{"iphone-notch",390,844,0,0,78,34},
	{"short-landscape",568,320,0,0,36,0},
	{"notch-landscape",844,390,59,59,38,21},
	{"tablet",720,960,12,12,40,15},
	{"desktop",1440,900,0,0,36,0},
	{"ultrawide",2048,1020,0,0,36,0},
}
local values = {
	{Coins=250,Opened=8,Orders=0,Perks={},OrderPrice=2500,Passes={}},
	{Coins=102000,Opened=20,Orders=1,Perks={orders=2},OrderPrice=2500,Passes={orderSlot=true}},
	{Coins=99999,Opened=150,Orders=2,Perks={orders=2},OrderPrice=2500,Passes={}},
	{Coins=18405000000,Opened=1000000,Orders=2,Perks={orders=1},OrderPrice=2500,Passes={}},
}
local function readRect(obj)
	local w,h=obj.Size.X.Offset,obj.Size.Y.Offset
	return {x=obj.Position.X.Offset-obj.AnchorPoint.X*w, y=obj.Position.Y.Offset-obj.AnchorPoint.Y*h,w=w,h=h}
end
local function overlaps(a,b)
	return a.x < b.x+b.w and b.x < a.x+a.w and a.y < b.y+b.h and b.y < a.y+a.h
end
local layouts={}
local stageBar = assert(card:FindFirstChild("Progress"))
local function meter(f)
	assert(math.abs(stageBar:FindFirstChild("Fraction").Value - f) < 1e-5)
	assert(#stageBar:GetChildren() == 13)
	local lit = 0
	for i = 1, 12 do
		local segment = assert(stageBar:FindFirstChild("Segment" .. i))
		local fill = assert(segment:FindFirstChild("Fill"))
		assert(not segment.Active and not segment.Selectable and not segment.Interactable)
		assert(not fill.Active and not fill.Selectable and not fill.Interactable)
		assert(math.abs(segment.Position.X.Scale - (i - 1) / 12) < 1e-5)
		assert(math.abs(segment.Size.X.Scale - 1 / 12) < 1e-5 and segment.Size.X.Offset == -2)
		local portion = math.clamp(f * 12 - (i - 1), 0, 1)
		assert(math.abs(fill.Size.X.Scale - portion) < 1e-5 and fill.Visible == (portion > 0))
		if i == 1 then
			assert(segment.BackgroundColor3 == roblox.Color3.fromRGB(65,64,58))
			assert(fill.BackgroundColor3 == roblox.Color3.fromRGB(239,180,87))
		end
		lit += fill.Size.X.Scale
	end
	assert(math.abs(lit / 12 - f) < 1e-5, "segments visually preserve exact progress")
end
local function lum(c)
	local function linear(v)
		return if v <= .04045 then v / 12.92 else ((v + .055) / 1.055)^2.4
	end
	return .2126 * linear(c.R) + .7152 * linear(c.G) + .0722 * linear(c.B)
end
local face = assert(card:FindFirstChild("Face"))
local rim = assert(card:FindFirstChild("Rim"))
assert(#face:GetChildren() == 13 and #rim:GetChildren() == 15)
local surface = face:FindFirstChild("Body").BackgroundColor3
assert(surface == roblox.Color3.fromRGB(26,32,36))
for _, name in {"Balance","BalanceCaption","Level","Orders","ProgressCount"} do
	local field = card:FindFirstChild(name)
	assert((lum(field.TextColor3) + .05) / (lum(surface) + .05) >= 7)
	assert(not field.Active and not field.Selectable and not field.Interactable)
end
local checks=0
for i,p in profiles do
	local name,wx,hy,left,right,top,bottom=table.unpack(p)
	local safeW,safeH=wx-left-right,hy-top-bottom
	workspace.CurrentCamera.ViewportSize=Vector2.new(wx,hy)
	overlay.AbsoluteSize=Vector2.new(safeW,safeH)
	overlay:GetPropertyChangedSignal("AbsoluteSize"):Fire()
	local cw,ch = card.Size.X.Offset, card.Size.Y.Offset
	local cardX,cardY = (safeW-cw)*0.5, card.Position.Y.Offset
	assert(cardX>=7 and cardY>=3 and cw+cardX<safeW and ch+cardY<safeH)
	assert(not card.Active and not card.Selectable and not card.Interactable and card.ZIndex==1)
	assert(stageBar.Visible)
	assert(not overlaps({x=cardX-1,y=cardY-1,w=cw+2,h=ch+2}, {x=safeW-72,y=48,w=64,h=24}), "overlaps ADMIN: "..name)
	-- The left control rail retains its old 72*scale width/height and position.
	local scale=math.clamp(hy/760,0.68,1)
	assert(not overlaps({x=cardX,y=cardY,w=cw,h=ch}, {x=12*scale,y=safeH*0.42-(72*4+10*3)*scale/2,w=72*scale,h=(72*4+10*3)*scale}), "overlaps menu: "..name)
	local boxes={}
	for _,n in {"Coin","BalanceCaption","Balance","Divider","Level","Orders","Progress","ProgressCount"} do
		boxes[n]=readRect(assert(card:FindFirstChild(n),n))
		local r=boxes[n]
		assert(r.x>=0 and r.y>=0 and r.w>0 and r.h>0 and r.x+r.w<=cw and r.y+r.h<=ch,n.." overflows "..name)
	end
	for a,box in boxes do for b,other in boxes do
		if a~=b then assert(not overlaps(box,other),name..": overlap "..a.." and "..b) end
	end end
	local stages={}
	for _,v in values do
		Hud.update(v,true)
		local level,floor,ceil=modules.Catalog.levelRange(v.Opened)
		local progress = if ceil then (v.Opened-floor)/(ceil-floor) else 1
		meter(progress)
		assert(card:FindFirstChild("Balance").Text==modules.Formatting.short(v.Coins))
		assert(card:FindFirstChild("Level").Text==modules.Format(modules.Texts.levelShort,{level=level}))
		assert(card:FindFirstChild("Orders").Text==modules.Format(modules.Texts.ordersCount,{orders=v.Orders,maximum=1+(v.Perks.orders or 0)+modules.Monetization.extraOrderSlots(v.Passes)}))
		assert(card:FindFirstChild("ProgressCount").Text==(if ceil then `{v.Opened} / {ceil}` else modules.Texts.levelMax))
		assert(cw==card.Size.X.Offset and ch==card.Size.Y.Offset and card:FindFirstChildOfClass("UIScale")==nil)
		local sample={fill=stageBar:FindFirstChild("Fraction").Value,labels={}}
		for _,n in {"BalanceCaption","Balance","Level","Orders","ProgressCount"} do
			local l=card:FindFirstChild(n)
			assert(l.TextScaled and not l.TextWrapped and l:FindFirstChild("TypeSize").MinTextSize>=10)
			sample.labels[n]={text=l.Text, max=l:FindFirstChild("TypeSize").MaxTextSize}
		end
		table.insert(stages,sample)
		checks+=1
	end
	screenMenu.Visible=false
	Hud.notice("Тест")
	assert(notices.Position.Y.Offset>cardY+ch)
	screenMenu.Visible=true
	Hud.notice("Тест")
	assert(notices.Position.Y.Offset==(if modules.Components.compact() then 4 else 72))
	screenMenu.Visible=false
	table.insert(layouts,{name=name,viewport={wx,hy},insets={left,right,top,bottom},card={x=left+cardX,y=top+cardY,w=cw,h=ch},boxes=boxes,stages=stages})
end
assert(counters.Perks==1 and counters.Shop==1)
-- A new level has cumulative 12/30 opened but its own progress is zero.
Hud.update({Coins=102000,Opened=12,Orders=1,Perks={},OrderPrice=2500,Passes={}},true)
assert(card:FindFirstChild("ProgressCount").Text=="12 / 30")
meter(0)
-- Regression through rotation while the gauge has an intermediate partial cell.
Hud.update(values[2],true)
overlay.AbsoluteSize = Vector2.new(360, 586)
overlay:GetPropertyChangedSignal("AbsoluteSize"):Fire()
assert(stageBar.Size.X.Offset >= 48)
meter(8 / 18)
-- Touch-only keyboard hints must stay absent and existing tap actions remain reachable.
services.UserInputService.KeyboardEnabled = false
local touchOverlay, touchLayer = make("ScreenGui"), make("Frame")
touchOverlay.AbsoluteSize, touchLayer.Parent = Vector2.new(360,586), touchOverlay
Hud.build(touchLayer,callbacks,touchOverlay)
local touchMenu = touchLayer:FindFirstChild("Menus")
for _,entry in {{"Perks","perksButton"},{"Reward","rewardButton"},{"Shop","shopButton"},{"Settings","settingsButton"}} do
	local button = assert(touchMenu:FindFirstChild(modules.Texts[entry[2]]))
	assert(not button:FindFirstChild("Клавиша") and button.Interactable)
	button.Activated:Fire()
	assert(counters[entry[1]] == 2)
end
local process=require("@lune/process")
if process.env.CORPA_HUD_FIXTURE=="1" then
	fs.writeFile("build/hud-layouts.json",require("@lune/serde").encode("json",layouts,true))
end
print(`Mobile HUD: {#profiles} inset-aware viewports, {checks} live status updates, anchor/overlap, exact 12-segment fractions (incl. rotation and level boundaries), contrast, menu controls and notices passed (synthetic).`)


-- An input-layer regression of the real iPhone 7 (374x666, portrait) issue.
-- Uses real SimulatorController / AdminController / Hud / Window / Settings,
-- with off-engine hit testing of the actual red X and AdminToggle geometry.
local playerGui = make("PlayerGui")
local player = make("Player")
playerGui.Parent = player
services.Players = { LocalPlayer = player }
local chatService = make("TextChatService")
services.TextChatService = chatService
services.ContextActionService = { BindActionAtPriority = function() end, UnbindAction = function() end }
services.RunService = { RenderStepped = event() }
services.UserInputService.GetLastInputType = function() return Enum.UserInputType.Touch end
services.UserInputService.InputBegan = event()
services.UserInputService.InputChanged = event()
services.UserInputService.InputEnded = event()
workspace.CurrentCamera.ViewportSize = Vector2.new(374, 666)
local safeSize = Vector2.new(374, 630)
workspace.CurrentCamera.GetPropertyChangedSignal = function() return event() end
workspace.GetServerTimeNow = function() return 0 end
env.task.spawn = function() end
env.task.defer = function() end
env.task.wait = coroutine.yield
local previewVolumes, actions = {}, {}
modules.Sfx.preload = function() end
modules.Sfx.setVolumes = function(uiValue, worldValue)
	table.insert(previewVolumes, {ui = uiValue, world = worldValue})
end
local remotes = {
	Action = {FireServer = function(_, ...) table.insert(actions, {...}) end},
	Admin = {OnClientEvent = event()},
	Interface = {OnClientEvent = event()},
}
shared.Network = { Remotes = "Remotes" }
shared.Config.LocalScenePreview = "LocalScene"
shared.Config.LocalPreviewAdmin = "LocalAdmin"
modules.LocalScene, modules.LocalAdmin = { Enabled = true }, { Enabled = true }
modules.Remotes = {
	Events = {Action="Action", Admin="Admin", Interface="Interface"},
	event = function(key) return assert(remotes[key], key) end,
}
local dataEvent = event()
modules.Data = { OnChanged = function(_, callback) dataEvent:Connect(callback) end }
local noOp = function() end
modules.Guide = {build=noOp, hide=noOp}
ui.Hud, modules.Hud = "Hud", Hud
ui.Guide = "Guide"
ui.Window, ui.Menus = "Window", "Menus"
modules.Window = loadFile(directory .. "Window.luau", ui)
modules.Menus = loadFile(directory .. "Menus.luau", ui)
ui.Screens = {Parent=ui}
for _, name in {"Collections","Daily","Dial","Inventory","Loot","Mop","Pipes","Perks","Showcase","Settings","Shop","Terminal"} do
	ui.Screens[name] = name
	modules[name] = {reset=noOp, render=noOp, tick=noOp}
end
modules.Settings = loadFile(directory .. "Screens/Settings.luau", ui.Screens)
local controllers = {DataController="Data", AdminController="AdminController", Parent={UI=ui, Audio=ui.Parent.Audio}}
modules.AdminController = loadFile("src/client/Controllers/AdminController.luau", controllers)
local simulator = loadFile("src/client/Controllers/SimulatorController.luau", controllers)
modules.AdminController:Start()
local loop = coroutine.create(function() simulator:Start() end)
local started, reason = coroutine.resume(loop)
assert(started, tostring(reason))
local corpa = playerGui:WaitForChild("CORPA")
corpa.AbsoluteSize = safeSize
corpa:GetPropertyChangedSignal("AbsoluteSize"):Fire()
local panel = corpa:WaitForChild("Menu")
local backdrop = corpa:WaitForChild("Backdrop")
local function findButton(root, name)
	for _, node in root:GetDescendants() do
		if node:IsA("TextButton") and node.Name == name then return node end
	end
	error("missing button " .. name)
end
local close = findButton(panel, "X")
local settings = findButton(corpa:WaitForChild("HUD"), modules.Texts.settingsButton)
local shop = findButton(corpa:WaitForChild("HUD"), modules.Texts.shopButton)
local data = table.clone(values[1])
data.Daily = {Day=0, Claimed=0, Rewards={}, Seconds=0, Counting=false}
data.Mop, data.Pipes = {Spots=0,Upgrades={}}, {Fixed=0,Upgrades={}}
data.Collections, data.Displays, data.Inventory, data.Effects = {}, {}, {}, {}
data.Effect, data.VolumeUi, data.VolumeWorld = "normal", 0.6, 0.5
dataEvent:Fire(data)

-- Consider Button.Activated only when the touch point is within a visible GUI
-- and the highest-DisplayOrder ScreenGui enabled for input at that point.
local function dim(u, span) return u.Scale * span + u.Offset end
local function rectFor(item)
	if item:IsA("ScreenGui") then return {x=0,y=0,w=safeSize.X,h=safeSize.Y} end
	local p = rectFor(item.Parent)
	local w, h = dim(item.Size.X, p.w), dim(item.Size.Y, p.h)
	local limit = item:FindFirstChildOfClass("UISizeConstraint")
	if limit and limit.MaxSize then w, h = math.min(w,limit.MaxSize.X), math.min(h,limit.MaxSize.Y) end
	return {x=p.x+dim(item.Position.X,p.w)-item.AnchorPoint.X*w,
		y=p.y+dim(item.Position.Y,p.h)-item.AnchorPoint.Y*h,w=w,h=h}
end
local function inputOrder(target)
	local node = target
	while node and not node:IsA("ScreenGui") do
		if not node.Visible or node.Interactable == false then return nil end
		node = node.Parent
	end
	return if node and node.Enabled then node.DisplayOrder else nil
end
local function touch(x,y,buttons)
	local winner, order = nil, -1
	for _, target in buttons do
		local rect, rank = rectFor(target), inputOrder(target)
		if rank and rank > order and x >= rect.x and x < rect.x+rect.w and y >= rect.y and y < rect.y+rect.h then
			winner, order = target, rank
		end
	end
	if winner then winner.Activated:Fire({UserInputType=Enum.UserInputType.Touch}) end
	return winner
end
local function tap(target, candidates)
	local rect = rectFor(target)
	return touch(rect.x+rect.w*0.5,rect.y+rect.h*0.5,candidates or {target})
end

assert(not playerGui:FindFirstChild("AdminPanel") and not chatService:FindFirstChild("AdminCommand"))
settings.Activated:Fire({UserInputType=Enum.UserInputType.Touch})
assert(panel.Visible and backdrop.Visible)
assert(not playerGui:FindFirstChild("AdminPanel"), "modal must not grant an unapproved client the admin UI")
remotes.Admin.OnClientEvent:Fire("enabled")
local adminGui = playerGui:WaitForChild("AdminPanel")
local admin = adminGui:WaitForChild("AdminToggle")
local adminPanel = assert(adminGui:FindFirstChildOfClass("Frame"))
local adminCommand = chatService:WaitForChild("AdminCommand")
assert(adminGui.DisplayOrder == 100 and corpa.DisplayOrder == 12)
assert(not adminGui.Enabled and not adminPanel.Visible, "late authorization must not create an overlapping hit target")
assert(close.Interactable)
local closeRect, adminRect = rectFor(close), rectFor(admin)
assert(overlaps(closeRect, adminRect), "fixture must capture the old iPhone 7 overlap")
local conflictX = (math.max(closeRect.x,adminRect.x)+math.min(closeRect.x+closeRect.w,adminRect.x+adminRect.w))/2
local conflictY = (math.max(closeRect.y,adminRect.y)+math.min(closeRect.y+closeRect.h,adminRect.y+adminRect.h))/2
adminCommand.Triggered:Fire()
assert(not adminPanel.Visible, "chat must not open admin above an active gameplay modal")

-- Existing Settings touch path: tap only the UI volume slider and release.
local content = panel:WaitForChild("Content")
local sliders = {}
for _, element in content:GetDescendants() do
	if element.Name == "Ползунок" then table.insert(sliders, element) end
end
assert(#sliders == 2)
local track = sliders[1].Parent
track.AbsolutePosition, track.AbsoluteSize = Vector2.new(25,160), Vector2.new(220,18)
local slideInput = {UserInputType=Enum.UserInputType.Touch, Position=Vector2.new(25+220*0.35,170)}
sliders[1].InputBegan:Fire(slideInput)
assert(modules.Settings.isDragging() and content.ScrollingEnabled==false)
assert(math.abs(previewVolumes[#previewVolumes].ui - .35) < 1e-5 and previewVolumes[#previewVolumes].world==nil)
services.UserInputService.InputEnded:Fire(slideInput)
assert(content.ScrollingEnabled and not modules.Settings.isDragging())
assert(actions[#actions][1]=="setVolume" and actions[#actions][2]=="ui" and actions[#actions][3]=="35")

assert(touch(conflictX,conflictY,{close,admin})==close, "old overlapping touch must close Settings")
assert(not panel.Visible and not backdrop.Visible and adminGui.Enabled and not adminPanel.Visible)
assert(tap(admin)==admin and adminPanel.Visible)
shop.Activated:Fire({UserInputType=Enum.UserInputType.Touch})
assert(panel.Visible and not adminGui.Enabled and adminPanel.Visible, "suspend without discarding already-open admin panel")
assert(tap(close,{close,admin})==close and adminGui.Enabled and adminPanel.Visible)
adminCommand.Triggered:Fire()
assert(not adminPanel.Visible)
remotes.Interface.OnClientEvent:Fire("menu","terminal")
assert(panel.Visible and not adminGui.Enabled)
assert(tap(close,{close,admin})==close and adminGui.Enabled)
print("iPhone 7 portrait modal: Settings and the higher-DisplayOrder ADMIN toggle overlap geometrically; the conflict tap reaches X, admin restores, aliases and touch volume preserved (real builders, synthetic input).")
