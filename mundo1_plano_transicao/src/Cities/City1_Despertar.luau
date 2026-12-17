--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Cities/City1_Despertar.luau
	Arquiteto da Capital: Cidade 1 — Cidade do Despertar
	Centro: (-800, 112, +1600) | Porte: 2.600 x 2.400 studs

	Arquitetura densa e monumental de civilização espiritual antiga (paleta fria/ancestral),
	dividida em 5 bairros distintos + Grande Muralha Concêntrica + Casa Inicial do Jogador:
	1. Casa Inicial do Jogador (interior 100% navegável, porta aberta para rua de pedra,
	   janela panorâmica enquadrando a Grande Catedral ao longe, lareira, mesa, estante,
	   tapete, lanterna quente discreta e SpawnLocation invisível funcional).
	2. Distrito das Catedrais & Monumentos (3 catedrais/basílicas monumentais + 3 torres-farol
	   de 298–408 studs visíveis de todo o horizonte, streaming persistente).
	3. Distrito Público & Praças (4 praças monumentais com estátuas/fontes ciano + 10 edifícios
	   cívicos: Prefeitura Ancestral, Grande Biblioteca da Gnose, Casa dos Arquivos, etc.).
	4. Bairro Residencial Baixo (36 residências variadas em pedra/madeira/reboco frio ao redor
	   da Casa Inicial do Jogador, preservando corredor visual limpo para a Grande Catedral).
	5. Bairro Comercial & Lojas (32 sobrados/lojas com varandas + 8 tendas detalhadas no
	   Mercado Sul).
	6. Setor Ribeirinho do Canal (3 pontes monumentais em arco sobre o canal espiritual ciano,
	   4 cais de pedra com amarrações/lanternas, 2 escadarias ribeirinhas e 6 armazéns/capitanias).
	7. Grande Muralha Concêntrica (Muralha Externa com portões fortificados Norte/Sul/Leste/Oeste
	   + 2 arcos fluviais e Muralha Interna da Acrópole das Catedrais com 3 portões de ponte).
	8. Ruas pavimentadas em pedra, becos estreitos e lanternas acompanhando o relevo real.

	Todas as construções passam por validação topográfica via TopoValidator (zero estruturas
	enterradas, flutuando ou sobrepostas).
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)

local City1_Despertar = {}

local P = WorldConfig.Palette

-- Coordenadas âncora da Grande Catedral (usadas para enquadrar a vista da Casa Inicial do Jogador)
local GRAND_CATHEDRAL_XZ = Vector3.new(-900, 0, 820)
local STARTER_HOUSE_XZ = Vector3.new(-1040, 0, 2060)

export type BuildingSpec = {
	name: string,
	x: number,
	z: number,
	yaw: number,
	width: number,
	depth: number,
	stories: number,
	styleIndex: number,
}

export type CityBuildReport = {
	cityName: string,
	totalBuildingsBuilt: number,
	starterHouseBuilt: boolean,
	monumentsBuilt: number,
	civicBuildingsBuilt: number,
	plazasBuilt: number,
	residentialBuilt: number,
	commercialBuilt: number,
	marketStallsBuilt: number,
	riversideBuildingsBuilt: number,
	bridgesBuilt: number,
	quaysBuilt: number,
	wallsBuilt: number,
	streetSegmentsBuilt: number,
	lanternsBuilt: number,
	rejectedCount: number,
}

-- Controle de rendimento periódico para não travar o Roblox Studio
local yieldCounter = 0
local function stepYield()
	yieldCounter += 1
	if yieldCounter % 15 == 0 then
		task.wait()
	end
end

local function ensureSubfolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Paletas arquitetônicas frias/ancestrais por distrito (reutilizadas sem caixas simples)
local RESIDENTIAL_STYLES: { ArchKit.HouseStyle } = {
	{
		wallColor = P.PlasterCold,
		wallMaterial = Enum.Material.Concrete,
		trimColor = P.StoneDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = false,
		chimney = true,
	},
	{
		wallColor = P.StoneMid,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneSlate,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = false,
		balcony = true,
		chimney = true,
	},
	{
		wallColor = P.StoneLight,
		wallMaterial = Enum.Material.Limestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = true,
		chimney = true,
	},
	{
		wallColor = P.StoneSlate,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.StoneLight,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		buttresses = true,
		chimney = true,
	},
}

local COMMERCIAL_STYLES: { ArchKit.HouseStyle } = {
	{
		wallColor = P.PlasterCold,
		wallMaterial = Enum.Material.Concrete,
		trimColor = P.StoneSlate,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = true,
		chimney = true,
	},
	{
		wallColor = P.StoneLight,
		wallMaterial = Enum.Material.Brick,
		trimColor = P.StoneDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = false,
		balcony = true,
		chimney = true,
	},
	{
		wallColor = P.StoneAncient,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.MarblePale,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		balcony = true,
		buttresses = true,
		chimney = true,
	},
	{
		wallColor = P.StoneMid,
		wallMaterial = Enum.Material.Limestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		balcony = true,
		chimney = true,
	},
}

local CIVIC_STYLES: { ArchKit.HouseStyle } = {
	{
		wallColor = P.MarblePale,
		wallMaterial = Enum.Material.Limestone,
		trimColor = P.StoneSlate,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		buttresses = true,
		balcony = true,
		chimney = false,
	},
	{
		wallColor = P.StoneLight,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		buttresses = true,
		octagonalCap = true,
		chimney = false,
	},
	{
		wallColor = P.StoneAncient,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.MarblePale,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		buttresses = true,
		balcony = true,
		chimney = true,
	},
}

local RIVERSIDE_STYLES: { ArchKit.HouseStyle } = {
	{
		wallColor = P.StoneSlate,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = true,
		balcony = true,
		chimney = true,
	},
	{
		wallColor = P.StoneMossy,
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofSlate,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		buttresses = true,
		balcony = false,
		chimney = true,
	},
}

