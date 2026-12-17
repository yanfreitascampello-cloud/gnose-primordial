--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Villages/Village2_Campos.luau
	Vilarejo dos Campos — Centro (+3400, +6200), porte 950 x 850 studs, Campos e Savanas.
	Assentamento rural aberto e espaçado composto por:
	- 28 residências, oficinas e sedes periféricas de pedra clara e reboco frio
	- 6 celeiros rurais detalhados com portas duplas de madeira, guincho de feno e fardos
	- 2 moinhos / torres de vigia rurais com galeria de observação e 4 pás treliçadas detalhadas
	- Praça aberta central com monumento antigo (monólito ancestral + pórtico de pilares)
	- Muros baixos de pedra seca, trilhas caminháveis e 4 pequenas propriedades periféricas
	Todas as construções validadas via TopoValidator.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local Village2_Campos = {}

local P = WorldConfig.Palette
local CFG = WorldConfig.Villages.Vilarejo2_Campos
local CX = CFG.center.X -- +3400
local CZ = CFG.center.Z -- +6200

export type VillageBuildSummary = {
	villageName: string,
	buildingsPlaced: number,
	buildingsAttempted: number,
	barnsPlaced: number,
	windmillsPlaced: number,
	landmarksPlaced: number,
	dryStoneWalls: number,
	trailsPlaced: number,
	totalStructures: number,
}

type LotSpec = {
	name: string,
	dx: number,
	dz: number,
	w: number,
	d: number,
	stories: number,
	yawDeg: number,
	styleKey: string,
}

type BarnSpec = {
	name: string,
	dx: number,
	dz: number,
	w: number,
	d: number,
	yawDeg: number,
}

-- Paletas luminosas frias dos Campos e Savanas (pedra clara, reboco frio e madeira envelhecida)
local STYLES: { [string]: ArchKit.HouseStyle } = {
	PlasterLight = {
		wallColor = P.PlasterCold,
		wallMaterial = Enum.Material.Concrete,
		trimColor = P.StoneLight,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = false,
		chimney = true,
	},
	StonePale = {
		wallColor = P.StoneLight,
		wallMaterial = Enum.Material.Limestone,
		trimColor = P.StoneMid,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		balcony = true,
		chimney = true,
	},
	FarmManor = {
		wallColor = P.PlasterCold,
		wallMaterial = Enum.Material.Concrete,
		trimColor = P.StoneMid,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = true,
		chimney = true,
	},
	StoneCottage = {
		wallColor = P.StoneLight,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.PlasterCold,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		chimney = true,
	},
}

local function ensureCleanFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function sampleGroundY(x: number, z: number): number
	local h, _ = TerrainMath.SamplePoint(x, z)
	return h
end

