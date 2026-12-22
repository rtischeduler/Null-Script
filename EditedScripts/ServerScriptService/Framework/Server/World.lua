-- Temporary greybox yard for judging the graphics. No voxels or destruction yet.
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

local function building(x, z, width, height, depth, color)
	box(x, 0, z, width, height, depth, Enum.Material.Brick, color)
	box(x, height, z, width + 2, 1, depth + 2, Enum.Material.Concrete, Color3.fromRGB(92, 90, 88))
	for row = 5, height - 6, 9 do
		for column = -width / 2 + 5, width / 2 - 5, 8 do
			local wx, wz = x + column, z + depth / 2
			box(wx, row, wz, 4.6, 5.6, 0.3, Enum.Material.Concrete, Color3.fromRGB(196, 190, 178))
			box(wx, row + 0.5, wz + 0.15, 3.6, 4.6, 0.2, Enum.Material.Glass, Color3.fromRGB(48, 62, 72))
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
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	for _, child in workspace:GetChildren() do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end

	folder = Instance.new("Folder")
	folder.Name = "Yard"
	folder.Parent = workspace

	box(0, -4, 0, 320, 4, 320, Enum.Material.Ground, Color3.fromRGB(122, 104, 80))
	box(0, 0, 0, 30, 0.1, 320, Enum.Material.Asphalt, Color3.fromRGB(86, 84, 82))
	box(-62, 0, -20, 80, 0.15, 90, Enum.Material.Concrete, Color3.fromRGB(150, 146, 138))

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

	local spawnPoint = Instance.new("SpawnLocation")
	spawnPoint.Anchored = true
	spawnPoint.Size = Vector3.new(8, 1, 8)
	spawnPoint.CFrame = CFrame.new(0, -0.5, 60)
	spawnPoint.Transparency = 1
	spawnPoint.CanCollide = false
	spawnPoint.Parent = folder
end

return World
