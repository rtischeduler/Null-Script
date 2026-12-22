local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local DARK = Color3.fromRGB(18, 18, 20)
local ACTIVE = Color3.fromRGB(90, 90, 100)
local LIGHT = Color3.fromRGB(235, 235, 240)
local RADIUS = 56

local state = { x = 0, y = 0, jump = false, duck = false, sprint = false }

if not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled then
	return state
end

GuiService.TouchControlsEnabled = false

local gui = Instance.new("ScreenGui")
gui.Name = "SourceTouch"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function circle(parent, size, position, transparency)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.Position = position
	frame.BackgroundColor3 = DARK
	frame.BackgroundTransparency = transparency
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = LIGHT
	stroke.Transparency = 0.75
	stroke.Parent = frame
	frame.Parent = parent
	return frame
end

local zone = Instance.new("Frame")
zone.AnchorPoint = Vector2.new(0, 1)
zone.Position = UDim2.fromScale(0, 1)
zone.Size = UDim2.fromScale(0.4, 0.6)
zone.BackgroundTransparency = 1
zone.Active = true
zone.Parent = gui

local home = UDim2.new(0, 110, 1, -100)
local base = circle(zone, RADIUS * 2, home, 0.45)
local knob = circle(base, 52, UDim2.fromScale(0.5, 0.5), 0.1)

local stickInput, stickStart
local held = {}

zone.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch or stickInput then
		return
	end
	stickInput = input
	stickStart = Vector2.new(input.Position.X, input.Position.Y)
	local offset = stickStart - zone.AbsolutePosition
	base.Position = UDim2.fromOffset(offset.X, offset.Y)
end)

local function button(text, size, position, key, toggle)
	local frame = circle(gui, size, position, 0.35)
	frame.Active = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 14
	label.TextColor3 = LIGHT
	label.Text = text
	label.Parent = frame

	local function set(value)
		state[key] = value
		frame.BackgroundColor3 = value and ACTIVE or DARK
	end

	frame.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if toggle then
			set(not state[key])
		else
			held[input] = set
			set(true)
		end
	end)
end

button("JUMP", 84, UDim2.new(1, -74, 1, -84), "jump", false)
button("DUCK", 64, UDim2.new(1, -166, 1, -62), "duck", true)
button("SPRINT", 64, UDim2.new(1, -66, 1, -178), "sprint", true)

UserInputService.InputChanged:Connect(function(input)
	if input ~= stickInput then
		return
	end
	local delta = Vector2.new(input.Position.X, input.Position.Y) - stickStart
	if delta.Magnitude > RADIUS then
		delta = delta.Unit * RADIUS
	end
	knob.Position = UDim2.new(0.5, delta.X, 0.5, delta.Y)
	state.x, state.y = delta.X / RADIUS, -delta.Y / RADIUS
end)

UserInputService.InputEnded:Connect(function(input)
	if input == stickInput then
		stickInput = nil
		state.x, state.y = 0, 0
		base.Position = home
		knob.Position = UDim2.fromScale(0.5, 0.5)
	elseif held[input] then
		held[input](false)
		held[input] = nil
	end
end)

return state