-- Constrói a Praça Aberta Central com Monumento Antigo de Pedra e Bronze
local function buildOpenMonumentPlaza(parent: Instance, centerXZ: Vector3): Model?
	local validPos, analysis = TopoValidator.FindValidPlacement("Praca_Monumento_Antigo", centerXZ, 0, 128, 128, {
		allowSteepSlope = false,
		preparePlateau = true,
	}, 72)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint("Praca_Monumento_Antigo", validPos.X, validPos.Z, 128, 128)
	local y = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, 0, 132, 132, y, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = "Praca_Aberta_Monumento_Antigo"
	local cf = CFrame.new(validPos.X, y, validPos.Z)

	-- Pavimento amplo de pedra clara escalonada
	ArchKit.Cylinder(model, "PlazaBase", Vector3.new(4.2, 124, 124),
		cf * CFrame.new(0, -1.9, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Cylinder(model, "PlazaMiddle", Vector3.new(1.0, 92, 92),
		cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Slate)
	ArchKit.Cylinder(model, "PlazaInner", Vector3.new(1.0, 48, 48),
		cf * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.MarblePale, Enum.Material.Limestone)

	-- Pedestal escalonado do Monumento Antigo
	ArchKit.Part(model, "MonumentBase1", Vector3.new(20, 3.0, 20), cf * CFrame.new(0, 3.0, 0), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "MonumentBase2", Vector3.new(14, 3.4, 14), cf * CFrame.new(0, 6.2, 0), P.StoneLight, Enum.Material.Limestone)

	-- Obelisco / Monólito antigo esculpido com faixas de bronze e pedra espiritual discreta
	ArchKit.Part(model, "ObeliskLower", Vector3.new(7.4, 16, 7.4), cf * CFrame.new(0, 15.8, 0), P.StoneAncient, Enum.Material.Slate)
	ArchKit.Part(model, "ObeliskBand", Vector3.new(7.9, 1.4, 7.9), cf * CFrame.new(0, 24.0, 0), P.BronzeAged, Enum.Material.Metal)
	ArchKit.Part(model, "ObeliskUpper", Vector3.new(5.6, 14, 5.6), cf * CFrame.new(0, 31.6, 0), P.MarblePale, Enum.Material.Limestone)
	ArchKit.Part(model, "RuneInlay", Vector3.new(6.0, 1.2, 6.0), cf * CFrame.new(0, 33.5, 0), P.WindowSpirit, Enum.Material.Glass, 0.25)

	-- Pirâmide de coroamento do obelisco (4 cunhas)
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "ObeliskCap", Vector3.new(5.6, 6.4, 2.8),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 41.8, 1.4), P.BronzeAged, Enum.Material.Metal)
	end

	-- 4 Pilares antigos em anel ao redor do monólito (vestígio ancestral)
	for i = 0, 3 do
		local ang = (i / 4) * math.pi * 2 + math.pi * 0.25
		local px = math.cos(ang) * 16.5
		local pz = math.sin(ang) * 16.5
		local pCF = cf * CFrame.new(px, 1.8, pz) * CFrame.Angles(0, -ang, 0)
		local pH = if i % 2 == 0 then 18 else 14.5
		ArchKit.Part(model, "AncientPillar_" .. (i + 1), Vector3.new(3.2, pH, 3.2), pCF * CFrame.new(0, pH * 0.5, 0), P.StoneLight, Enum.Material.Limestone)
		ArchKit.Part(model, "PillarCapital_" .. (i + 1), Vector3.new(4.2, 1.2, 4.2), pCF * CFrame.new(0, pH + 0.4, 0), P.StoneMid, Enum.Material.Slate)
	end

	-- Bancos de pedra clara e 8 lanternas quentes no perímetro da praça aberta
	for i = 0, 7 do
		local ang = (i / 8) * math.pi * 2
		local lx = validPos.X + math.cos(ang) * 53
		local lz = validPos.Z + math.sin(ang) * 53
		ArchKit.AddLantern(model, Vector3.new(lx, y + 0.4, lz), 11.5, false)

		if i % 2 == 1 then
			local bx = validPos.X + math.cos(ang) * 35
			local bz = validPos.Z + math.sin(ang) * 35
			local bCF = CFrame.new(bx, y + 1.0, bz) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
			ArchKit.Part(model, "PlazaBench", Vector3.new(9.0, 1.4, 2.6), bCF * CFrame.new(0, 1.0, 0), P.StoneLight, Enum.Material.Limestone)
		end
	end

	model.PrimaryPart = model:FindFirstChild("PlazaBase") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- Constrói Moinho / Torre de Vigia Rural detalhado com galeria de vigia e 4 pás treliçadas
