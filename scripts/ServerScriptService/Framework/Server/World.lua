-- Test yard, used only when the place has no Map model.
local World = {}

local folder

local function part(size, cframe, material, color, shape)
	local p = Instance.new(shape or "Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Material = material
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function box(x, y, z, sx, sy, sz, material, color)
	-- y is the height of the bottom face
	return part(Vector3.new(sx, sy, sz), CFrame.new(x, y + sy / 2, z), material, color)
end

-- hollow shell, so breaking a wall reveals the inside
local function building(x, z, width, height, depth, color)
	local brick = Enum.Material.Brick
	box(x, 0, z + depth / 2 - 0.5, width, height, 1, brick, color)
	box(x, 0, z - depth / 2 + 0.5, width, height, 1, brick, color)
	box(x - width / 2 + 0.5, 0, z, 1, height, depth - 2, brick, color)
	box(x + width / 2 - 0.5, 0, z, 1, height, depth - 2, brick, color)
	for level = 12, height - 6, 12 do
		box(x, level, z, width - 2, 1, depth - 2, Enum.Material.Wood, Color3.fromRGB(132, 96, 64))
	end
	box(x, height, z, width + 2, 1, depth + 2, Enum.Material.Concrete, Color3.fromRGB(92, 90, 88))
	for row = 5, height - 6, 9 do
		for column = -width / 2 + 5, width / 2 - 5, 8 do
			box(x + column, row, z + depth / 2 + 0.15, 4, 5, 0.3, Enum.Material.Glass, Color3.fromRGB(48, 62, 72))
		end
	end
end

local function conifer(x, z, scale)
	box(x, 0, z, 1.4 * scale, 4 * scale, 1.4 * scale, Enum.Material.Wood, Color3.fromRGB(82, 60, 44))
	for i = 0, 4 do
		local w = (8 - i * 1.5) * scale
		box(x, (3 + i * 2) * scale, z, w, 2.1 * scale, w, Enum.Material.Grass, Color3.fromRGB(52, 74, 48))
	end
end

function World.build()
	-- a Model named "Map" built in Studio replaces the test yard
	local custom = workspace:FindFirstChild("Map")
	if custom then
		return custom
	end

	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	for _, child in workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end

	local ground = Instance.new("Folder")
	ground.Name = "Yard"
	ground.Parent = workspace
	local map = Instance.new("Model")
	map.Name = "Map"
	map.Parent = workspace

	-- ground stays solid
	folder = ground
	box(0, -4, 0, 320, 4, 320, Enum.Material.Ground, Color3.fromRGB(122, 104, 80))
	box(0, 0, 0, 30, 0.1, 320, Enum.Material.Asphalt, Color3.fromRGB(86, 84, 82))
	box(-62, 0, -20, 80, 0.15, 90, Enum.Material.Concrete, Color3.fromRGB(150, 146, 138))

	folder = map
	building(-62, -40, 48, 34, 28, Color3.fromRGB(150, 78, 58))
	building(58, -18, 36, 25, 30, Color3.fromRGB(176, 150, 112))

	local containers = { Color3.fromRGB(168, 62, 44), Color3.fromRGB(48, 92, 118), Color3.fromRGB(190, 146, 52) }
	for i, color in containers do
		box(30 + (i % 2) * 2, (i == 3) and 8 or 0, 34 + (i % 2) * 11, 20, 8, 8, Enum.Material.CorrodedMetal, color)
	end

	local random = Random.new(7)
	for z = -150, 150, 17 do
		for _, side in { -1, 1 } do
			conifer(side * random:NextNumber(105, 148), z + random:NextNumber(-5, 5), random:NextNumber(0.9, 1.8))
		end
	end

	folder = ground
	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Anchored = true
	spawnPoint.Size = Vector3.new(8, 1, 8)
	spawnPoint.CFrame = CFrame.new(0, -0.5, 60)
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	spawnPoint.Parent = folder

	return map
end

return World
