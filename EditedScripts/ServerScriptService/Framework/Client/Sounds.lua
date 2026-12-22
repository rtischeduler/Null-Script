-- Impact sounds, chosen by the material that was struck.
local ContentProvider = game:GetService("ContentProvider")
local DebrisService = game:GetService("Debris")
local Players = game:GetService("Players")

local GRASS = "rbxassetid://138157417086550"
local STONE = "rbxassetid://129958081424108"

local BY_MATERIAL = {}
for _, material in { Enum.Material.Grass, Enum.Material.LeafyGrass } do
	BY_MATERIAL[material] = GRASS
end
for _, material in {
	Enum.Material.Brick, Enum.Material.Concrete, Enum.Material.Cobblestone, Enum.Material.Slate,
	Enum.Material.Rock, Enum.Material.Granite, Enum.Material.Marble, Enum.Material.Pavement,
	Enum.Material.Limestone, Enum.Material.Sandstone, Enum.Material.Basalt, Enum.Material.Pebble,
	Enum.Material.Asphalt,
} do
	BY_MATERIAL[material] = STONE
end

task.spawn(function()
	ContentProvider:PreloadAsync({ GRASS, STONE })
end)

local Sounds = {}

-- call before the damage is predicted, while the struck part is still there
function Sounds.impact(position)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { Players.LocalPlayer.Character }
	params.RespectCanCollide = true

	for _, part in workspace:GetPartBoundsInRadius(position, 0.5, params) do
		local id = BY_MATERIAL[part.Material]
		if id then
			local point = Instance.new("Attachment")
			point.Parent = workspace.Terrain
			point.WorldPosition = position

			local sound = Instance.new("Sound")
			sound.SoundId = id
			sound.PlaybackSpeed = 0.92 + math.random() * 0.16
			sound.RollOffMinDistance = 10
			sound.RollOffMaxDistance = 120
			sound.Parent = point
			sound:Play()
			DebrisService:AddItem(point, 5)
			return
		end
	end
end

return Sounds
