local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Tools = require(script.Parent.ToolData)

local Hud = {}

local function make(className, parent, props)
	local object = Instance.new(className)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function corner(parent, radius)
	make("UICorner", parent, { CornerRadius = radius or UDim.new(1, 0) })
end

function Hud.new(config, controls, viewmodel)
	local gui = make("ScreenGui", Players.LocalPlayer:WaitForChild("PlayerGui"), { Name = "Hud", ResetOnSpawn = false })
	local center = Vector2.new(0.5, 0.5)

	local function button(parent, text, position, size)
		local b = make("TextButton", parent, {
			AnchorPoint = center, Position = position, Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = config.Panel, BackgroundTransparency = 0.4, AutoButtonColor = false,
			Text = text, TextColor3 = Color3.new(1, 1, 1), TextSize = 14, Font = Enum.Font.GothamBold,
		})
		corner(b)
		make("UIStroke", b, {
			Color = Color3.new(1, 1, 1), Transparency = 0.7, Thickness = 1.5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		})
		return b
	end

	local dot = make("Frame", gui, {
		AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
	})
	corner(dot)

	local title = make("TextLabel", gui, {
		Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(150, 30),
		BackgroundColor3 = config.Panel, BackgroundTransparency = 0.35, BorderSizePixel = 0,
		Text = config.Title, TextColor3 = config.Accent, TextSize = 18, Font = Enum.Font.Oswald,
	})
	corner(title, UDim.new(0, 4))

	-- tool bar
	local slots = {}
	local function select(index)
		for i, slot in slots do
			slot.TextColor3 = i == index and config.Accent or Color3.new(1, 1, 1)
			slot.BackgroundTransparency = i == index and 0.15 or 0.55
		end
		viewmodel.setVisible(Tools[index].name == "SLEDGE")
	end
	for i, tool in Tools do
		local x = (i - (#Tools + 1) / 2) * 92
		local slot = make("TextButton", gui, {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, x, 1, -10), Size = UDim2.fromOffset(86, 40),
			BackgroundColor3 = config.Panel, BorderSizePixel = 0,
			Text = tool.name, TextSize = 14, Font = Enum.Font.GothamBold,
		})
		corner(slot, UDim.new(0, 5))
		slot.Activated:Connect(function()
			select(i)
		end)
		slots[i] = slot
	end
	select(1)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
			viewmodel.swing()
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			controls.sprint = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.LeftShift then
			controls.sprint = false
		end
	end)

	if not UserInputService.TouchEnabled then
		return
	end

	-- floating joystick in the lower left
	local zone = make("TextButton", gui, {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(0.38, 0.6),
		BackgroundTransparency = 1, Text = "",
	})
	local ring = make("Frame", gui, {
		AnchorPoint = center, Size = UDim2.fromOffset(120, 120), Visible = false,
		BackgroundColor3 = config.Panel, BackgroundTransparency = 0.6,
	})
	corner(ring)
	local knob = make("Frame", ring, {
		AnchorPoint = center, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.3,
	})
	corner(knob)

	local finger, origin
	zone.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and not finger then
			finger, origin = input, Vector2.new(input.Position.X, input.Position.Y)
			local offset = origin - gui.AbsolutePosition
			ring.Position = UDim2.fromOffset(offset.X, offset.Y)
			ring.Visible = true
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == finger then
			local delta = Vector2.new(input.Position.X, input.Position.Y) - origin
			local clamped = delta.Magnitude > 46 and delta.Unit * 46 or delta
			controls.move = clamped / 46
			knob.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger, controls.move, ring.Visible = nil, Vector2.zero, false
			knob.Position = UDim2.fromScale(0.5, 0.5)
		end
	end)

	local swing = button(gui, "SWING", UDim2.new(1, -150, 1, -80), 84)
	swing.Activated:Connect(viewmodel.swing)

	local jump = button(gui, "JUMP", UDim2.new(1, -60, 1, -120), 68)
	jump.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			controls.jump = true
		end
	end)
	jump.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			controls.jump = false
		end
	end)

	local run = button(gui, "RUN", UDim2.new(1, -60, 1, -205), 60)
	run.Activated:Connect(function()
		controls.sprint = not controls.sprint
		run.TextColor3 = controls.sprint and config.Accent or Color3.new(1, 1, 1)
	end)
end

return Hud
