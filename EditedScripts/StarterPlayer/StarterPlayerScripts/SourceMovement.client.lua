local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Source = ReplicatedStorage:WaitForChild("Source")
local cvars = require(Source:WaitForChild("ConVars"))
local GameMovement = require(Source:WaitForChild("GameMovement"))
local Trace = require(Source:WaitForChild("Trace"))
local Footsteps = require(Source:WaitForChild("Footsteps"))
local touch = require(Source:WaitForChild("MobileControls"))

local player = Players.LocalPlayer
local connection

local function down(...)
	if UserInputService:GetFocusedTextBox() then
		return false
	end
	for _, key in { ... } do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

local function createMove()
	local camera = workspace.CurrentCamera.CFrame
	local forward = Vector3.new(0, 1, 0):Cross(camera.RightVector)
	local function axis(positive, negative)
		return (down(positive) and 1 or 0) - (down(negative) and 1 or 0)
	end
	return {
		forward = forward,
		right = camera.RightVector,
		forwardmove = axis(Enum.KeyCode.W, Enum.KeyCode.S) * cvars.cl_forwardspeed + touch.y * cvars.cl_forwardspeed,
		sidemove = axis(Enum.KeyCode.D, Enum.KeyCode.A) * cvars.cl_sidespeed + touch.x * cvars.cl_sidespeed,
		jump = down(Enum.KeyCode.Space) or touch.jump,
		duck = down(Enum.KeyCode.LeftControl, Enum.KeyCode.C) or touch.duck,
		sprint = down(Enum.KeyCode.LeftShift) or touch.sprint,
		walk = down(Enum.KeyCode.LeftAlt),
	}
end

local function start(character)
	if connection then
		connection:Disconnect()
	end
	local humanoid = character:WaitForChild("Humanoid")
	local root = character:WaitForChild("HumanoidRootPart")
	humanoid.EvaluateStateMachine = false

	local scale = cvars.units_per_stud
	local rootHeight = humanoid.RigType == Enum.HumanoidRigType.R15
		and humanoid.HipHeight + root.Size.Y / 2
		or 3

	local movement = GameMovement.new(cvars, Trace(scale, { character }))
	movement.origin = (root.Position - Vector3.new(0, rootHeight, 0)) * scale
	local previous, accumulator = movement.origin, 0

	connection = RunService.PreSimulation:Connect(function(dt)
		if humanoid.Health <= 0 then
			return
		end
		accumulator = math.min(accumulator + dt, 0.1)
		while accumulator >= cvars.tickinterval do
			previous = movement.origin
			movement:PlayerMove(createMove(), cvars.tickinterval)
			Footsteps.update(movement, cvars.tickinterval)
			accumulator -= cvars.tickinterval
		end
		local position = previous:Lerp(movement.origin, accumulator / cvars.tickinterval) / scale
		local look = workspace.CurrentCamera.CFrame.LookVector
		local facing = Vector3.new(look.X, 0, look.Z)
		if facing.Magnitude < 0.001 then
			facing = root.CFrame.LookVector
		end
		local rootPosition = position + Vector3.new(0, rootHeight, 0)
		root.CFrame = CFrame.lookAt(rootPosition, rootPosition + facing)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		local running = root:FindFirstChild("Running")
		if running then
			running.Volume = 0
		end
		humanoid.CameraOffset = Vector3.new(0, movement.ducked and -28 / scale or 0, 0)
	end)
end

player.CharacterAdded:Connect(start)
if player.Character then
	start(player.Character)
end
