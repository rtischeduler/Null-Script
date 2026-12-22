local Surfaces = require(script.Parent:WaitForChild("Surfaces"))

local HULL_WIDTH = 32
local DIST_EPSILON = 0.03125

return function(unitsPerStud, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	overlap.RespectCanCollide = true

	return function(from, to, height)
		local size = Vector3.new(HULL_WIDTH, height, HULL_WIDTH) / unitsPerStud
		local center = (from + Vector3.new(0, height / 2, 0)) / unitsPerStud
		local delta = to - from
		local length = delta.Magnitude
		local result = { fraction = 1, endpos = to, normal = Vector3.zero, startsolid = false, allsolid = false }

		if length == 0 then
			local shrunk = size - Vector3.one * 0.05
			result.startsolid = #workspace:GetPartBoundsInBox(CFrame.new(center), shrunk, overlap) > 0
			return result
		end

		local direction = delta.Unit
		local cast = (delta + direction * DIST_EPSILON) / unitsPerStud
		local hit = workspace:Blockcast(CFrame.new(center), size, cast, params)
		if hit then
			local distance = math.clamp(hit.Distance * unitsPerStud - DIST_EPSILON, 0, length)
			result.fraction = distance / length
			result.endpos = from + direction * distance
			result.normal = hit.Normal
			result.surface = Surfaces.fromHit(hit.Instance, hit.Material)
		end
		return result
	end
end
