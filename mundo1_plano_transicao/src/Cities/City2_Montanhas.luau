--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Cities/City2_Montanhas.luau
	Cidade 2 — Cidade das Montanhas (Cidadela Fortificada da Crista).
	Centro: (-2600, -6800) | Altitude: Y +520..+880 | Porte: 2.000 x 1.800 studs.

	Identidade arquitetônica 100% própria (totalmente distinta da Capital):
	- Cidadela montanhosa fortificada em pedra escura, ardósia, basalto e ferro forjado,
	  moldada organicamente às encostas em 3 níveis/terraços escalonados:
	    1) Terraço Inferior dos Portões (Y ~480..615)
	    2) Terraço Médio Residencial e Oficinas (Y ~545..685)
	    3) Cidadela Superior / Fortaleza da Crista (Y ~625..880)
	- Grandes muralhas de crista acompanhando o relevo (ArchKit.BuildWallRing) + muros
	  de contenção de terraço com ameias.
	- Cidadela Principal monumental (torre-sentinela até Y ~875), 4 bastiões de encosta,
	  2 fortes de cabeça-de-ponte na crista leste e 6 torres de observação com contrafortes.
	- 4 Pontes monumentais de pedra sobre o desfiladeiro do Rio Principal Norte-Sul
	  (desnível de 260 a 384 studs sobre o abismo, com pilares descendo até o leito).
	- 8 Escadarias monumentais interligando os 3 terraços, as praças de vigia e a fortaleza.
	- 5 Praças de vigia + 60 edifícios montanhosos detalhados integrados às encostas
	  usando allowSteepSlope = true e preparePlateau = true no TopoValidator.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local City2_Montanhas = {}

local P = WorldConfig.Palette

export type BuildSummary = {
	cityName: string,
	walls: number,
	retainingRamparts: number,
	citadelMain: number,
	bastionsAndForts: number,
	watchtowers: number,
	bridges: number,
	staircases: number,
	watchPlazas: number,
	buildingsApproved: number,
	buildingsAttempted: number,
	buildingsRejected: number,
	steepSlopeAdaptations: number,
	moderateSlopeAdaptations: number,
	flatPlacements: number,
	totalStructures: number,
}

type BuildingSpec = {
	name: string,
	x: number,
	z: number,
	yaw: number,
	width: number,
	depth: number,
	stories: number,
	styleKey: string,
}

type BastionSpec = {
	name: string,
	x: number,
	z: number,
	size: number,
	height: number,
	yaw: number,
	isSpiritBeacon: boolean,
}

type TowerSpec = {
	name: string,
	x: number,
	z: number,
	baseWidth: number,
	height: number,
	isLandmark: boolean,
}

type BridgeSpec = {
	name: string,
	startPos: Vector3,
	endPos: Vector3,
	width: number,
	stoneColor: Color3,
}

type StairSpec = {
	name: string,
	bottomPos: Vector3,
	topPos: Vector3,
	width: number,
}

type PlazaSpec = {
	name: string,
	folderKey: string,
	x: number,
	z: number,
	radius: number,
	hasStatue: boolean,
	spiritWater: boolean,
}

-- Opções padrão de validação para a Cidade das Montanhas (encostas + terraços preparados)
local MOUNTAIN_OPTS: TopoValidator.ValidationOptions = {
	allowSteepSlope = true,
	allowWater = false,
	preparePlateau = true,
	marginStuds = 10,
}

-- Paletas arquitetônicas próprias das Montanhas (pedra escura/ardósia, telhados íngremes, contrafortes e chaminés)
local STYLES: { [string]: ArchKit.HouseStyle } = {
	Garrison = {
		wallColor = P.StoneDark,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.StoneMid,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = false,
		buttresses = true,
		octagonalCap = false,
		balcony = false,
		chimney = true,
	},
	Workshop = {
		wallColor = P.StoneSlate,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		buttresses = true,
		octagonalCap = false,
		balcony = false,
		chimney = true,
	},
	AlpineHome = {
		wallColor = P.StoneMid,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.StoneDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		buttresses = true,
		octagonalCap = false,
		balcony = true,
		chimney = true,
	},
	CitadelKeep = {
		wallColor = P.StoneSlate,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.StoneDark,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		buttresses = true,
		octagonalCap = false,
		balcony = true,
		chimney = true,
	},
}

local function ensureFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Braseiro de vigia em ferro forjado com luz discreta (sem neon saturado)
local function addMountainBrazier(parent: Instance, pos: Vector3, isSpiritFlame: boolean)
	local model = Instance.new("Model")
	model.Name = "WatchBrazier"

	ArchKit.Part(model, "Pedestal", Vector3.new(3.6, 4.2, 3.6), CFrame.new(pos + Vector3.new(0, 2.1, 0)), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "Bowl", Vector3.new(4.4, 1.8, 4.4), CFrame.new(pos + Vector3.new(0, 5.0, 0)), P.IronDark, Enum.Material.Metal)

	local glowColor = if isSpiritFlame then P.WindowSpirit else P.LanternWarm
	local ember = ArchKit.Part(model, "LanternGlow", Vector3.new(2.8, 1.6, 2.8), CFrame.new(pos + Vector3.new(0, 6.2, 0)), glowColor, Enum.Material.SmoothPlastic, 0.15)
	ember.CanCollide = false
	ember.CanTouch = false
	ember.CanQuery = false

	local pl = Instance.new("PointLight")
	pl.Color = glowColor
	pl.Brightness = 1.0
	pl.Range = 36
	pl.Shadows = false
	pl.Parent = ember

	model.Parent = parent
end

