--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Villages/Village1_Floresta.luau
	Vilarejo da Floresta — Centro (-6400, -1400), porte 900 x 850 studs, Floresta Densa.
	Assentamento completo dividido pelas duas margens secas do Rio Oeste da Floresta:
	- 36 construções detalhadas de pedra e madeira (enxaimel, WoodDark/WoodWeathered, telhados ardósia/musgo)
	- Clareira central com praça de pedra, poço coberto, bancos e lanternas quentes discretas
	- Casa Comunal / Estalagem da Clareira com alpendre e placa suspensa
	- 3 Oficinas de Lenhador / Serraria / Carpintaria com pátios de toras e cavaletes
	- 2 pontes de pedra musgosa e madeira cruzando o Riacho Oeste
	- Cercas rústicas de madeira, lanternas quentes e árvores preservadas integradas organicamente
	Todas as construções validadas via TopoValidator.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local Village1_Floresta = {}

local P = WorldConfig.Palette
local CFG = WorldConfig.Villages.Vilarejo1_Floresta
local CX = CFG.center.X -- -6400
local CZ = CFG.center.Z -- -1400

export type VillageBuildSummary = {
	villageName: string,
	buildingsPlaced: number,
	buildingsAttempted: number,
	landmarksPlaced: number,
	bridgesPlaced: number,
	fencesAndProps: number,
	preservedTrees: number,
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
	lumberYard: boolean?,
	innPorch: boolean?,
}

