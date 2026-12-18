--!strict
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Vector2, UDim, UDim2, Enum = roblox.Vector2, roblox.UDim, roblox.UDim2, roblox.Enum

local function event()
	local callbacks = {}
	return {
		Connect = function(_, callback)
			table.insert(callbacks, callback)
		end,
		Fire = function(_, ...)
			for _, callback in callbacks do
				callback(...)
			end
		end,
	}
end

local function make(class)
	local values = { ClassName = class, Name = class, Scale = 1, Position = UDim2.new(), AnchorPoint = Vector2.new() }
	local children, attributes = {}, {}
	for _, name in
		{
			"MouseEnter",
			"MouseLeave",
			"SelectionGained",
			"SelectionLost",
			"MouseButton1Down",
			"MouseButton1Up",
			"Activated",
		}
	do
		values[name] = event()
	end
	values.GetChildren = function()
		return table.clone(children)
	end
	values.IsA = function(_, requested)
		return requested == class
			or (requested == "GuiObject" and (class == "Frame" or class == "TextButton" or class == "TextLabel"))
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
			values[key] = value
		end,
	})
end

local sfxHistory = {}
local shared = {
	Catalog = "Catalog",
	Types = "Types",
	Config = { UiTheme = "Theme", Texts = { UI = "Texts" } },
	Util = { Format = "Format" },
}
local workspace = { CurrentCamera = { ViewportSize = Vector2.new(800, 634) } }
local services = {
	GuiService = {
		GetGuiInset = function()
			return Vector2.new(0, 36), Vector2.new(0, 0)
		end,
	},
	ReplicatedStorage = { Shared = shared },
	Workspace = workspace,
	TweenService = {
		Create = function(_, target, _, goal)
			return {
				Play = function()
					for key, value in goal do
						target[key] = value
					end
				end,
			}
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
	Sfx = {
		play = function(name)
			table.insert(sfxHistory, name)
		end,
	},
}
local ui = {
	Style = "Style",
	Components = "Components",
	Icons = "Icons",
	Format = "Formatting",
}
ui.Parent =
	{ Audio = { Sfx = "Sfx" }, Visuals = { ContainerPreview = "ContainerPreview", ItemPreview = "ItemPreview" } }
local env = {
	game = {
		GetService = function(_, name)
			return assert(services[name], name)
		end,
	},
	require = function(name)
		return assert(modules[name], tostring(name))
	end,
	Instance = { new = make },
	TweenInfo = {
		new = function(...)
			return { ... }
		end,
	},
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
modules.Components = loadFile(directory .. "Components.luau", ui)
local Window = loadFile(directory .. "Window.luau", ui)
local Dial = loadFile(directory .. "Screens/Dial.luau", { Parent = ui })
local Components, Style = modules.Components, modules.Style

local controller = fs.readFile("src/client/Controllers/SimulatorController.luau")
local start = assert(controller:find("local function stopDial", 1, true))
local finish = assert(controller:find("local function refresh", start, true))
local code = "local stopLocked = false\nlocal STOP_LOCK = 0.3\nlocal round = current\n"
	.. controller:sub(start, finish - 1)
	.. "\nreturn stopDial, bindStop"
local round =
	{ Id = "local-test", Start = 0, Phase = 0, Target = 0.25, Period = 5, Tolerance = 0.1, Stage = 1, Total = 3 }
local function buildStop()
	local bound, pending, opens
	opens = 0
	local context = {
		BindActionAtPriority = function(_, name, callback, touchButton, priority, key)
			assert(name == "CorpaDialStop" and touchButton == false)
			assert(key == Enum.KeyCode.Space and priority == Enum.ContextActionPriority.High.Value)
			bound = callback
		end,
		UnbindAction = function(_, name)
			assert(name == "CorpaDialStop")
			bound = nil
		end,
	}
	local stop, bind = luau.load(
		code,
		{
			environment = {
				ContextActionService = context,
				Enum = Enum,
				current = round,
				send = function(action, id)
					assert(action == "open" and id == round.Id)
					opens += 1
				end,
				task = {
					delay = function(_, callback)
						pending = callback
					end,
				},
			},
		}
	)()
	return function()
		stop(round)
	end,
		bind,
		function()
			return opens
		end,
		function(state)
			return assert(bound, "Space is not bound")("CorpaDialStop", state)
		end,
		function()
			assert(pending, "expected stop lock")()
			pending = nil
		end
end

local function pixels(udim, parent)
	return udim.Scale * parent + udim.Offset
end

local function checkGeometry(button, window, width, compact)
	local stroke = assert(button:FindFirstChild("Outline")).Thickness
	local visibleWidth = pixels(button.Parent.Size.X, math.min(width - 20, Window.DefaultSize.X))
	local margin = 0
	if not compact then
		local pad = assert(window.Content:FindFirstChildOfClass("UIPadding"))
		margin = pad.PaddingLeft.Offset
		visibleWidth -= pad.PaddingLeft.Offset + pad.PaddingRight.Offset
	end
	local scale = button:FindFirstChildOfClass("UIScale")
	local buttonWidth = pixels(button.Size.X, visibleWidth) * (if scale then scale.Scale else 1)
	local x = margin
		+ pixels(button.Position.X, visibleWidth)
		- (button.AnchorPoint and button.AnchorPoint.X or 0) * buttonWidth
	local clipWidth = if compact then visibleWidth else visibleWidth + margin * 2
	return x - stroke >= 0 and x + buttonWidth + stroke <= clipWidth
end

for _, viewport in
	{
		Vector2.new(1440, 900),
		Vector2.new(800, 634), -- screenshot proportions
		Vector2.new(390, 844),
		Vector2.new(800, 478), -- first regular height
		Vector2.new(800, 477), -- first side-dock height
		Vector2.new(740, 410),
	}
do
	workspace.CurrentCamera.ViewportSize = viewport
	local window = Window.build(make("ScreenGui"), function()
		error("Closed unexpectedly")
	end)
	local compact = Components.compact()
	window.SetCompact(compact)
	Components.setup(window.Content, window.Dock, function()
		error("Use the existing stop callback")
	end, function() end)
	Components.begin()
	local stop, bind, count, space, releaseLock = buildStop()
	bind(true)
	Dial.render(round, stop)
	local parent = if compact then window.Dock else window.Content
	local button = assert(parent:FindFirstChild(modules.Texts.dialStop))
	assert(window.Dock.Visible == compact and Components.preferred() == button)
	assert(button.Interactable and button.Selectable)
	assert(checkGeometry(button, window, viewport.X, compact), "regular stop face must fit at rest")

	table.clear(sfxHistory)
	local outline = assert(button:FindFirstChild("Outline"))
	assert(outline.Color == Style.Edge)
	button.MouseEnter:Fire()
	assert(checkGeometry(button, window, viewport.X, compact), "hovered stop face must fit")
	assert(not button:FindFirstChildOfClass("UIScale"), "stop must not resize on hover")
	assert(outline.Color == Style.Text and sfxHistory[1] == "hover")
	button.MouseButton1Down:Fire()
	assert(checkGeometry(button, window, viewport.X, compact), "pressed stop face must fit")
	button.MouseButton1Up:Fire()
	button.Activated:Fire()
	assert(count() == 1 and sfxHistory[2] == "click", "mouse stop must send exactly once")
	assert(space(Enum.UserInputState.Begin) == Enum.ContextActionResult.Sink and count() == 1)
	releaseLock()
	assert(
		space(Enum.UserInputState.Begin) == Enum.ContextActionResult.Sink and count() == 2,
		"Space sends and sinks jump"
	)
	assert(space(Enum.UserInputState.End) == Enum.ContextActionResult.Sink and count() == 2)
	releaseLock()
	button.SelectionGained:Fire()
	button.MouseLeave:Fire()
	assert(outline.Color == Style.Text, "mouse leaving must not clear gamepad focus")
	button.Activated:Fire()
	assert(count() == 3, "selected gamepad action must still stop")
	button.SelectionLost:Fire()
	assert(outline.Color == Style.Edge)
	bind(false)
end

local existing = Style.button(make("Frame"), "Ordinary button", function() end)
local scale = assert(existing:FindFirstChildOfClass("UIScale"))
existing.MouseEnter:Fire()
assert(scale.Scale == 1.05, "default buttons still retain their bounce")
existing.MouseButton1Down:Fire()
assert(scale.Scale == 0.92)
existing.MouseButton1Up:Fire()
existing.MouseLeave:Fire()
assert(scale.Scale == 1)

print(
	"Dial button: 6 normal/compact layouts, fixed rest/hover/press bounds, mouse/Space/gamepad, default button bounce"
)
