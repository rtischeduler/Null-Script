-- Turns the Block parts of a map into destructible voxel chunks.
-- An untouched chunk is one Part. A damaged chunk is greedy-meshed and unioned.
local GeometryService = game:GetService("GeometryService")
local DebrisService = game:GetService("Debris")
local Players = game:GetService("Players")

local VOXEL = 0.75 -- target voxel edge in studs
local CHUNK = 10 -- voxels per chunk edge
local RADIUS = 2.3 -- sledge damage radius
local DEBRIS_SHARE = 0.4 -- the rest of the broken voxels simply vanish
local DEBRIS_PER_HIT, DEBRIS_LIMIT, DEBRIS_LIFE = 24, 160, 9
local FALLEN_LIFE = 30 -- seconds before a collapsed section is cleared
local CRUMB = 6 -- loose pieces smaller than this just vanish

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
local rubbleCell = setmetatable({}, { __mode = "k" }) -- voxel size of fallen parts
local voxelFolder
local mapFloor = math.huge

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

local function loose(c, boxes)
	local model = Instance.new("Model")
	for _, box in boxes do
		makeBox(c, box).Parent = model
	end
	return model
end

local function show(c, instance)
	c.instance:Destroy()
	instance.Name = "Chunk"
	instance.Parent = c.folder
	c.instance = instance
end

local function build(c, boxes)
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
	-- union failed: keep loose boxes
	main:Destroy()
	for _, part in made do
		part:Destroy()
	end
	return loose(c, boxes)
end

