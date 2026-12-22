-- First-person sledgehammer held in front of the camera.
local RunService = game:GetService("RunService")

local Viewmodel = {}

function Viewmodel.new()
	local model = Instance.new("Model")
	local parts = {}
	local function add(size, offset, material, color)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.Material, p.Color = size, material, color
		p.Parent = model
		parts[p] = offset
	end
	add(Vector3.new(0.14, 1.7, 0.14), CFrame.new(), Enum.Material.Wood, Color3.fromRGB(128, 88, 52))
	add(Vector3.new(0.8, 0.42, 0.42), CFrame.new(0, 0.95, 0), Enum.Material.Metal, Color3.fromRGB(72, 74, 78))
	add(Vector3.new(0.34, 0.36, 0.34), CFrame.new(0, -0.55, 0), Enum.Material.SmoothPlastic, Color3.fromRGB(214, 170, 132))

	local swingStart = -1
	local visible = true
	local rest = CFrame.new(0.95, -1, -1.9) * CFrame.Angles(math.rad(-18), math.rad(-20), math.rad(14))

	RunService:BindToRenderStep("FrameworkViewmodel", Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		model.Parent = visible and camera or nil
		local t = math.clamp((os.clock() - swingStart) / 0.4, 0, 1)
		local swing = math.sin(t * math.pi)
		local base = camera.CFrame * rest * CFrame.new(0, 0, -0.5 * swing) * CFrame.Angles(math.rad(-75) * swing, 0, 0)
		for p, offset in parts do
			p.CFrame = base * offset
		end
	end)

	return {
		swing = function()
			if visible and os.clock() - swingStart >= 0.4 then
				swingStart = os.clock()
			end
		end,
		setVisible = function(value)
			visible = value
		end,
	}
end

return Viewmodel
