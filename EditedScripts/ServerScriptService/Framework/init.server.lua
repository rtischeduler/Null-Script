-- The only entry point. Builds the world, then unpacks the client into ReplicatedStorage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

require(script.Server.Graphics).apply()
require(script.Server.World).build()

local client = script.Client:Clone()
client.Name = "FrameworkClient"
client.Parent = ReplicatedStorage