-- Paletas arquitetônicas da Floresta Densa (enxaimel + pedra musgosa + madeira escura/envelhecida)
local STYLES: { [string]: ArchKit.HouseStyle } = {
	TimberSlate = {
		wallColor = P.WoodWeathered,
		wallMaterial = Enum.Material.WoodPlanks,
		trimColor = P.StoneMossy,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		chimney = true,
	},
	StoneMoss = {
		wallColor = P.StoneMid,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.WoodDark,
		roofColor = P.StoneMossy,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = true,
		chimney = true,
	},
	LumberDark = {
		wallColor = P.WoodDark,
		wallMaterial = Enum.Material.Wood,
		trimColor = P.StoneDark,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		chimney = true,
	},
	PlasterTimber = {
		wallColor = P.PlasterCold,
		wallMaterial = Enum.Material.Concrete,
		trimColor = P.WoodDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = true,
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

-- Amostra altura do terreno real com raycast e fallback determinístico
local function sampleGroundY(x: number, z: number): (number, boolean)
	local h, waterY = TerrainMath.SamplePoint(x, z)
	local isWater = (waterY ~= nil and waterY > h)
	return h, isWater
end

-- Constrói a Clareira Central com praça de pedra, poço coberto e bancos de madeira/pedra
local function buildCentralClearingAndWell(parent: Instance, centerXZ: Vector3): Model?
	local validPos, analysis = TopoValidator.FindValidPlacement("Clareira_Poco_Central", centerXZ, 0, 68, 68, {
		allowSteepSlope = false,
		preparePlateau = true,
	}, 72)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint("Clareira_Poco_Central", validPos.X, validPos.Z, 68, 68)
	local y = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, 0, 74, 74, y, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = "Clareira_Central_Poco"

	-- Pavimento circular de pedra musgosa em 2 degraus suaves
	ArchKit.Cylinder(model, "ClearingOuter", Vector3.new(4.2, 68, 68),
		CFrame.new(validPos.X, y - 1.9, validPos.Z) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneMossy, Enum.Material.Cobblestone)
	ArchKit.Cylinder(model, "ClearingInner", Vector3.new(1.0, 46, 46),
		CFrame.new(validPos.X, y + 0.5, validPos.Z) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneMid, Enum.Material.Slate)

	-- Poço de pedra central coberto com telhado de madeira e sarilho
	local wellCF = CFrame.new(validPos.X, y + 0.9, validPos.Z)
	ArchKit.Cylinder(model, "WellBase", Vector3.new(4.4, 11.5, 11.5),
		wellCF * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneDark, Enum.Material.Cobblestone)
	ArchKit.Cylinder(model, "WellRim", Vector3.new(1.0, 12.8, 12.8),
		wellCF * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Slate)
	local wellWater = ArchKit.Cylinder(model, "WellWater", Vector3.new(0.6, 8.6, 8.6),
		wellCF * CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.SpiritWater, Enum.Material.Glass)
	wellWater.Transparency = 0.25
	wellWater.CanCollide = false

	-- Postes de madeira e viga de sarilho
	for _, sx in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "WellPost", Vector3.new(1.2, 10.5, 1.2),
			wellCF * CFrame.new(sx * 5.2, 8.2, 0), P.WoodDark, Enum.Material.Wood)
	end
	ArchKit.Cylinder(model, "WinchAxle", Vector3.new(10.6, 1.0, 1.0),
		wellCF * CFrame.new(0, 9.2, 0), P.WoodWeathered, Enum.Material.Wood)
	ArchKit.Part(model, "WellRope", Vector3.new(0.25, 4.2, 0.25),
		wellCF * CFrame.new(0, 7.0, 0), P.WoodWeathered, Enum.Material.Fabric)
	ArchKit.Cylinder(model, "WellBucket", Vector3.new(1.8, 2.1, 2.1),
		wellCF * CFrame.new(0, 5.1, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.WoodDark, Enum.Material.WoodPlanks)

	-- Cobertura de duas águas do poço
	ArchKit.BuildGableRoof(model, wellCF * CFrame.new(0, 13.0, 0), 11.8, 9.6, 4.6, P.StoneMossy, Enum.Material.Slate)

	-- Bancos de pedra/madeira e lanternas quentes ao redor da clareira
	for i = 0, 5 do
		local ang = (i / 6) * math.pi * 2
		local bx = validPos.X + math.cos(ang) * 20
		local bz = validPos.Z + math.sin(ang) * 20
		local bCF = CFrame.new(bx, y + 1.0, bz) * CFrame.Angles(0, -ang + math.pi * 0.5, 0)
		ArchKit.Part(model, "BenchSeat", Vector3.new(7.4, 0.8, 2.2), bCF * CFrame.new(0, 1.2, 0), P.WoodWeathered, Enum.Material.WoodPlanks)
		for _, legX in ipairs({ -2.8, 2.8 }) do
			ArchKit.Part(model, "BenchLeg", Vector3.new(1.0, 1.6, 1.8), bCF * CFrame.new(legX, 0.4, 0), P.StoneDark, Enum.Material.Slate)
		end

		local lx = validPos.X + math.cos(ang + math.pi / 6) * 29
		local lz = validPos.Z + math.sin(ang + math.pi / 6) * 29
		ArchKit.AddLantern(model, Vector3.new(lx, y + 0.4, lz), 10, false)
	end

	model.PrimaryPart = model:FindFirstChild("ClearingOuter") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Adiciona alpendre rústico e placa suspensa na Casa Comunal / Estalagem
local function addInnPorchAndSign(parent: Instance, centerPos: Vector3, yawRad: number, floorY: number, depth: number)
	local model = Instance.new("Model")
	model.Name = "Alpendre_Estalagem"
	local cf = CFrame.new(centerPos.X, floorY, centerPos.Z) * CFrame.Angles(0, yawRad, 0)
	local frontZ = depth * 0.5 + 4.5

	ArchKit.Part(model, "PorchDeck", Vector3.new(26, 1.2, 8.5), cf * CFrame.new(0, 0.4, frontZ), P.WoodWeathered, Enum.Material.WoodPlanks)
	ArchKit.Part(model, "PorchRoof", Vector3.new(28, 1.1, 9.6), cf * CFrame.new(0, 10.6, frontZ), P.RoofSlate, Enum.Material.Slate)
	for _, px in ipairs({ -12, -5.5, 5.5, 12 }) do
		ArchKit.Part(model, "PorchPost", Vector3.new(1.1, 10.0, 1.1), cf * CFrame.new(px, 5.4, frontZ + 3.4), P.WoodDark, Enum.Material.Wood)
	end
	-- Placa suspensa da estalagem + lanternas quentes na entrada
	ArchKit.Part(model, "SignPost", Vector3.new(0.9, 11.5, 0.9), cf * CFrame.new(15.5, 5.8, frontZ + 4.0), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "SignArm", Vector3.new(5.5, 0.6, 0.6), cf * CFrame.new(13.0, 10.6, frontZ + 4.0), P.IronDark, Enum.Material.Metal)
	ArchKit.Part(model, "SignBoard", Vector3.new(4.4, 2.8, 0.5), cf * CFrame.new(12.6, 8.6, frontZ + 4.0), P.WoodWeathered, Enum.Material.WoodPlanks)

	ArchKit.AddLantern(model, (cf * CFrame.new(-13.5, 0.8, frontZ + 4.5)).Position, 9.5, false)
	ArchKit.AddLantern(model, (cf * CFrame.new(13.5, 0.8, frontZ + 4.5)).Position, 9.5, false)

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
end

-- Constrói pátio de lenhador (pilhas de toras, cavalete de serra e telheiro de secagem)
local function buildLumberYard(parent: Instance, name: string, centerPos: Vector3, yawRad: number): Model
	local model = Instance.new("Model")
	model.Name = name
	local gy, _ = sampleGroundY(centerPos.X, centerPos.Z)
	local cf = CFrame.new(centerPos.X, gy, centerPos.Z) * CFrame.Angles(0, yawRad, 0)

	-- Base de madeira/cascalho compactado
	ArchKit.Part(model, "YardPad", Vector3.new(18, 1.2, 12), cf * CFrame.new(0, 0.2, 0), P.StoneDark, Enum.Material.Ground)

	-- Pilha escalonada de toras (3 camadas)
	for row = 0, 2 do
		local count = 4 - row
		for i = 0, count - 1 do
			local lx = -4.2 + (i - (count - 1) * 0.5) * 2.0
			local ly = 1.6 + row * 1.7
			ArchKit.Cylinder(model, "Log_" .. row .. "_" .. i, Vector3.new(9.5, 1.9, 1.9),
				cf * CFrame.new(lx, ly, -1.6) * CFrame.Angles(0, math.pi * 0.5, 0), P.BarkDark, Enum.Material.Wood)
		end
	end

	-- Cavalete de serragem com viga sendo trabalhada
	for _, sx in ipairs({ -3.2, 3.2 }) do
		ArchKit.Part(model, "SawHorseLeg", Vector3.new(0.8, 3.2, 2.4), cf * CFrame.new(4.8 + sx, 2.0, 2.8), P.WoodDark, Enum.Material.Wood)
	end
	ArchKit.Part(model, "CutBeam", Vector3.new(9.0, 1.1, 1.2), cf * CFrame.new(4.8, 3.9, 2.8), P.WoodWeathered, Enum.Material.WoodPlanks)

	-- Telheiro simples aberto para lenha seca
	for _, px in ipairs({ -8.0, 0.2 }) do
		for _, pz in ipairs({ -5.4, 1.8 }) do
			ArchKit.Part(model, "ShedPost", Vector3.new(0.9, 8.2, 0.9), cf * CFrame.new(px, 4.4, pz), P.WoodDark, Enum.Material.Wood)
		end
	end
	ArchKit.Part(model, "ShedRoof", Vector3.new(10.5, 0.9, 9.2), cf * CFrame.new(-3.9, 8.8, -1.8) * CFrame.Angles(0.14, 0, 0), P.StoneMossy, Enum.Material.Slate)

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói ponte pequena/média de pedra musgosa e madeira sobre o Riacho Oeste
local function buildForestCreekBridge(parent: Instance, name: string, startPos: Vector3, endPos: Vector3, width: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local yA, _ = sampleGroundY(startPos.X, startPos.Z)
	local yB, _ = sampleGroundY(endPos.X, endPos.Z)
	local vec = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z)
	local span = math.max(20, vec.Magnitude)
	local yaw = math.atan2(vec.X, vec.Z)

	local segCount = math.max(8, math.ceil(span / 18))
	local segLen = span / segCount
	local deckFloorRef = math.max(yA, yB) + 2.5

	for s = 0, segCount - 1 do
		local tMid = (s + 0.5) / segCount
		local archLift = math.sin(tMid * math.pi) * math.clamp(span * 0.035, 3.0, 11.0)
		local sx = startPos.X + (endPos.X - startPos.X) * tMid
		local sz = startPos.Z + (endPos.Z - startPos.Z) * tMid
		local baseInterpY = yA + (yB - yA) * tMid
		local sy = math.max(baseInterpY + 2.0, deckFloorRef - 3.5) + archLift

		local cf = CFrame.new(sx, sy, sz) * CFrame.Angles(0, yaw, 0)

		-- Longarinas de madeira escura + tabuado envelhecido
		ArchKit.Part(model, "TimberBeam_L", Vector3.new(1.4, 2.0, segLen + 2.0), cf * CFrame.new(-width * 0.38, -1.2, 0), P.WoodDark, Enum.Material.Wood)
		ArchKit.Part(model, "TimberBeam_R", Vector3.new(1.4, 2.0, segLen + 2.0), cf * CFrame.new( width * 0.38, -1.2, 0), P.WoodDark, Enum.Material.Wood)
		ArchKit.Part(model, "TimberDeck", Vector3.new(width, 1.4, segLen + 1.8), cf, P.WoodWeathered, Enum.Material.WoodPlanks)

		-- Parapeitos laterais rústicos de madeira + pilares de pedra musgosa
		for _, side in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "BridgeRailTop", Vector3.new(0.8, 0.7, segLen + 1.5),
				cf * CFrame.new(side * (width * 0.5 - 0.6), 3.6, 0), P.WoodDark, Enum.Material.Wood)
			ArchKit.Part(model, "BridgeRailMid", Vector3.new(0.6, 0.5, segLen + 1.5),
				cf * CFrame.new(side * (width * 0.5 - 0.6), 2.0, 0), P.WoodWeathered, Enum.Material.Wood)
			ArchKit.Part(model, "BridgePost", Vector3.new(1.0, 4.2, 1.0),
				cf * CFrame.new(side * (width * 0.5 - 0.6), 2.1, -segLen * 0.45), P.WoodDark, Enum.Material.Wood)
		end

		-- Pilares de pedra musgosa descendo até 12 studs abaixo do leito real do riacho
		if s % 3 == 1 or s == segCount - 2 then
			local bedY, _ = sampleGroundY(sx, sz)
			local pBottom = bedY - 12
			local pH = math.max(10, sy - 1.5 - pBottom)
			ArchKit.Part(model, "CreekPier", Vector3.new(width * 0.88, pH, 5.2),
				CFrame.new(sx, pBottom + pH * 0.5, sz) * CFrame.Angles(0, yaw, 0), P.StoneMossy, Enum.Material.Cobblestone)
			ArchKit.Part(model, "PierCap", Vector3.new(width + 1.6, 1.4, 6.2),
				CFrame.new(sx, sy - 2.2, sz) * CFrame.Angles(0, yaw, 0), P.StoneDark, Enum.Material.Slate)
		end

		-- Lanternas quentes discretas ao longo da ponte
		if s == 2 or s == math.floor(segCount * 0.5) or s == segCount - 3 then
			ArchKit.AddLantern(model, (cf * CFrame.new(width * 0.5 - 0.8, 3.8, 0)).Position, 7.5, false)
			ArchKit.AddLantern(model, (cf * CFrame.new(-width * 0.5 + 0.8, 3.8, 0)).Position, 7.5, false)
		end
	end

	-- Cabeceiras maciças de pedra ancoradas em ambas as margens secas + rampas de acesso
	for idx, pt in ipairs({ { startPos.X, startPos.Z, yA, -1 }, { endPos.X, endPos.Z, yB, 1 } }) do
		local abH = 22
		local abCF = CFrame.new(pt[1], pt[3] + 2.0 - abH * 0.5, pt[2]) * CFrame.Angles(0, yaw, 0)
		ArchKit.Part(model, "BridgeAbutment_" .. idx, Vector3.new(width + 5, abH, 12), abCF, P.StoneDark, Enum.Material.Cobblestone)
		ArchKit.Part(model, "AbutmentRamp_" .. idx, Vector3.new(width + 2, 1.8, 10),
			CFrame.new(pt[1], pt[3] + 0.9, pt[2]) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, pt[4] * 8), P.StoneMid, Enum.Material.Cobblestone)
	end

	model.PrimaryPart = model:FindFirstChild("TimberDeck") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói segmento de cerca rústica de madeira acompanhando o solo
