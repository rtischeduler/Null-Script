local Surfaces = {}

local function surface(name, char, friction, jump, walk, run)
	Surfaces[name] = { name = name, char = char, friction = friction, jump = jump or 1, walk = walk or 0.2, run = run or 0.5 }
end

surface("antlion", "A", 0.8)
surface("bloodyflesh", "B", 0.8)
surface("concrete", "C", 0.8)
surface("dirt", "D", 0.8, 1, 0.25, 0.55)
surface("eggshell", "E", 0.8)
surface("flesh", "F", 0.8)
surface("grate", "G", 0.8)
surface("alienflesh", "H", 0.8)
surface("clip", "I", 0.8)
surface("plastic", "L", 0.8)
surface("metal", "M", 0.8)
surface("sand", "N", 0.8)
surface("foliage", "O", 0.8)
surface("computer", "P", 0.8)
surface("slosh", "S", 0.8)
surface("tile", "T", 0.8)
surface("vent", "V", 0.8, 1, 0.4, 0.7)
surface("wood", "W", 0.8)
surface("glass", "Y", 0.5)
surface("warpshield", "Z", 0.8)
surface("ice", "C", 0.1)

local materials = {
	concrete = "Plastic SmoothPlastic Concrete Brick Cobblestone Granite Slate Marble Pavement Asphalt Basalt Limestone Sandstone Rock CrackedLava Salt Plaster",
	dirt = "Ground Mud",
	sand = "Sand Snow",
	foliage = "Grass LeafyGrass Fabric Carpet",
	metal = "Metal CorrodedMetal Foil",
	grate = "DiamondPlate",
	wood = "Wood WoodPlanks Cardboard",
	tile = "CeramicTiles Pebble RoofShingles ClayRoofTiles",
	glass = "Glass Neon ForceField",
	ice = "Ice Glacier",
	slosh = "Water",
	flesh = "Leather Rubber",
}

local byMaterial = {}
for name, list in materials do
	for material in string.gmatch(list, "%a+") do
		byMaterial[material] = name
	end
end

function Surfaces.fromHit(instance, material)
	local override = instance and instance:GetAttribute("SurfaceProp")
	local entry = override and Surfaces[override]
	if type(entry) == "table" then
		return entry
	end
	return Surfaces[byMaterial[material.Name] or "concrete"]
end

return Surfaces