local function buildRuralWindmillWatchtower(parent: Instance, name: string, centerXZ: Vector3, yawRad: number): Model?
	local validPos, analysis = TopoValidator.FindValidPlacement(name, centerXZ, yawRad, 32, 32, {
		allowSteepSlope = false,
		preparePlateau = true,
	}, 80)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, 32, 32)
	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, yawRad, 34, 34, floorY, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = name
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, yawRad, 28, 28, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, yawRad, 0)

	-- Base robusta de pedra clara (andar térreo de moagem)
	local h1 = 18
	ArchKit.Part(model, "MillBase", Vector3.new(23, h1, 23), cf * CFrame.new(0, h1 * 0.5, 0), P.StoneLight, Enum.Material.Cobblestone)
	ArchKit.Part(model, "MillCollar1", Vector3.new(25.2, 1.6, 25.2), cf * CFrame.new(0, h1, 0), P.StoneMid, Enum.Material.Slate)

	-- Contrafortes rústicos nas 4 faces
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		if ang ~= 0 then
			ArchKit.Wedge(model, "MillButtress", Vector3.new(4.2, 12, 4.6),
				cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 6, 13.8), P.StoneMid, Enum.Material.Slate)
		end
	end

	-- Portal frontal (+Z)
	ArchKit.Part(model, "MillDoorFrame", Vector3.new(7.2, 10.0, 1.4), cf * CFrame.new(0, 5.0, 11.7), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "MillDoor", Vector3.new(5.4, 8.6, 0.9), cf * CFrame.new(0, 4.3, 11.6), P.WoodDark, Enum.Material.WoodPlanks)
	for stepIdx = 1, 3 do
		ArchKit.Part(model, "MillStep_" .. stepIdx, Vector3.new(8.2 + stepIdx * 0.7, 0.9, 1.8),
			cf * CFrame.new(0, 0.45 - (stepIdx - 1) * 0.7, 12.8 + (stepIdx - 1) * 1.5), P.StoneMid, Enum.Material.Cobblestone)
	end

	-- Corpo intermediário escalonado (reboco frio)
	local h2 = 22
	ArchKit.Part(model, "MillShaft", Vector3.new(18.5, h2, 18.5), cf * CFrame.new(0, h1 + h2 * 0.5, 0), P.PlasterCold, Enum.Material.Concrete)
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		local winCF = cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, h1 + h2 * 0.52, 9.45)
		ArchKit.Part(model, "Trim", Vector3.new(3.4, 5.6, 0.7), winCF, P.StoneMid, Enum.Material.Slate)
		ArchKit.Part(model, "WindowGlass", Vector3.new(2.2, 4.4, 0.8), winCF, P.WindowAmber, Enum.Material.Glass, 0.25)
	end

	-- Galeria de vigia rural em madeira circundando o topo da torre
	local deckY = h1 + h2
	ArchKit.Part(model, "WatchGalleryDeck", Vector3.new(26.5, 1.4, 26.5), cf * CFrame.new(0, deckY + 0.7, 0), P.WoodWeathered, Enum.Material.WoodPlanks)
	for _, side in ipairs({ -1, 1 }) do
		-- Mãos-francesas sustentando a galeria
		ArchKit.Wedge(model, "GalleryBraceX", Vector3.new(2.0, 5.2, 4.2),
			cf * CFrame.new(side * 11.0, deckY - 2.6, 0) * CFrame.Angles(0, side > 0 and -math.pi * 0.5 or math.pi * 0.5, 0), P.WoodDark, Enum.Material.Wood)
		ArchKit.Wedge(model, "GalleryBraceZ", Vector3.new(2.0, 5.2, 4.2),
			cf * CFrame.new(0, deckY - 2.6, side * 11.0) * CFrame.Angles(0, side > 0 and 0 or math.pi, 0), P.WoodDark, Enum.Material.Wood)
		-- Guarda-corpos da plataforma de vigia
		ArchKit.Part(model, "GalleryRailZ", Vector3.new(26.2, 0.7, 0.7), cf * CFrame.new(0, deckY + 4.4, side * 12.8), P.WoodDark, Enum.Material.Wood)
		ArchKit.Part(model, "GalleryRailX", Vector3.new(0.7, 0.7, 26.2), cf * CFrame.new(side * 12.8, deckY + 4.4, 0), P.WoodDark, Enum.Material.Wood)
	end
	for _, sx in ipairs({ -12.8, 0, 12.8 }) do
		for _, sz in ipairs({ -12.8, 12.8 }) do
			ArchKit.Part(model, "GalleryPost", Vector3.new(0.9, 4.2, 0.9), cf * CFrame.new(sx, deckY + 2.8, sz), P.WoodDark, Enum.Material.Wood)
		end
	end

	-- Câmara superior do eixo e vigia + telhado piramidal de ardósia
	local h3 = 14
	local capBaseY = deckY + 1.4
	ArchKit.Part(model, "CapHouse", Vector3.new(15.5, h3, 15.5), cf * CFrame.new(0, capBaseY + h3 * 0.5, 0), P.WoodWeathered, Enum.Material.WoodPlanks)
	local roofY = capBaseY + h3
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "CapRoof", Vector3.new(17.6, 11.5, 8.8),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, roofY + 5.75, 4.4), P.RoofSlate, Enum.Material.Slate)
	end
	ArchKit.Part(model, "CapFinial", Vector3.new(1.0, 7.5, 1.0), cf * CFrame.new(0, roofY + 14.5, 0), P.IronDark, Enum.Material.Metal)

	-- Eixo principal e 4 Pás treliçadas detalhadas do moinho (+Z)
	local hubCF = cf * CFrame.new(0, capBaseY + h3 * 0.55, 9.6) * CFrame.Angles(0, 0, math.rad(22))
	ArchKit.Cylinder(model, "WindShaft", Vector3.new(6.2, 3.2, 3.2),
		hubCF * CFrame.Angles(0, math.pi * 0.5, 0), P.IronDark, Enum.Material.Metal)
	ArchKit.Part(model, "HubCap", Vector3.new(3.8, 3.8, 2.2), hubCF * CFrame.new(0, 0, 2.6), P.BronzeAged, Enum.Material.Metal)

	local bladeLen = 28
	for b = 0, 3 do
		local bCF = hubCF * CFrame.Angles(0, 0, b * math.pi * 0.5) * CFrame.new(0, 0, 1.8)
		-- Longarina principal da pá
		ArchKit.Part(model, "BladeSpar_" .. (b + 1), Vector3.new(1.2, bladeLen, 1.0),
			bCF * CFrame.new(0, bladeLen * 0.5 + 1.2, 0), P.WoodDark, Enum.Material.Wood)
		-- Borda lateral da treliça
		ArchKit.Part(model, "BladeEdge_" .. (b + 1), Vector3.new(0.65, bladeLen - 5, 0.55),
			bCF * CFrame.new(5.2, bladeLen * 0.5 + 3.2, 0.25), P.WoodWeathered, Enum.Material.Wood)
		-- Ripas transversais da treliça
		for r = 1, 6 do
			local ry = 5.5 + (r - 1) * 4.2
			ArchKit.Part(model, "BladeRung", Vector3.new(5.8, 0.5, 0.45),
				bCF * CFrame.new(2.7, ry, 0.15), P.WoodWeathered, Enum.Material.Wood)
		end
		-- Vela de lona rústica levemente inclinada
		ArchKit.Part(model, "BladeSail_" .. (b + 1), Vector3.new(4.8, bladeLen - 6.5, 0.25),
			bCF * CFrame.new(2.8, bladeLen * 0.5 + 3.0, 0.45) * CFrame.Angles(0, math.rad(8), 0), P.MarblePale, Enum.Material.Fabric)
	end

	-- Lanternas quentes na base e na galeria de vigia
	ArchKit.AddLantern(model, (cf * CFrame.new(-7.5, 0.5, 15.0)).Position, 9.5, false)
	ArchKit.AddLantern(model, (cf * CFrame.new( 7.5, 0.5, 15.0)).Position, 9.5, false)

	model.PrimaryPart = model:FindFirstChild("MillBase") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- Constrói Celeiro Rural detalhado (base de pedra clara, portas duplas de madeira, guincho e feno)
