--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Villages/Village3_Encostas.luau
	Vilarejo das Encostas — Centro (+2800, -5600), porte 850 x 800 studs, Regiões Montanhosas.
	Assentamento alpino/rochosos escalonado em 4 patamares de Sul (baixo) para Norte (alto):
	- 30 construções em pedra adaptadas ao relevo (allowSteepSlope = true, preparePlateau = true, buttresses = true)
	- 6 escadarias de pedra via ArchKit.BuildMonumentalStaircase conectando todos os patamares
	- 4 linhas de muros de contenção reais com contrafortes cravados abaixo da encosta
	- Torre de Vigia da Encosta no patamar mais alto (marco visível do vale)
	- Praça Mirante com balcão panorâmico de pedra voltado para o sul
	Todas as construções validadas via TopoValidator.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local Village3_Encostas = {}

local P = WorldConfig.Palette
local CFG = WorldConfig.Villages.Vilarejo3_Encostas
local CX = CFG.center.X -- +2800
local CZ = CFG.center.Z -- -5600

export type VillageBuildSummary = {
	villageName: string,
	buildingsPlaced: number,
	buildingsAttempted: number,
	watchtowersPlaced: number,
	mirantePlazaPlaced: number,
	staircasesPlaced: number,
	retainingWallsPlaced: number,
	totalStructures: number,
}

type LotSpec = {
	name: string,
	tier: number,
	dx: number,
	dz: number,
	w: number,
	d: number,
	stories: number,
	yawDeg: number,
	styleKey: string,
}

