--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	WorldDetails/AtmosphereLighting.luau
	Configura a identidade visual e atmosférica do Plano Espiritual de Transição (Seções 4, 9 e 27):
	- Iluminação fria, discreta, ancestral e melancólica (não permanentemente escura, sem neon).
	- Volumetria via Atmosphere, nuvens densas frias, sombras naturais, contrastes equilibrados.
	- Presets de variação atmosférica (Luz Natural Fria, Céu Nublado Ancestral, Neblina nos Vales).
	- Água espiritual ciano/turquesa sobrenatural discreta.
]]

local Lighting = game:GetService("Lighting")
local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)

local AtmosphereLighting = {}

export type WeatherPreset = {
	name: string,
	clockTime: number,
	brightness: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	density: number,
	offset: number,
	atmosphereColor: Color3,
	decay: Color3,
	glare: number,
	haze: number,
	cloudCover: number,
	cloudDensity: number,
	cloudColor: Color3,
}

AtmosphereLighting.Presets = {
	LuzFriaAncestral = {
		name = "LuzFriaAncestral",
		clockTime = 14.2,
		brightness = 1.95,
		ambient = Color3.fromRGB(48, 56, 66),
		outdoorAmbient = Color3.fromRGB(84, 96, 110),
		density = 0.34,
		offset = 0.22,
		atmosphereColor = Color3.fromRGB(146, 168, 182),
		decay = Color3.fromRGB(76, 90, 106),
		glare = 0.14,
		haze = 1.8,
		cloudCover = 0.62,
		cloudDensity = 0.58,
		cloudColor = Color3.fromRGB(168, 180, 192),
	},
	CeuNubladoMelancolico = {
		name = "CeuNubladoMelancolico",
		clockTime = 16.4,
		brightness = 1.45,
		ambient = Color3.fromRGB(42, 49, 58),
		outdoorAmbient = Color3.fromRGB(72, 82, 94),
		density = 0.42,
		offset = 0.18,
		atmosphereColor = Color3.fromRGB(124, 140, 154),
		decay = Color3.fromRGB(64, 74, 88),
		glare = 0.08,
		haze = 2.4,
		cloudCover = 0.82,
		cloudDensity = 0.72,
		cloudColor = Color3.fromRGB(134, 146, 158),
	},
	NeblinaNosVales = {
		name = "NeblinaNosVales",
		clockTime = 8.6,
		brightness = 1.65,
		ambient = Color3.fromRGB(52, 64, 72),
		outdoorAmbient = Color3.fromRGB(88, 106, 114),
		density = 0.48,
		offset = 0.14,
		atmosphereColor = Color3.fromRGB(142, 174, 180),
		decay = Color3.fromRGB(74, 96, 104),
		glare = 0.18,
		haze = 2.8,
		cloudCover = 0.70,
		cloudDensity = 0.64,
		cloudColor = Color3.fromRGB(162, 178, 184),
	},
}

local function ensureChild(parent: Instance, className: string, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

function AtmosphereLighting.ApplyPreset(presetName: string?)
	local preset = AtmosphereLighting.Presets[presetName or "LuzFriaAncestral"] or AtmosphereLighting.Presets.LuzFriaAncestral

	-- Tecnologia de iluminação realista + sombras naturais
	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.32
	Lighting.ClockTime = preset.clockTime
	Lighting.GeographicLatitude = 48 -- Sol em ângulo mais baixo, destacando relevo e torres
	Lighting.Brightness = preset.brightness
	Lighting.Ambient = preset.ambient
	Lighting.OutdoorAmbient = preset.outdoorAmbient
	Lighting.ColorShift_Top = Color3.fromRGB(178, 198, 214)
	Lighting.ColorShift_Bottom = Color3.fromRGB(48, 56, 66)
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.48
	Lighting.ExposureCompensation = -0.08

	-- Atmosphere volumétrica
	local atmo = ensureChild(Lighting, "Atmosphere", "Gnose_Atmosphere") :: Atmosphere
	atmo.Density = preset.density
	atmo.Offset = preset.offset
	atmo.Color = preset.atmosphereColor
	atmo.Decay = preset.decay
	atmo.Glare = preset.glare
	atmo.Haze = preset.haze

	-- Sky limpo e sóbrio (sem cores artificiais)
	local sky = ensureChild(Lighting, "Sky", "Gnose_Sky") :: Sky
	sky.CelestialBodiesShown = true
	sky.MoonAngularSize = 14
	sky.SunAngularSize = 12
	sky.StarCount = 2600

	-- Nuvens volumétricas realistas em workspace.Terrain
	local clouds = ensureChild(workspace.Terrain, "Clouds", "Gnose_Clouds") :: Clouds
	clouds.Cover = preset.cloudCover
	clouds.Density = preset.cloudDensity
	clouds.Color = preset.cloudColor
	clouds.Enabled = true

	-- Correção de cor fria e cinematográfica (contraste sutil, saturação controlada)
	local cc = ensureChild(Lighting, "ColorCorrectionEffect", "Gnose_ColorCorrection") :: ColorCorrectionEffect
	cc.Brightness = -0.02
	cc.Contrast = 0.08
	cc.Saturation = -0.14
	cc.TintColor = Color3.fromRGB(236, 245, 250)
	cc.Enabled = true

	-- Bloom extremamente discreto (evita brilho exagerado/neon)
	local bloom = ensureChild(Lighting, "BloomEffect", "Gnose_SubtleBloom") :: BloomEffect
	bloom.Intensity = 0.14
	bloom.Size = 22
	bloom.Threshold = 1.65
	bloom.Enabled = true

	-- SunRays suaves atravessando copas e torres
	local rays = ensureChild(Lighting, "SunRaysEffect", "Gnose_SunRays") :: SunRaysEffect
	rays.Intensity = 0.07
	rays.Spread = 0.65
	rays.Enabled = true

	-- Água espiritual ciano/turquesa (Seção 9)
	local terrain = workspace.Terrain
	terrain.WaterColor = WorldConfig.Palette.SpiritWater
	terrain.WaterTransparency = 0.28
	terrain.WaterReflectance = 0.72
	terrain.WaterWaveSize = 0.14
	terrain.WaterWaveSpeed = 9

	print(string.format("[AtmosphereLighting] Preset '%s' aplicado ao Mundo 1.", preset.name))
end

return AtmosphereLighting
