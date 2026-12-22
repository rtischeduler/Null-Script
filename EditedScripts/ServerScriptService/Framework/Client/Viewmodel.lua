-- First-person sledgehammer. One spring drives float, camera sway and the swing.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Viewmodel = {}

-- poses are relative to the camera, pivoting at the grip
local REST_POS, REST_ROT = Vector3.new(0.85, -1.6, -1.45), Vector3.new(-0.12, 0, 0)
local WIND_POS, WIND_ROT = Vector3.new(1, -1.25, -1.1), Vector3.new(0.6, -0.15, -0.2)
local HIT_POS, HIT_ROT = Vector3.new(0.3, -0.85, -2), Vector3.new(-1.45, 0.1, 0.1)
local WINDUP, STRIKE_END = 0.16, 0.42
local HEAD = CFrame.new(0, 1.55, 0)

local function toCFrame(position, rotation)
	return CFrame.new(position) * CFrame.fromOrientation(rotation.X, rotation.Y, rotation.Z)
end

function Viewmodel.new(onHit)
	local model = Instance.new("Model")
	local parts = {}
	local function add(size, offset, material, color)
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size, p.Material, p.Color = size, material, color
		p.Parent = model
		parts[p] = offset
	end
	-- the sledgehammer is generated voxel by voxel
	local SIZE = 0.09
	local shades = Random.new(3)
	local function voxel(position, color)
		local shade = shades:NextNumber(0.9, 1.08)
		local tinted = Color3.new(color.R * shade, color.G * shade, color.B * shade)
		add(Vector3.one * SIZE, CFrame.new(position), Enum.Material.SmoothPlastic, tinted)
	end

	local wood, grip = Color3.fromRGB(156, 104, 56), Color3.fromRGB(58, 44, 36)
	for y = -3, 16 do
		for x = 0, 1 do
			for z = 0, 1 do
				voxel(Vector3.new((x - 0.5) * SIZE, y * SIZE, (z - 0.5) * SIZE), y < 3 and grip or wood)
			end
		end
	end

	local steel, face = Color3.fromRGB(66, 68, 72), Color3.fromRGB(128, 130, 132)
	for x = -2, 2 do
		for y = -2, 2 do
			for z = -4, 4 do
				local shell = math.abs(x) == 2 or math.abs(y) == 2 or math.abs(z) == 4
				local edge = math.abs(x) == 2 and math.abs(y) == 2 -- trimmed to round the head off
				if shell and not edge then
					voxel(HEAD.Position + Vector3.new(x, y, z) * SIZE, math.abs(z) == 4 and face or steel)
				end
			end
		end
	end

	local list, offsets, frames = {}, {}, {}
	for p, offset in parts do
		table.insert(list, p)
		table.insert(offsets, offset)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true

	local position, velocity = REST_POS, Vector3.zero
	local rotation, spin = REST_ROT, Vector3.zero
	local swingStart, struck = nil, false
	local lastCamera
	local visible = true

	-- does the hammer head, seen from the eye, reach into something solid?
	local function blocked(camera, atPosition, atRotation)
		local head = camera.CFrame * toCFrame(atPosition, atRotation) * HEAD
		local direction = head.Position - camera.CFrame.Position
		return workspace:Raycast(camera.CFrame.Position, direction + direction.Unit * 0.4, params)
	end

	RunService:BindToRenderStep("FrameworkViewmodel", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		model.Parent = visible and camera or nil
		if not visible then
			lastCamera, swingStart = nil, nil
			position, rotation, velocity, spin = REST_POS, REST_ROT, Vector3.zero, Vector3.zero
			return
		end
		dt = math.min(dt, 1 / 20)
		local character = Players.LocalPlayer.Character
		params.FilterDescendantsInstances = { character }

		-- how fast the camera is turning
		local turnX, turnY = 0, 0
		if lastCamera then
			local x, y = lastCamera:ToObjectSpace(camera.CFrame):ToOrientation()
			turnX, turnY = x / dt, y / dt
		end
		lastCamera = camera.CFrame

		local now = os.clock()
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local speed = root and Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude or 0
		local walk = math.clamp(speed / 16, 0, 1.3)

		local goalPosition, goalRotation = REST_POS, REST_ROT
		local stiffness, damping = 110, 15
		local age = swingStart and now - swingStart
		if age and age >= 0.6 then
			swingStart, age = nil, nil
		end
		-- the strike met nothing: it may still be pressed against or inside something
		if age and not struck and age >= STRIKE_END then
			struck = true
			local point = camera.CFrame.Position + camera.CFrame.LookVector * 1.5
			local overlap = OverlapParams.new()
			overlap.FilterType = Enum.RaycastFilterType.Exclude
			overlap.FilterDescendantsInstances = { character }
			overlap.RespectCanCollide = true
			if #workspace:GetPartBoundsInRadius(point, 2, overlap) > 0 then
				onHit(point)
			end
		end
		local striking = age ~= nil and not struck and age >= WINDUP and age < STRIKE_END
		if striking then
			goalPosition, goalRotation = HIT_POS, HIT_ROT
			stiffness, damping = 320, 24
		elseif age and not struck and age < WINDUP then
			goalPosition, goalRotation = WIND_POS, WIND_ROT
			stiffness, damping = 260, 28
		end

		-- float, walk bob and sway are layered onto whatever the current goal is
		goalPosition += Vector3.new(
			math.cos(now * 0.9) * 0.025 + math.sin(now * 7) * 0.05 * walk + math.clamp(turnY * 0.06, -0.3, 0.3),
			math.sin(now * 1.6) * 0.045 - math.abs(math.cos(now * 7)) * 0.07 * walk + math.clamp(-turnX * 0.05, -0.25, 0.25),
			0
		)
		goalRotation += Vector3.new(
			math.sin(now * 1.3) * 0.015 + math.clamp(-turnX * 0.05, -0.25, 0.25),
			math.clamp(-turnY * 0.06, -0.3, 0.3),
			math.sin(now * 1.1) * 0.02 + math.clamp(turnY * 0.05, -0.25, 0.25)
		)

		local steps = math.ceil(dt * 120)
		local h = dt / steps
		for _ = 1, steps do
			velocity += ((goalPosition - position) * stiffness - velocity * damping) * h
			spin += ((goalRotation - rotation) * stiffness - spin * damping) * h
			local nextPosition, nextRotation = position + velocity * h, rotation + spin * h
			local contact = striking and blocked(camera, nextPosition, nextRotation)
			if contact then
				-- damage lands where the crosshair points, if that is in reach
				local aim = workspace:Raycast(camera.CFrame.Position, camera.CFrame.LookVector * 6, params)
				onHit((aim or contact).Position)
				-- stop short of the surface and rebound
				struck, striking = true, false
				velocity, spin = velocity * -0.35, spin * -0.35
				goalPosition, goalRotation = REST_POS, REST_ROT
				stiffness, damping = 110, 11
			else
				position, rotation = nextPosition, nextRotation
			end
		end

		-- outside a swing, pull the hammer back rather than poke it through walls
		local retract = 0
		if not swingStart then
			local result = blocked(camera, position, rotation)
			if result then
				local head = (toCFrame(position, rotation) * HEAD).Position
				retract = math.clamp(head.Magnitude + 0.4 - result.Distance, 0, 1.2)
			end
		end

		local base = camera.CFrame * toCFrame(position + Vector3.new(0, 0, retract), rotation)
		for i, offset in offsets do
			frames[i] = base * offset
		end
		workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end)

	return {
		swing = function()
			if visible and not swingStart then
				swingStart, struck = os.clock(), false
			end
		end,
		setVisible = function(value)
			visible = value
		end,
	}
end

return Viewmodel
