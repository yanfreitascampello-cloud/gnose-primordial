--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Cities/City3_Rios.luau
	Cidade 3 — Cidade dos Rios em (+5400, 62, +600), porte 2.200 x 2.000 studs.

	Identidade arquitetônica e organização urbana (FLUVIAL / CANAIS / ILHOTAS):
	- Construída sobre a confluência do Rio Leste e Lago da Confluência Leste (waterY = 42).
	- Cais escalonados de pedra com pilares descendo até o leito do rio/lago (bedY - 14),
	  duas ilhotas urbanas artificiais na confluência e canais internos navegáveis.
	- 8 Pontes monumentais em arco (ArchKit.BuildMonumentalBridge) ligando margens,
	  ilhotas urbanas e canais.
	- 4 Praças ribeirinhas com fontes espirituais ciano (ArchKit.BuildMonumentalPlaza)
	  e jardins integrados aos quarteirões (canteiros de pedra, árvores ribeirinhas e caramanchões).
	- 55–65 edifícios antigos de pedra clara/musgosa, telhados verde-azulado envelhecido
	  (RoofTealOld) e varandas voltadas para a água, mais Catedral Fluvial, Arco Aquático
	  e 4 Torres de Maré.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local City3_Rios = {}

local P = WorldConfig.Palette
local CITY_CFG = WorldConfig.Cities.Cidade3_Rios
local CITY_CENTER = CITY_CFG.center -- (5400, 62, 600)
local WATER_Y = 42

export type CityBuildSummary = {
	cityName: string,
	buildingsPlaced: number,
	buildingsWest: number,
	buildingsEast: number,
	bridgesBuilt: number,
	plazasBuilt: number,
	gardensBuilt: number,
	quaysAndCanalsBuilt: number,
	monumentsBuilt: number,
}

-- Helper de criação limpa de pastas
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

-- Zonas de canal interno onde edifícios não devem ser posicionados
type CanalZone = {
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
}

local INTERNAL_CANALS: { CanalZone } = {
	{ minX = 5620, maxX = 6400, minZ = 295, maxZ = 385 },  -- Canal Leste Transversal
	{ minX = 4400, maxX = 4960, minZ = -105, maxZ = -15 }, -- Canal Oeste Navegável
}

local function isInsideCanalZone(x: number, z: number, pad: number): boolean
	for _, c in ipairs(INTERNAL_CANALS) do
		if x >= c.minX - pad and x <= c.maxX + pad and z >= c.minZ - pad and z <= c.maxZ + pad then
			return true
		end
	end
	return false
end

-- Calcula a direção (yaw em radianos) voltada para a água mais próxima (rio, lago ou canal)
local function getWaterFacingYaw(x: number, z: number): number
	-- Verifica proximidade de canais internos primeiro
	if x > 5640 and math.abs(z - 340) < 130 then
		return if z < 340 then 0 else math.pi
	end
	if x < 4950 and math.abs(z - (-60)) < 110 then
		return if z < -60 then 0 else math.pi
	end

	-- Caso contrário, orienta a frente (+Z local) para a confluência rio/lago
	local targetX = 5240
	local targetZ = math.clamp(z, -200, 1100)
	if z > 420 and x < 5550 then
		targetX = 4900
		targetZ = 900
	elseif z < 260 then
		-- Acompanha o eixo do Rio Leste no trecho norte
		targetX = 5220 + (z + 400) * 0.18
		targetZ = z
	end

	return math.atan2(targetX - x, targetZ - z)
end

-- ============================================================================
-- 1. CAIS DE PEDRA, CANAIS INTERNOS E ILHOTAS URBANAS NA CONFLUÊNCIA
-- ============================================================================

