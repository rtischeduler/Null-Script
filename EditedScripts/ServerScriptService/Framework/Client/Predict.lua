-- Draws the hammer's damage straight away, then steps aside when the server's version arrives.
local CollectionService = game:GetService("CollectionService")
local DebrisService = game:GetService("Debris")

local Mesh = require(script.Parent.Mesh)

local PIECES, SHARE, TIMEOUT = 24, 0.4, 1.5

local Predict = {}
local debris

local function read(instance, position)
	local look = instance:IsA("BasePart") and instance or instance:FindFirstChildWhichIsA("BasePart")
	local count = instance:GetAttribute("Count")
	if not look or not count then
		return nil
	end
	local c = {
		id = instance:GetAttribute("Id"), nx = count.X, ny = count.Y, nz = count.Z,
		cell = instance:GetAttribute("Cell"), cframe = instance:GetAttribute("Frame"),
		material = look.Material, color = look.Color,
		transparency = look.Transparency, reflectance = look.Reflectance,
	}
	c.size = count * c.cell
	-- skip distant chunks before decoding their voxels
	if not Mesh.near(c, position) then
		return nil
	end
	local bits = instance:GetAttribute("Cells")
	if bits ~= "" then
		c.cells = {}
		for i = 1, #bits do
			c.cells[i] = string.byte(bits, i) == 49
		end
	end
	return c
end

local function setHidden(instance, hidden)
	local list = instance:GetDescendants()
	table.insert(list, instance)
	for _, part in list do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = hidden and 1 or 0
			part.CanCollide = not hidden
			part.CanQuery = not hidden
		end
	end
end

local function throw(c, centre, hit, direction, random, span)
	local part = Instance.new("Part")
	Mesh.style(part, c)
	part.Anchored = false
	part.CanQuery, part.CanTouch = false, false
	part.Size = c.cell * math.min(span, 2) * random:NextNumber(0.6, 1)
	part.CFrame = c.cframe * CFrame.new(centre)
	local away = part.Position - hit
	away = away.Magnitude > 0.05 and away.Unit or -direction
	part.AssemblyLinearVelocity = away * random:NextNumber(8, 18) - direction * 6 + Vector3.new(0, random:NextNumber(4, 12), 0)
	part.AssemblyAngularVelocity = random:NextUnitVector() * 8
	part.Parent = debris
	DebrisService:AddItem(part, random:NextNumber(6, 8))
end

local function preview(instance, c)
	local model = Instance.new("Model")
	model.Name = "Predicted"
	for _, box in Mesh.greedy(c) do
		Mesh.makeBox(c, box).Parent = model
	end
	setHidden(instance, true)
	model.Parent = workspace

	local connection
	local function finish()
		if connection then
			connection:Disconnect()
			connection = nil
			model:Destroy()
		end
	end
	connection = instance.AncestryChanged:Connect(function()
		task.defer(finish)
	end)
	-- the server never confirmed it: put the original back
	task.delay(TIMEOUT, function()
		if connection then
			setHidden(instance, false)
			finish()
		end
	end)
end

function Predict.hit(position, direction, seed)
	if not debris then
		debris = Instance.new("Folder")
		debris.Name = "LocalDebris"
		debris.Parent = workspace
	end
	local random = Random.new(seed)
	local budget = PIECES
	for _, instance in CollectionService:GetTagged("VoxelChunk") do
		local c = read(instance, position)
		if not c then
			continue
		end
		local removed = Mesh.carve(c, position, seed)
		if #removed == 0 then
			continue
		end
		for _, clump in Mesh.clumps(c, removed, seed) do
			-- big lumps come from the server so they stay and can be broken
			if clump.count < Mesh.BIG and budget > 0 and random:NextNumber() < SHARE then
				budget -= 1
				throw(c, clump.centre, position, direction, random, clump.span)
			end
		end
		preview(instance, c)
	end
end

return Predict