local function buildRuralBarn(parent: Instance, spec: BarnSpec): Model?
	local centerXZ = Vector3.new(CX + spec.dx, 0, CZ + spec.dz)
	local yawRad = math.rad(spec.yawDeg)
	local validPos, analysis = TopoValidator.FindValidPlacement(spec.name, centerXZ, yawRad, spec.w, spec.d, {
		allowSteepSlope = false,
		preparePlateau = true,
	}, 72)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint(spec.name, validPos.X, validPos.Z, spec.w, spec.d)
	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, yawRad, spec.w, spec.d, floorY, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = spec.name
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, yawRad, spec.w, spec.d, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, yawRad, 0)
	local lowerH = 8.5
	local upperH = 9.5
	local totalH = lowerH + upperH

	-- Embocadura de pedra clara + corpo superior em madeira envelhecida
	ArchKit.Part(model, "BarnStoneBase", Vector3.new(spec.w, lowerH, spec.d), cf * CFrame.new(0, lowerH * 0.5, 0), P.StoneLight, Enum.Material.Cobblestone)
	ArchKit.Part(model, "BarnTimberUpper", Vector3.new(spec.w - 0.6, upperH, spec.d - 0.6), cf * CFrame.new(0, lowerH + upperH * 0.5, 0), P.WoodWeathered, Enum.Material.WoodPlanks)
	ArchKit.Part(model, "Trim", Vector3.new(spec.w + 1.2, 1.0, spec.d + 1.2), cf * CFrame.new(0, lowerH, 0), P.StoneMid, Enum.Material.Slate)

	-- Pilastras de madeira nas esquinas e laterais
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -0.5, 0, 0.5 }) do
			ArchKit.Part(model, "BarnPost", Vector3.new(1.4, totalH, 1.4),
				cf * CFrame.new(sx * (spec.w * 0.5), totalH * 0.5, sz * spec.d), P.WoodDark, Enum.Material.Wood)
		end
	end

	-- Grande porta dupla frontal de celeiro (+Z) com travessas
	local doorZ = spec.d * 0.5
	ArchKit.Part(model, "BarnDoorFrame", Vector3.new(13.6, 12.6, 1.4), cf * CFrame.new(0, 6.3, doorZ + 0.2), P.StoneDark, Enum.Material.Slate)
	for _, side in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "BarnDoorLeaf", Vector3.new(5.8, 11.4, 0.9), cf * CFrame.new(side * 3.1, 5.7, doorZ + 0.35), P.WoodDark, Enum.Material.WoodPlanks)
		ArchKit.Part(model, "Trim", Vector3.new(5.6, 0.8, 1.2), cf * CFrame.new(side * 3.1, 5.7, doorZ + 0.45), P.WoodWeathered, Enum.Material.Wood)
	end

	-- Janela do sótão de feno e viga de guincho saliente
	ArchKit.Part(model, "HayLoftFrame", Vector3.new(5.2, 4.8, 1.0), cf * CFrame.new(0, totalH - 2.6, doorZ + 0.25), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "HayLoftHatch", Vector3.new(4.0, 3.8, 0.8), cf * CFrame.new(0, totalH - 2.6, doorZ + 0.3), P.StoneDark, Enum.Material.WoodPlanks)
	ArchKit.Part(model, "HoistBeam", Vector3.new(1.1, 1.1, 6.5), cf * CFrame.new(0, totalH + 1.4, doorZ + 2.5), P.WoodDark, Enum.Material.Wood)

	-- Telhado inclinado amplo de celeiro
	ArchKit.BuildGableRoof(model, cf * CFrame.new(0, totalH, 0), spec.w, spec.d, math.clamp(spec.w * 0.34, 9, 14), P.RoofSlate, Enum.Material.Slate)

	-- Fardos de feno/palha secos ao lado do celeiro
	local hayColor = Color3.fromRGB(148, 134, 86)
	ArchKit.Part(model, "HayBale_1", Vector3.new(4.2, 2.8, 6.0), cf * CFrame.new(spec.w * 0.5 + 3.4, 1.4, 2.0), hayColor, Enum.Material.Grass)
	ArchKit.Part(model, "HayBale_2", Vector3.new(4.2, 2.8, 6.0), cf * CFrame.new(spec.w * 0.5 + 3.4, 1.4, -4.6), hayColor, Enum.Material.Grass)
	ArchKit.Part(model, "HayBale_3", Vector3.new(4.0, 2.6, 5.6), cf * CFrame.new(spec.w * 0.5 + 3.4, 4.1, -1.2), hayColor, Enum.Material.Grass)

	model.PrimaryPart = model:FindFirstChild("FoundationPlinth") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói Muro Baixo de Pedra Seca acompanhando suavemente o relevo dos campos