-- Constrói um trecho de cais de pedra com pilares descendo até o leito real do rio/lago
local function buildStoneQuayRun(
	parent: Instance,
	name: string,
	startXZ: Vector3,
	endXZ: Vector3,
	deckWidth: number,
	deckY: number
): Model
	local model = Instance.new("Model")
	model.Name = name

	local vec = Vector3.new(endXZ.X - startXZ.X, 0, endXZ.Z - startXZ.Z)
	local totalLen = vec.Magnitude
	local yaw = math.atan2(vec.X, vec.Z)
	local segLen = 32
	local segCount = math.max(2, math.ceil(totalLen / segLen))
	local stepLen = totalLen / segCount

	local stoneMossBlend = P.StoneLight:Lerp(P.StoneMossy, 0.35)
	local stoneSubmerged = P.StoneMossy:Lerp(P.StoneDark, 0.45)

	for i = 0, segCount - 1 do
		local tMid = (i + 0.5) / segCount
		local sx = startXZ.X + (endXZ.X - startXZ.X) * tMid
		local sz = startXZ.Z + (endXZ.Z - startXZ.Z) * tMid
		local bedY = TerrainMath.SamplePoint(sx, sz)
		local pierBottom = math.min(bedY, WATER_Y - 16) - 14
		local wallH = math.max(14, deckY - pierBottom)

		local segCF = CFrame.new(sx, deckY, sz) * CFrame.Angles(0, yaw, 0)

		-- Tabuleiro do cais
		ArchKit.Part(model, "QuayDeck", Vector3.new(deckWidth, 2.8, stepLen + 1.5),
			segCF * CFrame.new(0, -1.4, 0), stoneMossBlend, Enum.Material.Cobblestone)

		-- Moldura de borda (coping)
		ArchKit.Part(model, "Trim", Vector3.new(deckWidth + 1.2, 1.1, stepLen + 1.6),
			segCF * CFrame.new(0, 0.25, 0), P.StoneLight, Enum.Material.Slate)

		-- Muro de contenção lateral e arcos submersos
		ArchKit.Part(model, "QuayWall", Vector3.new(deckWidth * 0.88, wallH, stepLen + 1.0),
			CFrame.new(sx, pierBottom + wallH * 0.5, sz) * CFrame.Angles(0, yaw, 0), stoneSubmerged, Enum.Material.Cobblestone)

		-- Pilares maciços descendo até o leito do rio (reforço estrutural visível na água)
		if i % 2 == 0 or i == segCount - 1 then
			for _, side in ipairs({ -1, 1 }) do
				ArchKit.Part(model, "QuayPier", Vector3.new(4.2, wallH + 2.0, 5.4),
					CFrame.new(sx, pierBottom + (wallH + 2.0) * 0.5, sz) * CFrame.Angles(0, yaw, 0) * CFrame.new(side * (deckWidth * 0.46), 0, 0),
					P.StoneDark, Enum.Material.Slate)
			end
			-- Cabeço de amarração (bollard) em bronze envelhecido
			ArchKit.Cylinder(model, "MooringBollard", Vector3.new(2.8, 1.8, 1.8),
				segCF * CFrame.new(deckWidth * 0.38, 1.8, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
				P.BronzeAged, Enum.Material.Metal)
		end

		-- Lanterna ribeirinha espaçada ao longo do cais
		if i % 3 == 1 then
			local lPos = (segCF * CFrame.new(-deckWidth * 0.36, 0.6, 0)).Position
			ArchKit.AddLantern(model, lPos, 10, true)
		end
	end

	-- Escadaria de pedra descendo do cais até o nível da água no meio do trecho
	local midX = (startXZ.X + endXZ.X) * 0.5
	local midZ = (startXZ.Z + endXZ.Z) * 0.5
	local midCF = CFrame.new(midX, deckY, midZ) * CFrame.Angles(0, yaw, 0)
	for st = 1, 5 do
		local drop = st * 1.6
		ArchKit.Part(model, "WaterStep_" .. st, Vector3.new(3.2, 1.6, 14),
			midCF * CFrame.new(deckWidth * 0.5 + st * 1.9, -drop, 0), P.StoneMossy, Enum.Material.Cobblestone)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói uma ilhota urbana artificial sobre a confluência com pilares maciços até o leito
local function buildUrbanRiverIslet(
	parent: Instance,
	name: string,
	centerXZ: Vector3,
	radiusX: number,
	radiusZ: number,
	deckY: number
): Model
	local model = Instance.new("Model")
	model.Name = name

	local bedY = TerrainMath.SamplePoint(centerXZ.X, centerXZ.Z)
	local baseBottom = math.min(bedY, WATER_Y - 24) - 14
	local totalH = math.max(24, deckY - baseBottom)
	local stoneMoss = P.StoneLight:Lerp(P.StoneMossy, 0.3)

	-- Núcleo de alvenaria octogonal (dois blocos rotacionados 45°) descendo ao leito
	for _, rot in ipairs({ 0, math.pi * 0.25 }) do
		ArchKit.Part(model, "IsletCore", Vector3.new(radiusX * 1.68, totalH, radiusZ * 1.68),
			CFrame.new(centerXZ.X, baseBottom + totalH * 0.5, centerXZ.Z) * CFrame.Angles(0, rot, 0),
			P.StoneMossy:Lerp(P.StoneDark, 0.35), Enum.Material.Cobblestone)
		ArchKit.Part(model, "IsletDeck", Vector3.new(radiusX * 1.78, 3.2, radiusZ * 1.78),
			CFrame.new(centerXZ.X, deckY - 1.2, centerXZ.Z) * CFrame.Angles(0, rot, 0),
			stoneMoss, Enum.Material.Slate)
	end

	-- Anel de 12 pilares externos de quebra-mar cravados no leito do rio
	local pierCount = 12
	for i = 0, pierCount - 1 do
		local ang = (i / pierCount) * math.pi * 2
		local px = centerXZ.X + math.cos(ang) * (radiusX * 0.96)
		local pz = centerXZ.Z + math.sin(ang) * (radiusZ * 0.96)
		local pBed = TerrainMath.SamplePoint(px, pz)
		local pBot = math.min(pBed, WATER_Y - 22) - 14
		local pH = math.max(24, deckY + 2.5 - pBot)

		ArchKit.Part(model, "CutwaterPier_" .. i, Vector3.new(7.5, pH, 7.5),
			CFrame.new(px, pBot + pH * 0.5, pz) * CFrame.Angles(0, ang, 0), P.StoneDark, Enum.Material.Slate)

		-- Parapeito e lanternas espirituais ao redor da esplanada da ilhota
		if i % 2 == 0 then
			ArchKit.AddLantern(model, Vector3.new(px, deckY + 0.5, pz), 11, true)
		end
	end

	-- Pavimento interno claro de pedra trabalhada
	local avgR = (radiusX + radiusZ) * 0.5
	ArchKit.Cylinder(model, "IsletPaving", Vector3.new(1.2, avgR * 1.5, avgR * 1.5),
		CFrame.new(centerXZ.X, deckY + 0.6, centerXZ.Z) * CFrame.Angles(0, 0, math.pi * 0.5),
		P.StoneLight, Enum.Material.Limestone)

	model.PrimaryPart = model:FindFirstChild("IsletDeck") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói um canal urbano interno revestido de pedra com cais laterais, água espiritual e comportas
local function buildUrbanCanal(
	parent: Instance,
	name: string,
	startX: number,
	endX: number,
	centerZ: number,
	canalWidth: number
): Model
	local model = Instance.new("Model")
	model.Name = name

	local minX = math.min(startX, endX)
	local maxX = math.max(startX, endX)
	local length = maxX - minX
	local midX = (minX + maxX) * 0.5
	local groundY = TerrainMath.SamplePoint(midX, centerZ)
	local canalWaterY = math.min(groundY - 5.5, WATER_Y + 6)
	local bedY = canalWaterY - 9
	local quayTopY = groundY + 1.2

	-- Escava leito do canal no Smooth Terrain para manter passagem de água limpa
	local terrain = workspace.Terrain
	terrain:FillBlock(CFrame.new(midX, canalWaterY + 5, centerZ), Vector3.new(length, 16, canalWidth), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(midX, canalWaterY - 4.5, centerZ), Vector3.new(length, 9, canalWidth), Enum.Material.Water)

	-- Fundo de lajes de pedra submerso
	ArchKit.Part(model, "CanalBed", Vector3.new(length, 2.4, canalWidth + 6),
		CFrame.new(midX, bedY, centerZ), P.StoneDark, Enum.Material.Slate)

	-- Superfície sutil de brilho espiritual do canal (complementa a água voxel)
	local sheen = ArchKit.Part(model, "CanalWaterSheen", Vector3.new(length, 0.35, canalWidth - 1.5),
		CFrame.new(midX, canalWaterY + 0.1, centerZ), P.SpiritWater, Enum.Material.Glass, 0.42)
	sheen.CanCollide = false
	sheen.CanTouch = false
	sheen.CanQuery = false

	-- Muros de cais e passeios nas duas margens (+Z e -Z)
	local wallH = quayTopY - bedY + 4
	for _, side in ipairs({ -1, 1 }) do
		local wz = centerZ + side * (canalWidth * 0.5 + 4.5)
		ArchKit.Part(model, "CanalQuayWall", Vector3.new(length + 4, wallH, 9.0),
			CFrame.new(midX, bedY - 2 + wallH * 0.5, wz), P.StoneLight:Lerp(P.StoneMossy, 0.32), Enum.Material.Cobblestone)
		ArchKit.Part(model, "Trim", Vector3.new(length + 4, 1.1, 10.2),
			CFrame.new(midX, quayTopY + 0.4, wz), P.StoneLight, Enum.Material.Slate)

		-- Pilares de contraforte e lanternas ao longo do canal
		local segs = math.max(3, math.floor(length / 56))
		for s = 0, segs do
			local px = minX + (s / segs) * length
			ArchKit.Part(model, "CanalButtress", Vector3.new(3.4, wallH, 2.6),
				CFrame.new(px, bedY - 2 + wallH * 0.5, centerZ + side * (canalWidth * 0.5 + 0.4)), P.StoneDark, Enum.Material.Slate)
			if s % 2 == 1 then
				ArchKit.AddLantern(model, Vector3.new(px, quayTopY + 0.9, wz + side * 2.5), 9.5, true)
			end
		end
	end

	-- Arco de comporta / portal fluvial na extremidade interior do canal
	local archX = if startX > endX then minX + 12 else maxX - 12
	for _, side in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "LockPier", Vector3.new(8, 22, 8),
			CFrame.new(archX, quayTopY + 8, centerZ + side * (canalWidth * 0.5 + 3)), P.StoneMossy, Enum.Material.Cobblestone)
	end
	ArchKit.Part(model, "LockLintel", Vector3.new(7, 5, canalWidth + 14),
		CFrame.new(archX, quayTopY + 19, centerZ), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "LockRoof", Vector3.new(9, 2.5, canalWidth + 16),
		CFrame.new(archX, quayTopY + 22.5, centerZ), P.RoofTealOld, Enum.Material.Slate)

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- ============================================================================
-- 2. JARDINS RIBEIRINHOS, CANTEIROS DE PEDRA, ÁRVORES E CARAMANCHÕES
-- ============================================================================

