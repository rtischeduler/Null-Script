-- Movement input. Camera look and keyboard controls stay with Roblox's defaults.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local Controls = {}

function Controls.new(config)
	local self = { move = Vector2.zero, jump = false, sprint = false }
	local player = Players.LocalPlayer
	local wasMoving = false
	GuiService.TouchControlsEnabled = false

	-- runs after the default control module, so the touch input wins
	RunService:BindToRenderStep("FrameworkMove", Enum.RenderPriority.Input.Value + 1, function()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		humanoid.WalkSpeed = self.sprint and config.SprintSpeed or config.WalkSpeed
		if self.move.Magnitude > 0 then
			player:Move(Vector3.new(self.move.X, 0, self.move.Y), true)
			wasMoving = true
		elseif wasMoving then
			-- Move() stays in effect until replaced, so send an explicit stop
			player:Move(Vector3.zero, true)
			wasMoving = false
		end
		if self.jump then
			humanoid.Jump = true
		end
	end)

	return self
end

return Controls
