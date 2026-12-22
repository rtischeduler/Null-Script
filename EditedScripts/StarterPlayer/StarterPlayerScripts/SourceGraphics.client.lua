local Lighting = game:GetService("Lighting")

local SOURCE_FOV = 59.84

local lighting = {
	Ambient = Color3.fromRGB(70, 70, 70),
	OutdoorAmbient = Color3.fromRGB(128, 128, 128),
	Brightness = 2,
	ColorShift_Top = Color3.new(0, 0, 0),
	ColorShift_Bottom = Color3.new(0, 0, 0),
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0,
	ExposureCompensation = 0,
	GlobalShadows = true,
	ShadowSoftness = 0,
	FogStart = 0,
	FogEnd = 100000,
}

for property, value in lighting do
	Lighting[property] = value
end

local function strip(object)
	if object:IsA("PostEffect") then
		object.Enabled = false
	elseif object:IsA("Atmosphere") or object:IsA("Clouds") then
		task.defer(object.Destroy, object)
	end
end

local function watch(container)
	for _, object in container:GetDescendants() do
		strip(object)
	end
	container.DescendantAdded:Connect(strip)
end

watch(Lighting)
watch(workspace.Terrain)

local terrain = workspace.Terrain
terrain.WaterReflectance = 0.25
terrain.WaterWaveSize = 0.05
terrain.WaterWaveSpeed = 8

local function setupCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = SOURCE_FOV
		watch(camera)
	end
end

workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(setupCamera)
setupCamera()