-- Constrói canteiro elevado de pedra com árvore ribeirinha frondosa (estilo salgueiro/cipreste fluvial)
local function buildStonePlanterTree(parent: Instance, name: string, posXZ: Vector3, seed: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local y = TerrainMath.SamplePoint(posXZ.X, posXZ.Z)
	local scale = 0.85 + ((seed * 37) % 100) / 250 -- 0.85 a 1.25

	-- Canteiro octogonal de pedra musgosa com solo fértil
	ArchKit.Part(model, "PlanterBase", Vector3.new(11 * scale, 4.2, 11 * scale),
		CFrame.new(posXZ.X, y + 0.8, posXZ.Z), P.StoneMossy:Lerp(P.StoneLight, 0.25), Enum.Material.Cobblestone)
	ArchKit.Part(model, "Trim", Vector3.new(12.2 * scale, 0.9, 12.2 * scale),
		CFrame.new(posXZ.X, y + 3.0, posXZ.Z), P.StoneLight, Enum.Material.Slate)
	ArchKit.Part(model, "PlanterSoil", Vector3.new(9.2 * scale, 1.0, 9.2 * scale),
		CFrame.new(posXZ.X, y + 2.6, posXZ.Z), P.BarkDark, Enum.Material.Grass)

	-- Tronco inclinado orgânico + galhos
	local trunkH = 15 * scale
	local leanX = (((seed * 17) % 11) - 5) * 0.025
	local leanZ = (((seed * 29) % 11) - 5) * 0.025
	local trunkCF = CFrame.new(posXZ.X, y + 3.0 + trunkH * 0.5, posXZ.Z) * CFrame.Angles(leanX, seed * 0.7, leanZ)
	ArchKit.Cylinder(model, "Trunk", Vector3.new(trunkH, 2.4 * scale, 2.4 * scale),
		trunkCF * CFrame.Angles(0, 0, math.pi * 0.5), P.BarkPale, Enum.Material.Wood)

	-- Copa composta em camadas (salgueiro ribeirinho + ramos pendentes)
	local topPos = (trunkCF * CFrame.new(0, trunkH * 0.48, 0)).Position
	local canopyDefs = {
		{ off = Vector3.new(0, 3.2, 0),     sz = Vector3.new(14, 7.5, 14), col = P.FoliageWillow },
		{ off = Vector3.new(4.2, 0.5, 2.5), sz = Vector3.new(9, 8.5, 9),   col = P.FoliageDeep },
		{ off = Vector3.new(-4.0, 0.2, -2), sz = Vector3.new(9.5, 8.0, 9), col = P.FoliageWillow },
		{ off = Vector3.new(0, -1.8, -4.2), sz = Vector3.new(8.5, 9.0, 8), col = P.FoliageWillow:Lerp(P.FoliageDeep, 0.4) },
		{ off = Vector3.new(0.5, -1.5, 4.4),sz = Vector3.new(8.5, 9.0, 8), col = P.FoliageWillow },
	}
	for _, cd in ipairs(canopyDefs) do
		local leaf = ArchKit.Part(model, "Canopy", cd.sz * scale,
			CFrame.new(topPos + cd.off * scale) * CFrame.Angles(0, seed * 0.5, 0), cd.col, Enum.Material.Grass)
		leaf.CanCollide = false
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, true)
	return model
end

