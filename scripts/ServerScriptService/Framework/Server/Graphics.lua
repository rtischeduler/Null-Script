-- Warm low sun, cool shadows, soft haze and slightly muted colour.
local Lighting = game:GetService("Lighting")

local function make(className, props)
	local object = Instance.new(className)
	for key, value in props do
		object[key] = value
	end
	object.Parent = Lighting
end

local Graphics = {}

function Graphics.apply()
	Lighting:ClearAllChildren()
	Lighting.ClockTime = 15.6
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.6
	Lighting.ExposureCompensation = 0.05
	Lighting.Ambient = Color3.fromRGB(58, 62, 72)
	Lighting.OutdoorAmbient = Color3.fromRGB(112, 122, 140)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 222, 180)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.08

	make("Sky", { SunAngularSize = 9 })
	make("Atmosphere", {
		Density = 0.32, Offset = 0.15, Haze = 1.8, Glare = 0.6,
		Color = Color3.fromRGB(203, 204, 200), Decay = Color3.fromRGB(150, 130, 112),
	})
	make("BloomEffect", { Intensity = 0.45, Size = 32, Threshold = 1.45 })
	make("SunRaysEffect", { Intensity = 0.06, Spread = 0.6 })
	make("ColorCorrectionEffect", {
		Contrast = 0.15, Saturation = -0.08, TintColor = Color3.fromRGB(255, 243, 225),
	})
end

return Graphics
