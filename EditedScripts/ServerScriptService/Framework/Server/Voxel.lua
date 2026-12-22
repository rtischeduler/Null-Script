-- Turns the Block parts of a map into destructible voxel chunks.
-- An untouched chunk is one Part. A damaged chunk is greedy-meshed and unioned.
local GeometryService = game:GetService("GeometryService")
local DebrisService = game:GetService("Debris")

local VOXEL = 1 -- target voxel edge in studs
local CHUNK = 8 -- voxels per chunk edge
local RADIUS = 2.3 -- sledge damage radius
local DEBRIS_SHARE = 0.4 -- the rest of the broken voxels simply vanish
local DEBRIS_PER_HIT, DEBRIS_LIMIT, DEBRIS_LIFE = 18, 160, 9

local TOUGHNESS = {
	[Enum.Material.Glass] = 2,
	[Enum.Material.Wood] = 1.2,
	[Enum.Material.Grass] = 1.2,
	[Enum.Material.Concrete] = 0.8,
	[Enum.Material.Metal] = 0.55,
	[Enum.Material.CorrodedMetal] = 0.6,
}

local Voxel = {}
local chunks = {}
local random = Random.new()
local debrisFolder
local liveDebris = 0

local function index(c, x, y, z)
	return x + c.nx * (y + c.ny * z) + 1
end

-- merge filled cells into as few boxes as possible: {x, y, z, width, height, depth}
local function greedy(c)
	local used, boxes = {}, {}
	local function free(x, y, z)
		local i = index(c, x, y, z)
		return c.cells[i] and not used[i]
	end
	local function rowFree(x, y, z, w)
		for i = x, x + w - 1 do
			if not free(i, y, z) then
				return false
			end
		end
		return true
	end
	for z = 0, c.nz - 1 do
		for y = 0, c.ny - 1 do
			for x = 0, c.nx - 1 do
				if free(x, y, z) then
					local w, h, d = 1, 1, 1
					while x + w < c.nx and free(x + w, y, z) do
						w += 1
					end
					while y + h < c.ny and rowFree(x, y + h, z, w) do
						h += 1
					end
					while z + d < c.nz do
						local fits = true
						for j = y, y + h - 1 do
							fits = fits and rowFree(x, j, z + d, w)
						end
						if not fits then
							break
						end
						d += 1
					end
					for k = z, z + d - 1 do
						for j = y, y + h - 1 do
							for i = x, x + w - 1 do
								used[index(c, i, j, k)] = true
							end
						end
					end
					table.insert(boxes, { x, y, z, w, h, d })
				end
			end
		end
	end
	return boxes
end
Voxel._greedy = greedy

-- position of a point, given in voxel units from the chunk's minimum corner
local function localPoint(c, x, y, z)
	return Vector3.new(x, y, z) * c.cell - c.size / 2
end

local function style(part, c)
	part.Anchored = true
	part.Material = c.material
	part.Color = c.color
	part.Transparency = c.transparency
	part.Reflectance = c.reflectance
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function makeBox(c, box)
	local x, y, z, w, h, d = table.unpack(box)
	local part = Instance.new("Part")
	style(part, c)
	part.Size = Vector3.new(w, h, d) * c.cell
	part.CFrame = c.cframe * CFrame.new(localPoint(c, x + w / 2, y + h / 2, z + d / 2))
	return part
end

local function build(c)
	local boxes = greedy(c)
	if #boxes == 0 then
		return nil
	end
	local made = {}
	for _, box in boxes do
		table.insert(made, makeBox(c, box))
	end
	if #made == 1 then
		return made[1]
	end
	local main = table.remove(made, 1)
	local ok, result = pcall(function()
		return GeometryService:UnionAsync(main, made, {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
			SplitApart = false,
		})
	end)
	if ok and result[1] then
		local union = result[1]
		style(union, c)
		union.UsePartColor = true
		main:Destroy()
		for _, part in made do
			part:Destroy()
		end
		return union
	end
	-- union failed: keep the loose boxes so the damage still shows
	local model = Instance.new("Model")
	main.Parent = model
	for _, part in made do
		part.Parent = model
	end
	return model
end

-- rebuilds yield, so repeat until no newer damage is waiting
local function refresh(c)
	c.dirty = true
	if c.busy then
		return
	end
	c.busy = true
	task.spawn(function()
		while c.dirty do
			c.dirty = false
			local new = build(c)
			c.instance:Destroy()
			if not new then
				c.dead = true
				return
			end
			new.Name = "Chunk"
			new.Parent = c.folder
			c.instance = new
		end
		c.busy = false
	end)