local function buildDryStoneWall(parent: Instance, name: string, a: Vector3, b: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name

	local vec = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local totalLen = vec.Magnitude
	local yaw = math.atan2(vec.X, vec.Z)
	local segs = math.max(1, math.ceil(totalLen / 16))
	local segLen = totalLen / segs

	for s = 0, segs - 1 do
		local tMid = (s + 0.5) / segs
		local px = a.X + (b.X - a.X) * tMid
		local pz = a.Z + (b.Z - a.Z) * tMid
		local gy = sampleGroundY(px, pz)
		local cf = CFrame.new(px, gy, pz) * CFrame.Angles(0, yaw, 0)

		-- Corpo de pedra seca cravado 3 studs abaixo do terreno
		ArchKit.Part(model, "DryStoneSeg", Vector3.new(2.2, 6.8, segLen + 0.6), cf * CFrame.new(0, 0.4, 0), P.StoneLight, Enum.Material.Cobblestone)
		ArchKit.Part(model, "DryStoneCap", Vector3.new(2.6, 0.7, segLen + 0.6), cf * CFrame.new(0, 4.0, 0), P.StoneMid, Enum.Material.Slate)
	end

	-- Marcos de pedra nas pontas do muro
	for idx, pt in ipairs({ a, b }) do
		local gy = sampleGroundY(pt.X, pt.Z)
		ArchKit.Part(model, "WallEndPost_" .. idx, Vector3.new(3.2, 7.8, 3.2),
			CFrame.new(pt.X, gy + 1.0, pt.Z) * CFrame.Angles(0, yaw, 0), P.StoneMid, Enum.Material.Cobblestone)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói trilha rural caminhável com lajes espaçadas de pedra clara e terra batida
local function buildRuralTrail(parent: Instance, name: string, a: Vector3, b: Vector3, width: number): Model
	local model = Instance.new("Model")
	model.Name = name
	local vec = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local totalLen = vec.Magnitude
	local yaw = math.atan2(vec.X, vec.Z)
	local segs = math.max(2, math.ceil(totalLen / 18))
	local segLen = totalLen / segs

	for s = 0, segs - 1 do
		local tMid = (s + 0.5) / segs
		local px = a.X + (b.X - a.X) * tMid
		local pz = a.Z + (b.Z - a.Z) * tMid
		local gy = sampleGroundY(px, pz)
		local cf = CFrame.new(px, gy - 0.15, pz) * CFrame.Angles(0, yaw, 0)
		ArchKit.Part(model, "TrailSlab", Vector3.new(width, 1.0, segLen + 1.2), cf, P.StoneLight, Enum.Material.Cobblestone)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- 28 Construções espaçadas (núcleo ao redor da praça + 4 propriedades periféricas)
local HOUSE_LOTS: { LotSpec } = {
	-- Anel Interno Espaçado ao redor da Praça do Monumento Antigo (14 edificações)
	{ name = "Casa_Conselho_Campos", dx = 0,    dz = -120, w = 40, d = 26, stories = 2, yawDeg = 0,    styleKey = "FarmManor" },
	{ name = "Casa_Centro_01",       dx = -95,  dz = -110, w = 28, d = 22, stories = 2, yawDeg = 25,   styleKey = "PlasterLight" },
	{ name = "Casa_Centro_02",       dx = 95,   dz = -110, w = 28, d = 22, stories = 2, yawDeg = -25,  styleKey = "StonePale" },
	{ name = "Padaria_Campos",       dx = -125, dz = -25,  w = 28, d = 22, stories = 2, yawDeg = 85,   styleKey = "PlasterLight" },
	{ name = "Ferreiro_Campos",      dx = 125,  dz = -25,  w = 28, d = 22, stories = 1, yawDeg = -85,  styleKey = "StoneCottage" },
	{ name = "Tecelagem_Campos",     dx = -125, dz = 60,   w = 28, d = 22, stories = 2, yawDeg = 105,  styleKey = "StonePale" },
	{ name = "Casa_Centro_03",       dx = 125,  dz = 60,   w = 28, d = 22, stories = 2, yawDeg = -105, styleKey = "PlasterLight" },
	{ name = "Casa_Centro_04",       dx = -75,  dz = 125,  w = 28, d = 22, stories = 1, yawDeg = 155,  styleKey = "StoneCottage" },
	{ name = "Estalagem_Viajantes",  dx = 0,    dz = 135,  w = 34, d = 24, stories = 2, yawDeg = 180,  styleKey = "FarmManor" },
	{ name = "Casa_Centro_05",       dx = 80,   dz = 125,  w = 28, d = 22, stories = 2, yawDeg = -155, styleKey = "PlasterLight" },
	{ name = "Casa_Oeste_01",        dx = -195, dz = 30,   w = 26, d = 20, stories = 1, yawDeg = 75,   styleKey = "PlasterLight" },
	{ name = "Casa_Leste_01",        dx = 195,  dz = -55,  w = 26, d = 20, stories = 2, yawDeg = -95,  styleKey = "StonePale" },
	{ name = "Casa_Norte_01",        dx = -130, dz = -210, w = 26, d = 20, stories = 1, yawDeg = 15,   styleKey = "StoneCottage" },
	{ name = "Casa_Norte_02",        dx = 115,  dz = -205, w = 26, d = 20, stories = 2, yawDeg = -15,  styleKey = "PlasterLight" },

	-- Pequena Propriedade Periférica NW (3 construções + celeiro)
	{ name = "Fazenda_NW_Sede",      dx = -405, dz = -215, w = 28, d = 22, stories = 2, yawDeg = 45,   styleKey = "FarmManor" },
	{ name = "Fazenda_NW_Casa",      dx = -315, dz = -215, w = 24, d = 20, stories = 1, yawDeg = 20,   styleKey = "PlasterLight" },
	{ name = "Fazenda_NW_Anexo",     dx = -420, dz = -355, w = 24, d = 18, stories = 1, yawDeg = 60,   styleKey = "StoneCottage" },

	-- Pequena Propriedade Periférica NE (3 construções + celeiro)
	{ name = "Fazenda_NE_Sede",      dx = 300,  dz = -210, w = 28, d = 22, stories = 2, yawDeg = -45,  styleKey = "StonePale" },
	{ name = "Fazenda_NE_Casa",      dx = 410,  dz = -205, w = 24, d = 20, stories = 1, yawDeg = -60,  styleKey = "PlasterLight" },
	{ name = "Fazenda_NE_Anexo",     dx = 425,  dz = -355, w = 24, d = 18, stories = 1, yawDeg = -35,  styleKey = "StoneCottage" },

	-- Pequena Propriedade Periférica SW (3 construções + celeiro)
	{ name = "Fazenda_SW_Sede",      dx = -415, dz = 210,  w = 28, d = 22, stories = 2, yawDeg = 130,  styleKey = "FarmManor" },
	{ name = "Fazenda_SW_Casa",      dx = -290, dz = 210,  w = 24, d = 20, stories = 1, yawDeg = 155,  styleKey = "PlasterLight" },
	{ name = "Fazenda_SW_Curral",    dx = -240, dz = 340,  w = 26, d = 20, stories = 1, yawDeg = 170,  styleKey = "StoneCottage" },

	-- Pequena Propriedade Periférica SE (3 construções + celeiro)
	{ name = "Fazenda_SE_Sede",      dx = 285,  dz = 220,  w = 28, d = 22, stories = 2, yawDeg = -130, styleKey = "StonePale" },
	{ name = "Fazenda_SE_Casa",      dx = 415,  dz = 220,  w = 24, d = 20, stories = 1, yawDeg = -145, styleKey = "PlasterLight" },
	{ name = "Fazenda_SE_Anexo",     dx = 225,  dz = 345,  w = 26, d = 20, stories = 1, yawDeg = -165, styleKey = "StoneCottage" },

	-- Casas das Entradas Norte e Sul (2 construções)
	{ name = "Casa_Estrada_Norte",   dx = 0,    dz = -320, w = 28, d = 22, stories = 2, yawDeg = 0,    styleKey = "PlasterLight" },
	{ name = "Casa_Estrada_Sul",     dx = 0,    dz = 310,  w = 28, d = 22, stories = 2, yawDeg = 180,  styleKey = "StonePale" },
}

-- 6 Celeiros Rurais detalhados (2 junto aos moinhos + 4 nas propriedades periféricas)
local BARN_SPECS: { BarnSpec } = {
	{ name = "Celeiro_Moinho_Oeste",   dx = -280, dz = -90,  w = 36, d = 24, yawDeg = 60 },
	{ name = "Celeiro_Moinho_Leste",   dx = 295,  dz = 70,   w = 36, d = 24, yawDeg = -120 },
	{ name = "Celeiro_Propriedade_NW", dx = -355, dz = -295, w = 34, d = 22, yawDeg = 20 },
	{ name = "Celeiro_Propriedade_NE", dx = 355,  dz = -290, w = 34, d = 22, yawDeg = -20 },
	{ name = "Celeiro_Propriedade_SW", dx = -350, dz = 290,  w = 34, d = 22, yawDeg = 160 },
	{ name = "Celeiro_Propriedade_SE", dx = 345,  dz = 295,  w = 34, d = 22, yawDeg = -160 },
}

function Village2_Campos.Build(): VillageBuildSummary
	local hierarchy = WorkspaceOrganizer.EnsureHierarchy()
	local villageFolder = ensureCleanFolder(hierarchy.Villages, CFG.name)
	local buildingsFolder = ensureCleanFolder(villageFolder, "Construcoes")
	local landmarksFolder = ensureCleanFolder(villageFolder, "Moinhos_E_Monumento")
	local barnsFolder = ensureCleanFolder(villageFolder, "Celeiros_Rurais")
	local wallsTrailsFolder = ensureCleanFolder(villageFolder, "Muros_Trilhas_E_Detalhes")

	local buildingsPlaced = 0
	local barnsPlaced = 0
	local windmillsPlaced = 0
	local landmarksPlaced = 0
	local dryStoneWalls = 0
	local trailsPlaced = 0

	-- 1. Praça Aberta Central com Monumento Antigo
	if buildOpenMonumentPlaza(landmarksFolder, Vector3.new(CX, 0, CZ)) then
		landmarksPlaced += 1
	end
	task.wait()

	-- 2. Dois Moinhos / Torres de Vigia Rurais com pás treliçadas
	if buildRuralWindmillWatchtower(landmarksFolder, "Moinho_Vigia_Oeste", Vector3.new(CX - 210, 0, CZ - 140), math.rad(35)) then
		windmillsPlaced += 1
	end
	task.wait()

	if buildRuralWindmillWatchtower(landmarksFolder, "Moinho_Vigia_Leste", Vector3.new(CX + 220, 0, CZ + 125), math.rad(-145)) then
		windmillsPlaced += 1
	end
	task.wait()

	-- 3. 28 Construções espaçadas de pedra clara e reboco frio (validadas via TopoValidator)
	local validationOpts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
	}

	for idx, lot in ipairs(HOUSE_LOTS) do
		local style = STYLES[lot.styleKey] or STYLES.PlasterLight
		local model, analysis = ArchKit.BuildDetailedBuilding(
			buildingsFolder,
			lot.name,
			Vector3.new(CX + lot.dx, 0, CZ + lot.dz),
			math.rad(lot.yawDeg),
			lot.w,
			lot.d,
			lot.stories,
			style,
			validationOpts
		)
		if model and analysis.approved then
			buildingsPlaced += 1
		end
		if idx % 5 == 0 then
			task.wait()
		end
	end

	-- 4. 6 Celeiros Rurais detalhados (validados via TopoValidator)
	for idx, barn in ipairs(BARN_SPECS) do
		if buildRuralBarn(barnsFolder, barn) then
			barnsPlaced += 1
		end
		if idx % 3 == 0 then
			task.wait()
		end
	end

	-- 5. Muros Baixos de Pedra Seca (cercando propriedades periféricas e lavouras)
	local wallSegments: { { Vector3 } } = {
		-- Propriedade NW
		{ Vector3.new(CX - 455, 0, CZ - 390), Vector3.new(CX - 275, 0, CZ - 390) },
		{ Vector3.new(CX - 455, 0, CZ - 390), Vector3.new(CX - 455, 0, CZ - 165) },
		{ Vector3.new(CX - 455, 0, CZ - 165), Vector3.new(CX - 335, 0, CZ - 165) },
		-- Propriedade NE
		{ Vector3.new(CX + 265, 0, CZ - 390), Vector3.new(CX + 460, 0, CZ - 390) },
		{ Vector3.new(CX + 460, 0, CZ - 390), Vector3.new(CX + 460, 0, CZ - 155) },
		{ Vector3.new(CX + 325, 0, CZ - 155), Vector3.new(CX + 460, 0, CZ - 155) },
		-- Propriedade SW
		{ Vector3.new(CX - 455, 0, CZ + 160), Vector3.new(CX - 455, 0, CZ + 385) },
		{ Vector3.new(CX - 455, 0, CZ + 385), Vector3.new(CX - 195, 0, CZ + 385) },
		{ Vector3.new(CX - 455, 0, CZ + 160), Vector3.new(CX - 330, 0, CZ + 160) },
		-- Propriedade SE
		{ Vector3.new(CX + 455, 0, CZ + 165), Vector3.new(CX + 455, 0, CZ + 390) },
		{ Vector3.new(CX + 185, 0, CZ + 390), Vector3.new(CX + 455, 0, CZ + 390) },
		{ Vector3.new(CX + 325, 0, CZ + 165), Vector3.new(CX + 455, 0, CZ + 165) },
		-- Muros baixos de pastos e trilhas centrais
		{ Vector3.new(CX - 235, 0, CZ - 255), Vector3.new(CX - 65,  0, CZ - 255) },
		{ Vector3.new(CX + 65,  0, CZ - 255), Vector3.new(CX + 235, 0, CZ - 255) },
		{ Vector3.new(CX - 210, 0, CZ + 245), Vector3.new(CX - 60,  0, CZ + 245) },
		{ Vector3.new(CX + 60,  0, CZ + 245), Vector3.new(CX + 210, 0, CZ + 245) },
	}
	for i, seg in ipairs(wallSegments) do
		buildDryStoneWall(wallsTrailsFolder, "Muro_PedraSeca_" .. i, seg[1], seg[2])
		dryStoneWalls += 1
		if i % 6 == 0 then
			task.wait()
		end
	end

	-- 6. Trilhas caminháveis conectando praça, moinhos e propriedades periféricas
	local trailSegments: { { Vector3 } } = {
		{ Vector3.new(CX, 0, CZ - 62),  Vector3.new(CX, 0, CZ - 280) },
		{ Vector3.new(CX, 0, CZ + 62),  Vector3.new(CX, 0, CZ + 275) },
		{ Vector3.new(CX - 62, 0, CZ),  Vector3.new(CX - 265, 0, CZ) },
		{ Vector3.new(CX + 62, 0, CZ),  Vector3.new(CX + 265, 0, CZ) },
		{ Vector3.new(CX - 50, 0, CZ - 45), Vector3.new(CX - 185, 0, CZ - 125) },
		{ Vector3.new(CX + 50, 0, CZ + 45), Vector3.new(CX + 195, 0, CZ + 115) },
		{ Vector3.new(CX - 185, 0, CZ - 155), Vector3.new(CX - 335, 0, CZ - 245) },
		{ Vector3.new(CX + 165, 0, CZ - 115), Vector3.new(CX + 335, 0, CZ - 240) },
		{ Vector3.new(CX - 165, 0, CZ + 115), Vector3.new(CX - 330, 0, CZ + 240) },
		{ Vector3.new(CX + 195, 0, CZ + 145), Vector3.new(CX + 330, 0, CZ + 245) },
	}
	for i, tseg in ipairs(trailSegments) do
		buildRuralTrail(wallsTrailsFolder, "Trilha_Campos_" .. i, tseg[1], tseg[2], 11)
		trailsPlaced += 1
	end

	-- 7. Lanternas quentes discretas nos cruzamentos e entradas das propriedades
	local lanternPoints = {
		{ 0, -165 }, { 0, -265 }, { 0, 185 }, { 0, 265 },
		{ -170, 0 }, { 170, 0 }, { -160, -110 }, { 165, 100 },
		{ -300, -170 }, { 300, -165 }, { -305, 165 }, { 305, 170 },
	}
	for _, lp in ipairs(lanternPoints) do
		local lx, lz = CX + lp[1], CZ + lp[2]
		ArchKit.AddLantern(wallsTrailsFolder, Vector3.new(lx, sampleGroundY(lx, lz), lz), 10.5, false)
	end

	local totalBuildingCount = buildingsPlaced + barnsPlaced
	local totalStructures = totalBuildingCount + windmillsPlaced + landmarksPlaced
	print(string.format(
		"[Village2_Campos] Concluído: %d construções (%d casas + %d celeiros), %d moinhos/vigia, %d praça/monumento, %d muros pedra seca, %d trilhas.",
		totalBuildingCount, buildingsPlaced, barnsPlaced, windmillsPlaced, landmarksPlaced, dryStoneWalls, trailsPlaced
	))

	return {
		villageName = CFG.name,
		buildingsPlaced = totalBuildingCount,
		buildingsAttempted = #HOUSE_LOTS + #BARN_SPECS,
		barnsPlaced = barnsPlaced,
		windmillsPlaced = windmillsPlaced,
		landmarksPlaced = landmarksPlaced,
		dryStoneWalls = dryStoneWalls,
		trailsPlaced = trailsPlaced,
		totalStructures = totalStructures,
	}
end

return Village2_Campos