local function buildRusticFence(parent: Instance, name: string, a: Vector3, b: Vector3): Model
	local model = Instance.new("Model")
	model.Name = name
	local vec = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local totalLen = vec.Magnitude
	local yaw = math.atan2(vec.X, vec.Z)
	local segs = math.max(1, math.ceil(totalLen / 12))
	local segLen = totalLen / segs

	for s = 0, segs - 1 do
		local tMid = (s + 0.5) / segs
		local px = a.X + (b.X - a.X) * tMid
		local pz = a.Z + (b.Z - a.Z) * tMid
		local gy, isWater = sampleGroundY(px, pz)
		if not isWater then
			local cf = CFrame.new(px, gy, pz) * CFrame.Angles(0, yaw, 0)
			ArchKit.Part(model, "FencePost", Vector3.new(0.8, 4.6, 0.8), cf * CFrame.new(0, 2.0, -segLen * 0.45), P.WoodDark, Enum.Material.Wood)
			ArchKit.Part(model, "FenceRailUpper", Vector3.new(0.45, 0.55, segLen + 0.4), cf * CFrame.new(0, 3.4, 0), P.WoodWeathered, Enum.Material.Wood)
			ArchKit.Part(model, "FenceRailLower", Vector3.new(0.45, 0.55, segLen + 0.4), cf * CFrame.new(0, 1.9, 0), P.WoodWeathered, Enum.Material.Wood)
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói árvore antiga preservada integrada ao vilarejo (checando overlap com construções!)
local function buildPreservedForestTree(parent: Instance, name: string, x: number, z: number, seed: number): Model?
	local gy, isWater = sampleGroundY(x, z)
	if isWater then
		return nil
	end
	local overlap, _ = TopoValidator.CheckOverlap(x, z, 12, 12, 6)
	if overlap then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = name
	local scale = 0.85 + (seed % 5) * 0.14
	local trunkH = 26 * scale
	local trunkW = 3.2 * scale
	local cf = CFrame.new(x, gy, z) * CFrame.Angles(0, (seed * 1.37) % (math.pi * 2), 0)

	-- Tronco com raízes firmes no solo
	ArchKit.Cylinder(model, "Trunk", Vector3.new(trunkH + 4, trunkW, trunkW),
		cf * CFrame.new(0, trunkH * 0.5 - 1.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.BarkDark, Enum.Material.Wood)

	-- Copa orgânica em 3 níveis (conífera / carvalho ancestral da floresta densa)
	local leafCol = if seed % 2 == 0 then P.FoliageDeep else P.FoliagePine
	local tiers = {
		{ y = trunkH * 0.62, r = 16 * scale, h = 9 * scale },
		{ y = trunkH * 0.86, r = 13 * scale, h = 8 * scale },
		{ y = trunkH * 1.08, r = 8.5 * scale, h = 7 * scale },
	}
	for i, tier in ipairs(tiers) do
		local c = ArchKit.Part(model, "Canopy", Vector3.new(tier.r, tier.h, tier.r),
			cf * CFrame.new(0, tier.y, 0) * CFrame.Angles(0, i * 0.55, 0), leafCol, Enum.Material.Grass)
		c.CanCollide = false
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, true)
	return model