-- Constrói caramanchão (pérgola de pedra e madeira com trepadeiras, bancos e lanterna) integrado ao quarteirão
local function buildPergolaArbor(parent: Instance, name: string, centerXZ: Vector3, yawRad: number, length: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local y = TerrainMath.SamplePoint(centerXZ.X, centerXZ.Z)
	local cf = CFrame.new(centerXZ.X, y, centerXZ.Z) * CFrame.Angles(0, yawRad, 0)
	local width = 15

	-- Piso de pedra do jardim com fundação
	ArchKit.Part(model, "ArborFloor", Vector3.new(width + 2, 4.5, length + 2),
		cf * CFrame.new(0, -1.6, 0), P.StoneLight:Lerp(P.StoneMossy, 0.25), Enum.Material.Cobblestone)

	-- Colunas de pedra nas laterais + vigas de madeira + trepadeiras pendentes
	local bayCount = math.max(3, math.floor(length / 10))
	for i = 0, bayCount do
		local lz = -length * 0.5 + (i / bayCount) * length
		for _, side in ipairs({ -1, 1 }) do
			local lx = side * (width * 0.5 - 1.2)
			ArchKit.Part(model, "ArborCol", Vector3.new(1.8, 11.5, 1.8),
				cf * CFrame.new(lx, 6.2, lz), P.StoneLight, Enum.Material.Limestone)
			-- Canteiro estreito junto às colunas
			if i < bayCount then
				ArchKit.Part(model, "Bush", Vector3.new(2.2, 2.6, (length / bayCount) * 0.72),
					cf * CFrame.new(lx + side * 0.9, 1.8, lz + (length / bayCount) * 0.5), P.FoliageWillow, Enum.Material.Grass)
			end
		end
		-- Travessa superior da pérgola
		ArchKit.Part(model, "PergolaBeam", Vector3.new(width + 2.2, 1.0, 1.1),
			cf * CFrame.new(0, 12.2, lz), P.WoodWeathered, Enum.Material.Wood)
	end

	-- Longarinas e cobertura verde de trepadeiras
	for _, side in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "PergolaRunner", Vector3.new(1.1, 1.0, length + 2.4),
			cf * CFrame.new(side * (width * 0.5 - 1.2), 11.6, 0), P.WoodDark, Enum.Material.Wood)
		-- Banco de pedra sob o caramanchão
		ArchKit.Part(model, "GardenBench", Vector3.new(2.4, 1.8, length * 0.55),
			cf * CFrame.new(side * (width * 0.34), 1.4, 0), P.StoneMid, Enum.Material.Slate)
	end

	-- Folhagem trepadeira cobrindo o topo do caramanchão
	local vine = ArchKit.Part(model, "Canopy", Vector3.new(width + 1.2, 1.6, length + 1.2),
		cf * CFrame.new(0, 13.0, 0), P.FoliageWillow:Lerp(P.FoliageDeep, 0.3), Enum.Material.Grass)
	vine.CanCollide = false

	-- Lanterna central espiritual
	ArchKit.AddLantern(model, (cf * CFrame.new(0, 0.6, length * 0.5 + 3.5)).Position, 9.5, true)

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- ============================================================================
-- 3. MONUMENTOS EXCLUSIVOS DA CIDADE DOS RIOS (ARCO AQUÁTICO E TORRE DE MARÉ)
-- ============================================================================

