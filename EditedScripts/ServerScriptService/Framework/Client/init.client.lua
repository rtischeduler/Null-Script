local Players = game:GetService("Players")

local player = Players.LocalPlayer
local remote = game:GetService("ReplicatedStorage"):WaitForChild("SledgeHit")
player.CameraMode = Enum.CameraMode.LockFirstPerson

local Config = require(script.Config)
local Predict = require(script.Predict)
local Sounds = require(script.Sounds)
remote.OnClientEvent:Connect(function(position, direction, seed)
	Sounds.impact(position)
	Predict.hit(position, direction, seed)
end)
local viewmodel = require(script.Viewmodel).new(function(position)
	Sounds.impact(position)
	local seed = math.random(1, 100000)
	Predict.hit(position, (position - workspace.CurrentCamera.CFrame.Position).Unit, seed)
	remote:FireServer(position, seed)
end)
local controls = require(script.Controls).new(Config)
require(script.Hud).new(Config, controls, viewmodel)
require(script.Focus).new(Config)