end

local function spawnDebris(c, position, size, hit, direction)
	if liveDebris >= DEBRIS_LIMIT then
		return
	end
	local part = Instance.new("Part")
	style(part, c)
	part.Anchored = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = c.cframe.Rotation + position
	part.Parent = debrisFolder
	local away = position - hit
	away = away.Magnitude > 0.05 and away.Unit or -direction
	part.AssemblyLinearVelocity = away * random:NextNumber(8, 18) - direction * 6 + Vector3.new(0, random:NextNumber(4, 12), 0)
	part.AssemblyAngularVelocity = random:NextUnitVector() * 8
	part:SetNetworkOwner(nil)
	liveDebris += 1
	part.Destroying:Once(function()
		liveDebris -= 1
	end)
	DebrisService:AddItem(part, DEBRIS_LIFE + random:NextNumber(0, 2))
end

local function damage(c, hit, direction, budget)
	local reach = RADIUS * (TOUGHNESS[c.material] or 1)
	local p = c.cframe:PointToObjectSpace(hit)
	local half = c.size / 2
	if (p - p:Max(-half):Min(half)).Magnitude > reach then
		return budget
	end

	if not c.cells then
		c.cells = table.create(c.nx * c.ny * c.nz, true)
	end

	local removed = false
	for z = 0, c.nz - 1 do
		for y = 0, c.ny - 1 do
			for x = 0, c.nx - 1 do
				local i = index(c, x, y, z)
				if c.cells[i] then
					local centre = localPoint(c, x + 0.5, y + 0.5, z + 0.5)
					-- random reach per voxel gives a ragged edge
					if (centre - p).Magnitude <= reach * random:NextNumber(0.75, 1.15) then
						c.cells[i] = false
						removed = true
						if budget > 0 and random:NextNumber() < DEBRIS_SHARE then
							budget -= 1
							spawnDebris(c, c.cframe * centre, c.cell * random:NextNumber(0.6, 1), hit, direction)
						end
					end
				end
			end
		end
	end
	if removed then
		refresh(c)
	end
	return budget
end

function Voxel.hit(position, direction)
	local budget = DEBRIS_PER_HIT
	for i = #chunks, 1, -1 do
		local c = chunks[i]
		if c.dead then
			table.remove(chunks, i)
		else
			budget = damage(c, position, direction, budget)
		end
	end
end

local function convertPart(source, folder)
	local size = source.Size
	local count = Vector3.new(
		math.max(1, math.round(size.X / VOXEL)),
		math.max(1, math.round(size.Y / VOXEL)),
		math.max(1, math.round(size.Z / VOXEL))
	)
	local cell = size / count
	for x = 0, count.X - 1, CHUNK do
		for y = 0, count.Y - 1, CHUNK do
			for z = 0, count.Z - 1, CHUNK do
				local nx = math.min(CHUNK, count.X - x)
				local ny = math.min(CHUNK, count.Y - y)
				local nz = math.min(CHUNK, count.Z - z)
				local chunkSize = Vector3.new(nx, ny, nz) * cell
				local c = {
					nx = nx, ny = ny, nz = nz, cell = cell, size = chunkSize, folder = folder,
					cframe = source.CFrame * CFrame.new(Vector3.new(x, y, z) * cell + chunkSize / 2 - size / 2),
					material = source.Material, color = source.Color,
					transparency = source.Transparency, reflectance = source.Reflectance,
				}
				c.instance = makeBox(c, { 0, 0, 0, nx, ny, nz })
				c.instance.Name = "Chunk"
				c.instance.Parent = folder
				table.insert(chunks, c)
			end
		end
	end
	source:Destroy()
end

function Voxel.convert(map)
	debrisFolder = Instance.new("Folder")
	debrisFolder.Name = "VoxelDebris"
	debrisFolder.Parent = workspace

	local sources = {}
	for _, object in map:GetDescendants() do
		if
			object.ClassName == "Part"
			and object.Shape == Enum.PartType.Block
			and object.Anchored
			and object.Transparency < 1
			and #object:GetChildren() == 0
			and not object:GetAttribute("Indestructible")
		then
			table.insert(sources, object)
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Voxels"
	folder.Parent = map
	for i, source in sources do
		convertPart(source, folder)
		if i % 40 == 0 then
			task.wait()
		end
	end
end

return Voxel
