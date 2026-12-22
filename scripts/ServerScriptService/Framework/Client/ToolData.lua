-- Voxel data for every tool. Positions are in voxel units relative to the grip.
--   min, max  corners of a block of voxels
--   origin    stud offset of the block from the grip
--   ends      colour of the two end layers along Z
--   hollow    only the outer shell is generated
--   rounded   trims the long edges
local wood, grip = Color3.fromRGB(156, 104, 56), Color3.fromRGB(58, 44, 36)
local steel, face = Color3.fromRGB(66, 68, 72), Color3.fromRGB(128, 130, 132)

return {
	{
		name = "SLEDGE",
		voxelSize = 0.09,
		tip = Vector3.new(0, 1.55, 0), -- striking head, used for wall contact
		blocks = {
			{ min = Vector3.new(-0.5, -3, -0.5), max = Vector3.new(0.5, 2, 0.5), color = grip },
			{ min = Vector3.new(-0.5, 3, -0.5), max = Vector3.new(0.5, 16, 0.5), color = wood },
			{
				min = Vector3.new(-2, -2, -4), max = Vector3.new(2, 2, 4), origin = Vector3.new(0, 1.55, 0),
				color = steel, ends = face, hollow = true, rounded = true,
			},
		},
	},
}