end

-- Planta completa das 36 construções do Vilarejo da Floresta (ambas as margens secas do Riacho Oeste)
local LOTS: { LotSpec } = {
	-- MARGEM NORDESTE — Clareira Central, Casa Comunal / Estalagem e Residências da Clareira (17 construções)
	{ name = "CasaComunal_Estalagem",  dx = 280,  dz = -315, w = 44, d = 28, stories = 2, yawDeg = 0,    styleKey = "PlasterTimber", innPorch = true },
	{ name = "Cavalaria_Estalagem",    dx = 365,  dz = -315, w = 28, d = 20, stories = 1, yawDeg = -15,  styleKey = "LumberDark" },
	{ name = "Casa_NE_01_Anciao",      dx = 190,  dz = -315, w = 26, d = 22, stories = 2, yawDeg = 20,   styleKey = "StoneMoss" },
	{ name = "Casa_NE_02_Bosque",      dx = 120,  dz = -370, w = 24, d = 20, stories = 2, yawDeg = 35,   styleKey = "TimberSlate" },
	{ name = "Casa_NE_03_Norte",       dx = 210,  dz = -385, w = 26, d = 20, stories = 1, yawDeg = 10,   styleKey = "TimberSlate" },
	{ name = "Casa_NE_04_Tecelao",     dx = 300,  dz = -390, w = 26, d = 20, stories = 2, yawDeg = -5,   styleKey = "PlasterTimber" },
	{ name = "Casa_NE_05_Guarda",      dx = 390,  dz = -385, w = 26, d = 22, stories = 2, yawDeg = -25,  styleKey = "StoneMoss" },
	{ name = "Herbalista_Clareira",    dx = 185,  dz = -230, w = 24, d = 20, stories = 2, yawDeg = 90,   styleKey = "StoneMoss" },
	{ name = "Entalhador_Clareira",    dx = 375,  dz = -230, w = 26, d = 22, stories = 2, yawDeg = -90,  styleKey = "TimberSlate" },
	{ name = "Casa_NE_06_Leste",       dx = 430,  dz = -285, w = 24, d = 20, stories = 1, yawDeg = -105, styleKey = "LumberDark" },
	{ name = "Casa_NE_07_Pinhal",      dx = 430,  dz = -180, w = 24, d = 20, stories = 2, yawDeg = -85,  styleKey = "TimberSlate" },
	{ name = "Armazem_Clareira",       dx = 375,  dz = -145, w = 26, d = 22, stories = 2, yawDeg = -135, styleKey = "LumberDark" },
	{ name = "Casa_NE_08_Ponte",       dx = 280,  dz = -135, w = 26, d = 20, stories = 2, yawDeg = 180,  styleKey = "PlasterTimber" },
	{ name = "Casa_NE_09_Margem",      dx = 200,  dz = -145, w = 24, d = 20, stories = 1, yawDeg = 145,  styleKey = "TimberSlate" },
	{ name = "Casa_NE_10_Trilha",      dx = 430,  dz = -95,  w = 24, d = 20, stories = 1, yawDeg = -125, styleKey = "StoneMoss" },
	{ name = "Casa_NE_11_Riacho",      dx = 355,  dz = -70,  w = 26, d = 20, stories = 2, yawDeg = -160, styleKey = "TimberSlate" },
	{ name = "Casa_NE_12_BordaNW",     dx = 135,  dz = -295, w = 24, d = 20, stories = 1, yawDeg = 60,   styleKey = "LumberDark" },

	-- MARGEM OESTE E SUDOESTE — Oficinas de Lenhador, Serraria e Bairro dos Lenhadores (19 construções)
	{ name = "Oficina_Lenhador_Norte",  dx = -280, dz = -70,  w = 32, d = 22, stories = 2, yawDeg = 75,  styleKey = "LumberDark", lumberYard = true },
	{ name = "Serraria_Do_Riacho",      dx = -230, dz = 65,   w = 34, d = 24, stories = 2, yawDeg = 55,  styleKey = "LumberDark", lumberYard = true },
	{ name = "Oficina_Carpinteiro_Sul", dx = -120, dz = 250,  w = 30, d = 22, stories = 2, yawDeg = 15,  styleKey = "TimberSlate", lumberYard = true },
	{ name = "Casa_W_01_CabanaNW",      dx = -370, dz = -150, w = 26, d = 20, stories = 1, yawDeg = 95,  styleKey = "TimberSlate" },
	{ name = "Casa_W_02_CacadorNW",     dx = -360, dz = -250, w = 24, d = 20, stories = 2, yawDeg = 110, styleKey = "StoneMoss" },
	{ name = "Casa_W_03_OrlaNorte",     dx = -375, dz = -340, w = 24, d = 20, stories = 1, yawDeg = 130, styleKey = "LumberDark" },
	{ name = "Casa_W_04_Lenhador",      dx = -375, dz = -45,  w = 26, d = 20, stories = 2, yawDeg = 85,  styleKey = "PlasterTimber" },
	{ name = "Casa_W_05_Lenhador",      dx = -375, dz = 55,   w = 26, d = 22, stories = 2, yawDeg = 80,  styleKey = "TimberSlate" },
	{ name = "Casa_W_06_Alameda",       dx = -320, dz = 145,  w = 26, d = 20, stories = 1, yawDeg = 45,  styleKey = "StoneMoss" },
	{ name = "Casa_W_07_BosqueW",       dx = -405, dz = 165,  w = 24, d = 20, stories = 2, yawDeg = 65,  styleKey = "TimberSlate" },
	{ name = "Casa_W_08_SulOeste",      dx = -375, dz = 255,  w = 26, d = 22, stories = 2, yawDeg = 30,  styleKey = "PlasterTimber" },
	{ name = "Casa_W_09_Forno",         dx = -290, dz = 255,  w = 26, d = 20, stories = 1, yawDeg = 10,  styleKey = "StoneMoss" },
	{ name = "Defumador_Bosque",        dx = -225, dz = 180,  w = 24, d = 20, stories = 1, yawDeg = 40,  styleKey = "LumberDark" },
	{ name = "Casa_SW_01_Borda",        dx = -355, dz = 345,  w = 26, d = 22, stories = 2, yawDeg = 0,   styleKey = "TimberSlate" },
	{ name = "Casa_SW_02_Cesteiro",     dx = -255, dz = 345,  w = 26, d = 20, stories = 2, yawDeg = -10, styleKey = "StoneMoss" },
	{ name = "Casa_SW_03_Mateiro",      dx = -160, dz = 345,  w = 26, d = 20, stories = 1, yawDeg = -15, styleKey = "TimberSlate" },
	{ name = "Casa_Cacador_Sul",        dx = -50,  dz = 335,  w = 26, d = 22, stories = 2, yawDeg = -20, styleKey = "PlasterTimber" },
	{ name = "Celeiro_Sul_Floresta",    dx = 45,   dz = 335,  w = 26, d = 20, stories = 1, yawDeg = -35, styleKey = "LumberDark" },
	{ name = "Casa_SW_04_VigiaSul",     dx = 130,  dz = 365,  w = 24, d = 20, stories = 2, yawDeg = -50, styleKey = "StoneMoss" },
}