-- Arco Aquático Monumental sobre o canal norte do Rio Leste
local function buildWaterGateArch(parent: Instance, name: string, centerXZ: Vector3, yawRad: number, span: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local cf = CFrame.new(centerXZ.X, WATER_Y, centerXZ.Z) * CFrame.Angles(0, yawRad, 0)
	local halfSpan = span * 0.5
	local pierBottom = WATER_Y - 38
	local pierTop = WATER_Y + 58
	local pierH = pierTop - pierBottom
	local stoneMoss = P.StoneLight:Lerp(P.StoneMossy, 0.32)

	-- Duas torres-pilares gêmeas mergulhadas no rio
	for _, side in ipairs({ -1, 1 }) do
		local pCF = cf * CFrame.new(side * halfSpan, 0, 0)
		ArchKit.Part(model, "WaterGatePier", Vector3.new(22, pierH, 24),
			pCF * CFrame.new(0, (pierBottom + pierTop) * 0.5 - WATER_Y, 0), stoneMoss, Enum.Material.Cobblestone)
		-- Quebra-mar triangular na linha d'água
		ArchKit.Wedge(model, "PierCutwater", Vector3.new(18, 28, 12),
			pCF * CFrame.new(0, -6, 18), P.StoneDark, Enum.Material.Slate)
		-- Pavilhão superior com telhado verde-azulado envelhecido
		ArchKit.Part(model, "GatePavilion", Vector3.new(25, 16, 26),
			pCF * CFrame.new(0, 58 + 8, 0), P.StoneLight, Enum.Material.Slate)
		ArchKit.BuildGableRoof(model, pCF * CFrame.new(0, 74, 0), 25, 26, 14, P.RoofTealOld, Enum.Material.Slate)
		-- Janelas espirituais viradas para o rio
		ArchKit.Part(model, "WindowGlass", Vector3.new(8, 10, 26.8),
			pCF * CFrame.new(0, 66, 0), P.WindowSpirit, Enum.Material.Glass, 0.2)
	end

	-- Arco monumental em segmentos ligando os dois pilares acima da passagem fluvial
	local archSegs = 9
	local segW = (span - 14) / archSegs
	for i = 0, archSegs - 1 do
		local t = (i + 0.5) / archSegs
		local lx = -halfSpan + 7 + t * (span - 14)
		local lift = math.sin(t * math.pi) * 20
		ArchKit.Part(model, "ArchVoussoir_" .. i, Vector3.new(segW + 2.5, 9.5, 14),
			cf * CFrame.new(lx, 36 + lift, 0), stoneMoss, Enum.Material.Slate)
	end

	-- Galeria superior coberta cruzando sobre o arco
	ArchKit.Part(model, "ArchGallery", Vector3.new(span - 8, 11, 13),
		cf * CFrame.new(0, 58, 0), P.StoneLight, Enum.Material.Cobblestone)
	ArchKit.Part(model, "ArchRoof", Vector3.new(span - 4, 4.5, 16),
		cf * CFrame.new(0, 65.5, 0), P.RoofTealOld, Enum.Material.Slate)
	-- Medalhão central de bronze
	ArchKit.Cylinder(model, "CrestMedallion", Vector3.new(3.0, 12, 12),
		cf * CFrame.new(0, 58, 6.8) * CFrame.Angles(0, math.pi * 0.5, 0), P.BronzeAged, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("ArchGallery") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- Torre de Maré central construída diretamente sobre a Ilhota da Confluência
local function buildConfluenceTideTower(parent: Instance, name: string, centerXZ: Vector3, deckY: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local originCF = CFrame.new(centerXZ.X, deckY, centerXZ.Z)
	local stoneMoss = P.StoneLight:Lerp(P.StoneMossy, 0.30)

	-- Plinto octogonal com escala de maré em bronze
	ArchKit.Part(model, "TidePlinth", Vector3.new(36, 12, 36), originCF * CFrame.new(0, 6, 0), P.StoneDark, Enum.Material.Cobblestone)
	ArchKit.Part(model, "TidePlinthRot", Vector3.new(36, 12, 36), originCF * CFrame.new(0, 6, 0) * CFrame.Angles(0, math.pi * 0.25, 0), P.StoneDark, Enum.Material.Cobblestone)

	-- Três segmentos telescópicos com anéis de maré em bronze e vitrais ciano
	ArchKit.Part(model, "TideShaft1", Vector3.new(26, 48, 26), originCF * CFrame.new(0, 36, 0), stoneMoss, Enum.Material.Cobblestone)
	ArchKit.Part(model, "TideRing1", Vector3.new(29.5, 2.6, 29.5), originCF * CFrame.new(0, 60, 0), P.BronzeAged, Enum.Material.Metal)

	ArchKit.Part(model, "TideShaft2", Vector3.new(21, 44, 21), originCF * CFrame.new(0, 82, 0), P.StoneLight, Enum.Material.Slate)
	ArchKit.Part(model, "TideRing2", Vector3.new(24.5, 2.6, 24.5), originCF * CFrame.new(0, 104, 0), P.BronzeAged, Enum.Material.Metal)

	-- Câmara do farol fluvial (4 faces abertas com brilho espiritual ciano discreto)
	ArchKit.Part(model, "BeaconBase", Vector3.new(25, 3.0, 25), originCF * CFrame.new(0, 106, 0), P.StoneDark, Enum.Material.Slate)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "BeaconPillar", Vector3.new(3.2, 26, 3.2),
				originCF * CFrame.new(sx * 9.0, 120, sz * 9.0), P.StoneLight, Enum.Material.Limestone)
		end
	end
	local beaconCore = ArchKit.Cylinder(model, "WindowGlass", Vector3.new(20, 11, 11),
		originCF * CFrame.new(0, 120, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.WindowSpirit, Enum.Material.Glass)
	beaconCore.Transparency = 0.22
	local beaconLight = Instance.new("PointLight")
	beaconLight.Color = P.WindowSpirit
	beaconLight.Brightness = 1.2
	beaconLight.Range = 56
	beaconLight.Shadows = false
	beaconLight.Parent = beaconCore

	-- Pináculo alto verde-azulado envelhecido (RoofTealOld)
	local roofBaseY = 133
	ArchKit.Part(model, "BeaconCrown", Vector3.new(26, 3.0, 26), originCF * CFrame.new(0, roofBaseY, 0), P.StoneDark, Enum.Material.Slate)
	local spireH = 54
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "TideSpire", Vector3.new(22, spireH, 11),
			originCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, roofBaseY + 1.5 + spireH * 0.5, 5.5),
			P.RoofTealOld, Enum.Material.Slate)
	end
	ArchKit.Part(model, "SpireNeedle", Vector3.new(1.8, 22, 1.8),
		originCF * CFrame.new(0, roofBaseY + spireH + 11, 0), P.BronzeAged, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("TideShaft1") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- ============================================================================
-- 4. ESTILOS ARQUITETÔNICOS DA CIDADE DOS RIOS (PEDRA CLARA/MUSGOSA + ROOFTEALOLD)
-- ============================================================================

local RIVER_STYLES: { ArchKit.HouseStyle } = {
	-- 1. Sobrado ribeirinho de pedra clara e telhado verde-azulado envelhecido com varanda
	{
		wallColor = P.StoneLight,
		wallMaterial = Enum.Material.Limestone,
		trimColor = P.StoneMossy,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		buttresses = false,
		octagonalCap = false,
		balcony = true,
		chimney = true,
	},
	-- 2. Casa de canal em pedra esverdeada musgosa com vigas antigas e varanda para água
	{
		wallColor = P.StoneMossy:Lerp(P.StoneLight, 0.35),
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		buttresses = false,
		octagonalCap = false,
		balcony = true,
		chimney = true,
	},
	-- 3. Residência patrícia de reboco frio e cunhais musgosos com varanda e contrafortes suaves
	{
		wallColor = P.PlasterCold:Lerp(P.StoneMossy, 0.18),
		wallMaterial = Enum.Material.Concrete,
		trimColor = P.StoneMossy,
		roofColor = P.RoofTealOld:Lerp(P.RoofSlate, 0.25),
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		buttresses = true,
		octagonalCap = false,
		balcony = true,
		chimney = true,
	},
	-- 4. Armazém fluvial antigo de pedra clara lavada pela névoa
	{
		wallColor = P.StoneLight:Lerp(P.MarblePale, 0.25),
		wallMaterial = Enum.Material.Brick,
		trimColor = P.StoneSlate,
		roofColor = P.RoofTealOld,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowAmber,
		halfTimber = true,
		buttresses = false,
		octagonalCap = false,
		balcony = true,
		chimney = false,
	},
}

-- ============================================================================
-- CONSTRUTOR PRINCIPAL: City3_Rios.Build()
-- ============================================================================

function City3_Rios.Build(): CityBuildSummary
	local folders = WorkspaceOrganizer.EnsureHierarchy()
	local cityFolder = ensureFolder(folders.Cities, "Cidade3_Rios")

	local fCanaisCais = ensureFolder(cityFolder, "CanaisCais")
	local fPontes = ensureFolder(cityFolder, "Pontes")
	local fPracasJardins = ensureFolder(cityFolder, "PracasJardins")
	local fDistritoOeste = ensureFolder(cityFolder, "DistritoOeste")
	local fDistritoLeste = ensureFolder(cityFolder, "DistritoLeste")
	local fMonumentos = ensureFolder(cityFolder, "Monumentos")

	local summary: CityBuildSummary = {
		cityName = CITY_CFG.displayName,
		buildingsPlaced = 0,
		buildingsWest = 0,
		buildingsEast = 0,
		bridgesBuilt = 0,
		plazasBuilt = 0,
		gardensBuilt = 0,
		quaysAndCanalsBuilt = 0,
		monumentsBuilt = 0,
	}

	print("[City3_Rios] Iniciando construção da Cidade dos Rios em (+5400, +600)...")

	-- ------------------------------------------------------------------------
	-- ETAPA 1: CANAIS, CAIS DE PEDRA E ILHOTAS URBANAS SOBRE A CONFLUÊNCIA
	-- ------------------------------------------------------------------------
	local quayDeckY = 55
	local quayRuns = {
		{ name = "Cais_LesteNorte",     a = Vector3.new(5645, 0, -340), b = Vector3.new(5655, 0, 290),  w = 24 },
		{ name = "Cais_LesteCentral",   a = Vector3.new(5660, 0, 390),  b = Vector3.new(5640, 0, 1120), w = 26 },
		{ name = "Cais_SudesteLago",    a = Vector3.new(5610, 0, 1140), b = Vector3.new(5240, 0, 1450), w = 22 },
		{ name = "Cais_OesteNorte",     a = Vector3.new(4920, 0, -330), b = Vector3.new(4940, 0, -110), w = 22 },
		{ name = "Cais_OesteCentral",   a = Vector3.new(4940, 0, -10),  b = Vector3.new(4880, 0, 280),  w = 22 },
		{ name = "Cais_LagoNoroeste",   a = Vector3.new(4860, 0, 290),  b = Vector3.new(4440, 0, 420),  w = 20 },
		{ name = "Cais_MargemSudoeste", a = Vector3.new(4310, 0, 820),  b = Vector3.new(4360, 0, 1340), w = 20 },
	}
	for _, q in ipairs(quayRuns) do
		buildStoneQuayRun(fCanaisCais, q.name, q.a, q.b, q.w, quayDeckY)
		summary.quaysAndCanalsBuilt += 1
		task.wait()
	end

	-- Duas Ilhotas Urbanas artificiais sobre a confluência Rio Leste + Lago Leste
	buildUrbanRiverIslet(fCanaisCais, "Ilhota_Confluencia", Vector3.new(5180, 0, 660), 92, 92, 54)
	buildUrbanRiverIslet(fCanaisCais, "Ilhota_FozSul", Vector3.new(4900, 0, 1080), 72, 72, 54)
	summary.quaysAndCanalsBuilt += 2
	task.wait()

	-- Dois Canais Urbanos Internos revestidos de pedra
	buildUrbanCanal(fCanaisCais, "Canal_Leste_Transversal", 5645, 6390, 340, 34)
	buildUrbanCanal(fCanaisCais, "Canal_Oeste_Navegavel", 4420, 4945, -60, 30)
	summary.quaysAndCanalsBuilt += 2
	task.wait()

	-- ------------------------------------------------------------------------
	-- ETAPA 2: 8 PONTES MONUMENTAIS EM ARCO (ArchKit.BuildMonumentalBridge)
	-- ------------------------------------------------------------------------
	local bridgeStone = P.StoneLight:Lerp(P.StoneMossy, 0.28)
	local bridges = {
		{ name = "Ponte_ConfluenciaNorte",  a = Vector3.new(4930, 0, -150), b = Vector3.new(5655, 0, -120), w = 24 },
		{ name = "Ponte_ArcoReal_Oeste",    a = Vector3.new(4800, 0, 300),  b = Vector3.new(5150, 0, 610),  w = 22 },
		{ name = "Ponte_ArcoReal_Leste",    a = Vector3.new(5240, 0, 650),  b = Vector3.new(5675, 0, 620),  w = 26 },
		{ name = "Ponte_EntreIlhotas",      a = Vector3.new(5130, 0, 730),  b = Vector3.new(4940, 0, 1030), w = 20 },
		{ name = "Ponte_LagoSudoeste",      a = Vector3.new(4320, 0, 1080), b = Vector3.new(4850, 0, 1080), w = 22 },
		{ name = "Ponte_ConfluenciaSul",    a = Vector3.new(4960, 0, 1085), b = Vector3.new(5590, 0, 1140), w = 22 },
		{ name = "Ponte_CanalLeste_Oeste",  a = Vector3.new(5860, 0, 275),  b = Vector3.new(5860, 0, 405),  w = 18 },
		{ name = "Ponte_CanalLeste_Leste",  a = Vector3.new(6180, 0, 275),  b = Vector3.new(6180, 0, 405),  w = 18 },
		{ name = "Ponte_CanalOeste",        a = Vector3.new(4660, 0, -125), b = Vector3.new(4660, 0, 5),    w = 16 },
	}
	for _, br in ipairs(bridges) do
		ArchKit.BuildMonumentalBridge(fPontes, br.name, br.a, br.b, br.w, bridgeStone)
		summary.bridgesBuilt += 1
		task.wait()
	end

	-- ------------------------------------------------------------------------
	-- ETAPA 3: MONUMENTOS (CATEDRAL FLUVIAL, 4 TORRES DE MARÉ, ARCO AQUÁTICO)
	-- ------------------------------------------------------------------------
	local riverOpts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
		marginStuds = 8,
	}

	-- Catedral Fluvial voltada para o oeste (eixo da Ponte Arco Real e Ilhota da Confluência)
	local cathStone = P.StoneLight:Lerp(P.StoneMossy, 0.25)
	local cathedral = ArchKit.BuildCathedral(
		fMonumentos,
		"Catedral_Das_Aguas",
		Vector3.new(6060, 0, 620),
		-math.pi * 0.5,
		1.02,
		cathStone,
		P.RoofTealOld,
		riverOpts
	)
	if cathedral then
		summary.monumentsBuilt += 1
		-- Espelhos d'água espirituais ladeando a Catedral Fluvial
		local cathY = TerrainMath.SamplePoint(6060, 620)
		for _, side in ipairs({ -1, 1 }) do
			local basinModel = Instance.new("Model")
			basinModel.Name = if side < 0 then "EspelhoAgua_CatedralNorte" else "EspelhoAgua_CatedralSul"
			local bz = 620 + side * 86
			ArchKit.Part(basinModel, "BasinRim", Vector3.new(112, 3.0, 24), CFrame.new(6055, cathY + 1.0, bz), P.StoneLight, Enum.Material.Slate)
			local wPart = ArchKit.Part(basinModel, "BasinWater", Vector3.new(104, 2.2, 18), CFrame.new(6055, cathY + 1.6, bz), P.SpiritWater, Enum.Material.Glass, 0.28)
			wPart.CanCollide = false
			basinModel.Parent = fMonumentos
			WorkspaceOrganizer.OptimizeModel(basinModel, false, false)
		end
	end
	task.wait()

	-- Arco Aquático monumental sobre a entrada norte do canal da cidade
	buildWaterGateArch(fMonumentos, "Arco_Aquatico_Confluencia", Vector3.new(5280, 0, 110), 0.14, 152)
	summary.monumentsBuilt += 1

	-- Torre de Maré Central sobre a Ilhota da Confluência (marco visível no horizonte!)
	buildConfluenceTideTower(fMonumentos, "TorreMare_Confluencia", Vector3.new(5180, 0, 660), 54)
	summary.monumentsBuilt += 1
	task.wait()

	-- 3 Torres de Maré nas margens estratégicas da confluência
	local tideTowers = {
		{ name = "TorreMare_EntradaNorte", pos = Vector3.new(5720, 0, -310), baseW = 28, h = 148, landmark = true },
		{ name = "TorreMare_PontalOeste",  pos = Vector3.new(4460, 0, 220),  baseW = 24, h = 128, landmark = false },
		{ name = "TorreMare_FozSul",       pos = Vector3.new(5560, 0, 1440), baseW = 26, h = 138, landmark = true },
	}
	for _, tt in ipairs(tideTowers) do
		local tm = ArchKit.BuildMonumentalTower(
			fMonumentos,
			tt.name,
			tt.pos,
			tt.baseW,
			tt.h,
			P.StoneLight:Lerp(P.StoneMossy, 0.35),
			P.RoofTealOld,
			tt.landmark,
			riverOpts
		)
		if tm then
			summary.monumentsBuilt += 1
		end
		task.wait()
	end

	-- ------------------------------------------------------------------------
	-- ETAPA 4: PRAÇAS RIBEIRINHAS COM FONTES ESPIRITUAIS E JARDINS INTEGRADOS
	-- ------------------------------------------------------------------------
	local plazas = {
		{ name = "Praca_CaisLeste",       pos = Vector3.new(5815, 0, 620),  r = 52 },
		{ name = "Praca_MiranteOeste",    pos = Vector3.new(4680, 0, 110),  r = 46 },
		{ name = "Praca_JardimSudeste",   pos = Vector3.new(5790, 0, 1260), r = 48 },
		{ name = "Praca_CanaisNordeste",  pos = Vector3.new(6120, 0, -70),  r = 44 },
	}
	for _, pl in ipairs(plazas) do
		ArchKit.BuildMonumentalPlaza(fPracasJardins, pl.name, pl.pos, pl.r, false, true)
		TopoValidator.RegisterFootprint(pl.name, pl.pos.X, pl.pos.Z, pl.r * 2 + 8, pl.r * 2 + 8)
		summary.plazasBuilt += 1
		task.wait()
	end

	-- Caramanchões (pérgolas de pedra + trepadeiras) integrados aos quarteirões e passeios
	local arbors = {
		{ name = "Caramanchao_CaisLesteNorte", pos = Vector3.new(5720, 0, 110),  yaw = 0,              len = 44 },
		{ name = "Caramanchao_CaisLesteSul",   pos = Vector3.new(5730, 0, 880),  yaw = 0,              len = 48 },
		{ name = "Caramanchao_CanalLeste",     pos = Vector3.new(6020, 0, 265),  yaw = math.pi * 0.5,  len = 46 },
		{ name = "Caramanchao_CanalLesteSul",  pos = Vector3.new(6020, 0, 415),  yaw = math.pi * 0.5,  len = 46 },
		{ name = "Caramanchao_OesteMirante",   pos = Vector3.new(4800, 0, 100),  yaw = 0.2,            len = 40 },
		{ name = "Caramanchao_SudesteLago",    pos = Vector3.new(5560, 0, 1280), yaw = -0.6,           len = 42 },
		{ name = "Caramanchao_IlhotaSul",      pos = Vector3.new(4900, 0, 1080), yaw = math.pi * 0.5,  len = 36 },
	}
	for _, arb in ipairs(arbors) do
		buildPergolaArbor(fPracasJardins, arb.name, arb.pos, arb.yaw, arb.len)
		TopoValidator.RegisterFootprint(arb.name, arb.pos.X, arb.pos.Z, 20, arb.len + 6)
		summary.gardensBuilt += 1
	end
	task.wait()

	-- Canteiros elevados de pedra com árvores ribeirinhas integrados à malha urbana
	local treeSpots: { Vector3 } = {
		-- Orla Leste e Canal Leste
		Vector3.new(5705, 0, -210), Vector3.new(5705, 0, -40),  Vector3.new(5710, 0, 220),
		Vector3.new(5710, 0, 460),  Vector3.new(5715, 0, 760),  Vector3.new(5705, 0, 1020),
		Vector3.new(5950, 0, 270),  Vector3.new(6110, 0, 270),  Vector3.new(6290, 0, 270),
		Vector3.new(5950, 0, 410),  Vector3.new(6110, 0, 410),  Vector3.new(6290, 0, 410),
		Vector3.new(6240, 0, 620),  Vector3.new(6240, 0, 900),  Vector3.new(5980, 0, 1140),
		Vector3.new(5660, 0, 1370), Vector3.new(5950, 0, -180), Vector3.new(6300, 0, -120),
		-- Distrito Oeste e Orla Noroeste
		Vector3.new(4870, 0, -240), Vector3.new(4870, 0, 20),   Vector3.new(4810, 0, 220),
		Vector3.new(4560, 0, 250),  Vector3.new(4520, 0, -160), Vector3.new(4760, 0, -200),
		Vector3.new(4260, 0, 860),  Vector3.new(4280, 0, 1180),
	}
	for idx, tp in ipairs(treeSpots) do
		buildStonePlanterTree(fPracasJardins, "CanteiroArvore_" .. idx, tp, idx + 11)
		summary.gardensBuilt += 1
		if idx % 6 == 0 then
			task.wait()
		end
	end

	-- ------------------------------------------------------------------------
	-- ETAPA 5: DISTRITO OESTE E DISTRITO LESTE (55–65 EDIFÍCIOS RIBEIRINHOS)
	-- ------------------------------------------------------------------------
	type BuildingLot = {
		district: string,
		x: number,
		z: number,
		w: number,
		d: number,
		stories: number,
		styleIdx: number,
	}

	local sectorLists: { { BuildingLot } } = { {}, {}, {}, {} }
	local function addLot(sectorIdx: number, district: string, x: number, z: number, w: number, d: number, stories: number, styleIdx: number)
		if isInsideCanalZone(x, z, math.max(w, d) * 0.5 + 8) then
			return
		end
		table.insert(sectorLists[sectorIdx], {
			district = district,
			x = x,
			z = z,
			w = w,
			d = d,
			stories = stories,
			styleIdx = styleIdx,
		})
	end

	-- --- SETOR 1: DISTRITO OESTE (Península Noroeste + Terraço Sudoeste: ~23 candidatos) ---
	local westNorthX = { 4420, 4520, 4620, 4730, 4830 }
	for i, bx in ipairs(westNorthX) do
		addLot(1, "Oeste", bx, -295 + (i % 2) * 18, 30 + (i % 3) * 4, 24 + (i % 2) * 4, 2 + (i % 2), (i % 4) + 1)
		addLot(1, "Oeste", bx, -185 - (i % 2) * 14, 28 + ((i + 1) % 3) * 4, 22 + (i % 2) * 4, 2 + ((i + 1) % 3), ((i + 1) % 4) + 1)
	end
	local westSouthCoords = {
		{ 4440, 45 },  { 4555, 40 },  { 4815, 30 },  { 4865, 145 },
		{ 4555, 195 }, { 4710, 235 }, { 4390, 125 }, { 4360, -70 },
	}
	for i, c in ipairs(westSouthCoords) do
		addLot(1, "Oeste", c[1], c[2], 30 + (i % 3) * 3, 24 + (i % 2) * 3, 2 + (i % 3), (i % 4) + 1)
	end
	local westLakeZ = { 650, 770, 940, 1180, 1310 }
	for i, bz in ipairs(westLakeZ) do
		addLot(1, "Oeste", 4220 + (i % 2) * 28, bz, 28 + (i % 2) * 4, 24, 2 + (i % 2), ((i + 2) % 4) + 1)
	end

	-- --- SETOR 2: DISTRITO LESTE-NORTE (ao norte do Canal Leste: ~22 candidatos) ---
	local eastNorthCols = { 5790, 5915, 6045, 6235, 6365 }
	local eastNorthRows = { -285, -165, -25, 105, 225 }
	local enIdx = 0
	for _, bz in ipairs(eastNorthRows) do
		for _, bx in ipairs(eastNorthCols) do
			enIdx += 1
			local dPlazaNE = math.sqrt((bx - 6120) ^ 2 + (bz - (-70)) ^ 2)
			local dTowerN = math.sqrt((bx - 5720) ^ 2 + (bz - (-310)) ^ 2)
			if dPlazaNE > 72 and dTowerN > 62 then
				local jitterX = ((enIdx * 19) % 21) - 10
				local jitterZ = ((enIdx * 13) % 17) - 8
				local w = 30 + (enIdx % 4) * 3
				local d = 24 + ((enIdx + 1) % 3) * 3
				local stories = if bx < 5920 then 3 + (enIdx % 2) else 2 + (enIdx % 2)
				addLot(2, "Leste", bx + jitterX, bz + jitterZ, w, d, stories, (enIdx % 4) + 1)
			end
		end
	end

	-- --- SETOR 3: DISTRITO LESTE-CENTRAL (ao sul do Canal Leste e em volta da Catedral: 23 candidatos) ---
	local eastMidCoords = {
		{ 5780, 470 }, { 5905, 475 }, { 6050, 470 }, { 6210, 475 }, { 6355, 470 },
		{ 6280, 610 }, { 6395, 620 }, { 6280, 745 }, { 6395, 760 },
		{ 5795, 790 }, { 5920, 810 }, { 6065, 815 }, { 6200, 855 }, { 6350, 890 },
		{ 5775, 955 }, { 5915, 965 }, { 6060, 975 }, { 6205, 1005 }, { 6355, 1040 },
		{ 5755, 1095 }, { 5920, 1110 }, { 6080, 1130 }, { 6240, 1165 },
	}
	for i, c in ipairs(eastMidCoords) do
		local w = 32 + (i % 3) * 4
		local d = 24 + (i % 2) * 4
		local stories = 2 + (i % 3)
		addLot(3, "Leste", c[1], c[2], w, d, stories, ((i + 1) % 4) + 1)
	end

	-- --- SETOR 4: DISTRITO SUDESTE (ao redor da Praça Jardim Sudeste: 8 candidatos) ---
	local eastSouthCoords = {
		{ 5430, 1345 }, { 5645, 1395 }, { 5895, 1395 }, { 6045, 1320 },
		{ 6185, 1350 }, { 5975, 1475 }, { 5755, 1485 }, { 5350, 1465 },
	}
	for i, c in ipairs(eastSouthCoords) do
		addLot(4, "Leste", c[1], c[2], 30 + (i % 3) * 3, 24 + (i % 2) * 3, 2 + (i % 2), (i % 4) + 1)
	end

	-- Intercala os 4 setores em round-robin para garantir distribuição urbana equilibrada em todas as margens
	local lots: { BuildingLot } = {}
	local maxSectorLen = 0
	for _, sl in ipairs(sectorLists) do
		if #sl > maxSectorLen then
			maxSectorLen = #sl
		end
	end
	for i = 1, maxSectorLen do
		for _, sl in ipairs(sectorLists) do
			if sl[i] then
				table.insert(lots, sl[i])
			end
		end
	end

	-- Posiciona até 62 edifícios aprovados pelo TopoValidator (alvo oficial: 55–65)
	local TARGET_BUILDINGS = 62
	for idx, lot in ipairs(lots) do
		if summary.buildingsPlaced >= TARGET_BUILDINGS then
			break
		end

		local yaw = getWaterFacingYaw(lot.x, lot.z)
		local style = RIVER_STYLES[lot.styleIdx]
		local parentFolder = if lot.district == "Oeste" then fDistritoOeste else fDistritoLeste
		local bName = string.format("Edificio_%s_%02d", lot.district, idx)

		local model = ArchKit.BuildDetailedBuilding(
			parentFolder,
			bName,
			Vector3.new(lot.x, 0, lot.z),
			yaw,
			lot.w,
			lot.d,
			lot.stories,
			style,
			riverOpts
		)
		if model then
			summary.buildingsPlaced += 1
			if lot.district == "Oeste" then
				summary.buildingsWest += 1
			else
				summary.buildingsEast += 1
			end
		end

		if idx % 3 == 0 then
			task.wait()
		end
	end

	print(string.format(
		"[City3_Rios] Concluída! Edifícios: %d (Oeste=%d, Leste=%d) | Pontes: %d | Praças: %d | Jardins: %d | Cais/Canais: %d | Monumentos: %d",
		summary.buildingsPlaced,
		summary.buildingsWest,
		summary.buildingsEast,
		summary.bridgesBuilt,
		summary.plazasBuilt,
		summary.gardensBuilt,
		summary.quaysAndCanalsBuilt,
		summary.monumentsBuilt
	))

	return summary
end

return City3_Rios
