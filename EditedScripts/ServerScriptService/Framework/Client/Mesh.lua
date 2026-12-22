-- Voxel maths shared by the server and the client's prediction, so both carve the same hole.
local Mesh = {}

Mesh.RADIUS = 2.3
Mesh.TOUGHNESS = {
	[Enum.Material.Glass] = 2,
	[Enum.Material.Wood] = 1.2,
	[Enum.Material.Grass] = 1.2,
	[Enum.Material.Concrete] = 0.8,
	[Enum.Material.Metal] = 0.55,
	[Enum.Material.CorrodedMetal] = 0.6,
}

local function index(c, x, y, z)
	return x + c.nx * (y + c.ny * z) + 1
end
Mesh.index = index

-- position of a point, given in voxel units from the chunk's minimum corner
function Mesh.localPoint(c, x, y, z)
	return Vector3.new(x, y, z) * c.cell - c.size / 2
end

function Mesh.style(part, c)
	part.Anchored = true
	part.Material = c.material
	part.Color = c.color
	part.Transparency = c.transparency
	part.Reflectance = c.reflectance
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

function Mesh.makeBox(c, box)
	local x, y, z, w, h, d = table.unpack(box)
	local part = Instance.new("Part")
	Mesh.style(part, c)
	part.Size = Vector3.new(w, h, d) * c.cell
	part.CFrame = c.cframe * CFrame.new(Mesh.localPoint(c, x + w / 2, y + h / 2, z + d / 2))
	return part
end

-- merge filled cells into as few boxes as possible: {x, y, z, width, height, depth}
function Mesh.greedy(c)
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

function Mesh.reach(c)
	return Mesh.RADIUS * (Mesh.TOUGHNESS[c.material] or 1)
end

function Mesh.near(c, hit)
	local p = c.cframe:PointToObjectSpace(hit)
	local half = c.size / 2
	return (p - p:Max(-half):Min(half)).Magnitude <= Mesh.reach(c)
end

-- removes voxels around the hit and returns their local centres. Same seed, same hole.
function Mesh.carve(c, hit, seed)
	local removed = {}
	if not Mesh.near(c, hit) then
		return removed
	end
	local random = Random.new(seed + c.id * 7919)
	local reach, p = Mesh.reach(c), c.cframe:PointToObjectSpace(hit)
	for z = 0, c.nz - 1 do
		for y = 0, c.ny - 1 do
			for x = 0, c.nx - 1 do
				local limit = reach * random:NextNumber(0.75, 1.15) -- ragged edge
				local i = index(c, x, y, z)
				if not c.cells or c.cells[i] then
					local centre = Mesh.localPoint(c, x + 0.5, y + 0.5, z + 0.5)
					if (centre - p).Magnitude <= limit then
						c.cells = c.cells or table.create(c.nx * c.ny * c.nz, true)
						c.cells[i] = false
						table.insert(removed, centre)
					end
				end
			end
		end
	end
	return removed
end

return Mesh