-- Cidadela Principal / Fortaleza da Crista (identidade monumental montanhosa exclusiva, sem copiar a Capital)
local function buildMainCitadel(parent: Instance, centerXZ: Vector3): (Model?, TopoValidator.PlacementAnalysis)
	local width = 124
	local depth = 104
	local validPos, analysis = TopoValidator.FindValidPlacement("Cidadela_Principal_Crista", centerXZ, 0, width, depth, MOUNTAIN_OPTS, 96)
	if not validPos or not analysis.approved then
		return nil, analysis
	end

	TopoValidator.RegisterFootprint("Cidadela_Principal_Crista", validPos.X, validPos.Z, width, depth)
	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, 0, width + 12, depth + 12, floorY, Enum.Material.Slate)

	local model = Instance.new("Model")
	model.Name = "Cidadela_Principal_Crista"

	-- Embasamento maciço e muro de contenção de pedra escura descendo até a rocha matriz
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, 0, width + 8, depth + 8, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z)

	-- 1. Muralha-cortina da fortaleza (base fortificada com talude inclinado / glacis)
	local curtainH = 30
	ArchKit.Part(model, "CitadelBaseCurtain", Vector3.new(118, curtainH, 96), cf * CFrame.new(0, curtainH * 0.5, 0), P.StoneDark, Enum.Material.Cobblestone)
	ArchKit.Part(model, "CurtainCornice", Vector3.new(122, 2.6, 100), cf * CFrame.new(0, curtainH + 1.3, 0), P.StoneSlate, Enum.Material.Slate)

	-- Taludes defensivos (glacis) nas laterais e fundos
	for _, sx in ipairs({ -1, 1 }) do
		ArchKit.Wedge(model, "GlacisSide", Vector3.new(86, 18, 10),
			cf * CFrame.new(sx * 64, 9, 0) * CFrame.Angles(0, sx > 0 and -math.pi * 0.5 or math.pi * 0.5, 0), P.StoneDark, Enum.Material.Slate)
	end
	ArchKit.Wedge(model, "GlacisNorth", Vector3.new(110, 20, 12),
		cf * CFrame.new(0, 10, -54) * CFrame.Angles(0, math.pi, 0), P.StoneDark, Enum.Material.Slate)

	-- Ameias perimetrais na cortina
	for xOff = -48, 48, 16 do
		for _, sz in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "CurtainMerlon", Vector3.new(6, 4.5, 3),
				cf * CFrame.new(xOff, curtainH + 4.8, sz * 48.5), P.StoneSlate, Enum.Material.Slate)
		end
	end

	-- 2. Corpo principal do Donjon / Salão da Crista (elevado acima da cortina)
	local keepW = 74
	local keepD = 62
	local keepH = 56
	local keepBaseY = curtainH
	ArchKit.Part(model, "MainDonjon", Vector3.new(keepW, keepH, keepD), cf * CFrame.new(0, keepBaseY + keepH * 0.5, -4), P.StoneSlate, Enum.Material.Slate)
	ArchKit.Part(model, "DonjonCrown", Vector3.new(keepW + 4.5, 3.0, keepD + 4.5), cf * CFrame.new(0, keepBaseY + keepH, -4), P.StoneDark, Enum.Material.Slate)

	-- Telhado íngreme de duas águas em ardósia escura
	ArchKit.BuildGableRoof(model, cf * CFrame.new(0, keepBaseY + keepH + 1.5, -4), keepW, keepD, 24, P.RoofCharcoal, Enum.Material.Slate)

	-- Contrafortes pesados escalonados nas faces leste e oeste do Donjon
	for iz = -2, 2 do
		local bz = -4 + iz * 13
		for _, sx in ipairs({ -1, 1 }) do
			ArchKit.Wedge(model, "CitadelButtress", Vector3.new(4.2, keepH * 0.85, 11),
				cf * CFrame.new(sx * (keepW * 0.5 + 5.5), keepBaseY + keepH * 0.425, bz) * CFrame.Angles(0, sx > 0 and -math.pi * 0.5 or math.pi * 0.5, 0),
				P.StoneDark, Enum.Material.Slate)
		end
	end

	-- Janelas lancetas frias (vidro espírito discreto) nas faces do Donjon
	for ix = -2, 2 do
		local wx = ix * 13
		for _, sz in ipairs({ -1, 1 }) do
			local wz = -4 + sz * (keepD * 0.5 + 0.3)
			ArchKit.Part(model, "Trim", Vector3.new(4.2, 18, 1.0), cf * CFrame.new(wx, keepBaseY + keepH * 0.56, wz), P.StoneDark, Enum.Material.Slate)
			ArchKit.Part(model, "WindowGlass", Vector3.new(2.6, 15, 1.2), cf * CFrame.new(wx, keepBaseY + keepH * 0.56, wz), P.WindowSpirit, Enum.Material.Glass, 0.22)
		end
	end

	-- 3. Quatro torres monumentais de esquina com ameias e pináculos de ardósia
	local cornerH = 92
	local cornerW = 24
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local tcf = cf * CFrame.new(sx * 54, 0, sz * 44)
			ArchKit.Part(model, "CornerTower", Vector3.new(cornerW, cornerH, cornerW), tcf * CFrame.new(0, cornerH * 0.5, 0), P.StoneSlate:Lerp(P.StoneDark, 0.2), Enum.Material.Cobblestone)
			ArchKit.Part(model, "CornerMachicolation", Vector3.new(cornerW + 4.4, 3.6, cornerW + 4.4), tcf * CFrame.new(0, cornerH + 1.8, 0), P.StoneDark, Enum.Material.Slate)

			-- Pináculo piramidal íngreme de 4 águas
			local spH = 34
			for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
				ArchKit.Wedge(model, "CornerSpire", Vector3.new(cornerW * 0.92, spH, cornerW * 0.46),
					tcf * CFrame.Angles(0, ang, 0) * CFrame.new(0, cornerH + 3.6 + spH * 0.5, cornerW * 0.23), P.RoofSlate, Enum.Material.Slate)
			end
			ArchKit.Part(model, "CornerFinial", Vector3.new(1.2, 12, 1.2), tcf * CFrame.new(0, cornerH + 3.6 + spH + 5, 0), P.IronDark, Enum.Material.Metal)

			-- Braseiro no parapeito da esquina
			addMountainBrazier(model, (tcf * CFrame.new(-sx * 8, curtainH + 2.6, -sz * 6)).Position, true)
		end
	end

	-- 4. Torre-Sentinela Central da Crista (silhueta dominante até Y ~ +875)
	local spireBaseY = keepBaseY + keepH + 14
	local centralW = 28
	local centralH = 74
	local centralCF = cf * CFrame.new(0, spireBaseY, -4)
	ArchKit.Part(model, "CentralSentinelShaft", Vector3.new(centralW, centralH, centralW), centralCF * CFrame.new(0, centralH * 0.5, 0), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "CentralGallery", Vector3.new(centralW + 6, 3.8, centralW + 6), centralCF * CFrame.new(0, centralH + 1.9, 0), P.StoneMid, Enum.Material.Slate)

	-- Janelas-farol no topo da Torre-Sentinela
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		local fcf = centralCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, centralH * 0.72, centralW * 0.5 + 0.3)
		ArchKit.Part(model, "Trim", Vector3.new(8, 22, 1.0), fcf, P.IronDark, Enum.Material.Metal)
		ArchKit.Part(model, "WindowGlass", Vector3.new(5.2, 18, 1.2), fcf, P.WindowSpirit, Enum.Material.Glass, 0.18)
	end

	local mainSpireH = 44
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "CentralSpireFace", Vector3.new(centralW * 0.94, mainSpireH, centralW * 0.47),
			centralCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, centralH + 3.8 + mainSpireH * 0.5, centralW * 0.235), P.RoofTealOld, Enum.Material.Slate)
	end
	ArchKit.Part(model, "CrestNeedle", Vector3.new(2.0, 26, 2.0), centralCF * CFrame.new(0, centralH + 3.8 + mainSpireH + 11, 0), P.BronzeAged, Enum.Material.Metal)

	-- 5. Barbacã e Portal Blindado Sul (+Z) voltado para a Praça de Armas
	local gateZ = 48
	ArchKit.Part(model, "BarbicanFrame", Vector3.new(28, 26, 12), cf * CFrame.new(0, 13, gateZ + 4), P.StoneDark, Enum.Material.Cobblestone)
	ArchKit.Part(model, "BarbicanArch", Vector3.new(20, 7, 13), cf * CFrame.new(0, 22.5, gateZ + 4), P.StoneSlate, Enum.Material.Slate)
	ArchKit.Part(model, "IronGate", Vector3.new(15, 18, 2.2), cf * CFrame.new(0, 9, gateZ + 7.5), P.WoodDark, Enum.Material.WoodPlanks)
	-- Grades de ferro do rastrilho (portcullis)
	for gx = -6, 6, 3 do
		ArchKit.Part(model, "PortcullisBar", Vector3.new(0.7, 19, 0.7), cf * CFrame.new(gx, 9.5, gateZ + 9.2), P.IronDark, Enum.Material.Metal)
	end
	for _, sx in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "BarbicanTurret", Vector3.new(11, 38, 11), cf * CFrame.new(sx * 16, 19, gateZ + 6), P.StoneSlate, Enum.Material.Slate)
		addMountainBrazier(model, (cf * CFrame.new(sx * 16, 38, gateZ + 6)).Position, false)
	end
	-- Escadaria de entrada da barbacã
	for step = 1, 6 do
		ArchKit.Part(model, "CitadelEntryStep_" .. step, Vector3.new(24 + step * 2.4, 1.4, 2.8),
			cf * CFrame.new(0, 0.7 - (step - 1) * 0.7, gateZ + 11 + step * 2.4), P.StoneMid, Enum.Material.Cobblestone)
	end

	model.PrimaryPart = model:FindFirstChild("MainDonjon") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model, analysis
