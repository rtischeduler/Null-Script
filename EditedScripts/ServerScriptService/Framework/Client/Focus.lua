-- Autofocus depth of field that behaves like a thin lens: the wider the aperture
-- and the closer the subject, the blurrier everything else gets.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LENSES = {
	{ name = "f/2.8", aperture = 6 },
	{ name = "f/1.4", aperture = 14 },
	{ name = "DOF OFF", aperture = 0 },
	{ name = "f/5.6", aperture = 3 },
}
local MAX_DISTANCE = 200

local Focus = {}

function Focus.new(config)
	local player = Players.LocalPlayer
	local effect = Instance.new("DepthOfFieldEffect")
	local lens, distance = 1, 40

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude

	local gui = Instance.new("ScreenGui")
	gui.Name = "Lens"
	gui.ResetOnSpawn = false
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -12, 0, 12)
	button.Size = UDim2.fromOffset(92, 34)
	button.BackgroundColor3 = config.Panel
	button.BackgroundTransparency = 0.35
	button.TextColor3 = config.Accent
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.Text = LENSES[lens].name
	Instance.new("UICorner").Parent = button
	button.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")

	local function cycle()
		lens = lens % #LENSES + 1
		button.Text = LENSES[lens].name
	end
	button.Activated:Connect(cycle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F then
			cycle()
		end
	end)

	RunService:BindToRenderStep("FrameworkFocus", Enum.RenderPriority.Camera.Value + 2, function(dt)
		local camera = workspace.CurrentCamera
		local aperture = LENSES[lens].aperture
		effect.Parent = camera
		effect.Enabled = aperture > 0

		params.FilterDescendantsInstances = { player.Character }
		local hit = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * MAX_DISTANCE, params)
		local target = hit and math.max(hit.Distance, 3) or MAX_DISTANCE
		-- ease in log space so near and far refocus at the same pace
		distance *= (target / distance) ^ (1 - math.exp(-7 * dt))

		effect.FocusDistance = distance
		effect.InFocusRadius = math.clamp(distance * 3 / math.max(aperture, 1), 2, 50)
		effect.FarIntensity = math.clamp(aperture / distance, 0.04, 0.75)
		-- kept low so the hammer stays readable
		effect.NearIntensity = math.clamp(aperture * 0.012, 0, 0.18)
	end)
end

return Focus
