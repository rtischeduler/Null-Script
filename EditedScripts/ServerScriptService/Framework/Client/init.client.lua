local Players = game:GetService("Players")

local player = Players.LocalPlayer
local remote = game:GetService("ReplicatedStorage"):WaitForChild("SledgeHit")
player.CameraMode = Enum.CameraMode.LockFirstPerson

local Config = require(script.Config)
local viewmodel = require(script.Viewmodel).new(function(position)
	remote:FireServer(position)
end)
local controls = require(script.Controls).new(Config)
require(script.Hud).new(Config, controls, viewmodel)
require(script.Focus).new(Config)