end

-- Bastião de Encosta / Forte de Cabeça-de-Ponte (fundação profunda + glacis + ameias + guarita)
local function buildSlopeBastion(parent: Instance, spec: BastionSpec): (Model?, TopoValidator.PlacementAnalysis)
	local validPos, analysis = TopoValidator.FindValidPlacement(spec.name, Vector3.new(spec.x, 0, spec.z), spec.yaw, spec.size, spec.size, MOUNTAIN_OPTS, 80)
	if not validPos or not analysis.approved then
		return nil, analysis
	end

	TopoValidator.RegisterFootprint(spec.name, validPos.X, validPos.Z, spec.size, spec.size)
	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, spec.yaw, spec.size + 6, spec.size + 6, floorY, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = spec.name

	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, spec.yaw, spec.size + 4, spec.size + 4, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, spec.yaw, 0)
	local bodyW = spec.size - 6
	local h = spec.height

	-- Corpo maciço do bastião
	ArchKit.Part(model, "BastionBody", Vector3.new(bodyW, h, bodyW), cf * CFrame.new(0, h * 0.5, 0), P.StoneSlate, Enum.Material.Cobblestone)
	ArchKit.Part(model, "BastionCollar", Vector3.new(bodyW + 3.6, 2.4, bodyW + 3.6), cf * CFrame.new(0, h + 1.2, 0), P.StoneDark, Enum.Material.Slate)

	-- Contrafortes/glacis nas 4 faces
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "BastionButtress", Vector3.new(bodyW * 0.34, h * 0.65, 7),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, h * 0.325, bodyW * 0.5 + 3.5), P.StoneDark, Enum.Material.Slate)
		-- Seteira (fenda de vigia iluminada)
		local slitCF = cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, h * 0.68, bodyW * 0.5 + 0.25)
		ArchKit.Part(model, "Trim", Vector3.new(3.2, 9.5, 0.7), slitCF, P.IronDark, Enum.Material.Metal)
		ArchKit.Part(model, "WindowGlass", Vector3.new(1.6, 7.6, 0.85), slitCF, if spec.isSpiritBeacon then P.WindowSpirit else P.WindowAmber, Enum.Material.Glass, 0.22)
	end

	-- Ameias e 4 guaritas de canto no terraço superior
	local topY = h + 2.4
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local cornerCF = cf * CFrame.new(sx * (bodyW * 0.5 - 1.5), topY, sz * (bodyW * 0.5 - 1.5))
			ArchKit.Part(model, "BastionTurret", Vector3.new(9, 14, 9), cornerCF * CFrame.new(0, 7, 0), P.StoneDark, Enum.Material.Slate)
			ArchKit.Part(model, "TurretCap", Vector3.new(10.6, 2.2, 10.6), cornerCF * CFrame.new(0, 14.5, 0), P.RoofCharcoal, Enum.Material.Slate)
		end
	end

	-- Pavilhão central coberto de ardósia + braseiro de sinalização
	local keepCapW = bodyW * 0.54
	ArchKit.Part(model, "BastionKeep", Vector3.new(keepCapW, 18, keepCapW), cf * CFrame.new(0, topY + 9, 0), P.StoneMid, Enum.Material.Slate)
	ArchKit.BuildGableRoof(model, cf * CFrame.new(0, topY + 18, 0), keepCapW, keepCapW, 11, P.RoofSlate, Enum.Material.Slate)
	addMountainBrazier(model, (cf * CFrame.new(0, topY, bodyW * 0.36)).Position, spec.isSpiritBeacon)

	-- Portal fortificado (+Z)
	ArchKit.Part(model, "DoorFrame", Vector3.new(8.5, 11, 2.0), cf * CFrame.new(0, 5.5, bodyW * 0.5 + 0.6), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "DoorIron", Vector3.new(6.0, 9.2, 1.2), cf * CFrame.new(0, 4.6, bodyW * 0.5 + 0.9), P.IronDark, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("BastionBody") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model, analysis
end

-- Muro de contenção escalonado com ameias entre terraços (deixando aberturas limpas para escadarias)
local function buildTerraceRetainingRampart(parent: Instance, name: string, segments: { { x1: number, z1: number, x2: number, z2: number } }, wallHeight: number): Model
	local model = Instance.new("Model")
	model.Name = name

	for _, seg in ipairs(segments) do
		local vec = Vector3.new(seg.x2 - seg.x1, 0, seg.z2 - seg.z1)
		local totalLen = vec.Magnitude
		local segCount = math.max(1, math.ceil(totalLen / 24))
		local yaw = math.atan2(vec.X, vec.Z)

		for s = 0, segCount - 1 do
			local t0 = s / segCount
			local t1 = (s + 1) / segCount
			local ax = seg.x1 + (seg.x2 - seg.x1) * t0
			local az = seg.z1 + (seg.z2 - seg.z1) * t0
			local bx = seg.x1 + (seg.x2 - seg.x1) * t1
			local bz = seg.z1 + (seg.z2 - seg.z1) * t1
			local midX = (ax + bx) * 0.5
			local midZ = (az + bz) * 0.5
			local len = totalLen / segCount

			local yA = TerrainMath.SamplePoint(ax, az)
			local yB = TerrainMath.SamplePoint(bx, bz)
			local yNorth = TerrainMath.SamplePoint(midX, midZ - 16)
			local ySouth = TerrainMath.SamplePoint(midX, midZ + 16)
			local baseMin = math.min(yA, yB, ySouth) - 10
			local topY = math.max(yA, yB, yNorth) + wallHeight
			local h = math.max(12, topY - baseMin)

			local segCF = CFrame.new(midX, baseMin + h * 0.5, midZ) * CFrame.Angles(0, yaw, 0)
			ArchKit.Part(model, "RetainingWall", Vector3.new(7.5, h, len + 1.4), segCF, P.StoneDark, Enum.Material.Cobblestone)
			ArchKit.Part(model, "RampartCoping", Vector3.new(9.0, 1.6, len + 1.4),
				CFrame.new(midX, topY + 0.8, midZ) * CFrame.Angles(0, yaw, 0), P.StoneSlate, Enum.Material.Slate)

			-- Ameia e contraforte frontal voltado para o terraço inferior
			ArchKit.Part(model, "Merlon", Vector3.new(2.0, 3.4, 5.4),
				CFrame.new(midX, topY + 2.8, midZ) * CFrame.Angles(0, yaw, 0) * CFrame.new(-3.2, 0, 0), P.StoneSlate, Enum.Material.Slate)
			if s % 2 == 0 then
				ArchKit.Wedge(model, "TerraceButtress", Vector3.new(3.2, h * 0.72, 6.0),
					CFrame.new(midX, baseMin + h * 0.36, midZ + 5.8) * CFrame.Angles(0, 0, 0), P.StoneDark, Enum.Material.Slate)
			end
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Cabeceiras monumentais com pilones de pedra e braseiros nas pontas de cada ponte de desfiladeiro
local function decorateBridgeHead(parent: Instance, posXZ: Vector3, yawRad: number, width: number)
	local y = TerrainMath.SamplePoint(posXZ.X, posXZ.Z)
	local cf = CFrame.new(posXZ.X, y, posXZ.Z) * CFrame.Angles(0, yawRad, 0)
	local halfW = width * 0.5 + 3.5

	for _, side in ipairs({ -1, 1 }) do
		local pCF = cf * CFrame.new(side * halfW, 0, 0)
		ArchKit.Part(parent, "BridgePylonBase", Vector3.new(7.5, 22, 7.5), pCF * CFrame.new(0, 4, 0), P.StoneDark, Enum.Material.Cobblestone)
		ArchKit.Part(parent, "BridgePylonCap", Vector3.new(8.8, 2.0, 8.8), pCF * CFrame.new(0, 15.5, 0), P.StoneSlate, Enum.Material.Slate)
		addMountainBrazier(parent, (pCF * CFrame.new(0, 16.5, 0)).Position, true)
	end
end

-- Praça de Vigia montanhosa (envolve ArchKit.BuildMonumentalPlaza + registra footprint + braseiros/parapeitos)
local function buildWatchPlaza(parent: Instance, spec: PlazaSpec): Model
	local centerXZ = Vector3.new(spec.x, 0, spec.z)
	TopoValidator.RegisterFootprint(spec.name, spec.x, spec.z, spec.radius * 2, spec.radius * 2)

	local plazaModel = ArchKit.BuildMonumentalPlaza(parent, spec.name, centerXZ, spec.radius, spec.hasStatue, spec.spiritWater)
	local y = TerrainMath.SamplePoint(spec.x, spec.z)

	-- Pilastras de vigia com braseiros de ferro nos pontos cardeais da praça
	for _, ang in ipairs({ math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75 }) do
		local bx = spec.x + math.cos(ang) * (spec.radius * 0.90)
		local bz = spec.z + math.sin(ang) * (spec.radius * 0.90)
		addMountainBrazier(plazaModel, Vector3.new(bx, y + 0.5, bz), spec.spiritWater)
	end

	return plazaModel
end

-- Listas determinísticas dos 60 lotes montanhosos distribuídos sobre as prateleiras naturais dos 3 terraços
local function getTerraceBuildingSpecs(): { { folderKey: string, specs: { BuildingSpec } } }
	-- Terraço Inferior dos Portões (19 edifícios — Prateleiras Z ~ -6340 e Z ~ -6545)
	local inferior: { BuildingSpec } = {
		{ name = "CasaPortao_Oeste01",    x = -3110, z = -6360, yaw = 0.06,  width = 30, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "Quartel_PortaoSul02",   x = -3050, z = -6300, yaw = -0.05, width = 28, depth = 22, stories = 2, styleKey = "Garrison" },
		{ name = "Estalagem_Subida03",    x = -2960, z = -6400, yaw = 0.04,  width = 28, depth = 22, stories = 3, styleKey = "AlpineHome" },
		{ name = "Alojamento_Guarda04",   x = -2730, z = -6385, yaw = -0.06, width = 30, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "CasaPedra_Inferior05",  x = -2650, z = -6315, yaw = 0.05,  width = 28, depth = 24, stories = 2, styleKey = "AlpineHome" },
		{ name = "Armazem_Caravanas06",   x = -2570, z = -6385, yaw = 0.0,   width = 32, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "Taverna_Montanha07",    x = -2490, z = -6315, yaw = -0.08, width = 28, depth = 24, stories = 3, styleKey = "AlpineHome" },
		{ name = "Oficina_Ferreiro08",    x = -2410, z = -6385, yaw = 0.04,  width = 30, depth = 22, stories = 2, styleKey = "Workshop" },
		{ name = "CasaPonte_Leste09",     x = -2330, z = -6320, yaw = -0.04, width = 28, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "Posto_PedagioPonte10",  x = -2140, z = -6395, yaw = -0.10, width = 26, depth = 22, stories = 2, styleKey = "Garrison" },
		-- Prateleira B do Terraço Inferior (Z ~ -6545, corredor central aberto em X ~ -2810)
		{ name = "Quartel_EncostaSW11",   x = -3040, z = -6548, yaw = 0.05,  width = 30, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "CasaArdosia_Inf12",     x = -2960, z = -6542, yaw = -0.04, width = 28, depth = 22, stories = 2, styleKey = "AlpineHome" },
		{ name = "Guarita_Escadaria13",   x = -2888, z = -6548, yaw = 0.0,   width = 28, depth = 22, stories = 3, styleKey = "Garrison" },
		{ name = "Deposito_Minerio14",    x = -2730, z = -6545, yaw = 0.04,  width = 28, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "CasaPedra_Inf15",       x = -2645, z = -6542, yaw = -0.06, width = 30, depth = 24, stories = 2, styleKey = "AlpineHome" },
		{ name = "Forja_Baixa16",         x = -2560, z = -6548, yaw = 0.03,  width = 28, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "Estabulo_Pedra17",      x = -2475, z = -6544, yaw = -0.05, width = 30, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "CasaVigia_Inf18",       x = -2390, z = -6548, yaw = 0.06,  width = 28, depth = 22, stories = 2, styleKey = "AlpineHome" },
		{ name = "Quartel_EncostaSE19",   x = -2315, z = -6542, yaw = -0.04, width = 28, depth = 24, stories = 3, styleKey = "Garrison" },
	}

	-- Terraço Médio Residencial e Oficinas (25 edifícios — Prateleiras Z ~ -6710 e Z ~ -6875)
	local medio: { BuildingSpec } = {
		{ name = "Residencia_Serra01",    x = -3165, z = -6712, yaw = 0.06,  width = 30, depth = 24, stories = 2, styleKey = "AlpineHome" },
		{ name = "CasaPedra_Oeste02",     x = -3085, z = -6708, yaw = -0.04, width = 28, depth = 24, stories = 3, styleKey = "AlpineHome" },
		{ name = "Fundicao_Oeste03",      x = -3005, z = -6714, yaw = 0.02,  width = 32, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "Oficina_Pedreiros04",   x = -2925, z = -6708, yaw = -0.06, width = 28, depth = 22, stories = 2, styleKey = "Workshop" },
		{ name = "CasaForja_Central05",   x = -2848, z = -6712, yaw = 0.05,  width = 30, depth = 24, stories = 3, styleKey = "Workshop" },
		{ name = "Guilda_Ferreiros06",    x = -2620, z = -6712, yaw = -0.04, width = 30, depth = 24, stories = 3, styleKey = "Workshop" },
		{ name = "Forja_Grande07",        x = -2538, z = -6708, yaw = 0.03,  width = 32, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "CasaArdosia_Med08",     x = -2458, z = -6714, yaw = -0.05, width = 28, depth = 24, stories = 3, styleKey = "AlpineHome" },
		{ name = "Oficina_Armas09",       x = -2378, z = -6708, yaw = 0.06,  width = 30, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "CasaMirante_Med10",     x = -2300, z = -6712, yaw = -0.06, width = 28, depth = 22, stories = 2, styleKey = "AlpineHome" },
		{ name = "Sobrado_Encosta11",     x = -3120, z = -6665, yaw = 0.08,  width = 26, depth = 20, stories = 2, styleKey = "AlpineHome" },
		{ name = "Oficina_Cunhagem12",    x = -2500, z = -6665, yaw = -0.04, width = 26, depth = 20, stories = 2, styleKey = "Workshop" },
		{ name = "CasaGuarda_Leste13",    x = -2340, z = -6665, yaw = 0.05,  width = 26, depth = 20, stories = 2, styleKey = "Garrison" },
		-- Prateleira D do Terraço Médio (Z ~ -6875, corredor central aberto em X ~ -2795)
		{ name = "Solar_EncostaOeste14",  x = -3190, z = -6876, yaw = 0.05,  width = 30, depth = 24, stories = 3, styleKey = "AlpineHome" },
		{ name = "CasaArtesao_15",        x = -3110, z = -6872, yaw = -0.05, width = 28, depth = 24, stories = 2, styleKey = "AlpineHome" },
		{ name = "Oficina_Escudos16",     x = -3030, z = -6878, yaw = 0.04,  width = 30, depth = 24, stories = 2, styleKey = "Workshop" },
		{ name = "Salao_GuildaSerra17",   x = -2950, z = -6872, yaw = 0.0,   width = 32, depth = 24, stories = 3, styleKey = "AlpineHome" },
		{ name = "CasaPedra_Escada18",    x = -2872, z = -6876, yaw = -0.04, width = 28, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "CasaPedra_Escada19",    x = -2718, z = -6876, yaw = 0.04,  width = 30, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "Oficina_Alquimia20",    x = -2636, z = -6872, yaw = -0.05, width = 30, depth = 24, stories = 3, styleKey = "Workshop" },
		{ name = "Residencia_Mestre21",   x = -2554, z = -6878, yaw = 0.05,  width = 30, depth = 24, stories = 3, styleKey = "AlpineHome" },
		{ name = "CasaArdosia_Leste22",   x = -2472, z = -6872, yaw = -0.06, width = 28, depth = 24, stories = 2, styleKey = "AlpineHome" },
		{ name = "Quartel_Mirante23",     x = -2392, z = -6876, yaw = 0.04,  width = 28, depth = 24, stories = 2, styleKey = "Garrison" },
		{ name = "Sobrado_RochaOeste24",  x = -3150, z = -6825, yaw = -0.08, width = 26, depth = 20, stories = 2, styleKey = "AlpineHome" },
		{ name = "Sobrado_ForjaAlta25",   x = -2675, z = -6825, yaw = 0.06,  width = 26, depth = 20, stories = 2, styleKey = "Workshop" },
	}

	-- Cidadela Superior / Fortaleza da Crista (16 edifícios — Prateleiras Z ~ -7040, -7200 e -7355)
	local superior: { BuildingSpec } = {
		{ name = "Arsenal_Cidadela01",    x = -3120, z = -7042, yaw = 0.04,  width = 28, depth = 24, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Quartel_Capitaes02",    x = -3040, z = -7038, yaw = -0.03, width = 30, depth = 24, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Arquivo_Pedra03",       x = -2960, z = -7042, yaw = 0.0,   width = 28, depth = 24, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Salao_Estrategia04",    x = -2720, z = -7042, yaw = 0.0,   width = 30, depth = 24, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Casa_Sentinelas05",     x = -2640, z = -7038, yaw = 0.04,  width = 28, depth = 24, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Mosteiro_Crista06",     x = -2560, z = -7042, yaw = -0.04, width = 32, depth = 24, stories = 3, styleKey = "CitadelKeep" },
		{ name = "CasaNobre_Ardosia07",   x = -2480, z = -7038, yaw = 0.05,  width = 28, depth = 24, stories = 2, styleKey = "CitadelKeep" },
		{ name = "Guarita_PonteGuarda08", x = -2400, z = -7042, yaw = -0.05, width = 28, depth = 22, stories = 2, styleKey = "Garrison" },
		-- Flancos da Cidadela Principal (Z ~ -7200)
		{ name = "Torreao_Oeste09",       x = -3060, z = -7200, yaw = 0.03,  width = 32, depth = 26, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Arsenal_Nobre10",       x = -2978, z = -7200, yaw = 0.0,   width = 30, depth = 26, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Salao_GuardaReal11",    x = -2692, z = -7200, yaw = 0.0,   width = 32, depth = 26, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Torreao_Leste12",       x = -2610, z = -7200, yaw = -0.03, width = 30, depth = 26, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Guarita_PonteNorte13",  x = -2520, z = -7200, yaw = 0.04,  width = 28, depth = 24, stories = 2, styleKey = "Garrison" },
		-- Prateleira Alta da Crista Norte (Z ~ -7355)
		{ name = "Posto_CristaNW14",      x = -3060, z = -7355, yaw = 0.05,  width = 28, depth = 22, stories = 2, styleKey = "CitadelKeep" },
		{ name = "Observatorio_Norte15",  x = -2960, z = -7355, yaw = 0.0,   width = 28, depth = 22, stories = 3, styleKey = "CitadelKeep" },
		{ name = "Posto_CristaNE16",      x = -2700, z = -7355, yaw = -0.05, width = 28, depth = 22, stories = 2, styleKey = "CitadelKeep" },
	}

	return {
		{ folderKey = "TerracoInferior", specs = inferior },
		{ folderKey = "TerracoMedio", specs = medio },
		{ folderKey = "CidadelaSuperior", specs = superior },
	}
end

function City2_Montanhas.Build(): BuildSummary
	local hierarchy = WorkspaceOrganizer.EnsureHierarchy()

	-- Recria pasta limpa da Cidade 2 se já existir
	local existingCity = hierarchy.Cities:FindFirstChild("Cidade2_Montanhas")
	if existingCity then
		existingCity:Destroy()
	end

	local cityFolder = ensureFolder(hierarchy.Cities, "Cidade2_Montanhas")
	local fMuralhas = ensureFolder(cityFolder, "Muralhas")
	local fFortalezas = ensureFolder(cityFolder, "Fortalezas")
	local fTerracoInferior = ensureFolder(cityFolder, "TerracoInferior")
	local fTerracoMedio = ensureFolder(cityFolder, "TerracoMedio")
	local fCidadelaSuperior = ensureFolder(cityFolder, "CidadelaSuperior")
	local fPontes = ensureFolder(cityFolder, "PontesDesfiladeiro")
	local fEscadarias = ensureFolder(cityFolder, "Escadarias")

	local folderByKey: { [string]: Folder } = {
		TerracoInferior = fTerracoInferior,
		TerracoMedio = fTerracoMedio,
		CidadelaSuperior = fCidadelaSuperior,
	}

	local summary: BuildSummary = {
		cityName = "Cidade2_Montanhas",
		walls = 0,
		retainingRamparts = 0,
		citadelMain = 0,
		bastionsAndForts = 0,
		watchtowers = 0,
		bridges = 0,
		staircases = 0,
		watchPlazas = 0,
		buildingsApproved = 0,
		buildingsAttempted = 0,
		buildingsRejected = 0,
		steepSlopeAdaptations = 0,
		moderateSlopeAdaptations = 0,
		flatPlacements = 0,
		totalStructures = 0,
	}

	local function recordAnalysis(a: TopoValidator.PlacementAnalysis)
		if a.class == "Classe3_EncostaIngreme" then
			summary.steepSlopeAdaptations += 1
		elseif a.class == "Classe2_EncostaModerada" then
			summary.moderateSlopeAdaptations += 1
		elseif a.class == "Classe1_Plano" then
			summary.flatPlacements += 1
		end
	end

	-- =========================================================================
	-- 1. CIDADELA PRINCIPAL + 4 BASTIÕES DE ENCOSTA + 2 FORTES DA CRISTA LESTE
	-- =========================================================================
	local citadelModel, citadelAnalysis = buildMainCitadel(fFortalezas, Vector3.new(-2840, 0, -7200))
	if citadelModel then
		summary.citadelMain += 1
		recordAnalysis(citadelAnalysis)
	end
	task.wait()

	local bastions: { BastionSpec } = {
		-- 4 Bastiões de Encosta principais nos quatro quadrantes da cidade
		{ name = "Bastiao_Encosta_Noroeste",  x = -3180, z = -7200, size = 48, height = 42, yaw = 0.20,  isSpiritBeacon = true },
		{ name = "Bastiao_Encosta_Nordeste",  x = -2420, z = -7200, size = 48, height = 42, yaw = -0.25, isSpiritBeacon = true },
		{ name = "Bastiao_Encosta_Sudoeste",  x = -3140, z = -6545, size = 48, height = 38, yaw = 0.15,  isSpiritBeacon = false },
		{ name = "Bastiao_Encosta_Sudeste",   x = -2220, z = -6545, size = 48, height = 38, yaw = -0.20, isSpiritBeacon = false },
		-- 2 Fortes de Cabeça-de-Ponte na Crista Leste (margem oposta do desfiladeiro)
		{ name = "Forte_CristaLeste_Norte",   x = -1480, z = -7080, size = 40, height = 36, yaw = -math.pi * 0.5, isSpiritBeacon = true },
		{ name = "Forte_CristaLeste_Sul",     x = -1460, z = -6320, size = 44, height = 38, yaw = -math.pi * 0.5, isSpiritBeacon = false },
	}

	for _, bSpec in ipairs(bastions) do
		local bModel, bAnalysis = buildSlopeBastion(fFortalezas, bSpec)
		if bModel then
			summary.bastionsAndForts += 1
			recordAnalysis(bAnalysis)
		end
		task.wait()
	end

	-- =========================================================================
	-- 2. TORRES DE OBSERVAÇÃO MONUMENTAIS COM CONTRAFORTE (6 TORRES)
	-- =========================================================================
	local towers: { TowerSpec } = {
		{ name = "Torre_Vigia_PicoNW",        x = -3200, z = -7040, baseWidth = 26, height = 118, isLandmark = true },
		{ name = "Torre_Vigia_CristaNorte",   x = -2840, z = -7355, baseWidth = 28, height = 132, isLandmark = true },
		{ name = "Torre_Vigia_DesfiladeiroN", x = -2320, z = -7040, baseWidth = 24, height = 108, isLandmark = true },
		{ name = "Torre_Vigia_DesfiladeiroM", x = -2220, z = -6710, baseWidth = 24, height = 102, isLandmark = true },
		{ name = "Torre_Vigia_PortaoSul",     x = -2980, z = -6340, baseWidth = 24, height = 96,  isLandmark = true },
		{ name = "Torre_Vigia_SerraOeste",    x = -3240, z = -6710, baseWidth = 24, height = 108, isLandmark = true },
	}

	for _, tSpec in ipairs(towers) do
		local tModel, tAnalysis = ArchKit.BuildMonumentalTower(
			fFortalezas,
			tSpec.name,
			Vector3.new(tSpec.x, 0, tSpec.z),
			tSpec.baseWidth,
			tSpec.height,
			P.StoneSlate,
			P.RoofCharcoal,
			tSpec.isLandmark,
			MOUNTAIN_OPTS
		)
		if tModel then
			summary.watchtowers += 1
			recordAnalysis(tAnalysis)
		end
		task.wait()
	end

	-- =========================================================================
	-- 3. GRANDES MURALHAS DE CRISTA E MUROS DE CONTENÇÃO DE TERRAÇO
	-- =========================================================================
	-- Anel 1: Grande Muralha Externa da Crista e Encostas (com portões Sul e acessos às pontes)
	local outerWallPoints: { Vector3 } = {
		Vector3.new(-3275, 0, -7395), -- 1: Crista NW
		Vector3.new(-2840, 0, -7405), -- 2: Crista Norte Central
		Vector3.new(-2340, 0, -7385), -- 3: Borda NE do Desfiladeiro
		Vector3.new(-2320, 0, -7255), -- 4: Entrada Ponte Cidadela (vão 3->4 tem portão)
		Vector3.new(-2300, 0, -7005), -- 5: Entrada Ponte Guarda (vão 4->5 tem portão)
		Vector3.new(-2180, 0, -6640), -- 6: Entrada Ponte Ferreiros (vão 5->6 tem portão)
		Vector3.new(-2085, 0, -6245), -- 7: Entrada Ponte Encostas (vão 6->7 tem portão)
		Vector3.new(-2480, 0, -6225), -- 8: Muralha Sul Leste
		Vector3.new(-2760, 0, -6225), -- 9: Flanco Leste do Portão Sul
		Vector3.new(-2940, 0, -6225), -- 10: Flanco Oeste do Portão Sul (vão 9->10 = Portão Principal Sul)
		Vector3.new(-3225, 0, -6275), -- 11: Encosta SW
		Vector3.new(-3275, 0, -6680), -- 12: Crista Oeste Média
		Vector3.new(-3285, 0, -7060), -- 13: Crista Oeste Alta
	}
	ArchKit.BuildWallRing(fMuralhas, "Muralha_Externa_Crista", outerWallPoints, 26, 10, P.StoneSlate, {
		[3] = true,
		[4] = true,
		[5] = true,
		[6] = true,
		[9] = true,
	})
	summary.walls += 1
	task.wait()

	-- Anel 2: Muralha Interna da Cidadela Superior (separa Cidadela Superior do Terraço Médio)
	local citadelWallPoints: { Vector3 } = {
		Vector3.new(-3225, 0, -7380), -- 1: Canto NW Cidadela
		Vector3.new(-2370, 0, -7370), -- 2: Canto NE Cidadela
		Vector3.new(-2355, 0, -6962), -- 3: Canto SE Cidadela
		Vector3.new(-2730, 0, -6958), -- 4: Flanco Leste do Portão da Cidadela
		Vector3.new(-2890, 0, -6958), -- 5: Flanco Oeste do Portão da Cidadela (vão 4->5 = Portão da Cidadela)
		Vector3.new(-3235, 0, -6962), -- 6: Canto SW Cidadela
	}
	ArchKit.BuildWallRing(fMuralhas, "Muralha_Cidadela_Superior", citadelWallPoints, 22, 8, P.StoneDark, {
		[4] = true,
	})
	summary.walls += 1
	task.wait()

	-- Anel 3: Muralha do Posto Avançado da Crista Leste (ancoragem fortificada na margem leste)
	local eastOutpostWall: { Vector3 } = {
		Vector3.new(-1560, 0, -6405),
		Vector3.new(-1385, 0, -6405),
		Vector3.new(-1385, 0, -6235),
		Vector3.new(-1560, 0, -6235),
	}
	ArchKit.BuildWallRing(fMuralhas, "Muralha_Posto_CristaLeste", eastOutpostWall, 18, 7, P.StoneDark, {
		[4] = true, -- Portão voltado para a Ponte Real das Encostas
	})
	summary.walls += 1
	task.wait()

	-- Muros de contenção escalonados nos degraus entre Terraço Inferior -> Médio -> Superior
	buildTerraceRetainingRampart(fMuralhas, "Muro_Contencao_TerracoInferiorMedio", {
		{ x1 = -3210, z1 = -6628, x2 = -3130, z2 = -6628 },
		{ x1 = -3055, z1 = -6628, x2 = -2845, z2 = -6628 },
		{ x1 = -2750, z1 = -6628, x2 = -2295, z2 = -6628 },
		{ x1 = -2215, z1 = -6628, x2 = -2150, z2 = -6628 },
	}, 9)
	summary.retainingRamparts += 1

	buildTerraceRetainingRampart(fMuralhas, "Muro_Contencao_TerracoMedioInterno", {
		{ x1 = -3210, z1 = -6792, x2 = -3140, z2 = -6792 },
		{ x1 = -3055, z1 = -6792, x2 = -2845, z2 = -6792 },
		{ x1 = -2735, z1 = -6792, x2 = -2335, z2 = -6792 },
	}, 8)
	summary.retainingRamparts += 1
	task.wait()

	-- =========================================================================
	-- 4. PONTES MONUMENTAIS DE PEDRA SOBRE DESFILADEIROS (4 PONTES)
	--    Cotas verificadas nas duas margens (|yA - yB| <= 8 studs, abismo 260..384 studs)
	-- =========================================================================
	local bridges: { BridgeSpec } = {
		{
			name = "Ponte_Desfiladeiro_Cidadela",
			startPos = Vector3.new(-2320, 0, -7320),
			endPos = Vector3.new(-1880, 0, -7320),
			width = 24,
			stoneColor = P.StoneSlate,
		},
		{
			name = "Ponte_Desfiladeiro_Guarda",
			startPos = Vector3.new(-2300, 0, -7080),
			endPos = Vector3.new(-1740, 0, -7080),
			width = 22,
			stoneColor = P.StoneMid,
		},
		{
			name = "Ponte_Desfiladeiro_Ferreiros",
			startPos = Vector3.new(-2180, 0, -6720),
			endPos = Vector3.new(-1620, 0, -6720),
			width = 22,
			stoneColor = P.StoneSlate,
		},
		{
			name = "Ponte_Desfiladeiro_Encostas",
			startPos = Vector3.new(-2080, 0, -6320),
			endPos = Vector3.new(-1600, 0, -6320),
			width = 26,
			stoneColor = P.StoneDark,
		},
	}

	for _, br in ipairs(bridges) do
		local brModel = ArchKit.BuildMonumentalBridge(fPontes, br.name, br.startPos, br.endPos, br.width, br.stoneColor)
		local yaw = math.atan2(br.endPos.X - br.startPos.X, br.endPos.Z - br.startPos.Z)
		decorateBridgeHead(brModel, br.startPos, yaw, br.width)
		decorateBridgeHead(brModel, br.endPos, yaw, br.width)
		summary.bridges += 1
		task.wait()
	end

	-- =========================================================================
	-- 5. PRAÇAS DE VIGIA NOS 3 TERRAÇOS (5 PRAÇAS)
	-- =========================================================================
	local plazas: { PlazaSpec } = {
		{ name = "Praca_Vigia_PortaoSul",         folderKey = "TerracoInferior",  x = -2840, z = -6340, radius = 38, hasStatue = true,  spiritWater = false },
		{ name = "Praca_Vigia_PonteSul",          folderKey = "TerracoInferior",  x = -2220, z = -6340, radius = 34, hasStatue = false, spiritWater = true },
		{ name = "Praca_Vigia_LargoForjas",       folderKey = "TerracoMedio",     x = -2740, z = -6710, radius = 42, hasStatue = false, spiritWater = true },
		{ name = "Praca_Vigia_MiranteLeste",      folderKey = "TerracoMedio",     x = -2280, z = -6875, radius = 34, hasStatue = true,  spiritWater = false },
		{ name = "Praca_Armas_Cidadela",          folderKey = "CidadelaSuperior", x = -2840, z = -7040, radius = 42, hasStatue = true,  spiritWater = false },
	}

	for _, pSpec in ipairs(plazas) do
		buildWatchPlaza(folderByKey[pSpec.folderKey], pSpec)
		summary.watchPlazas += 1
		task.wait()
	end

	-- =========================================================================
	-- 6. ESCADARIAS MONUMENTAIS CONECTANDO OS 3 TERRAÇOS E A FORTALEZA (8 ESCADARIAS)
	-- =========================================================================
	local stairs: { StairSpec } = {
		-- Acesso externo pela rota Despertar_Montanhas até o Portão Sul
		{ name = "Escadaria_Acesso_PortaoSul",       bottomPos = Vector3.new(-2855, 0, -6165), topPos = Vector3.new(-2845, 0, -6295), width = 26 },
		-- Eixo Cerimonial Central: Terraço Inferior -> Terraço Médio -> Cidadela -> Fortaleza
		{ name = "Escadaria_Central_Inf_Med",        bottomPos = Vector3.new(-2815, 0, -6390), topPos = Vector3.new(-2785, 0, -6665), width = 28 },
		{ name = "Escadaria_Central_Med_Cidadela",   bottomPos = Vector3.new(-2785, 0, -6760), topPos = Vector3.new(-2815, 0, -6995), width = 28 },
		{ name = "Escadaria_Cidadela_Fortaleza",     bottomPos = Vector3.new(-2840, 0, -7085), topPos = Vector3.new(-2840, 0, -7145), width = 30 },
		-- Eixo da Encosta Oeste (liga Terraço Inferior SW -> Médio Oeste -> Bastião NW)
		{ name = "Escadaria_Oeste_Inf_Med",          bottomPos = Vector3.new(-3090, 0, -6420), topPos = Vector3.new(-3090, 0, -6655), width = 18 },
		{ name = "Escadaria_Oeste_Med_Sup",          bottomPos = Vector3.new(-3095, 0, -6755), topPos = Vector3.new(-3105, 0, -6995), width = 18 },
		-- Eixo do Desfiladeiro Leste (liga Ponte Sul -> Mirante Leste -> Bastião NE / Ponte Norte)
		{ name = "Escadaria_Leste_Inf_Med",          bottomPos = Vector3.new(-2250, 0, -6390), topPos = Vector3.new(-2255, 0, -6665), width = 18 },
		{ name = "Escadaria_Leste_Med_Sup",          bottomPos = Vector3.new(-2295, 0, -6915), topPos = Vector3.new(-2345, 0, -7155), width = 18 },
	}

	for _, st in ipairs(stairs) do
		ArchKit.BuildMonumentalStaircase(fEscadarias, st.name, st.bottomPos, st.topPos, st.width, P.StoneSlate)
		summary.staircases += 1
		task.wait()
	end

	-- =========================================================================
	-- 7. 60 EDIFÍCIOS MONTANHOSOS DETALHADOS INTEGRADOS ÀS ENCOSTAS
	-- =========================================================================
	local terraceGroups = getTerraceBuildingSpecs()
	local builtSinceYield = 0

	for _, group in ipairs(terraceGroups) do
		local targetFolder = folderByKey[group.folderKey]
		for _, spec in ipairs(group.specs) do
			summary.buildingsAttempted += 1
			local style = STYLES[spec.styleKey] or STYLES.AlpineHome

			local bModel, analysis = ArchKit.BuildDetailedBuilding(
				targetFolder,
				spec.name,
				Vector3.new(spec.x, 0, spec.z),
				spec.yaw,
				spec.width,
				spec.depth,
				spec.stories,
				style,
				MOUNTAIN_OPTS
			)

			if bModel then
				summary.buildingsApproved += 1
				recordAnalysis(analysis)

				-- Lanterna de rua montanhosa junto à fachada em edifícios alternados
				if summary.buildingsApproved % 3 == 0 then
					local frontX = spec.x + math.sin(spec.yaw) * (spec.depth * 0.5 + 5)
					local frontZ = spec.z + math.cos(spec.yaw) * (spec.depth * 0.5 + 5)
					local lanternY = TerrainMath.SamplePoint(frontX, frontZ)
					ArchKit.AddLantern(targetFolder, Vector3.new(frontX, lanternY, frontZ), 11, group.folderKey == "CidadelaSuperior")
				end
			else
				summary.buildingsRejected += 1
			end

			builtSinceYield += 1
			if builtSinceYield >= 5 then
				builtSinceYield = 0
				task.wait()
			end
		end
	end

	summary.totalStructures = summary.walls
		+ summary.retainingRamparts
		+ summary.citadelMain
		+ summary.bastionsAndForts
		+ summary.watchtowers
		+ summary.bridges
		+ summary.staircases
		+ summary.watchPlazas
		+ summary.buildingsApproved

	return summary
end

return City2_Montanhas