-- Estilos montanhosos em pedra com contrafortes obrigatórios (buttresses = true)
local STYLES: { [string]: ArchKit.HouseStyle } = {
	MountainStone = {
		wallColor = P.StoneMid,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		buttresses = true,
		chimney = true,
	},
	SlateFortified = {
		wallColor = P.StoneSlate,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.StoneLight,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		buttresses = true,
		balcony = true,
		chimney = true,
	},
	AlpineTimberStone = {
		wallColor = P.StoneMid,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.WoodDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		buttresses = true,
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

-- Constrói Praça Mirante panorâmica no Patamar 3 com muro de contenção sul, parapeito e braseiro de pedra
local function buildOverlookMirantePlaza(parent: Instance, centerXZ: Vector3): Model?
	local width = 82
	local depth = 58
	local validPos, analysis = TopoValidator.FindValidPlacement("Praca_Mirante_Encosta", centerXZ, 0, width, depth, {
		allowSteepSlope = true,
		preparePlateau = true,
	}, 72)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint("Praca_Mirante_Encosta", validPos.X, validPos.Z, width, depth)
	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, 0, width + 6, depth + 6, floorY, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = "Praca_Mirante_Encosta"

	-- Fundação robusta de contenção sob toda a praça mirante (garante zero flutuação sobre a encosta sul)
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, 0, width, depth, floorY, analysis.foundationBottomY - 6, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z)

	-- Pavimento em pedra ardósia + roseta central do mirante
	ArchKit.Part(model, "MiranteDeck", Vector3.new(width, 1.4, depth), cf * CFrame.new(0, 0.7, 0), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Cylinder(model, "MiranteCompassRing", Vector3.new(0.8, 34, 34),
		cf * CFrame.new(0, 1.6, 4) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Slate)

	-- Balcão semicircular/saliente voltado para o sul (+Z) sobre os patamares inferiores
	local southZ = depth * 0.5
	local southGroundY = sampleGroundY(validPos.X, validPos.Z + southZ + 8)
	local bastionBot = math.min(southGroundY - 12, analysis.foundationBottomY - 6)
	local bastionH = math.max(14, (floorY + 1.4) - bastionBot)
	ArchKit.Part(model, "OverlookBastion", Vector3.new(34, bastionH, 16),
		CFrame.new(validPos.X, bastionBot + bastionH * 0.5, validPos.Z + southZ + 6), P.StoneDark, Enum.Material.Cobblestone)

	-- Contrafortes estruturais do balcão mirante
	for _, bx in ipairs({ -14, 0, 14 }) do
		ArchKit.Wedge(model, "MiranteButtress", Vector3.new(4.2, bastionH * 0.78, 7.5),
			CFrame.new(validPos.X + bx, bastionBot + bastionH * 0.39, validPos.Z + southZ + 17.5), P.StoneSlate, Enum.Material.Slate)
	end

	-- Parapeito de pedra com ameias ao longo das bordas do mirante (deixando aberturas centrais N e S para as escadarias)
	for _, side in ipairs({ -1, 1 }) do
		-- Bordas Leste e Oeste
		ArchKit.Part(model, "MiranteParapetSide", Vector3.new(2.2, 4.0, depth - 4),
			cf * CFrame.new(side * (width * 0.5 - 1.1), 3.4, 0), P.StoneDark, Enum.Material.Slate)
		-- Borda Sul à esquerda e direita da escadaria central (abertura central de 22 studs)
		ArchKit.Part(model, "MiranteParapetSouth", Vector3.new(28, 4.2, 2.4),
			cf * CFrame.new(side * 27, 3.5, southZ - 1.2), P.StoneDark, Enum.Material.Slate)
		-- Guarda-corpos laterais do balcão panorâmico
		ArchKit.Part(model, "BalconyParapet", Vector3.new(2.2, 4.0, 13),
			cf * CFrame.new(side * 15.9, 3.4, southZ + 6.5), P.StoneSlate, Enum.Material.Slate)
	end
	ArchKit.Part(model, "BalconyFrontParapet", Vector3.new(34, 4.0, 2.4),
		cf * CFrame.new(0, 3.4, southZ + 13.0), P.StoneLight, Enum.Material.Slate)

	-- Braseiro / Pedestal ancestral de vigia no centro do mirante
	ArchKit.Part(model, "BrazierPlinth", Vector3.new(10, 3.2, 10), cf * CFrame.new(0, 3.0, 4), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "BrazierPillar", Vector3.new(5.4, 7.5, 5.4), cf * CFrame.new(0, 8.2, 4), P.StoneLight, Enum.Material.Limestone)
	ArchKit.Part(model, "BrazierBowl", Vector3.new(7.4, 2.4, 7.4), cf * CFrame.new(0, 13.0, 4), P.IronDark, Enum.Material.Metal)
	local spiritEmber = ArchKit.Part(model, "LanternGlow", Vector3.new(4.4, 1.8, 4.4), cf * CFrame.new(0, 14.4, 4), P.LanternWarm, Enum.Material.SmoothPlastic, 0.15)
	spiritEmber.CanCollide = false
	local pl = Instance.new("PointLight")
	pl.Color = P.LanternWarm
	pl.Brightness = 1.1
	pl.Range = 42
	pl.Shadows = false
	pl.Parent = spiritEmber

	-- Bancos de pedra e lanternas nos cantos do mirante
	for _, sx in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "MiranteBench", Vector3.new(2.6, 1.6, 12), cf * CFrame.new(sx * 33, 2.2, -2), P.StoneLight, Enum.Material.Limestone)
		ArchKit.AddLantern(model, (cf * CFrame.new(sx * 36, 1.4, southZ - 4)).Position, 11.5, false)
		ArchKit.AddLantern(model, (cf * CFrame.new(sx * 36, 1.4, -southZ + 4)).Position, 11.5, true)
		ArchKit.AddLantern(model, (cf * CFrame.new(sx * 14.5, 1.4, southZ + 11.5)).Position, 9.5, false)
	end

	model.PrimaryPart = model:FindFirstChild("MiranteDeck") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- Constrói Muro de Contenção REAL escalonado com fundação profunda e contrafortes de pedra
local function buildRealRetainingWall(parent: Instance, name: string, startX: number, endX: number, worldZ: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local span = math.abs(endX - startX)
	local minX = math.min(startX, endX)
	local segLen = 22
	local segCount = math.max(1, math.ceil(span / segLen))
	local actualLen = span / segCount
	local wallThick = 5.5

	for s = 0, segCount - 1 do
		local sx = minX + (s + 0.5) * actualLen
		-- Compara cota do patamar superior (norte, -Z) com encosta inferior (sul, +Z)
		local yUpper = sampleGroundY(sx, worldZ - 14)
		local yAtWall = sampleGroundY(sx, worldZ)
		local yLower = sampleGroundY(sx, worldZ + 14)

		local topY = math.max(yUpper, yAtWall) + 2.8
		local bottomY = math.min(yLower, yAtWall) - 16.0
		local wallH = math.max(14, topY - bottomY)

		-- Corpo maciço do muro de contenção
		ArchKit.Part(model, "RetainingCore", Vector3.new(actualLen + 1.0, wallH, wallThick),
			CFrame.new(sx, bottomY + wallH * 0.5, worldZ), P.StoneDark, Enum.Material.Cobblestone)

		-- Coroamento / parapeito de segurança voltado para o patamar
		ArchKit.Part(model, "RetainingCoping", Vector3.new(actualLen + 1.2, 1.4, wallThick + 1.6),
			CFrame.new(sx, topY + 0.7, worldZ), P.StoneLight, Enum.Material.Slate)
		ArchKit.Part(model, "RetainingParapet", Vector3.new(actualLen + 0.8, 3.2, 2.0),
			CFrame.new(sx, topY + 2.8, worldZ + wallThick * 0.35), P.StoneMid, Enum.Material.Slate)

		-- Contraforte diagonal de pedra cravado na face sul (+Z) em cada segmento
		ArchKit.Wedge(model, "RetainingButtress", Vector3.new(3.8, wallH * 0.78, 6.4),
			CFrame.new(sx, bottomY + wallH * 0.39, worldZ + wallThick * 0.5 + 3.1), P.StoneSlate, Enum.Material.Slate)

		-- Lanterna discreta a cada 3 segmentos
		if s % 3 == 1 then
			ArchKit.AddLantern(model, Vector3.new(sx, topY + 1.4, worldZ - 1.0), 9.0, false)
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- 30 Construções em pedra distribuídas nos 4 patamares escalonados da encosta
local TERRACE_LOTS: { LotSpec } = {
	-- PATAMAR 1 — Base da Encosta (Sul, dz ~ +275..+285) — 8 construções
	{ name = "P1_Casa_01_EntradaW",   tier = 1, dx = -345, dz = 275, w = 26, d = 20, stories = 2, yawDeg = 5,   styleKey = "MountainStone" },
	{ name = "P1_Casa_02_Alpinista",  tier = 1, dx = -270, dz = 280, w = 26, d = 20, stories = 2, yawDeg = 0,   styleKey = "AlpineTimberStone" },
	{ name = "P1_Estalagem_Tropeiro", tier = 1, dx = -115, dz = 275, w = 28, d = 22, stories = 2, yawDeg = 10,  styleKey = "SlateFortified" },
	{ name = "P1_Posto_Suprimentos",  tier = 1, dx = -55,  dz = 285, w = 24, d = 20, stories = 1, yawDeg = 0,   styleKey = "MountainStone" },
	{ name = "P1_Casa_03_Encosta",    tier = 1, dx = 60,   dz = 280, w = 26, d = 20, stories = 2, yawDeg = -5,  styleKey = "MountainStone" },
	{ name = "P1_Armazem_Encosta",    tier = 1, dx = 140,  dz = 275, w = 28, d = 22, stories = 2, yawDeg = -10, styleKey = "SlateFortified" },
	{ name = "P1_Casa_04_Guia",       tier = 1, dx = 235,  dz = 280, w = 26, d = 20, stories = 2, yawDeg = 0,   styleKey = "AlpineTimberStone" },
	{ name = "P1_Casa_05_Leste",      tier = 1, dx = 330,  dz = 275, w = 26, d = 20, stories = 1, yawDeg = -15, styleKey = "MountainStone" },

	-- PATAMAR 2 — Terraço dos Artesãos e Pedreiros (Médio-Sul, dz ~ +105..+110) — 8 construções
	{ name = "P2_Casa_01_Oeste",      tier = 2, dx = -345, dz = 105, w = 26, d = 20, stories = 2, yawDeg = 5,   styleKey = "SlateFortified" },
	{ name = "P2_Oficina_Pedreiro",   tier = 2, dx = -270, dz = 110, w = 26, d = 20, stories = 2, yawDeg = 0,   styleKey = "MountainStone" },
	{ name = "P2_Forja_Montanha",     tier = 2, dx = -115, dz = 105, w = 28, d = 22, stories = 2, yawDeg = 8,   styleKey = "SlateFortified" },
	{ name = "P2_Casa_02_Escada",     tier = 2, dx = -55,  dz = 110, w = 24, d = 20, stories = 2, yawDeg = 0,   styleKey = "AlpineTimberStone" },
	{ name = "P2_Casa_03_Mestre",     tier = 2, dx = 60,   dz = 105, w = 26, d = 20, stories = 2, yawDeg = -8,  styleKey = "MountainStone" },
	{ name = "P2_Oficina_Canteiro",   tier = 2, dx = 130,  dz = 110, w = 26, d = 20, stories = 1, yawDeg = 0,   styleKey = "AlpineTimberStone" },
	{ name = "P2_Casa_04_Pedreira",   tier = 2, dx = 265,  dz = 105, w = 26, d = 20, stories = 2, yawDeg = -5,  styleKey = "SlateFortified" },
	{ name = "P2_Casa_05_Leste",      tier = 2, dx = 345,  dz = 110, w = 26, d = 20, stories = 2, yawDeg = -10, styleKey = "MountainStone" },

	-- PATAMAR 3 — Terraço da Praça Mirante (Médio-Norte, dz ~ -70..-140) — 8 construções
	{ name = "P3_Casa_01_MiranteW",   tier = 3, dx = -345, dz = -75,  w = 26, d = 20, stories = 2, yawDeg = 10,  styleKey = "MountainStone" },
	{ name = "P3_Casa_02_MiranteW",   tier = 3, dx = -265, dz = -75,  w = 26, d = 20, stories = 2, yawDeg = 5,   styleKey = "AlpineTimberStone" },
	{ name = "P3_Casa_Conselho",      tier = 3, dx = -125, dz = -70,  w = 28, d = 22, stories = 2, yawDeg = 20,  styleKey = "SlateFortified" },
	{ name = "P3_Casa_Anciaos",       tier = 3, dx = 125,  dz = -70,  w = 28, d = 22, stories = 2, yawDeg = -20, styleKey = "SlateFortified" },
	{ name = "P3_Casa_03_MiranteE",   tier = 3, dx = 265,  dz = -75,  w = 26, d = 20, stories = 2, yawDeg = -5,  styleKey = "AlpineTimberStone" },
	{ name = "P3_Casa_04_MiranteE",   tier = 3, dx = 345,  dz = -75,  w = 26, d = 20, stories = 2, yawDeg = -10, styleKey = "MountainStone" },
	{ name = "P3_Casa_05_AltaW",      tier = 3, dx = -265, dz = -140, w = 24, d = 18, stories = 2, yawDeg = 0,   styleKey = "MountainStone" },
	{ name = "P3_Casa_06_AltaE",      tier = 3, dx = 265,  dz = -140, w = 24, d = 18, stories = 2, yawDeg = 0,   styleKey = "MountainStone" },

	-- PATAMAR 4 — Cidadela / Alta Encosta junto à Torre de Vigia (Norte, dz ~ -265..-270) — 6 construções
	{ name = "P4_Casa_01_CristaW",    tier = 4, dx = -305, dz = -265, w = 26, d = 20, stories = 2, yawDeg = 10,  styleKey = "SlateFortified" },
	{ name = "P4_Quartel_Vigia",      tier = 4, dx = -230, dz = -270, w = 26, d = 20, stories = 2, yawDeg = 5,   styleKey = "MountainStone" },
	{ name = "P4_Casa_Capitao",       tier = 4, dx = -110, dz = -265, w = 28, d = 22, stories = 2, yawDeg = 12,  styleKey = "SlateFortified" },
	{ name = "P4_Casa_Observador",    tier = 4, dx = 110,  dz = -265, w = 28, d = 22, stories = 2, yawDeg = -12, styleKey = "SlateFortified" },
	{ name = "P4_Casa_02_CristaE",    tier = 4, dx = 225,  dz = -270, w = 26, d = 20, stories = 2, yawDeg = -5,  styleKey = "AlpineTimberStone" },
	{ name = "P4_Casa_03_Sentinel",   tier = 4, dx = 310,  dz = -265, w = 26, d = 20, stories = 2, yawDeg = -10, styleKey = "MountainStone" },
}

function Village3_Encostas.Build(): VillageBuildSummary
	local hierarchy = WorkspaceOrganizer.EnsureHierarchy()
	local villageFolder = ensureCleanFolder(hierarchy.Villages, CFG.name)
	local buildingsFolder = ensureCleanFolder(villageFolder, "Patamares_Construcoes")
	local stairsWallsFolder = ensureCleanFolder(villageFolder, "Escadarias_E_Contencao")
	local landmarksFolder = ensureCleanFolder(villageFolder, "Torre_E_Mirante")
	local detailsFolder = ensureCleanFolder(villageFolder, "Lanternas_E_Detalhes")

	local buildingsPlaced = 0
	local watchtowersPlaced = 0
	local mirantePlazaPlaced = 0
	local staircasesPlaced = 0
	local retainingWallsPlaced = 0

	local steepOpts: TopoValidator.ValidationOptions = {
		allowSteepSlope = true,
		allowWater = false,
		preparePlateau = true,
	}

	-- 1. Torre de Vigia da Encosta no patamar mais alto (marco de longa distância)
	local tower, towerAnalysis = ArchKit.BuildMonumentalTower(
		landmarksFolder,
		"Torre_Vigia_Encosta",
		Vector3.new(CX, 0, CZ - 280),
		28,
		96,
		P.StoneSlate,
		P.RoofCharcoal,
		true,
		steepOpts
	)
	if tower and towerAnalysis.approved then
		watchtowersPlaced += 1
	end
	task.wait()

	-- 2. Praça Mirante panorâmica no Patamar 3
	if buildOverlookMirantePlaza(landmarksFolder, Vector3.new(CX, 0, CZ - 60)) then
		mirantePlazaPlaced += 1
	end
	task.wait()

	-- 3. 30 Construções em pedra adaptadas à encosta (allowSteepSlope, preparePlateau, buttresses)
	for idx, lot in ipairs(TERRACE_LOTS) do
		local style = STYLES[lot.styleKey] or STYLES.MountainStone
		local model, analysis = ArchKit.BuildDetailedBuilding(
			buildingsFolder,
			lot.name,
			Vector3.new(CX + lot.dx, 0, CZ + lot.dz),
			math.rad(lot.yawDeg),
			lot.w,
			lot.d,
			lot.stories,
			style,
			steepOpts
		)
		if model and analysis.approved then
			buildingsPlaced += 1
		end
		if idx % 5 == 0 then
			task.wait()
		end
	end

	-- 4. Escadarias de pedra conectando todos os 4 patamares escalonados (via ArchKit.BuildMonumentalStaircase)
	local staircases = {
		-- Eixo Monumental Central (Patamar 1 -> Patamar 2 -> Praça Mirante -> Torre de Vigia)
		{ name = "Escadaria_Central_P1_P2", bot = Vector3.new(CX, 0, CZ + 255), top = Vector3.new(CX, 0, CZ + 135), w = 18 },
		{ name = "Escadaria_Central_P2_P3", bot = Vector3.new(CX, 0, CZ + 75),  top = Vector3.new(CX, 0, CZ - 18),  w = 20 },
		{ name = "Escadaria_Central_P3_P4", bot = Vector3.new(CX, 0, CZ - 102), top = Vector3.new(CX, 0, CZ - 230), w = 18 },
		-- Escadarias Laterais de Circulação entre Patamares
		{ name = "Escadaria_Oeste_P1_P2",   bot = Vector3.new(CX - 195, 0, CZ + 260), top = Vector3.new(CX - 195, 0, CZ + 135), w = 13 },
		{ name = "Escadaria_Leste_P2_P3",   bot = Vector3.new(CX + 195, 0, CZ + 85),  top = Vector3.new(CX + 195, 0, CZ - 45),  w = 13 },
		{ name = "Escadaria_Oeste_P3_P4",   bot = Vector3.new(CX - 185, 0, CZ - 105), top = Vector3.new(CX - 185, 0, CZ - 235), w = 13 },
	}
	for _, sc in ipairs(staircases) do
		ArchKit.BuildMonumentalStaircase(stairsWallsFolder, sc.name, sc.bot, sc.top, sc.w, P.StoneMid)
		staircasesPlaced += 1
		task.wait()
	end

	-- 5. Muros de Contenção Reais ao longo da borda sul de cada um dos 4 patamares (respeitando vãos das escadarias)
	local retainingWallSpecs = {
		-- Patamar 1 (borda sul dz = +332)
		{ name = "MuroContencao_P1_Oeste", x1 = CX - 385, x2 = CX - 24,  z = CZ + 332 },
		{ name = "MuroContencao_P1_Leste", x1 = CX + 24,  x2 = CX + 375, z = CZ + 332 },
		-- Patamar 2 (borda sul dz = +168 — vãos em dx=-195 e dx=0)
		{ name = "MuroContencao_P2_ExtW",  x1 = CX - 385, x2 = CX - 216, z = CZ + 168 },
		{ name = "MuroContencao_P2_MidW",  x1 = CX - 174, x2 = CX - 22,  z = CZ + 168 },
		{ name = "MuroContencao_P2_Leste", x1 = CX + 22,  x2 = CX + 385, z = CZ + 168 },
		-- Patamar 3 (borda sul dz = +8 — vãos no eixo central da Praça Mirante e dx=+195)
		{ name = "MuroContencao_P3_Oeste", x1 = CX - 385, x2 = CX - 52,  z = CZ + 8 },
		{ name = "MuroContencao_P3_MidE",  x1 = CX + 52,  x2 = CX + 174, z = CZ + 8 },
		{ name = "MuroContencao_P3_ExtE",  x1 = CX + 216, x2 = CX + 385, z = CZ + 8 },
		-- Patamar 4 (borda sul dz = -196 — vãos em dx=-185 e dx=0)
		{ name = "MuroContencao_P4_ExtW",  x1 = CX - 355, x2 = CX - 206, z = CZ - 196 },
		{ name = "MuroContencao_P4_MidW",  x1 = CX - 164, x2 = CX - 22,  z = CZ - 196 },
		{ name = "MuroContencao_P4_Leste", x1 = CX + 22,  x2 = CX + 355, z = CZ - 196 },
	}
	for i, rw in ipairs(retainingWallSpecs) do
		buildRealRetainingWall(stairsWallsFolder, rw.name, rw.x1, rw.x2, rw.z)
		retainingWallsPlaced += 1
		if i % 4 == 0 then
			task.wait()
		end
	end

	-- 6. Lanternas de pedra/ferro ao longo das passagens de cada patamar e base das escadarias
	local lanternCoords = {
		{ -14, 255 }, { 14, 255 }, { -14, 132 }, { 14, 132 },
		{ -14, 72 },  { 14, 72 },  { -14, -225 }, { 14, -225 },
		{ -195, 265 }, { -195, 130 }, { 195, 90 }, { 195, -50 },
		{ -185, -100 }, { -185, -240 }, { -220, 290 }, { 200, 290 },
		{ -215, 125 }, { 215, 125 }, { -215, -90 }, { 215, -90 },
	}
	for idx, lc in ipairs(lanternCoords) do
		local lx, lz = CX + lc[1], CZ + lc[2]
		local gy = sampleGroundY(lx, lz)
		ArchKit.AddLantern(detailsFolder, Vector3.new(lx, gy, lz), 10.5, idx % 4 == 0)
	end

	local totalStructures = buildingsPlaced + watchtowersPlaced + mirantePlazaPlaced + staircasesPlaced
	print(string.format(
		"[Village3_Encostas] Concluído: %d/%d construções em 4 patamares, %d torre vigia, %d praça mirante, %d escadarias, %d muros de contenção.",
		buildingsPlaced, #TERRACE_LOTS, watchtowersPlaced, mirantePlazaPlaced, staircasesPlaced, retainingWallsPlaced
	))

	return {
		villageName = CFG.name,
		buildingsPlaced = buildingsPlaced,
		buildingsAttempted = #TERRACE_LOTS,
		watchtowersPlaced = watchtowersPlaced,
		mirantePlazaPlaced = mirantePlazaPlaced,
		staircasesPlaced = staircasesPlaced,
		retainingWallsPlaced = retainingWallsPlaced,
		totalStructures = totalStructures,
	}
end

return Village3_Encostas
