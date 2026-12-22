local Players = game:GetService("Players")

local player = Players.LocalPlayer
player.CameraMode = Enum.CameraMode.LockFirstPerson

local Config = require(script.Config)
local viewmodel = require(script.Viewmodel).new()
local controls = require(script.Controls).new(Config)
require(script.Hud).new(Config, controls, viewmodel)
require(script.Focus).new(Config)