-- Removed voxels disappear immediately so nothing lingers in mid-air or blocks
-- falling pieces. The union (which yields) replaces the loose boxes when ready.
local function refresh(c)
	c.version += 1
	c.comps = nil
	local boxes = greedy(c)
	if #boxes == 0 then
		c.dead = true
		c.instance:Destroy()
		return
	end
	show(c, loose(c, boxes))
	if c.busy or #boxes == 1 then
		return
	end
	c.busy = true
	task.spawn(function()
		while not c.dead do
			local version = c.version
			local new = build(c, greedy(c))
			if version == c.version then
				show(c, new)
				break
			end
			new:Destroy()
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

-- axis-aligned bounds of a box in world space
local function bounds(cframe, size)
	local r, u, l, h = cframe.RightVector, cframe.UpVector, cframe.LookVector, size / 2
	local e = Vector3.new(
		math.abs(r.X) * h.X + math.abs(u.X) * h.Y + math.abs(l.X) * h.Z,
		math.abs(r.Y) * h.X + math.abs(u.Y) * h.Y + math.abs(l.Y) * h.Z,
		math.abs(r.Z) * h.X + math.abs(u.Z) * h.Y + math.abs(l.Z) * h.Z
	)
	return { min = cframe.Position - e, max = cframe.Position + e }
end

-- touching across a face counts, touching only along an edge or corner does not
local function touching(a, b)
	local x = math.min(a.max.X, b.max.X) - math.max(a.min.X, b.min.X)
	local y = math.min(a.max.Y, b.max.Y) - math.max(a.min.Y, b.min.Y)
	local z = math.min(a.max.Z, b.max.Z) - math.max(a.min.Z, b.min.Z)
	if x < -0.05 or y < -0.05 or z < -0.05 then
		return false
	end
	return (x > 0.05 and 1 or 0) + (y > 0.05 and 1 or 0) + (z > 0.05 and 1 or 0) >= 2
end

local STEPS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

-- connected pieces inside one chunk, cached until the chunk changes
local function components(c)
	if c.comps then
		return c.comps
	end
	local masks = {}
	if not c.cells then
		masks[1] = { count = c.nx * c.ny * c.nz }
	else
		local seen = {}
		for start = 1, c.nx * c.ny * c.nz do
			if c.cells[start] and not seen[start] then
				seen[start] = true
				local mask, queue = { count = 0, cells = {} }, { start }
				while #queue > 0 do
					local i = table.remove(queue)
					mask.cells[i] = true
					mask.count += 1
					local n = i - 1
					local x, y, z = n % c.nx, n // c.nx % c.ny, n // (c.nx * c.ny)
					for _, d in STEPS do
						local a, b, e = x + d[1], y + d[2], z + d[3]
						if a >= 0 and b >= 0 and e >= 0 and a < c.nx and b < c.ny and e < c.nz then
							local j = index(c, a, b, e)
							if c.cells[j] and not seen[j] then
								seen[j] = true
								table.insert(queue, j)
							end
						end
					end
				end
				table.insert(masks, mask)
			end
		end
	end
	for _, comp in masks do
		comp.chunk = c
		comp.boxes = c.cells and greedy({ nx = c.nx, ny = c.ny, nz = c.nz, cells = comp.cells })
			or { { 0, 0, 0, c.nx, c.ny, c.nz } }
		comp.bounds = {}
		for _, box in comp.boxes do
			local x, y, z, w, h, d = table.unpack(box)
			local centre = c.cframe * CFrame.new(localPoint(c, x + w / 2, y + h / 2, z + d / 2))
			table.insert(comp.bounds, bounds(centre, Vector3.new(w, h, d) * c.cell))
		end
	end
	c.comps = masks
	return masks
end

local function joined(a, b)
	for _, p in a.bounds do
		for _, q in b.bounds do
			if touching(p, q) then
				return true
			end
		end
	end
	return false
end

-- held up by the ground or any other anchored scenery that is not a voxel chunk
local function grounded(comp, params)
	if comp.grounded == nil then
		comp.grounded = false
		for _, b in comp.bounds do
			if b.min.Y <= mapFloor + 0.3 then
				comp.grounded = true
				break
			end
			local size = b.max - b.min + Vector3.one * 0.2
			for _, part in workspace:GetPartBoundsInBox(CFrame.new((b.min + b.max) / 2), size, params) do
				if part.Anchored then
					comp.grounded = true
				end
			end
			if comp.grounded then
				break
			end
		end
	end
	return comp.grounded
end

-- turn an unsupported set of pieces into one falling assembly
local function fall(pieces)
	local total = 0
	for _, comp in pieces do
		total += comp.count
	end
	local model = Instance.new("Model")
	model.Name = "Collapsed"
	local root
	local changed = {}
	for _, comp in pieces do
		local c = comp.chunk
		if total >= CRUMB then
			for _, box in comp.boxes do
				local part = makeBox(c, box)
				part.Anchored = false
				part.CanTouch = false
				part.Parent = model
				rubbleCell[part] = c.cell
				if root then
					local weld = Instance.new("WeldConstraint")
					weld.Part0, weld.Part1 = root, part
					weld.Parent = part
				else
					root = part
				end
			end
		end
		if not c.cells then
			c.cells = table.create(c.nx * c.ny * c.nz, true)
		end
		for i = 1, c.nx * c.ny * c.nz do
			if not comp.cells or comp.cells[i] then
				c.cells[i] = false
			end
		end
		changed[c] = true
	end
	for c in changed do
		refresh(c)
	end
	if root then
		model.Parent = debrisFolder
		DebrisService:AddItem(model, FALLEN_LIFE)
	end
end

-- walk outwards from every piece near the damage; no route to the ground means it falls
local function collapse(near)
	local exclude = { voxelFolder, debrisFolder }
	for _, player in Players:GetPlayers() do
		table.insert(exclude, player.Character)
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	params.RespectCanCollide = true

	local stable, falling = {}, {}
	for c in near do
		if c.dead then
			continue
		end
		for _, seed in components(c) do
			if stable[seed] or falling[seed] then
				continue
			end
			local seen, stack, found, held = { [seed] = true }, { seed }, {}, false
			while #stack > 0 and not held do
				local comp = table.remove(stack)
				table.insert(found, comp)
				if stable[comp] or grounded(comp, params) then
					held = true
					break
				end
				-- links are sorted high to low, so the lowest is explored first
				for _, other in comp.chunk.links do
					if not other.dead then
						for _, nextComp in components(other) do
							if not seen[nextComp] and joined(comp, nextComp) then
								seen[nextComp] = true
								table.insert(stack, nextComp)
							end
						end
					end
				end
			end
			if held then
				for comp in seen do
					stable[comp] = true
				end
			else
				for _, comp in found do
					falling[comp] = true
				end
				-- collect first, drop after the search so the graph stays unchanged
				table.insert(falling, found)
			end
		end
	end
	for _, pieces in ipairs(falling) do
		fall(pieces)
	end
end

-- which chunks touch which, found once after conversion
local function link()
	local grid = {}
	for _, c in chunks do
		c.links = {}
		c.bounds = bounds(c.cframe, c.size)
		mapFloor = math.min(mapFloor, c.bounds.min.Y)
		local lo, hi = (c.bounds.min - Vector3.one * 0.1) // 8, (c.bounds.max + Vector3.one * 0.1) // 8
		local tried = {}
		for x = lo.X, hi.X do
			for y = lo.Y, hi.Y do
				for z = lo.Z, hi.Z do
					local key = x .. "," .. y .. "," .. z
					grid[key] = grid[key] or {}
					for _, other in grid[key] do
						if not tried[other] and touching(c.bounds, other.bounds) then
							table.insert(c.links, other)
							table.insert(other.links, c)
						end
						tried[other] = true
					end
					table.insert(grid[key], c)
				end
			end
		end
	end
	for _, c in chunks do
		table.sort(c.links, function(a, b)
			return a.cframe.Position.Y > b.cframe.Position.Y
		end)
	end
end

local function damage(c, hit, direction, budget, near)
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
		near[c] = true
		for _, other in c.links do
			near[other] = true
		end
	end
	return budget
end

-- fallen sections can be broken too, so nobody stays pinned under one
local function smash(position, direction, budget)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { debrisFolder }
	local models = {}
	for _, part in workspace:GetPartBoundsInRadius(position, RADIUS * 2, params) do
		local cell = rubbleCell[part]
		if not cell then
			continue
		end
		local count = part.Size / cell
		local c = {
			nx = math.round(count.X), ny = math.round(count.Y), nz = math.round(count.Z),
			cell = cell, size = part.Size, cframe = part.CFrame, material = part.Material,
			color = part.Color, transparency = part.Transparency, reflectance = part.Reflectance,
		}
		c.cells = table.create(c.nx * c.ny * c.nz, true)
		local reach = RADIUS * (TOUGHNESS[c.material] or 1)
		local p = c.cframe:PointToObjectSpace(position)
		local removed = false
		for z = 0, c.nz - 1 do
			for y = 0, c.ny - 1 do
				for x = 0, c.nx - 1 do
					local centre = localPoint(c, x + 0.5, y + 0.5, z + 0.5)
					if (centre - p).Magnitude <= reach then
						c.cells[index(c, x, y, z)] = false
						removed = true
						if budget > 0 and random:NextNumber() < DEBRIS_SHARE then
							budget -= 1
							spawnDebris(c, c.cframe * centre, c.cell * 0.8, position, direction)
						end
					end
				end
			end
		end
		if removed then
			local model = part.Parent
			for _, box in greedy(c) do
				local piece = makeBox(c, box)
				piece.Anchored = false
				piece.CanTouch = false
				piece.Parent = model
				rubbleCell[piece] = cell
			end
			models[model] = true
			part:Destroy()
		end
	end
	-- the removed parts may have held the welds, so join what is left again
	for model in models do
		local root
		for _, part in model:GetChildren() do
			part:ClearAllChildren()
			if root then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = root, part
				weld.Parent = part
			else
				root = part
			end
		end
	end
	return budget
end

function Voxel.hit(position, direction)
	local budget, near = DEBRIS_PER_HIT, {}
	for i = #chunks, 1, -1 do
		local c = chunks[i]
		if c.dead then
			table.remove(chunks, i)
		else
			budget = damage(c, position, direction, budget, near)
		end
	end
	smash(position, direction, budget)
	collapse(near)
end

local function convertPart(source, folder)
	local size = source.Size
	local count = Vector3.new(
		math.max(1, math.ceil(size.X / VOXEL - 0.05)),
		math.max(1, math.ceil(size.Y / VOXEL - 0.05)),
		math.max(1, math.ceil(size.Z / VOXEL - 0.05))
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
					version = 0, material = source.Material, color = source.Color,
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

-- everything the hammer can break
function Voxel.targets()
	return { voxelFolder, debrisFolder }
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
	voxelFolder = folder
	folder.Name = "Voxels"
	folder.Parent = map
	for i, source in sources do
		convertPart(source, folder)
		if i % 40 == 0 then
			task.wait()
		end
	end
	link()
end

return Voxel
