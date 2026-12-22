local SoundService = game:GetService("SoundService")

local Source = script.Parent
local found, assets = pcall(function()
	local module = Source:FindFirstChild("AssetIds")
	return module and require(module)
end)
assets = found and assets or {}

local FALLBACK = "rbxasset://sounds/action_footsteps_plastic.mp3"

local Footsteps = {}
local timer = 0

local function pick(name)
	local list = {}
	for key, id in assets do
		if string.match(key, "^sounds/footsteps/" .. name .. "%d*$") then
			table.insert(list, id)
		end
	end
	return #list > 0 and "rbxassetid://" .. list[math.random(#list)] or FALLBACK
end

function Footsteps.update(movement, dt)
	timer = math.max(timer - dt * 1000, 0)
	local velocity, surface = movement.velocity, movement.surface
	if timer > 0 or not movement.onGround or not surface then
		return
	end
	local speed = velocity.Magnitude
	if speed < (movement.ducked and 60 or 90) then
		return
	end
	local walking = speed < (movement.ducked and 80 or 220)
	timer = (walking and 400 or 300) + (movement.ducked and 100 or 0)

	local sound = Instance.new("Sound")
	sound.SoundId = pick(surface.name)
	sound.Volume = (walking and surface.walk or surface.run) * (movement.ducked and 0.65 or 1)
	sound.PlayOnRemove = true
	sound.Parent = SoundService
	sound:Destroy()
end

return Footsteps