-- ============================================================================
-- 1. CASA INICIAL DO JOGADOR (INTERIOR NAVEGÁVEL + SPAWNLOCATION INVISÍVEL)
-- ============================================================================
local function buildPlayerStarterHouse(parent: Folder): boolean
	-- Calcula yaw exato para que a face Norte (-Z) da casa enquadre a Grande Catedral ao longe
	local dxVista = GRAND_CATHEDRAL_XZ.X - STARTER_HOUSE_XZ.X
	local dzVista = GRAND_CATHEDRAL_XZ.Z - STARTER_HOUSE_XZ.Z
	-- Em CFrame.Angles(0, yaw, 0), o eixo local -Z aponta para (-sin(yaw), 0, -cos(yaw)).
	-- Queremos (-sin(yaw), -cos(yaw)) paralelo a (dxVista, dzVista), logo yaw = atan2(-dxVista, -dzVista).
	local yawRad = math.atan2(-dxVista, -dzVista)

	local W = 32
	local D = 28
	local wallH = 14
	local wallT = 1.6

	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
		marginStuds = 10,
	}

	local validPos, analysis = TopoValidator.FindValidPlacement("CasaInicial_Jogador", STARTER_HOUSE_XZ, yawRad, W, D, opts, 64)
	if not validPos or not analysis.approved then
		warn("[City1_Despertar] Falha ao validar lote da Casa Inicial do Jogador: " .. analysis.reason)
		return false
	end

	-- Registra o footprint da casa e um corredor visual ao norte (-Z) para nenhuma casa bloquear a Catedral
	TopoValidator.RegisterFootprint("CasaInicial_Jogador", validPos.X, validPos.Z, W + 4, D + 4)
	local vistaDir = Vector3.new(-math.sin(yawRad), 0, -math.cos(yawRad))
	local vistaCenter = validPos + vistaDir * 85
	TopoValidator.RegisterFootprint("CorredorVista_CasaInicial", vistaCenter.X, vistaCenter.Z, 44, 110)

	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, yawRad, W + 6, D + 8, floorY, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = "CasaInicial_Jogador"

	-- Fundação de pedra ancorada bem abaixo do terreno mínimo (zero flutuação)
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, yawRad, W, D, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, yawRad, 0)

	-- Piso interno de tábuas de madeira (navegável)
	local floorPart = ArchKit.Part(model, "InteriorWoodFloor", Vector3.new(W - 0.6, 0.8, D - 0.6),
		cf * CFrame.new(0, 0.4, 0), P.WoodWeathered, Enum.Material.WoodPlanks)

	-- Pilares de canto em madeira escura e embasamento de pedra
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "CornerTimber", Vector3.new(2.2, wallH + 0.6, 2.2),
				cf * CFrame.new(sx * (W * 0.5 - 0.6), wallH * 0.5 + 0.5, sz * (D * 0.5 - 0.6)), P.WoodDark, Enum.Material.Wood)
		end
	end

	-- PAREDE SUL (+Z): PORTA ABERTA VOLTADA PARA A RUA DE PEDRA
	-- Abertura central de 6.8 studs de largura x 9.6 studs de altura (100% caminhável)
	local doorW = 6.8
	local doorH = 9.6
	local sideSegW = (W - doorW) * 0.5
	local southZ = D * 0.5 - wallT * 0.5

	for _, sx in ipairs({ -1, 1 }) do
		local segX = sx * (doorW * 0.5 + sideSegW * 0.5)
		-- Base de pedra (wainscot)
		ArchKit.Part(model, "SouthWallBase", Vector3.new(sideSegW, 4.0, wallT),
			cf * CFrame.new(segX, 2.8, southZ), P.StoneMid, Enum.Material.Cobblestone)
		-- Parte superior em reboco frio
		ArchKit.Part(model, "SouthWallUpper", Vector3.new(sideSegW, wallH - 4.0, wallT),
			cf * CFrame.new(segX, 4.8 + (wallH - 4.0) * 0.5, southZ), P.PlasterCold, Enum.Material.Concrete)
	end
	-- Bandeira acima da porta aberta
	local transomH = wallH - doorH
	ArchKit.Part(model, "SouthDoorTransom", Vector3.new(doorW + 0.4, transomH, wallT),
		cf * CFrame.new(0, 0.8 + doorH + transomH * 0.5, southZ), P.PlasterCold, Enum.Material.Concrete)

	-- Moldura de pedra do portal e folha de madeira ABERTA para dentro (65°)
	ArchKit.Part(model, "DoorJamb_L", Vector3.new(1.1, doorH + 0.6, wallT + 0.7),
		cf * CFrame.new(-doorW * 0.5 - 0.45, 0.8 + doorH * 0.5, southZ), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "DoorJamb_R", Vector3.new(1.1, doorH + 0.6, wallT + 0.7),
		cf * CFrame.new(doorW * 0.5 + 0.45, 0.8 + doorH * 0.5, southZ), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "DoorLintel", Vector3.new(doorW + 3.0, 1.3, wallT + 1.0),
		cf * CFrame.new(0, 0.8 + doorH + 0.55, southZ), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "DoorCanopy", Vector3.new(doorW + 4.4, 0.9, 4.2),
		cf * CFrame.new(0, 0.8 + doorH + 1.6, southZ + 2.2), P.RoofSlate, Enum.Material.Slate)

	-- Folha da porta aberta girada para dentro na dobradiça esquerda (não bloqueia a passagem!)
	local hingeCF = cf * CFrame.new(-doorW * 0.5 + 0.25, 0.8 + doorH * 0.5, southZ - wallT * 0.45)
	ArchKit.Part(model, "OpenFrontDoorLeaf", Vector3.new(doorW - 0.4, doorH - 0.3, 0.55),
		hingeCF * CFrame.Angles(0, math.rad(68), 0) * CFrame.new((doorW - 0.4) * 0.5, 0, 0), P.WoodDark, Enum.Material.WoodPlanks)

	-- Degraus de pedra saindo da porta aberta diretamente até a rua pavimentada
	for s = 1, 3 do
		ArchKit.Part(model, "EntryStep_" .. s, Vector3.new(doorW + 2.4 + s * 0.8, 0.9, 2.0),
			cf * CFrame.new(0, 0.45 - (s - 1) * 0.55, D * 0.5 + 1.2 + (s - 1) * 1.9), P.StoneMid, Enum.Material.Cobblestone)
	end

	-- PAREDE NORTE (-Z): JANELA PANORÂMICA ENQUADRANDO A GRANDE CATEDRAL AO LONGE
	local winW = 12.0
	local winSillH = 3.8
	local winH = 6.8
	local northZ = -D * 0.5 + wallT * 0.5
	local northSideW = (W - winW) * 0.5

	for _, sx in ipairs({ -1, 1 }) do
		local segX = sx * (winW * 0.5 + northSideW * 0.5)
		ArchKit.Part(model, "NorthWallBase", Vector3.new(northSideW, 4.0, wallT),
			cf * CFrame.new(segX, 2.8, northZ), P.StoneMid, Enum.Material.Cobblestone)
		ArchKit.Part(model, "NorthWallUpper", Vector3.new(northSideW, wallH - 4.0, wallT),
			cf * CFrame.new(segX, 4.8 + (wallH - 4.0) * 0.5, northZ), P.PlasterCold, Enum.Material.Concrete)
	end
	-- Peitoril baixo e verga superior da janela da Catedral
	ArchKit.Part(model, "VistaWindowSillWall", Vector3.new(winW + 0.4, winSillH, wallT),
		cf * CFrame.new(0, 0.8 + winSillH * 0.5, northZ), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "VistaWindowSillLedge", Vector3.new(winW + 1.6, 0.65, wallT + 1.2),
		cf * CFrame.new(0, 0.8 + winSillH + 0.1, northZ), P.WoodDark, Enum.Material.Wood)
	local northHeaderH = wallH - (winSillH + winH)
	ArchKit.Part(model, "VistaWindowHeader", Vector3.new(winW + 0.4, northHeaderH, wallT),
		cf * CFrame.new(0, 0.8 + winSillH + winH + northHeaderH * 0.5, northZ), P.PlasterCold, Enum.Material.Concrete)

	-- Moldura e caixilhos delicados da janela + vidro cristalino para ver a silhueta da Grande Catedral
	ArchKit.Part(model, "VistaFrameL", Vector3.new(0.6, winH, wallT + 0.4),
		cf * CFrame.new(-winW * 0.5, 0.8 + winSillH + winH * 0.5, northZ), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "VistaFrameR", Vector3.new(0.6, winH, wallT + 0.4),
		cf * CFrame.new(winW * 0.5, 0.8 + winSillH + winH * 0.5, northZ), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "VistaMullionCenter", Vector3.new(0.35, winH, 0.55),
		cf * CFrame.new(0, 0.8 + winSillH + winH * 0.5, northZ), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "VistaMullionBar", Vector3.new(winW, 0.3, 0.5),
		cf * CFrame.new(0, 0.8 + winSillH + winH * 0.62, northZ), P.WoodDark, Enum.Material.Wood)
	-- Vidro translúcido (colisão ativa para segurança, transparência alta para enquadramento limpo)
	ArchKit.Part(model, "VistaCathedralGlass", Vector3.new(winW - 0.5, winH - 0.3, 0.25),
		cf * CFrame.new(0, 0.8 + winSillH + winH * 0.5, northZ), P.MarblePale, Enum.Material.Glass, 0.82)

	-- PAREDE OESTE (-X): PAREDE SÓLIDA COM LAREIRA DE PEDRA
	local westX = -W * 0.5 + wallT * 0.5
	ArchKit.Part(model, "WestWallBase", Vector3.new(wallT, 4.0, D - wallT * 2),
		cf * CFrame.new(westX, 2.8, 0), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "WestWallUpper", Vector3.new(wallT, wallH - 4.0, D - wallT * 2),
		cf * CFrame.new(westX, 4.8 + (wallH - 4.0) * 0.5, 0), P.PlasterCold, Enum.Material.Concrete)

	-- LAREIRA DE PEDRA detalhada encostada na parede Oeste
	local fpX = -W * 0.5 + wallT + 1.8
	ArchKit.Part(model, "FireplaceHearth", Vector3.new(4.8, 0.7, 9.6),
		cf * CFrame.new(fpX + 0.5, 1.15, -1.0), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "FireplaceJamb_N", Vector3.new(3.4, 6.2, 1.8),
		cf * CFrame.new(fpX, 4.2, -4.4), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "FireplaceJamb_S", Vector3.new(3.4, 6.2, 1.8),
		cf * CFrame.new(fpX, 4.2, 2.4), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "FireplaceBack", Vector3.new(1.2, 6.2, 5.2),
		cf * CFrame.new(fpX - 1.2, 4.2, -1.0), P.StoneDark, Enum.Material.Basalt)
	ArchKit.Part(model, "FireplaceMantel", Vector3.new(4.2, 1.1, 9.4),
		cf * CFrame.new(fpX + 0.3, 7.6, -1.0), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "FireplaceBreast", Vector3.new(3.0, wallH - 6.8, 6.4),
		cf * CFrame.new(fpX - 0.3, 8.1 + (wallH - 6.8) * 0.5, -1.0), P.StoneMid, Enum.Material.Cobblestone)
	-- Chaminé externa atravessando o telhado
	ArchKit.Part(model, "StarterChimney", Vector3.new(3.8, 15.0, 4.4),
		cf * CFrame.new(westX + 0.4, wallH + 6.5, -1.0), P.StoneDark, Enum.Material.Brick)
	ArchKit.Part(model, "StarterChimneyCap", Vector3.new(4.6, 0.9, 5.2),
		cf * CFrame.new(westX + 0.4, wallH + 14.3, -1.0), P.StoneMid, Enum.Material.Slate)
	-- Lenha e brasa quente discreta na lareira
	ArchKit.Cylinder(model, "FirewoodLog1", Vector3.new(3.4, 0.8, 0.8),
		cf * CFrame.new(fpX + 0.1, 1.9, -1.0) * CFrame.Angles(0, math.rad(78), 0), P.BarkDark, Enum.Material.Wood)
	ArchKit.Cylinder(model, "FirewoodLog2", Vector3.new(3.0, 0.75, 0.75),
		cf * CFrame.new(fpX + 0.3, 2.2, -0.7) * CFrame.Angles(0, math.rad(106), 0), P.BarkDark, Enum.Material.Wood)
	local ember = ArchKit.Part(model, "LanternGlow", Vector3.new(1.4, 0.55, 2.4),
		cf * CFrame.new(fpX + 0.15, 1.8, -1.0), P.LanternWarm, Enum.Material.SmoothPlastic, 0.15)
	local hearthLight = Instance.new("PointLight")
	hearthLight.Color = P.LanternWarm
	hearthLight.Brightness = 0.85
	hearthLight.Range = 22
	hearthLight.Shadows = false
	hearthLight.Parent = ember

	-- PAREDE LESTE (+X): JANELA LATERAL + ESTANTE DE LIVROS
	local eastX = W * 0.5 - wallT * 0.5
	local sideWinZ = -5.5
	local sideWinW = 5.0
	local sideWinH = 5.2
	-- Segmento Sul da parede Leste (onde fica a estante)
	ArchKit.Part(model, "EastWallSouthBase", Vector3.new(wallT, 4.0, 14.0),
		cf * CFrame.new(eastX, 2.8, 4.5), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "EastWallSouthUpper", Vector3.new(wallT, wallH - 4.0, 14.0),
		cf * CFrame.new(eastX, 4.8 + (wallH - 4.0) * 0.5, 4.5), P.PlasterCold, Enum.Material.Concrete)
	-- Segmento Norte da parede Leste (após a janela)
	ArchKit.Part(model, "EastWallNorthBase", Vector3.new(wallT, 4.0, 5.4),
		cf * CFrame.new(eastX, 2.8, -10.5), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "EastWallNorthUpper", Vector3.new(wallT, wallH - 4.0, 5.4),
		cf * CFrame.new(eastX, 4.8 + (wallH - 4.0) * 0.5, -10.5), P.PlasterCold, Enum.Material.Concrete)
	-- Peitoril e verga da janela Leste
	ArchKit.Part(model, "EastWinSill", Vector3.new(wallT, 4.0, sideWinW + 0.6),
		cf * CFrame.new(eastX, 2.8, sideWinZ), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "EastWinHeader", Vector3.new(wallT, wallH - 4.0 - sideWinH, sideWinW + 0.6),
		cf * CFrame.new(eastX, 4.8 + sideWinH + (wallH - 4.0 - sideWinH) * 0.5, sideWinZ), P.PlasterCold, Enum.Material.Concrete)
	ArchKit.Part(model, "EastWinGlass", Vector3.new(0.25, sideWinH, sideWinW),
		cf * CFrame.new(eastX, 4.8 + sideWinH * 0.5, sideWinZ), P.WindowAmber, Enum.Material.Glass, 0.72)

	-- ESTANTE DE LIVROS encostada na parede Leste (Z = +3.5)
	local bsX = W * 0.5 - wallT - 1.3
	local bsZ = 3.5
	ArchKit.Part(model, "BookshelfBack", Vector3.new(0.4, 9.2, 8.0), cf * CFrame.new(bsX + 0.9, 5.4, bsZ), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "BookshelfSideN", Vector3.new(2.0, 9.2, 0.5), cf * CFrame.new(bsX, 5.4, bsZ - 3.85), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "BookshelfSideS", Vector3.new(2.0, 9.2, 0.5), cf * CFrame.new(bsX, 5.4, bsZ + 3.85), P.WoodDark, Enum.Material.Wood)
	local bookPalette: { Color3 } = {
		P.StoneAncient, P.RoofTealOld, P.BronzeAged, P.WoodDark, P.StoneSlate, Color3.fromRGB(98, 56, 52),
	}
	for shelf = 0, 4 do
		local sy = 1.2 + shelf * 2.15
		ArchKit.Part(model, "BookshelfBoard_" .. shelf, Vector3.new(2.0, 0.35, 7.6), cf * CFrame.new(bsX, sy, bsZ), P.WoodWeathered, Enum.Material.Wood)
		if shelf < 4 then
			for b = 1, 5 do
				local bz = bsZ - 2.8 + (b - 1) * 1.35
				local bh = 1.15 + ((shelf * 5 + b) % 3) * 0.22
				local bCol = bookPalette[((shelf * 3 + b) % #bookPalette) + 1]
				ArchKit.Part(model, "Book_" .. shelf .. "_" .. b, Vector3.new(1.2, bh, 0.85),
					cf * CFrame.new(bsX + 0.1, sy + 0.18 + bh * 0.5, bz), bCol, Enum.Material.SmoothPlastic)
			end
		end
	end

	-- MESA DE MADEIRA + 2 CADEIRAS + PERGAMINHO (lado leste-central, deixando passagem livre)
	local tblX, tblZ = 5.2, -4.5
	ArchKit.Part(model, "TableTop", Vector3.new(6.4, 0.55, 4.2), cf * CFrame.new(tblX, 3.8, tblZ), P.WoodWeathered, Enum.Material.WoodPlanks)
	for _, lx in ipairs({ -2.7, 2.7 }) do
		for _, lz in ipairs({ -1.7, 1.7 }) do
			ArchKit.Part(model, "TableLeg", Vector3.new(0.45, 3.0, 0.45), cf * CFrame.new(tblX + lx, 2.3, tblZ + lz), P.WoodDark, Enum.Material.Wood)
		end
	end
	-- Pergaminho e tinteiro sobre a mesa
	ArchKit.Part(model, "ParchmentScroll", Vector3.new(1.8, 0.1, 1.3),
		cf * CFrame.new(tblX - 0.8, 4.12, tblZ + 0.2) * CFrame.Angles(0, 0.18, 0), P.PlasterCold, Enum.Material.SmoothPlastic)
	-- Cadeira de madeira próxima à mesa
	ArchKit.Part(model, "ChairSeat", Vector3.new(2.0, 0.35, 2.0), cf * CFrame.new(tblX - 4.2, 2.4, tblZ), P.WoodDark, Enum.Material.Wood)
	ArchKit.Part(model, "ChairBack", Vector3.new(0.35, 2.4, 2.0), cf * CFrame.new(tblX - 5.05, 3.7, tblZ), P.WoodDark, Enum.Material.Wood)
	for _, cx in ipairs({ -0.8, 0.8 }) do
		for _, cz in ipairs({ -0.8, 0.8 }) do
			ArchKit.Part(model, "ChairLeg", Vector3.new(0.28, 1.6, 0.28), cf * CFrame.new(tblX - 4.2 + cx, 1.6, tblZ + cz), P.WoodDark, Enum.Material.Wood)
		end
	end

	-- TAPETE TECIDO NO CENTRO DA SALA (CanCollide = false para caminhar suavemente)
	local rugBase = ArchKit.Part(model, "WovenRug", Vector3.new(10.5, 0.16, 8.5),
		cf * CFrame.new(-0.5, 0.88, 0.8), P.RoofTealOld, Enum.Material.Fabric)
	rugBase.CanCollide = false
	local rugInner = ArchKit.Part(model, "WovenRugTrim", Vector3.new(8.2, 0.18, 6.2),
		cf * CFrame.new(-0.5, 0.89, 0.8), P.StoneAncient, Enum.Material.Fabric)
	rugInner.CanCollide = false

	-- LANTERNA QUENTE DISCRETA (pendente em corrente de ferro do caibro central + lanterna de mesa)
	ArchKit.Part(model, "LanternChain", Vector3.new(0.18, 4.2, 0.18),
		cf * CFrame.new(0.5, wallH - 1.8, -0.5), P.IronDark, Enum.Material.Metal)
	ArchKit.Part(model, "LanternHousingTop", Vector3.new(1.4, 0.45, 1.4),
		cf * CFrame.new(0.5, wallH - 4.0, -0.5), P.IronDark, Enum.Material.Metal)
	local roomBulb = ArchKit.Part(model, "LanternGlow", Vector3.new(0.95, 1.35, 0.95),
		cf * CFrame.new(0.5, wallH - 4.85, -0.5), P.LanternWarm, Enum.Material.SmoothPlastic, 0.12)
	local roomLight = Instance.new("PointLight")
	roomLight.Color = P.LanternWarm
	roomLight.Brightness = 1.05
	roomLight.Range = 28
	roomLight.Shadows = false
	roomLight.Parent = roomBulb
	ArchKit.Part(model, "LanternHousingBot", Vector3.new(1.2, 0.3, 1.2),
		cf * CFrame.new(0.5, wallH - 5.6, -0.5), P.IronDark, Enum.Material.Metal)

	-- TETO INTERNO (vigas expostas) + EMPAENAS TRIANGULARES + TELHADO INCLINADO DE DUAS ÁGUAS
	local ceilingY = wallH + 0.8
	ArchKit.Part(model, "CeilingDeck", Vector3.new(W - 0.6, 0.7, D - 0.6),
		cf * CFrame.new(0, ceilingY, 0), P.WoodDark, Enum.Material.WoodPlanks)
	for bz = -D * 0.36, D * 0.36, D * 0.24 do
		ArchKit.Part(model, "CeilingBeam", Vector3.new(W - 1.2, 1.0, 0.9),
			cf * CFrame.new(0, ceilingY - 0.7, bz), P.WoodDark, Enum.Material.Wood)
	end

	local roofH = 9.5
	local roofBaseCF = cf * CFrame.new(0, ceilingY + 0.35, 0)
	-- Fechamento triangular das duas empenas (Norte e Sul) para o telhado não ter frestas
	for _, sz in ipairs({ -1, 1 }) do
		local gz = sz * (D * 0.5 - 0.7)
		ArchKit.Wedge(model, "GableFill_L", Vector3.new(1.2, roofH, W * 0.5),
			roofBaseCF * CFrame.new(-W * 0.25, roofH * 0.5, gz) * CFrame.Angles(0, math.pi * 0.5, 0), P.PlasterCold, Enum.Material.Concrete)
		ArchKit.Wedge(model, "GableFill_R", Vector3.new(1.2, roofH, W * 0.5),
			roofBaseCF * CFrame.new(W * 0.25, roofH * 0.5, gz) * CFrame.Angles(0, -math.pi * 0.5, 0), P.PlasterCold, Enum.Material.Concrete)
	end
	ArchKit.BuildGableRoof(model, roofBaseCF, W, D, roofH, P.RoofSlate, Enum.Material.Slate)

	-- Pequena mureta de jardim ao Norte para emoldurar a vista da Catedral + lanterna de porta fora da casa
	ArchKit.Part(model, "GardenWall_W", Vector3.new(1.4, 2.8, 12), cf * CFrame.new(-W * 0.5 + 1.0, 1.4, -D * 0.5 - 6.0), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Part(model, "GardenWall_E", Vector3.new(1.4, 2.8, 12), cf * CFrame.new(W * 0.5 - 1.0, 1.4, -D * 0.5 - 6.0), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.AddLantern(model, (cf * CFrame.new(doorW * 0.5 + 3.2, 0.2, D * 0.5 + 4.5)).Position, 9.5, false)

	-- SPAWNLOCATION INVISÍVEL POSICIONADO CORRETAMENTE DENTRO DA SALA (olhando para a janela da Catedral!)
	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "SpawnInicial_Despertar"
	spawnLoc.Anchored = true
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Duration = 0
	spawnLoc.Neutral = true
	spawnLoc.Size = Vector3.new(6, 1, 6)
	-- Posicionado sobre o tapete no centro da sala; sua frente (-Z) olha direto para a janela da Grande Catedral!
	spawnLoc.CFrame = cf * CFrame.new(-0.5, 1.35, 1.2)
	-- Remove o Decal padrão branco do SpawnLocation para manter o tapete limpo
	spawnLoc:ClearAllChildren()
	spawnLoc.Parent = model

	model.PrimaryPart = floorPart
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)

	-- Garante propriedades críticas do SpawnLocation e do tapete após otimização
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Duration = 0
	rugBase.CanCollide = false
	rugInner.CanCollide = false

	stepYield()
	return true
end

-- ============================================================================
-- 2. DISTRITO DAS CATEDRAIS & MONUMENTOS (HORIZONTE DE 280–420 STUDS)
-- ============================================================================
local function buildMonuments(parent: Folder): number
	local built = 0
	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
		marginStuds = 12,
	}

	-- 3 Catedrais / Basílicas Monumentais (visíveis de toda a região)
	local cathedrals = {
		{ name = "Grande_Catedral_Despertar", x = -900,  z = 820, yaw = 0.0,   scale = 1.45, stone = P.StoneLight,   roof = P.RoofSlate   },
		{ name = "Basilica_Vigilia_Oeste",    x = -1480, z = 780, yaw = 0.18,  scale = 1.12, stone = P.StoneMid,     roof = P.RoofTealOld },
		{ name = "Catedral_Crepusculo_Leste", x = -340,  z = 720, yaw = -0.20, scale = 1.15, stone = P.StoneAncient, roof = P.RoofCharcoal },
	}

	for _, c in ipairs(cathedrals) do
		local m = ArchKit.BuildCathedral(parent, c.name, Vector3.new(c.x, 0, c.z), c.yaw, c.scale, c.stone, c.roof, opts)
		if m then
			built += 1
		end
		stepYield()
	end

	-- 3 Torres-Farol Monumentais (altura total com pináculo e agulha: 298 a 408 studs)
	local towers = {
		{ name = "TorreFarol_Alvorecer",    x = -620,  z = 620,  baseW = 36, height = 295, stone = P.MarblePale,   roof = P.RoofTealOld  },
		{ name = "TorreFarol_VigiliaOeste", x = -1200, z = 620,  baseW = 32, height = 248, stone = P.StoneLight,   roof = P.RoofSlate    },
		{ name = "TorreFarol_CanalSul",     x = -1520, z = 1940, baseW = 30, height = 215, stone = P.StoneMid,     roof = P.RoofCharcoal },
	}

	for _, t in ipairs(towers) do
		local m, analysis = ArchKit.BuildMonumentalTower(parent, t.name, Vector3.new(t.x, 0, t.z), t.baseW, t.height, t.stone, t.roof, true, opts)
		if m then
			-- Farol espiritual discreto no campanário superior (referência visual à distância)
			local beaconY = analysis.recommendedFloorY + t.height * 0.88
			local beacon = ArchKit.Part(m, "LanternGlow", Vector3.new(t.baseW * 0.34, 6, t.baseW * 0.34),
				CFrame.new(t.x, beaconY, t.z), P.WindowSpirit, Enum.Material.SmoothPlastic, 0.15)
			beacon.CanCollide = false
			local pl = Instance.new("PointLight")
			pl.Color = P.WindowSpirit
			pl.Brightness = 1.2
			pl.Range = 60
			pl.Shadows = false
			pl.Parent = beacon
			built += 1
		end
		stepYield()
	end

	return built
end

-- ============================================================================
-- 3. DISTRITO PÚBLICO & PRAÇAS MONUMENTAIS
-- ============================================================================
local function buildPublicDistrict(parent: Folder): (number, number)
	local plazasBuilt = 0
	local civicBuilt = 0

	-- 4 Praças Monumentais (estátuas ancestrais e fontes espirituais ciano)
	local plazas = {
		{ name = "Praca_Despertar_Central", x = -900,  z = 1085, radius = 72, hasStatue = true,  spiritWater = false },
		{ name = "Praca_FontesCiano",       x = -540,  z = 960,  radius = 56, hasStatue = false, spiritWater = true  },
		{ name = "Praca_Vigilia_Oeste",     x = -1340, z = 1020, radius = 50, hasStatue = false, spiritWater = true  },
		{ name = "Praca_Mercado_Sul",       x = -660,  z = 2060, radius = 54, hasStatue = true,  spiritWater = false },
	}

	for _, pl in ipairs(plazas) do
		ArchKit.BuildMonumentalPlaza(parent, pl.name, Vector3.new(pl.x, 0, pl.z), pl.radius, pl.hasStatue, pl.spiritWater)
		-- Registra a praça no TopoValidator para nenhum edifício posterior invadir o largo
		TopoValidator.RegisterFootprint(pl.name, pl.x, pl.z, pl.radius * 2, pl.radius * 2)
		plazasBuilt += 1
		stepYield()
	end

	-- 10 Edifícios Públicos & Culturais (Prefeitura, Grande Biblioteca, Arquivos, Tribunal, Claustros)
	local civicSpecs: { BuildingSpec } = {
		{ name = "Prefeitura_Capital",   x = -520,  z = 810,  yaw = 0.0,   width = 48, depth = 34, stories = 3, styleIndex = 1 },
		{ name = "Biblioteca_Ancestral", x = -1170, z = 940,  yaw = 0.0,   width = 50, depth = 36, stories = 3, styleIndex = 2 },
		{ name = "Casa_Arquivos",        x = -680,  z = 960,  yaw = 0.0,   width = 38, depth = 28, stories = 2, styleIndex = 3 },
		{ name = "Tribunal_Pedras",      x = -1140, z = 1070, yaw = 0.0,   width = 40, depth = 30, stories = 3, styleIndex = 1 },
		{ name = "Salao_Sabios",         x = -650,  z = 1100, yaw = 0.0,   width = 38, depth = 28, stories = 2, styleIndex = 2 },
		{ name = "Observatorio_Norte",   x = -1040, z = 620,  yaw = 0.0,   width = 34, depth = 34, stories = 3, styleIndex = 2 },
		{ name = "Claustro_Oeste",       x = -1660, z = 860,  yaw = 0.15,  width = 42, depth = 30, stories = 2, styleIndex = 3 },
		{ name = "Claustro_Norte",       x = -1360, z = 580,  yaw = 0.0,   width = 44, depth = 30, stories = 2, styleIndex = 1 },
		{ name = "Albergue_Peregrinos",  x = -340,  z = 930,  yaw = -0.20, width = 40, depth = 28, stories = 2, styleIndex = 3 },
		{ name = "Curia_Leste",          x = -160,  z = 800,  yaw = -0.25, width = 38, depth = 28, stories = 3, styleIndex = 1 },
	}

	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
	}

	for _, b in ipairs(civicSpecs) do
		local style = CIVIC_STYLES[((b.styleIndex - 1) % #CIVIC_STYLES) + 1]
		local m = ArchKit.BuildDetailedBuilding(parent, b.name, Vector3.new(b.x, 0, b.z), b.yaw, b.width, b.depth, b.stories, style, opts)
		if m then
			civicBuilt += 1
		end
		stepYield()
	end

	return plazasBuilt, civicBuilt
end

-- ============================================================================
-- 4. SETOR RIBEIRINHO DO CANAL: PONTES MONUMENTAIS, CAIS E ARMAZÉNS
-- ============================================================================
local function buildRiversideAndBridges(parent: Folder): (number, number, number)
	local bridgesBuilt = 0
	local quaysBuilt = 0
	local riversideBuildingsBuilt = 0

	-- 3 Pontes Monumentais em Arco atravessando o canal espiritual ciano (RioOesteFloresta)
	local bridges = {
		{ name = "Ponte_Central_Despertar", a = Vector3.new(-880, 0, 1280),  b = Vector3.new(-720, 0, 1820),  width = 28, color = P.StoneMid   },
		{ name = "Ponte_Oeste_Alvorecer",   a = Vector3.new(-1420, 0, 1140), b = Vector3.new(-1540, 0, 1660), width = 22, color = P.StoneLight },
		{ name = "Ponte_Leste_Mercadores",  a = Vector3.new(-360, 0, 1080),  b = Vector3.new(-200, 0, 1620),  width = 24, color = P.StoneSlate },
	}

	for _, br in ipairs(bridges) do
		ArchKit.BuildMonumentalBridge(parent, br.name, br.a, br.b, br.width, br.color)
		-- Protege as cabeceiras da ponte no registro de footprints
		TopoValidator.RegisterFootprint(br.name .. "_N", br.a.X, br.a.Z, br.width + 12, 36)
		TopoValidator.RegisterFootprint(br.name .. "_S", br.b.X, br.b.Z, br.width + 12, 36)
		bridgesBuilt += 1
		stepYield()
	end

	-- 4 Cais / Mirantes de Pedra com pilares até o leito, balaustradas, amarrações e lanternas ciano
	local quays = {
		{ name = "Cais_Norte_Central", x = -1020, z = 1260, yaw = -0.22, w = 64, d = 18 },
		{ name = "Cais_Sul_Central",   x = -880,  z = 1790, yaw = 0.28,  w = 66, d = 18 },
		{ name = "Cais_Oeste_Sul",     x = -1390, z = 1730, yaw = -0.26, w = 54, d = 16 },
		{ name = "Cais_Leste_Sul",     x = -340,  z = 1610, yaw = 0.42,  w = 56, d = 16 },
	}

	for _, q in ipairs(quays) do
		local qModel = Instance.new("Model")
		qModel.Name = q.name
		local yTop = TerrainMath.SamplePoint(q.x, q.z)
		local deckY = math.max(yTop + 1.5, 58)
		local pierBottom = 26
		local wallH = deckY - pierBottom
		local qCF = CFrame.new(q.x, deckY, q.z) * CFrame.Angles(0, q.yaw, 0)

		-- Corpo maciço do cais descendo abaixo do leito
		ArchKit.Part(qModel, "QuayWall", Vector3.new(q.w, wallH, q.d),
			qCF * CFrame.new(0, -wallH * 0.5, 0), P.StoneDark, Enum.Material.Cobblestone)
		ArchKit.Part(qModel, "QuayDeck", Vector3.new(q.w + 2, 1.4, q.d + 2),
			qCF * CFrame.new(0, 0.7, 0), P.StoneMid, Enum.Material.Slate)

		-- Cabeços de amarração em bronze/ferro e lanternas ciano ao longo do cais
		for i = -2, 2 do
			local bx = i * (q.w * 0.2)
			ArchKit.Cylinder(qModel, "MooringBollard", Vector3.new(2.8, 1.8, 1.8),
				qCF * CFrame.new(bx, 2.2, q.d * 0.4) * CFrame.Angles(0, 0, math.pi * 0.5), P.IronDark, Enum.Material.Metal)
			if i == -2 or i == 0 or i == 2 then
				ArchKit.AddLantern(qModel, (qCF * CFrame.new(bx, 1.4, -q.d * 0.36)).Position, 9.5, true)
			end
		end

		-- Passarela de madeira projetada sobre a borda do canal
		ArchKit.Part(qModel, "WoodenJetty", Vector3.new(12, 1.0, 14),
			qCF * CFrame.new(0, -1.8, q.d * 0.5 + 6.5), P.WoodDark, Enum.Material.WoodPlanks)
		for _, sx in ipairs({ -4.8, 4.8 }) do
			ArchKit.Cylinder(qModel, "JettyPiling", Vector3.new(wallH, 1.8, 1.8),
				qCF * CFrame.new(sx, -wallH * 0.5 - 1.5, q.d * 0.5 + 12) * CFrame.Angles(0, 0, math.pi * 0.5), P.WoodDark, Enum.Material.Wood)
		end

		qModel.Parent = parent
		WorkspaceOrganizer.OptimizeModel(qModel, false, false)
		quaysBuilt += 1
		stepYield()
	end

	-- 2 Escadarias Ribeirinhas conectando passeios elevados às margens do canal
	ArchKit.BuildMonumentalStaircase(parent, "Escadaria_Cais_Norte", Vector3.new(-1020, 0, 1285), Vector3.new(-1020, 0, 1225), 14, P.StoneMid)
	ArchKit.BuildMonumentalStaircase(parent, "Escadaria_Cais_Sul",   Vector3.new(-880, 0, 1765),  Vector3.new(-880, 0, 1825),  14, P.StoneMid)

	-- 6 Construções Ribeirinhas (Armazéns do Canal, Casa do Barqueiro, Capitania Fluvial)
	local riversideSpecs: { BuildingSpec } = {
		{ name = "Armazem_Canal_SW1", x = -1660, z = 1740, yaw = -0.25, width = 32, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Armazem_Canal_SW2", x = -1780, z = 1700, yaw = -0.25, width = 30, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Casa_Barqueiro_S",  x = -540,  z = 1760, yaw = 0.35,  width = 28, depth = 20, stories = 2, styleIndex = 1 },
		{ name = "Armazem_Canal_SE1", x = -420,  z = 1720, yaw = 0.38,  width = 30, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Armazem_Canal_SE2", x = -310,  z = 1690, yaw = 0.38,  width = 28, depth = 20, stories = 2, styleIndex = 1 },
		{ name = "Capitania_Norte",   x = -1120, z = 1180, yaw = -0.20, width = 32, depth = 22, stories = 2, styleIndex = 2 },
	}

	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
	}

	for _, b in ipairs(riversideSpecs) do
		local style = RIVERSIDE_STYLES[((b.styleIndex - 1) % #RIVERSIDE_STYLES) + 1]
		local m = ArchKit.BuildDetailedBuilding(parent, b.name, Vector3.new(b.x, 0, b.z), b.yaw, b.width, b.depth, b.stories, style, opts)
		if m then
			riversideBuildingsBuilt += 1
		end
		stepYield()
	end

	return bridgesBuilt, quaysBuilt, riversideBuildingsBuilt
end

-- ============================================================================
-- 5. BAIRRO RESIDENCIAL BAIXO (36 CASAS AO REDOR DA CASA INICIAL DO JOGADOR)
-- ============================================================================
local function buildResidentialDistrict(parent: Folder): number
	local built = 0
	local specs: { BuildingSpec } = {
		-- Fileira da Rua do Despertar (mesmo alinhamento da Casa Inicial, deixando (-1040, 2060) livre)
		{ name = "Casa_Res_01", x = -1120, z = 2060, yaw = 0.0,     width = 24, depth = 20, stories = 2, styleIndex = 1 },
		{ name = "Casa_Res_02", x = -1200, z = 2060, yaw = 0.0,     width = 26, depth = 22, stories = 1, styleIndex = 2 },
		{ name = "Casa_Res_03", x = -1280, z = 2060, yaw = 0.0,     width = 22, depth = 20, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_04", x = -1360, z = 2060, yaw = 0.0,     width = 28, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Casa_Res_05", x = -1440, z = 2060, yaw = 0.0,     width = 24, depth = 20, stories = 1, styleIndex = 4 },
		{ name = "Casa_Res_06", x = -1620, z = 2060, yaw = 0.0,     width = 26, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Casa_Res_07", x = -1720, z = 2060, yaw = 0.0,     width = 24, depth = 20, stories = 1, styleIndex = 3 },
		{ name = "Casa_Res_08", x = -1820, z = 2060, yaw = 0.10,    width = 24, depth = 20, stories = 2, styleIndex = 1 },

		-- Lado Sul da Rua do Despertar (voltadas para Norte / rua central)
		{ name = "Casa_Res_09", x = -1040, z = 2170, yaw = math.pi, width = 26, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Casa_Res_10", x = -1130, z = 2170, yaw = math.pi, width = 24, depth = 20, stories = 1, styleIndex = 1 },
		{ name = "Casa_Res_11", x = -1220, z = 2170, yaw = math.pi, width = 28, depth = 22, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_12", x = -1310, z = 2170, yaw = math.pi, width = 22, depth = 20, stories = 1, styleIndex = 4 },
		{ name = "Casa_Res_13", x = -1400, z = 2170, yaw = math.pi, width = 26, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Casa_Res_14", x = -1490, z = 2170, yaw = math.pi, width = 24, depth = 20, stories = 2, styleIndex = 1 },
		{ name = "Casa_Res_15", x = -1590, z = 2170, yaw = math.pi, width = 28, depth = 22, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_16", x = -1690, z = 2170, yaw = math.pi, width = 24, depth = 20, stories = 1, styleIndex = 2 },
		{ name = "Casa_Res_17", x = -1790, z = 2170, yaw = math.pi, width = 26, depth = 20, stories = 2, styleIndex = 4 },

		-- Travessas Residenciais Sul (becos estreitos e quintais antigos)
		{ name = "Casa_Res_18", x = -1050, z = 2310, yaw = 0.0,     width = 26, depth = 22, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_19", x = -1150, z = 2310, yaw = 0.0,     width = 24, depth = 20, stories = 1, styleIndex = 1 },
		{ name = "Casa_Res_20", x = -1250, z = 2310, yaw = 0.0,     width = 28, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Casa_Res_21", x = -1350, z = 2310, yaw = 0.0,     width = 24, depth = 20, stories = 2, styleIndex = 4 },
		{ name = "Casa_Res_22", x = -1450, z = 2310, yaw = 0.0,     width = 26, depth = 22, stories = 1, styleIndex = 1 },
		{ name = "Casa_Res_23", x = -1560, z = 2310, yaw = 0.0,     width = 24, depth = 20, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_24", x = -1670, z = 2310, yaw = 0.0,     width = 26, depth = 20, stories = 2, styleIndex = 2 },
		{ name = "Casa_Res_25", x = -1080, z = 2440, yaw = math.pi, width = 26, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Casa_Res_26", x = -1190, z = 2440, yaw = math.pi, width = 28, depth = 22, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_27", x = -1300, z = 2440, yaw = math.pi, width = 24, depth = 20, stories = 1, styleIndex = 2 },
		{ name = "Casa_Res_28", x = -1410, z = 2440, yaw = math.pi, width = 26, depth = 22, stories = 2, styleIndex = 4 },
		{ name = "Casa_Res_29", x = -1530, z = 2440, yaw = math.pi, width = 24, depth = 20, stories = 1, styleIndex = 1 },

		-- Fileira Oeste-Norte (respeitando o corredor visual livre diante da Casa Inicial)
		{ name = "Casa_Res_30", x = -1140, z = 1930, yaw = 0.0,     width = 24, depth = 20, stories = 1, styleIndex = 2 },
		{ name = "Casa_Res_31", x = -1240, z = 1930, yaw = 0.0,     width = 26, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Casa_Res_32", x = -1340, z = 1930, yaw = 0.0,     width = 24, depth = 20, stories = 2, styleIndex = 3 },
		{ name = "Casa_Res_33", x = -1430, z = 1920, yaw = 0.0,     width = 24, depth = 20, stories = 1, styleIndex = 4 },
		{ name = "Casa_Res_34", x = -1640, z = 1920, yaw = 0.0,     width = 26, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Casa_Res_35", x = -1750, z = 1900, yaw = 0.0,     width = 24, depth = 20, stories = 2, styleIndex = 2 },
		{ name = "Casa_Res_36", x = -1850, z = 1880, yaw = 0.15,    width = 24, depth = 20, stories = 1, styleIndex = 3 },
	}

	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
	}

	for _, b in ipairs(specs) do
		local style = RESIDENTIAL_STYLES[((b.styleIndex - 1) % #RESIDENTIAL_STYLES) + 1]
		local m = ArchKit.BuildDetailedBuilding(parent, b.name, Vector3.new(b.x, 0, b.z), b.yaw, b.width, b.depth, b.stories, style, opts)
		if m then
			built += 1
		end
		stepYield()
	end

	return built
end

-- ============================================================================
-- 6. BAIRRO COMERCIAL & LOJAS (32 SOBRADOS/LOJAS + 8 TENDAS DE MERCADO)
-- ============================================================================
local function buildMarketStall(parent: Folder, name: string, centerXZ: Vector3, yawRad: number, canopyColor: Color3): boolean
	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = false,
		marginStuds = 6,
	}
	local validPos, analysis = TopoValidator.FindValidPlacement(name, centerXZ, yawRad, 14, 10, opts, 24)
	if not validPos or not analysis.approved then
		return false
	end
	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, 14, 10)

	local floorY = analysis.recommendedFloorY
	local model = Instance.new("Model")
	model.Name = name
	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, yawRad, 0)

	-- Base de pedra nivelada até o solo
	local baseH = math.max(2.0, floorY - analysis.foundationBottomY)
	ArchKit.Part(model, "StallPlinth", Vector3.new(13.6, baseH, 9.6),
		cf * CFrame.new(0, -baseH * 0.5, 0), P.StoneDark, Enum.Material.Cobblestone)

	-- 4 postes de madeira escura
	for _, sx in ipairs({ -5.8, 5.8 }) do
		for _, sz in ipairs({ -3.8, 3.8 }) do
			local postH = if sz > 0 then 8.2 else 9.6
			ArchKit.Part(model, "StallPost", Vector3.new(0.65, postH, 0.65),
				cf * CFrame.new(sx, postH * 0.5, sz), P.WoodDark, Enum.Material.Wood)
		end
	end

	-- Toldo inclinado em tecido ancestral
	ArchKit.Part(model, "StallCanopy", Vector3.new(14.0, 0.5, 10.2),
		cf * CFrame.new(0, 9.0, 0) * CFrame.Angles(math.rad(10), 0, 0), canopyColor, Enum.Material.Fabric)
	-- Balcão e caixotes de mercadorias
	ArchKit.Part(model, "StallCounter", Vector3.new(11.4, 3.2, 2.8),
		cf * CFrame.new(0, 1.6, 2.2), P.WoodWeathered, Enum.Material.WoodPlanks)
	ArchKit.Part(model, "MerchantCrate1", Vector3.new(2.2, 2.2, 2.2),
		cf * CFrame.new(-3.8, 1.1, -1.8), P.WoodDark, Enum.Material.WoodPlanks)
	ArchKit.Part(model, "MerchantCrate2", Vector3.new(1.8, 1.8, 1.8),
		cf * CFrame.new(3.6, 0.9, -2.0) * CFrame.Angles(0, 0.4, 0), P.WoodWeathered, Enum.Material.WoodPlanks)

	-- Pequena lanterna pendente na frente da barraca
	local lamp = ArchKit.Part(model, "LanternGlow", Vector3.new(0.75, 1.0, 0.75),
		cf * CFrame.new(0, 7.2, 4.2), P.LanternWarm, Enum.Material.SmoothPlastic, 0.15)
	local pl = Instance.new("PointLight")
	pl.Color = P.LanternWarm
	pl.Brightness = 0.65
	pl.Range = 16
	pl.Shadows = false
	pl.Parent = lamp

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	stepYield()
	return true
end

local function buildCommercialDistrict(parent: Folder): (number, number)
	local shopsBuilt = 0
	local stallsBuilt = 0

	local specs: { BuildingSpec } = {
		-- Avenida Comercial Oeste (entre Bairro Residencial e Mercado Sul)
		{ name = "Loja_Com_01", x = -910, z = 1890, yaw = math.pi * 0.5,  width = 28, depth = 22, stories = 3, styleIndex = 1 },
		{ name = "Loja_Com_02", x = -910, z = 1980, yaw = math.pi * 0.5,  width = 26, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Loja_Com_03", x = -910, z = 2070, yaw = math.pi * 0.5,  width = 30, depth = 24, stories = 3, styleIndex = 3 },
		{ name = "Loja_Com_04", x = -910, z = 2170, yaw = math.pi * 0.5,  width = 28, depth = 22, stories = 2, styleIndex = 4 },
		{ name = "Loja_Com_05", x = -910, z = 2270, yaw = math.pi * 0.5,  width = 30, depth = 24, stories = 3, styleIndex = 1 },
		{ name = "Loja_Com_06", x = -910, z = 2380, yaw = math.pi * 0.5,  width = 28, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Loja_Com_07", x = -910, z = 2490, yaw = math.pi * 0.5,  width = 26, depth = 22, stories = 2, styleIndex = 3 },

		-- Frente Norte do Mercado Sul (alinhada ao longo da avenida das pontes)
		{ name = "Loja_Com_08", x = -810, z = 1910, yaw = 0.0,            width = 28, depth = 22, stories = 3, styleIndex = 4 },
		{ name = "Loja_Com_09", x = -660, z = 1910, yaw = 0.0,            width = 32, depth = 24, stories = 3, styleIndex = 1 },
		{ name = "Loja_Com_10", x = -560, z = 1910, yaw = 0.0,            width = 28, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Loja_Com_11", x = -460, z = 1910, yaw = 0.0,            width = 30, depth = 24, stories = 3, styleIndex = 3 },
		{ name = "Loja_Com_12", x = -360, z = 1910, yaw = 0.0,            width = 28, depth = 22, stories = 2, styleIndex = 4 },
		{ name = "Loja_Com_13", x = -260, z = 1910, yaw = 0.0,            width = 26, depth = 22, stories = 2, styleIndex = 1 },

		-- Setor Leste das Guildas e Sobrados com Varandas
		{ name = "Loja_Com_14", x = -510, z = 2040, yaw = -math.pi * 0.5, width = 30, depth = 24, stories = 3, styleIndex = 2 },
		{ name = "Loja_Com_15", x = -410, z = 2040, yaw = 0.0,            width = 28, depth = 22, stories = 2, styleIndex = 3 },
		{ name = "Loja_Com_16", x = -310, z = 2040, yaw = 0.0,            width = 28, depth = 22, stories = 3, styleIndex = 4 },
		{ name = "Loja_Com_17", x = -220, z = 2040, yaw = -math.pi * 0.5, width = 26, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Loja_Com_18", x = -510, z = 2150, yaw = -math.pi * 0.5, width = 28, depth = 22, stories = 3, styleIndex = 2 },
		{ name = "Loja_Com_19", x = -410, z = 2150, yaw = math.pi,        width = 30, depth = 24, stories = 2, styleIndex = 1 },
		{ name = "Loja_Com_20", x = -310, z = 2150, yaw = math.pi,        width = 26, depth = 22, stories = 3, styleIndex = 3 },
		{ name = "Loja_Com_21", x = -220, z = 2150, yaw = -math.pi * 0.5, width = 26, depth = 22, stories = 2, styleIndex = 4 },

		-- Galerias Sul do Mercado (tavernas, boticários, oficinas e casas de comércio)
		{ name = "Loja_Com_22", x = -790, z = 2230, yaw = math.pi,        width = 30, depth = 24, stories = 3, styleIndex = 1 },
		{ name = "Loja_Com_23", x = -680, z = 2230, yaw = math.pi,        width = 34, depth = 24, stories = 3, styleIndex = 3 },
		{ name = "Loja_Com_24", x = -570, z = 2230, yaw = math.pi,        width = 28, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Loja_Com_25", x = -460, z = 2280, yaw = 0.0,            width = 30, depth = 24, stories = 2, styleIndex = 4 },
		{ name = "Loja_Com_26", x = -360, z = 2280, yaw = 0.0,            width = 28, depth = 22, stories = 3, styleIndex = 1 },
		{ name = "Loja_Com_27", x = -260, z = 2280, yaw = 0.0,            width = 26, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Loja_Com_28", x = -790, z = 2370, yaw = 0.0,            width = 28, depth = 22, stories = 2, styleIndex = 3 },
		{ name = "Loja_Com_29", x = -680, z = 2370, yaw = 0.0,            width = 32, depth = 24, stories = 3, styleIndex = 4 },
		{ name = "Loja_Com_30", x = -570, z = 2370, yaw = 0.0,            width = 28, depth = 22, stories = 2, styleIndex = 1 },
		{ name = "Loja_Com_31", x = -460, z = 2410, yaw = math.pi,        width = 30, depth = 22, stories = 2, styleIndex = 2 },
		{ name = "Loja_Com_32", x = -680, z = 2490, yaw = math.pi,        width = 32, depth = 24, stories = 3, styleIndex = 3 },
	}

	local opts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
	}

	for _, b in ipairs(specs) do
		local style = COMMERCIAL_STYLES[((b.styleIndex - 1) % #COMMERCIAL_STYLES) + 1]
		local m = ArchKit.BuildDetailedBuilding(parent, b.name, Vector3.new(b.x, 0, b.z), b.yaw, b.width, b.depth, b.stories, style, opts)
		if m then
			shopsBuilt += 1
		end
		stepYield()
	end

	-- 8 Tendas de Mercado em arco ao redor da Praça do Mercado Sul (-660, 2060)
	local canopyColors: { Color3 } = { P.RoofTealOld, P.StoneAncient, P.BronzeAged, P.RoofSlate }
	local marketAnglesDeg = { 24, 66, 114, 156, 204, 246, 294, 336 }
	for idx, deg in ipairs(marketAnglesDeg) do
		local rad = math.rad(deg)
		local mx = -660 + math.cos(rad) * 76
		local mz = 2060 + math.sin(rad) * 76
		local yawToCenter = math.atan2(-660 - mx, 2060 - mz)
		local col = canopyColors[((idx - 1) % #canopyColors) + 1]
		if buildMarketStall(parent, string.format("Tenda_Mercado_%02d", idx), Vector3.new(mx, 0, mz), yawToCenter, col) then
			stallsBuilt += 1
		end
	end

	return shopsBuilt, stallsBuilt
end

-- ============================================================================
-- 7. GRANDE MURALHA CONCÊNTRICA (EXTERNA COM 4 PORTÕES + INTERNA DA ACRÓPOLE)
-- ============================================================================
local function buildConcentricWalls(parent: Folder): number
	-- Anel Externo Monumental (14 vértices cercando toda a Cidade do Despertar)
	-- Portões fortificados:
	--   [1] Portão Norte   | [4] Arco Fluvial Leste | [5] Portão Leste
	--   [8] Portão Sul     | [11] Portão Oeste      | [12] Arco Fluvial Oeste
	local outerPoints: { Vector3 } = {
		Vector3.new(-1120, 0, 460),   -- 1 -> [1] Portão Norte
		Vector3.new(-680,  0, 460),   -- 2
		Vector3.new(-160,  0, 580),   -- 3
		Vector3.new(40,    0, 880),   -- 4 -> [4] Arco Fluvial Leste (sobre o canal)
		Vector3.new(20,    0, 1480),  -- 5 -> [5] Portão Leste
		Vector3.new(-80,   0, 2060),  -- 6
		Vector3.new(-340,  0, 2540),  -- 7
		Vector3.new(-720,  0, 2680),  -- 8 -> [8] Portão Sul
		Vector3.new(-1180, 0, 2680),  -- 9
		Vector3.new(-1760, 0, 2520),  -- 10
		Vector3.new(-2000, 0, 1980),  -- 11 -> [11] Portão Oeste
		Vector3.new(-2020, 0, 1460),  -- 12 -> [12] Arco Fluvial Oeste (sobre o canal)
		Vector3.new(-1960, 0, 920),   -- 13
		Vector3.new(-1620, 0, 560),   -- 14
	}
	local outerGates: { [number]: boolean } = {
		[1] = true,  -- Portão Norte
		[4] = true,  -- Arco Fluvial Leste
		[5] = true,  -- Portão Leste
		[8] = true,  -- Portão Sul
		[11] = true, -- Portão Oeste
		[12] = true, -- Arco Fluvial Oeste
	}

	ArchKit.BuildWallRing(parent, "MuralhaExterna_Despertar", outerPoints, 36, 12, P.StoneMid, outerGates)
	stepYield()

	-- Anel Interno Concêntrico (Muralha da Acrópole / Distrito das Catedrais na margem Norte)
	-- Portões fortificados abertos alinhados com as 3 pontes sobre o canal
	local innerPoints: { Vector3 } = {
		Vector3.new(-1690, 0, 620),   -- 1
		Vector3.new(-1100, 0, 520),   -- 2 -> [2] Portão Norte da Acrópole
		Vector3.new(-700,  0, 520),   -- 3
		Vector3.new(-120,  0, 660),   -- 4
		Vector3.new(-140,  0, 980),   -- 5 -> [5] Portão da Ponte Leste
		Vector3.new(-580,  0, 1140),  -- 6 -> [6] Portão da Ponte Central
		Vector3.new(-1180, 0, 1220),  -- 7 -> [7] Portão da Ponte Oeste
		Vector3.new(-1680, 0, 1040),  -- 8
	}
	local innerGates: { [number]: boolean } = {
		[2] = true, -- Portão Norte da Acrópole
		[5] = true, -- Acesso Ponte Leste
		[6] = true, -- Acesso Ponte Central
		[7] = true, -- Acesso Ponte Oeste
	}

	ArchKit.BuildWallRing(parent, "MuralhaInterna_Acropole", innerPoints, 22, 8, P.StoneSlate, innerGates)
	stepYield()

	return 2
end

-- ============================================================================
-- 8. RUAS PAVIMENTADAS EM PEDRA, BECOS ESTREITOS E LANTERNAS DE RUA
-- ============================================================================
local function buildPavedStreet(
	parent: Folder,
	name: string,
	points: { Vector3 },
	width: number,
	lanternSpacing: number,
	spiritTint: boolean
): (number, number)
	local model = Instance.new("Model")
	model.Name = name
	local segsBuilt = 0
	local lanternsBuilt = 0

	for i = 1, #points - 1 do
		local a = points[i]
		local b = points[i + 1]
		local flatVec = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local totalLen = flatVec.Magnitude
		if totalLen >= 4 then
			local segCount = math.max(1, math.ceil(totalLen / 28))
			local distAccum = 0

			for s = 0, segCount - 1 do
				local t0 = s / segCount
				local t1 = (s + 1) / segCount
				local x0 = a.X + (b.X - a.X) * t0
				local z0 = a.Z + (b.Z - a.Z) * t0
				local x1 = a.X + (b.X - a.X) * t1
				local z1 = a.Z + (b.Z - a.Z) * t1
				local y0, w0 = TerrainMath.SamplePoint(x0, z0)
				local y1, w1 = TerrainMath.SamplePoint(x1, z1)

				-- Pula trechos que atravessam água (as pontes já cobrem o canal)
				if w0 == nil and w1 == nil then
					local p0 = Vector3.new(x0, y0, z0)
					local p1 = Vector3.new(x1, y1, z1)
					local mid = (p0 + p1) * 0.5
					local segLen = (p1 - p0).Magnitude
					local lookCF = CFrame.lookAt(mid, p1)

					-- Laje de paralelepípedo embutida no solo (altura 3.6 studs garante zero fresta em ondulações)
					ArchKit.Part(model, "StreetSlab", Vector3.new(width, 3.6, segLen + 2.0),
						lookCF * CFrame.new(0, -1.35, 0), P.StoneMid, Enum.Material.Cobblestone)
					-- Meios-fios laterais de pedra escura
					for _, side in ipairs({ -1, 1 }) do
						ArchKit.Part(model, "StreetCurb", Vector3.new(1.4, 3.8, segLen + 1.8),
							lookCF * CFrame.new(side * (width * 0.5 + 0.5), -1.15, 0), P.StoneDark, Enum.Material.Slate)
					end
					segsBuilt += 1

					-- Lanternas alternadas ao longo do meio-fio
					distAccum += segLen
					if lanternSpacing > 0 and distAccum >= lanternSpacing then
						distAccum = 0
						local sideSign = if (lanternsBuilt % 2 == 0) then 1 else -1
						local lPos = (lookCF * CFrame.new(sideSign * (width * 0.5 + 2.4), 0.35, 0)).Position
						local lY, lW = TerrainMath.SamplePoint(lPos.X, lPos.Z)
						if lW == nil then
							ArchKit.AddLantern(model, Vector3.new(lPos.X, lY, lPos.Z), 11, spiritTint)
							lanternsBuilt += 1
						end
					end
				end
			end
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	stepYield()
	return segsBuilt, lanternsBuilt
end

local function buildStreetsAndLanterns(parent: Folder): (number, number)
	local totalSegs = 0
	local totalLanterns = 0

	local streetDefs = {
		-- Avenida Cerimonial Norte (Portão Norte -> Grande Catedral -> Praça Central -> Ponte Central)
		{
			name = "Avenida_Cerimonial_Norte",
			width = 24,
			spacing = 80,
			spirit = true,
			pts = {
				Vector3.new(-900, 0, 470),
				Vector3.new(-900, 0, 620),
				Vector3.new(-900, 0, 1085),
				Vector3.new(-880, 0, 1275),
			},
		},
		-- Avenida Transversal da Acrópole (Basílica Oeste <-> Praça Central <-> Praça Fontes Ciano <-> Catedral Leste)
		{
			name = "Avenida_Acropole_LesteOeste",
			width = 18,
			spacing = 90,
			spirit = true,
			pts = {
				Vector3.new(-1640, 0, 1020),
				Vector3.new(-1340, 0, 1020),
				Vector3.new(-900, 0, 1085),
				Vector3.new(-540, 0, 960),
				Vector3.new(-220, 0, 920),
			},
		},
		-- Eixo Sul Principal (Ponte Central -> Praça do Mercado Sul -> Portão Sul)
		{
			name = "Avenida_Mercado_Sul",
			width = 22,
			spacing = 75,
			spirit = false,
			pts = {
				Vector3.new(-720, 0, 1825),
				Vector3.new(-660, 0, 2060),
				Vector3.new(-860, 0, 2240),
				Vector3.new(-940, 0, 2670),
			},
		},
		-- Rua do Despertar (passa diretamente diante da porta aberta da Casa Inicial do Jogador!)
		{
			name = "Rua_do_Despertar",
			width = 16,
			spacing = 70,
			spirit = false,
			pts = {
				Vector3.new(-1980, 0, 1980),
				Vector3.new(-1740, 0, 2115),
				Vector3.new(-1040, 0, 2115),
				Vector3.new(-660,  0, 2060),
				Vector3.new(-100,  0, 1980),
			},
		},
		-- Travessa Residencial Sul (beco pavimentado entre as fileiras de casas antigas)
		{
			name = "Beco_Residencial_Sul",
			width = 11,
			spacing = 85,
			spirit = false,
			pts = {
				Vector3.new(-1760, 0, 2240),
				Vector3.new(-1380, 0, 2240),
				Vector3.new(-980,  0, 2240),
			},
		},
		-- Travessa Residencial Externa (ao fundo das casas residenciais)
		{
			name = "Beco_Jardins_Sul",
			width = 10,
			spacing = 95,
			spirit = false,
			pts = {
				Vector3.new(-1640, 0, 2375),
				Vector3.new(-1020, 0, 2375),
			},
		},
		-- Beco Comercial Leste (entre os sobrados com varandas e a Ponte Leste)
		{
			name = "Rua_Mercadores_Leste",
			width = 14,
			spacing = 80,
			spirit = false,
			pts = {
				Vector3.new(-200, 0, 1630),
				Vector3.new(-360, 0, 1975),
				Vector3.new(-360, 0, 2210),
				Vector3.new(-460, 0, 2345),
			},
		},
		-- Acesso da Ponte Oeste ao Bairro Residencial
		{
			name = "Rua_Ponte_Oeste",
			width = 15,
			spacing = 85,
			spirit = true,
			pts = {
				Vector3.new(-1540, 0, 1670),
				Vector3.new(-1540, 0, 1980),
				Vector3.new(-1540, 0, 2115),
			},
		},
	}

	for _, st in ipairs(streetDefs) do
		local segs, lants = buildPavedStreet(parent, st.name, st.pts, st.width, st.spacing, st.spirit)
		totalSegs += segs
		totalLanterns += lants
	end

	return totalSegs, totalLanterns
end

-- ============================================================================
-- FUNÇÃO PRINCIPAL DE CONSTRUÇÃO DA CIDADE 1 — CIDADE DO DESPERTAR
-- ============================================================================
function City1_Despertar.Build(): CityBuildReport
	yieldCounter = 0
	local folders = WorkspaceOrganizer.EnsureHierarchy()

	-- Idempotência: recria pasta limpa da Cidade 1 se já existir
	local existingCity = folders.Cities:FindFirstChild("Cidade1_Despertar")
	if existingCity then
		existingCity:Destroy()
	end

	local cityRoot = ensureSubfolder(folders.Cities, "Cidade1_Despertar")
	local fMuralhas = ensureSubfolder(cityRoot, "Muralhas")
	local fMonumentos = ensureSubfolder(cityRoot, "Monumentos")
	local fResidencial = ensureSubfolder(cityRoot, "BairroResidencial")
	local fComercial = ensureSubfolder(cityRoot, "BairroComercial")
	local fPublico = ensureSubfolder(cityRoot, "DistritoPublico")
	local fPontes = ensureSubfolder(cityRoot, "Pontes")
	local fRuasLanternas = ensureSubfolder(cityRoot, "RuasLanternas")
	local fCasaInicial = ensureSubfolder(cityRoot, "CasaInicialJogador")

	local rejectedBefore = TopoValidator.Stats.rejected

	-- Ordem estratégica:
	-- 1) Casa Inicial do Jogador primeiro (garante lote prioritário e corredor visual livre até a Grande Catedral)
	local starterOk = buildPlayerStarterHouse(fCasaInicial)

	-- 2) Distrito das Catedrais & Monumentos (âncoras monumentais de 298–408 studs)
	local monumentsBuilt = buildMonuments(fMonumentos)

	-- 3) Distrito Público & Praças Monumentais (registra praças antes dos lotes menores)
	local plazasBuilt, civicBuilt = buildPublicDistrict(fPublico)

	-- 4) Setor Ribeirinho do Canal: Pontes Monumentais, Cais, Escadarias e Armazéns
	local bridgesBuilt, quaysBuilt, riversideBuilt = buildRiversideAndBridges(fPontes)

	-- 5) Bairro Residencial Baixo (36 casas variadas ao redor da Casa Inicial)
	local residentialBuilt = buildResidentialDistrict(fResidencial)

	-- 6) Bairro Comercial & Lojas (32 sobrados/lojas com varandas + 8 tendas de mercado)
	local commercialBuilt, marketStallsBuilt = buildCommercialDistrict(fComercial)

	-- 7) Grande Muralha Concêntrica (Muralha Externa com 4 portões cardinais + 2 arcos fluviais e Muralha Interna)
	local wallsBuilt = buildConcentricWalls(fMuralhas)

	-- 8) Ruas Pavimentadas, Becos Estreitos e Lanternas de Rua
	local streetSegsBuilt, lanternsBuilt = buildStreetsAndLanterns(fRuasLanternas)

	local totalBuildings = (if starterOk then 1 else 0)
		+ monumentsBuilt
		+ civicBuilt
		+ residentialBuilt
		+ commercialBuilt
		+ riversideBuilt

	local report: CityBuildReport = {
		cityName = "Cidade1_Despertar",
		totalBuildingsBuilt = totalBuildings,
		starterHouseBuilt = starterOk,
		monumentsBuilt = monumentsBuilt,
		civicBuildingsBuilt = civicBuilt,
		plazasBuilt = plazasBuilt,
		residentialBuilt = residentialBuilt,
		commercialBuilt = commercialBuilt,
		marketStallsBuilt = marketStallsBuilt,
		riversideBuildingsBuilt = riversideBuilt,
		bridgesBuilt = bridgesBuilt,
		quaysBuilt = quaysBuilt,
		wallsBuilt = wallsBuilt,
		streetSegmentsBuilt = streetSegsBuilt,
		lanternsBuilt = lanternsBuilt,
		rejectedCount = TopoValidator.Stats.rejected - rejectedBefore,
	}

	print(string.format(
		"[City1_Despertar] Construção concluída: %d edifícios (%d monumentos, %d cívicos, %d residenciais, %d comerciais, %d ribeirinhos, casa inicial=%s) + %d praças + %d tendas + %d pontes + %d cais + %d muralhas concêntricas + %d trechos de rua + %d lanternas.",
		report.totalBuildingsBuilt,
		report.monumentsBuilt,
		report.civicBuildingsBuilt,
		report.residentialBuilt,
		report.commercialBuilt,
		report.riversideBuildingsBuilt,
		tostring(report.starterHouseBuilt),
		report.plazasBuilt,
		report.marketStallsBuilt,
		report.bridgesBuilt,
		report.quaysBuilt,
		report.wallsBuilt,
		report.streetSegmentsBuilt,
		report.lanternsBuilt
	))

	return report
end

return City1_Despertar