function Village1_Floresta.Build(): VillageBuildSummary
	local hierarchy = WorkspaceOrganizer.EnsureHierarchy()
	local villageFolder = ensureCleanFolder(hierarchy.Villages, CFG.name)
	local buildingsFolder = ensureCleanFolder(villageFolder, "Construcoes")
	local landmarksFolder = ensureCleanFolder(villageFolder, "Clareira_E_Marcos")
	local bridgesFolder = ensureCleanFolder(villageFolder, "Pontes_E_Caminhos")
	local detailsFolder = ensureCleanFolder(villageFolder, "Cercas_Lanternas_E_Bosque")

	local buildingsPlaced = 0
	local landmarksPlaced = 0
	local bridgesPlaced = 0
	local fencesAndProps = 0
	local preservedTrees = 0

	-- 1. Clareira Central com Poço e Praça de Pedra (Margem NE)
	local clearing = buildCentralClearingAndWell(landmarksFolder, Vector3.new(CX + 280, 0, CZ - 220))
	if clearing then
		landmarksPlaced += 1
	end
	task.wait()

	-- 2. Construção validada das 36 edificações de pedra e madeira
	local validationOpts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
	}

	for idx, lot in ipairs(LOTS) do
		local style = STYLES[lot.styleKey] or STYLES.TimberSlate
		local pos = Vector3.new(CX + lot.dx, 0, CZ + lot.dz)
		local yawRad = math.rad(lot.yawDeg)

		local model, analysis = ArchKit.BuildDetailedBuilding(
			buildingsFolder,
			lot.name,
			pos,
			yawRad,
			lot.w,
			lot.d,
			lot.stories,
			style,
			validationOpts
		)

		if model and analysis.approved then
			buildingsPlaced += 1
			local placedCF = model:GetPivot()
			if lot.innPorch then
				addInnPorchAndSign(landmarksFolder, placedCF.Position, yawRad, analysis.recommendedFloorY, lot.d)
				fencesAndProps += 1
			end
			if lot.lumberYard then
				local yardOffset = CFrame.new(placedCF.Position.X, 0, placedCF.Position.Z)
					* CFrame.Angles(0, yawRad, 0)
					* CFrame.new(lot.w * 0.5 + 13, 0, 4)
				buildLumberYard(detailsFolder, lot.name .. "_PatioToras", yardOffset.Position, yawRad)
				fencesAndProps += 1
			end
		end

		if idx % 5 == 0 then
			task.wait()
		end
	end

	-- 3. Duas Pontes Pequenas de pedra musgosa e madeira sobre o Riacho Oeste
	buildForestCreekBridge(
		bridgesFolder,
		"Ponte_Norte_Clareira",
		Vector3.new(CX - 260, 0, CZ - 185),
		Vector3.new(CX + 148, 0, CZ - 185),
		14
	)
	bridgesPlaced += 1
	task.wait()

	buildForestCreekBridge(
		bridgesFolder,
		"Ponte_Sul_Lenhadores",
		Vector3.new(CX - 80, 0, CZ + 200),
		Vector3.new(CX + 275, 0, CZ - 55),
		14
	)
	bridgesPlaced += 1
	task.wait()

	-- 4. Cercas rústicas de madeira delimitando hortas, pátios e margens do riacho
	local fenceSegments: { { Vector3 } } = {
		{ Vector3.new(CX + 150, 0, CZ - 260), Vector3.new(CX + 150, 0, CZ - 165) },
		{ Vector3.new(CX + 215, 0, CZ - 105), Vector3.new(CX + 325, 0, CZ - 105) },
		{ Vector3.new(CX + 395, 0, CZ - 345), Vector3.new(CX + 445, 0, CZ - 255) },
		{ Vector3.new(CX - 330, 0, CZ - 115), Vector3.new(CX - 330, 0, CZ + 20) },
		{ Vector3.new(CX - 285, 0, CZ + 115), Vector3.new(CX - 185, 0, CZ + 130) },
		{ Vector3.new(CX - 335, 0, CZ + 300), Vector3.new(CX - 180, 0, CZ + 300) },
		{ Vector3.new(CX - 90,  0, CZ + 295), Vector3.new(CX + 75,  0, CZ + 295) },
		{ Vector3.new(CX - 185, 0, CZ - 15),  Vector3.new(CX - 160, 0, CZ + 115) },
	}
	for i, seg in ipairs(fenceSegments) do
		buildRusticFence(detailsFolder, "Cerca_Madeira_" .. i, seg[1], seg[2])
		fencesAndProps += 1
	end

	-- 5. Lanternas quentes discretas ao longo das trilhas internas das duas margens
	local lanternOffsets = {
		{ 165, -185 }, { 225, -185 }, { 335, -185 }, { 280, -270 }, { 245, -350 },
		{ 345, -350 }, { 395, -185 }, { 320, -100 }, { -275, -175 }, { -325, -95 },
		{ -285, 10 },  { -255, 120 }, { -180, 215 }, { -115, 295 }, { -265, 300 },
		{ -5, 285 },   { 85, 320 },   { -335, 200 },
	}
	for _, lo in ipairs(lanternOffsets) do
		local lx, lz = CX + lo[1], CZ + lo[2]
		local gy, isWater = sampleGroundY(lx, lz)
		if not isWater then
			ArchKit.AddLantern(detailsFolder, Vector3.new(lx, gy, lz), 10.5, false)
			fencesAndProps += 1
		end
	end
	task.wait()

	-- 6. Integração orgânica com árvores preservadas dentro das folgas e orla do vilarejo
	local treeCoords = {
		{ 230, -265 }, { 330, -265 }, { 160, -345 }, { 255, -425 }, { 355, -425 },
		{ 455, -335 }, { 465, -225 }, { 455, -135 }, { 415, -45 },  { 255, -90 },
		{ -320, -205 }, { -415, -210 }, { -425, -100 }, { -425, 15 }, { -430, 115 },
		{ -345, 205 }, { -255, 220 }, { -175, 295 }, { -415, 295 }, { -310, 395 },
		{ -195, 395 }, { -95, 390 },  { 15, 395 },   { 105, 415 },  { -320, -305 },
		{ -420, -305 }, { -195, 125 }, { 165, -110 },
	}
	for idx, tc in ipairs(treeCoords) do
		local tree = buildPreservedForestTree(detailsFolder, "Arvore_Preservada_" .. idx, CX + tc[1], CZ + tc[2], idx * 17)
		if tree then
			preservedTrees += 1
		end
		if idx % 10 == 0 then
			task.wait()
		end
	end

	local totalStructures = buildingsPlaced + landmarksPlaced + bridgesPlaced
	print(string.format(
		"[Village1_Floresta] Concluído: %d/%d construções, %d clareira/poço, %d pontes, %d cercas/lanternas/pátios, %d árvores preservadas.",
		buildingsPlaced, #LOTS, landmarksPlaced, bridgesPlaced, fencesAndProps, preservedTrees
	))

	return {
		villageName = CFG.name,
		buildingsPlaced = buildingsPlaced,
		buildingsAttempted = #LOTS,
		landmarksPlaced = landmarksPlaced,
		bridgesPlaced = bridgesPlaced,
		fencesAndProps = fencesAndProps,
		preservedTrees = preservedTrees,
		totalStructures = totalStructures,
	}
end

return Village1_Floresta
