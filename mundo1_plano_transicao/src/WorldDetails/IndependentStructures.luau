--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	WorldDetails/IndependentStructures.luau
	Construtor completo das 52 Estruturas Independentes (13 por tile: NW, NE, SW, SE)
	conforme Seções 8, 10, 28 e 29.

	Tipos suportados (todos com arquitetura detalhada, NUNCA caixas, e validação TopoValidator):
	- Watchtower        -> Torres
	- AncientRuins      -> Ruinas
	- Sanctuary         -> Santuarios
	- MonumentalBridge  -> Pontes (via ArchKit.BuildMonumentalBridge)
	- MountainFort      -> Fortalezas
	- IsolatedHomestead -> Propriedades (via ArchKit.BuildDetailedBuilding + anexos rurais)
	- CavernPortal      -> Cavernas (integrado às cavernas esculpidas no relevo)
	- ObeliskMonument   -> Monumentos
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local IndependentStructures = {}

local P = WorldConfig.Palette
local B = WorldConfig.Biomes

export type StructureEntry = {
	id: string,
	name: string,
	kind: string,
	x: number,
	z: number,
	tile: string,
	allowSteep: boolean,
}

export type BuildSummary = {
	totalExpected: number,
	totalBuilt: number,
	byKind: { [string]: number },
	byTile: { [string]: number },
}

local KIND_TO_FOLDER: { [string]: string } = {
	Watchtower        = "Torres",
	AncientRuins      = "Ruinas",
	Sanctuary         = "Santuarios",
	MonumentalBridge  = "Pontes",
	MountainFort      = "Fortalezas",
	IsolatedHomestead = "Propriedades",
	CavernPortal      = "Cavernas",
	ObeliskMonument   = "Monumentos",
}

-- Direções exatas das 3 cavernas esculpidas em TerrainBuilder.BuildCavesAndWaterfalls
local CAVE_DIRECTIONS: { [string]: Vector3 } = {
	NW_04 = Vector3.new(0.7, 0, -0.7).Unit,
	NE_04 = Vector3.new(-0.7, 0, -0.7).Unit,
	SW_06 = Vector3.new(0.6, 0, 0.8).Unit,
}

-- ============================================================================
-- HELPERS DETERMINÍSTICOS E TOPOGRÁFICOS
-- ============================================================================

local function hashSeed(x: number, z: number): number
	local n = math.sin(x * 0.0137 + z * 0.0293) * 43758.5453
	return n - math.floor(n)
end

local function stonePaletteForBiome(biome: string): (Color3, Color3, Color3)
	if biome == B.TERRAS_ANTIGAS then
		return P.StoneAncient, P.StoneDark, P.RoofCharcoal
	elseif biome == B.MONTANHAS then
		return P.StoneSlate, P.StoneDark, P.RoofSlate
	elseif biome == B.FLORESTA_DENSA then
		return P.StoneMossy, P.StoneDark, P.RoofTealOld
	elseif biome == B.CAMPOS_SAVANAS then
		return P.StoneMid, P.StoneDark, P.RoofCharcoal
	else
		return P.StoneLight, P.StoneSlate, P.RoofTealOld
	end
end

local function tagStructure(model: Model, entry: StructureEntry, biome: string, analysisClass: string)
	model:SetAttribute("StructureId", entry.id)
	model:SetAttribute("StructureKind", entry.kind)
	model:SetAttribute("Tile", entry.tile)
	model:SetAttribute("Biome", biome)
	model:SetAttribute("TopoClass", analysisClass)
end

-- Valida posicionamento via TopoValidator com fallback controlado em terrenos montanhosos extremos
local function resolveValidatedPlacement(
	entry: StructureEntry,
	yawRad: number,
	width: number,
	depth: number,
	allowWater: boolean?
): (Vector3, TopoValidator.PlacementAnalysis)
	local desired = Vector3.new(entry.x, 0, entry.z)
	local opts1: TopoValidator.ValidationOptions = {
		allowSteepSlope = entry.allowSteep,
		allowWater = allowWater == true,
		preparePlateau = true,
	}
	local pos, analysis = TopoValidator.FindValidPlacement(entry.name, desired, yawRad, width, depth, opts1, 128)
	if pos and analysis.approved then
		return pos, analysis
	end

	-- 2ª tentativa controlada em encosta íngreme com raio expandido
	local opts2: TopoValidator.ValidationOptions = {
		allowSteepSlope = true,
		allowWater = allowWater == true,
		preparePlateau = true,
	}
	local pos2, analysis2 = TopoValidator.FindValidPlacement(entry.name, desired, yawRad, width, depth, opts2, 240)
	if pos2 and analysis2.approved then
		return pos2, analysis2
	end

	-- Último recurso seguro: usa o ponto original com platô preparado e fundação estendida
	local fallbackAnalysis = TopoValidator.AnalyzeFootprint(entry.name, desired, yawRad, width, depth, opts2)
	warn(string.format("[IndependentStructures] %s (%s) adaptado com platô reforçado em encosta extrema: %s", entry.id, entry.name, fallbackAnalysis.reason))
	return desired, fallbackAnalysis
end

-- Encontra o segmento de rio mais próximo e calcula o eixo transversal para atravessar de margem a margem
local function computeRiverCrossing(x: number, z: number): (Vector3, Vector3, number)
	local bestDist = 1e9
	local bestCenter = Vector3.new(x, 0, z)
	local bestDir = Vector3.new(1, 0, 0)
	local bestWidth = 170

	for _, pts in pairs(WorldConfig.Rivers) do
		for i = 1, #pts - 1 do
			local a = pts[i]
			local b = pts[i + 1]
			local dx = b.x - a.x
			local dz = b.z - a.z
			local l2 = dx * dx + dz * dz
			if l2 > 1 then
				local t = math.clamp(((x - a.x) * dx + (z - a.z) * dz) / l2, 0, 1)
				local px = a.x + t * dx
				local pz = a.z + t * dz
				local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
				if d < bestDist then
					bestDist = d
					bestCenter = Vector3.new(px, 0, pz)
					local tangent = Vector3.new(dx, 0, dz).Unit
					bestDir = Vector3.new(-tangent.Z, 0, tangent.X).Unit
					bestWidth = a.w + (b.w - a.w) * t
				end
			end
		end
	end

	-- Expande até encontrar margens secas sólidas em ambos os lados
	local halfSpan = math.clamp(bestWidth * 1.45, 130, 240)
	for _ = 1, 6 do
		local pA = bestCenter - bestDir * halfSpan
		local pB = bestCenter + bestDir * halfSpan
		local _, wA = TerrainMath.SamplePoint(pA.X, pA.Z)
		local _, wB = TerrainMath.SamplePoint(pB.X, pB.Z)
		if wA == nil and wB == nil then
			break
		end
		halfSpan += 28
	end

	local startPos = bestCenter - bestDir * halfSpan
	local endPos = bestCenter + bestDir * halfSpan
	return startPos, endPos, bestWidth
end

-- ============================================================================
-- 1. WATCHTOWER (Torres)
-- Torre de vigia de pedra com plataforma superior, ameias, lanterna e escada de base
-- ============================================================================
local function buildWatchtower(folder: Folder, entry: StructureEntry): Model
	local yaw = hashSeed(entry.x, entry.z) * math.pi * 2
	local baseW = 24
	local pos, analysis = resolveValidatedPlacement(entry, yaw, baseW + 4, baseW + 4, false)
	TopoValidator.RegisterFootprint(entry.name, pos.X, pos.Z, baseW + 4, baseW + 4)

	local floorY = analysis.recommendedFloorY
	if analysis.class ~= "Classe1_Plano" then
		TopoValidator.PrepareTerrainPlateau(pos, yaw, baseW + 6, baseW + 6, floorY, Enum.Material.Cobblestone)
	end

	local _, _, biome = TerrainMath.SamplePoint(pos.X, pos.Z)
	local stoneMain, stoneTrim, roofCol = stonePaletteForBiome(biome)

	local model = Instance.new("Model")
	model.Name = entry.name

	TopoValidator.BuildFoundationAndRetainingWall(model, pos, yaw, baseW + 4, baseW + 4, floorY, analysis.foundationBottomY, P.StoneDark)

	-- Orienta a porta para o lado mais baixo/acessível da encosta
	local lowDir = analysis.lowestEdgeDir
	local doorYaw = math.atan2(lowDir.X, lowDir.Z)
	local cf = CFrame.new(pos.X, floorY, pos.Z) * CFrame.Angles(0, doorYaw, 0)

	-- Base robusta + 4 contrafortes de canto
	local lowerH = 24
	local upperH = 26
	local totalH = lowerH + upperH
	ArchKit.Part(model, "TowerLower", Vector3.new(baseW, lowerH, baseW), cf * CFrame.new(0, lowerH * 0.5, 0), stoneMain, Enum.Material.Cobblestone)
	ArchKit.Part(model, "BeltCornice", Vector3.new(baseW + 2.6, 2.0, baseW + 2.6), cf * CFrame.new(0, lowerH, 0), stoneTrim, Enum.Material.Slate)

	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "BaseButtress", Vector3.new(5.5, lowerH * 0.78, 6.0),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, lowerH * 0.39, baseW * 0.5 + 3.0), stoneTrim, Enum.Material.Slate)
	end

	-- Corpo superior ligeiramente afilado + seteiras
	local upperW = baseW - 3.6
	ArchKit.Part(model, "TowerUpper", Vector3.new(upperW, upperH, upperW), cf * CFrame.new(0, lowerH + upperH * 0.5, 0), stoneMain:Lerp(P.StoneLight, 0.1), Enum.Material.Slate)
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		local fCF = cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, lowerH + upperH * 0.52, upperW * 0.5 + 0.15)
		ArchKit.Part(model, "Trim", Vector3.new(2.2, 7.2, 0.6), fCF, P.StoneDark, Enum.Material.Slate)
		ArchKit.Part(model, "WindowGlass", Vector3.new(1.1, 5.8, 0.75), fCF, P.WindowAmber, Enum.Material.Glass, 0.25)
	end

	-- Plataforma superior em balanço apoiada por mísulas + ameias nos 4 lados
	local platW = baseW + 5.0
	ArchKit.Part(model, "WatchPlatform", Vector3.new(platW, 2.4, platW), cf * CFrame.new(0, totalH + 1.2, 0), stoneTrim, Enum.Material.Slate)
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		local sideCF = cf * CFrame.Angles(0, ang, 0)
		-- Mísulas de apoio sob a plataforma
		for _, ox in ipairs({ -7, 0, 7 }) do
			ArchKit.Wedge(model, "Corbel", Vector3.new(2.2, 4.4, 3.6),
				sideCF * CFrame.new(ox, totalH - 2.2, upperW * 0.5 + 1.8) * CFrame.Angles(math.pi, 0, 0), P.StoneDark, Enum.Material.Slate)
		end
		-- Parapeito + 4 merlões (ameias)
		ArchKit.Part(model, "ParapetWall", Vector3.new(platW, 3.0, 2.0), sideCF * CFrame.new(0, totalH + 3.9, platW * 0.5 - 1.0), stoneMain, Enum.Material.Cobblestone)
		for mIdx = -1.5, 1.5, 1 do
			ArchKit.Part(model, "Merlon", Vector3.new(3.6, 2.8, 2.2),
				sideCF * CFrame.new(mIdx * (platW * 0.27), totalH + 6.7, platW * 0.5 - 1.0), stoneTrim, Enum.Material.Slate)
		end
	end

	-- Abrigo de vigia no topo (4 pilares de madeira/ferro + telhado piramidal em 4 cunhas)
	local roofBaseY = totalH + 13.0
	local shelterW = upperW * 0.62
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "RoofPost", Vector3.new(1.5, 10.8, 1.5),
				cf * CFrame.new(sx * (shelterW * 0.5 - 0.8), totalH + 7.6, sz * (shelterW * 0.5 - 0.8)), P.WoodDark, Enum.Material.Wood)
		end
	end
	local roofH = 10.5
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "WatchRoof", Vector3.new(shelterW + 4.4, roofH, (shelterW + 4.4) * 0.5),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, roofBaseY + roofH * 0.5, (shelterW + 4.4) * 0.25), roofCol, Enum.Material.Slate)
	end
	ArchKit.Part(model, "Finial", Vector3.new(1.0, 5.5, 1.0), cf * CFrame.new(0, roofBaseY + roofH + 2.5, 0), P.BronzeAged, Enum.Material.Metal)

	-- Lanterna de sinalização na plataforma superior + lanterna junto à entrada
	ArchKit.AddLantern(model, (cf * CFrame.new(platW * 0.34, totalH + 2.4, platW * 0.34)).Position, 9, false)
	ArchKit.AddLantern(model, (cf * CFrame.new(6.5, 0, baseW * 0.5 + 4.5)).Position, 10, false)

	-- Portal de entrada + escada de base descendo até o terreno
	ArchKit.Part(model, "DoorFrame", Vector3.new(7.4, 10.2, 2.0), cf * CFrame.new(0, 5.1, baseW * 0.5 + 0.5), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "DoorWood", Vector3.new(5.2, 8.6, 1.0), cf * CFrame.new(0, 4.3, baseW * 0.5 + 0.4), P.WoodDark, Enum.Material.WoodPlanks)
	for step = 1, 6 do
		local stepZ = baseW * 0.5 + 1.8 + (step - 1) * 1.8
		local stepY = 0.6 - (step - 1) * 1.1
		local wPos = (cf * CFrame.new(0, 0, stepZ)).Position
		local gY = TerrainMath.SamplePoint(wPos.X, wPos.Z)
		local topY = math.max(floorY + stepY, gY + 0.4)
		local botY = math.min(gY - 3.0, topY - 2.0)
		local sh = math.max(2.0, topY - botY)
		ArchKit.Part(model, "BaseStair_" .. step, Vector3.new(8.2 + step * 0.5, sh, 2.0),
			CFrame.new(wPos.X, botY + sh * 0.5, wPos.Z) * CFrame.Angles(0, doorYaw, 0), stoneMain, Enum.Material.Cobblestone)
	end

	model.PrimaryPart = model:FindFirstChild("TowerLower") :: BasePart?
	tagStructure(model, entry, biome, analysis.class)
	model.Parent = folder
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- ============================================================================
-- 2. ANCIENT RUINS (Ruinas)
-- Paredes quebradas, colunas caídas, arcos semirruídos, lajes musgosas e altar central
-- ============================================================================
local function buildAncientRuins(folder: Folder, entry: StructureEntry): Model
	local yaw = hashSeed(entry.x, entry.z) * math.pi * 2
	local spanW, spanD = 56, 56
	local pos, analysis = resolveValidatedPlacement(entry, yaw, spanW, spanD, false)
	TopoValidator.RegisterFootprint(entry.name, pos.X, pos.Z, spanW, spanD)

	local floorY = analysis.recommendedFloorY
	if analysis.class ~= "Classe1_Plano" then
		TopoValidator.PrepareTerrainPlateau(pos, yaw, spanW + 6, spanD + 6, floorY, Enum.Material.Cobblestone)
	end

	local _, _, biome = TerrainMath.SamplePoint(pos.X, pos.Z)
	local stoneMain, stoneTrim, _ = stonePaletteForBiome(biome)

	local model = Instance.new("Model")
	model.Name = entry.name

	TopoValidator.BuildFoundationAndRetainingWall(model, pos, yaw, spanW - 4, spanD - 4, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(pos.X, floorY, pos.Z) * CFrame.Angles(0, yaw, 0)

	-- Lajes de pedra musgosa formando o pátio das ruínas
	for ix = -2, 2 do
		for iz = -2, 2 do
			local hNoise = hashSeed(entry.x + ix * 31, entry.z + iz * 47)
			if hNoise > 0.14 then
				local col = if hNoise > 0.55 then P.StoneMossy else stoneMain
				ArchKit.Part(model, "MossyFlagstone", Vector3.new(9.6, 1.4, 9.6),
					cf * CFrame.new(ix * 10.2, 0.4 + (hNoise - 0.5) * 0.4, iz * 10.2) * CFrame.Angles(0, (hNoise - 0.5) * 0.08, 0),
					col, if hNoise > 0.55 then Enum.Material.Cobblestone else Enum.Material.Slate)
			end
		end
	end

	-- Paredes quebradas escalonadas no perímetro (simulando colapso antigo)
	local wallSegments = {
		{ x = -22, z = -12, w = 3.2, h = 16, d = 22, rot = 0 },
		{ x = -22, z = 8,   w = 3.2, h = 9,  d = 14, rot = 0 },
		{ x = 22,  z = -10, w = 3.2, h = 13, d = 18, rot = 0 },
		{ x = 22,  z = 14,  w = 3.2, h = 7,  d = 12, rot = 0 },
		{ x = -8,  z = -23, w = 24,  h = 18, d = 3.4, rot = 0 },
		{ x = 14,  z = -23, w = 14,  h = 10, d = 3.4, rot = 0 },
	}
	for idx, ws in ipairs(wallSegments) do
		ArchKit.Part(model, "BrokenWall_" .. idx, Vector3.new(ws.w, ws.h, ws.d),
			cf * CFrame.new(ws.x, ws.h * 0.5, ws.z), stoneMain, Enum.Material.Cobblestone)
		-- Cunhas irregulares no topo quebrado
		ArchKit.Wedge(model, "WallRuinTop_" .. idx, Vector3.new(math.min(ws.w, ws.d), 4.2, math.max(ws.w, ws.d) * 0.45),
			cf * CFrame.new(ws.x, ws.h + 2.1, ws.z) * CFrame.Angles(0, ws.w > ws.d and math.pi * 0.5 or 0, 0),
			P.StoneMossy, Enum.Material.Slate)
	end

	-- Dois arcos semirruídos monumentais (entrada sul + transepto norte)
	for _, az in ipairs({ 20, -14 }) do
		for _, sx in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "ArchPier", Vector3.new(4.2, 20, 4.2),
				cf * CFrame.new(sx * 9.5, 10, az), stoneTrim, Enum.Material.Slate)
			ArchKit.Part(model, "ArchCapital", Vector3.new(5.4, 1.8, 5.4),
				cf * CFrame.new(sx * 9.5, 20.6, az), P.StoneLight, Enum.Material.Slate)
		end
		-- Verga / arco parcial quebrado no topo
		if az == 20 then
			ArchKit.Part(model, "ArchLintel", Vector3.new(23, 3.2, 4.4), cf * CFrame.new(0, 22.8, az), stoneMain, Enum.Material.Cobblestone)
		else
			ArchKit.Part(model, "BrokenArchL", Vector3.new(10.5, 3.0, 4.2), cf * CFrame.new(-6.2, 22.4, az) * CFrame.Angles(0, 0, 0.08), stoneMain, Enum.Material.Cobblestone)
			ArchKit.Part(model, "BrokenArchR", Vector3.new(7.5, 2.8, 4.2), cf * CFrame.new(7.6, 22.2, az) * CFrame.Angles(0, 0, -0.12), stoneMain, Enum.Material.Cobblestone)
		end
	end

	-- Colunas em pé (inteiras e partidas) + 2 colunas caídas tombadas no chão
	local standingCols = {
		{ x = -14, z = -4, h = 17 },
		{ x = -14, z = 10, h = 11 },
		{ x = 14,  z = -4, h = 14 },
		{ x = 14,  z = 10, h = 7  },
	}
	for idx, c in ipairs(standingCols) do
		ArchKit.Part(model, "ColBase_" .. idx, Vector3.new(4.0, 1.6, 4.0), cf * CFrame.new(c.x, 0.8, c.z), stoneTrim, Enum.Material.Slate)
		ArchKit.Cylinder(model, "ColShaft_" .. idx, Vector3.new(c.h, 2.8, 2.8),
			cf * CFrame.new(c.x, 1.6 + c.h * 0.5, c.z) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Limestone)
	end
	-- Colunas caídas sobre as lajes
	ArchKit.Cylinder(model, "FallenColumn_1", Vector3.new(13, 2.8, 2.8),
		cf * CFrame.new(-7.5, 2.2, 11.5) * CFrame.Angles(0, 0.55, 0.05), P.StoneLight, Enum.Material.Limestone)
	ArchKit.Cylinder(model, "FallenColumn_2", Vector3.new(10.5, 2.6, 2.6),
		cf * CFrame.new(9.5, 2.1, -11.5) * CFrame.Angles(0, -0.82, -0.04), P.StoneMossy, Enum.Material.Limestone)

	-- Altar central ancestral gasto
	ArchKit.Part(model, "AltarStep1", Vector3.new(14, 1.5, 14), cf * CFrame.new(0, 1.2, 0), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "AltarStep2", Vector3.new(10, 1.5, 10), cf * CFrame.new(0, 2.7, 0), stoneMain, Enum.Material.Cobblestone)
	ArchKit.Part(model, "AltarTable", Vector3.new(6.8, 3.8, 4.2), cf * CFrame.new(0, 5.3, 0), P.MarblePale, Enum.Material.Limestone)
	ArchKit.Part(model, "AltarRuneTrim", Vector3.new(7.2, 0.6, 4.6), cf * CFrame.new(0, 7.2, 0), P.BronzeAged, Enum.Material.Metal)

	-- Escombros e uma lanterna antiga bruxuleante
	for i = 1, 5 do
		local ang = i * 1.25
		ArchKit.Part(model, "Rubble_" .. i, Vector3.new(3.2, 2.2, 2.6),
			cf * CFrame.new(math.cos(ang) * 17, 1.5, math.sin(ang) * 16) * CFrame.Angles(0.2 * i, ang, 0.15),
			P.StoneMossy, Enum.Material.Rock)
	end
	ArchKit.AddLantern(model, (cf * CFrame.new(6.2, 1.0, 6.2)).Position, 9, true)

	model.PrimaryPart = model:FindFirstChild("AltarTable") :: BasePart?
	tagStructure(model, entry, biome, analysis.class)
	model.Parent = folder
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- ============================================================================
-- 3. SANCTUARY (Santuarios)
-- Colunata circular/quadrada, altar de pedra clara, bacia de água ciano e lanternas
-- ============================================================================
local function buildSanctuary(folder: Folder, entry: StructureEntry): Model
	local yaw = hashSeed(entry.x, entry.z) * math.pi * 2
	local radius = 28
	local pos, analysis = resolveValidatedPlacement(entry, yaw, radius * 2, radius * 2, false)
	TopoValidator.RegisterFootprint(entry.name, pos.X, pos.Z, radius * 2, radius * 2)

	local floorY = analysis.recommendedFloorY
	if analysis.class ~= "Classe1_Plano" then
		TopoValidator.PrepareTerrainPlateau(pos, yaw, radius * 2 + 6, radius * 2 + 6, floorY, Enum.Material.Cobblestone)
	end

	local _, _, biome = TerrainMath.SamplePoint(pos.X, pos.Z)
	local model = Instance.new("Model")
	model.Name = entry.name

	TopoValidator.BuildFoundationAndRetainingWall(model, pos, yaw, radius * 1.75, radius * 1.75, floorY, analysis.foundationBottomY, P.StoneSlate)

	local cf = CFrame.new(pos.X, floorY, pos.Z) * CFrame.Angles(0, yaw, 0)
	local isCircular = hashSeed(entry.x + 17, entry.z - 23) > 0.45

	-- Plataforma cerimonial em 3 degraus de pedra clara
	ArchKit.Cylinder(model, "SanctuaryTier1", Vector3.new(2.0, radius * 1.9, radius * 1.9),
		cf * CFrame.new(0, 1.0, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Cylinder(model, "SanctuaryTier2", Vector3.new(1.8, radius * 1.65, radius * 1.65),
		cf * CFrame.new(0, 2.8, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Slate)
	ArchKit.Cylinder(model, "SanctuaryTier3", Vector3.new(1.4, radius * 1.38, radius * 1.38),
		cf * CFrame.new(0, 4.3, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.MarblePale, Enum.Material.Limestone)

	local deckY = 5.0
	local colH = 19.0
	local colCount = 8
	local colPositions: { Vector3 } = {}

	if isCircular then
		local rCol = radius * 0.72
		for i = 0, colCount - 1 do
			local ang = (i / colCount) * math.pi * 2
			table.insert(colPositions, Vector3.new(math.cos(ang) * rCol, 0, math.sin(ang) * rCol))
		end
	else
		local s = radius * 0.62
		colPositions = {
			Vector3.new(-s, 0, -s), Vector3.new(0, 0, -s), Vector3.new(s, 0, -s),
			Vector3.new(s, 0, 0),   Vector3.new(s, 0, s),  Vector3.new(0, 0, s),
			Vector3.new(-s, 0, s),  Vector3.new(-s, 0, 0),
		}
	end

	-- Colunata completa + arquitrave conectando as colunas
	for i, lp in ipairs(colPositions) do
		local cCF = cf * CFrame.new(lp.X, deckY, lp.Z)
		ArchKit.Part(model, "ColPlinth_" .. i, Vector3.new(4.2, 2.0, 4.2), cCF * CFrame.new(0, 1.0, 0), P.StoneSlate, Enum.Material.Slate)
		ArchKit.Cylinder(model, "ColShaft_" .. i, Vector3.new(colH, 2.6, 2.6),
			cCF * CFrame.new(0, 2.0 + colH * 0.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.MarblePale, Enum.Material.Limestone)
		ArchKit.Part(model, "ColCapital_" .. i, Vector3.new(4.4, 1.8, 4.4), cCF * CFrame.new(0, 2.0 + colH + 0.9, 0), P.StoneLight, Enum.Material.Slate)

		local nextLp = colPositions[(i % #colPositions) + 1]
		local segVec = nextLp - lp
		local segLen = segVec.Magnitude
		local segYaw = math.atan2(segVec.X, segVec.Z)
		local mid = (lp + nextLp) * 0.5
		ArchKit.Part(model, "Architrave_" .. i, Vector3.new(2.8, 2.6, segLen + 1.2),
			cf * CFrame.new(mid.X, deckY + colH + 4.1, mid.Z) * CFrame.Angles(0, segYaw, 0), P.StoneLight, Enum.Material.Limestone)
	end

	-- Bacia espiritual ciano no centro + altar de pedra clara atrás da bacia
	ArchKit.Cylinder(model, "SpiritBasinRim", Vector3.new(3.2, 15.5, 15.5),
		cf * CFrame.new(0, deckY + 1.6, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.MarblePale, Enum.Material.Limestone)
	local basinWater = ArchKit.Cylinder(model, "SpiritBasinWater", Vector3.new(2.6, 12.6, 12.6),
		cf * CFrame.new(0, deckY + 2.0, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.SpiritWater, Enum.Material.Glass)
	basinWater.Transparency = 0.22
	basinWater.CanCollide = false
	local wLight = Instance.new("PointLight")
	wLight.Color = P.WindowSpirit
	wLight.Brightness = 0.9
	wLight.Range = 30
	wLight.Shadows = false
	wLight.Parent = basinWater

	-- Altar elevado de pedra clara + estela de bronze
	ArchKit.Part(model, "AltarPedestal", Vector3.new(9.5, 3.6, 5.0), cf * CFrame.new(0, deckY + 1.8, -10.5), P.MarblePale, Enum.Material.Limestone)
	ArchKit.Part(model, "AltarTop", Vector3.new(10.6, 1.0, 5.8), cf * CFrame.new(0, deckY + 4.0, -10.5), P.BronzeAged, Enum.Material.Metal)
	ArchKit.Part(model, "AltarBackStele", Vector3.new(5.0, 12.5, 1.4), cf * CFrame.new(0, deckY + 9.5, -12.6), P.StoneLight, Enum.Material.Slate)

	-- 4 lanternas espirituais ao redor do santuário
	for i = 0, 3 do
		local ang = (i / 4) * math.pi * 2 + math.pi * 0.25
		local lPos = (cf * CFrame.new(math.cos(ang) * (radius * 0.52), deckY, math.sin(ang) * (radius * 0.52))).Position
		ArchKit.AddLantern(model, lPos, 10, true)
	end

	model.PrimaryPart = model:FindFirstChild("SanctuaryTier1") :: BasePart?
	tagStructure(model, entry, biome, analysis.class)
	model.Parent = folder
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- ============================================================================
-- 4. MONUMENTAL BRIDGE (Pontes)
-- Ponte monumental em arco atravessando o rio/desfiladeiro (ArchKit.BuildMonumentalBridge)
-- ============================================================================
local function buildMonumentalBridge(folder: Folder, entry: StructureEntry): Model
	local startPos, endPos = computeRiverCrossing(entry.x, entry.z)
	local vec = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z)
	local yaw = math.atan2(vec.X, vec.Z)

	-- Auditoria topográfica obrigatória nas duas cabeceiras via TopoValidator
	local opts: TopoValidator.ValidationOptions = { allowSteepSlope = true, allowWater = true, ignoreOverlap = true }
	local aStart = TopoValidator.AnalyzeFootprint(entry.name .. "_CabA", startPos, yaw, 28, 20, opts)
	local aEnd = TopoValidator.AnalyzeFootprint(entry.name .. "_CabB", endPos, yaw, 28, 20, opts)
	TopoValidator.RegisterFootprint(entry.name .. "_CabA", startPos.X, startPos.Z, 28, 20)
	TopoValidator.RegisterFootprint(entry.name .. "_CabB", endPos.X, endPos.Z, 28, 20)

	local _, _, biome = TerrainMath.SamplePoint(entry.x, entry.z)
	local stoneMain, stoneTrim, _ = stonePaletteForBiome(biome)

	local bridgeWidth = 24
	local model = ArchKit.BuildMonumentalBridge(folder, entry.name, startPos, endPos, bridgeWidth, stoneMain)

	-- Pilares/obeliscos ornamentais nas 4 esquinas das cabeceiras
	local yA = TerrainMath.SamplePoint(startPos.X, startPos.Z)
	local yB = TerrainMath.SamplePoint(endPos.X, endPos.Z)
	for _, endPt in ipairs({ { startPos.X, yA + 4, startPos.Z }, { endPos.X, yB + 4, endPos.Z } }) do
		local endCF = CFrame.new(endPt[1], endPt[2], endPt[3]) * CFrame.Angles(0, yaw, 0)
		for _, side in ipairs({ -1, 1 }) do
			local pCF = endCF * CFrame.new(side * (bridgeWidth * 0.5 + 1.4), 0, 0)
			ArchKit.Part(model, "BridgePylon", Vector3.new(4.2, 16, 4.2), pCF * CFrame.new(0, 8, 0), stoneTrim, Enum.Material.Slate)
			ArchKit.Part(model, "PylonBand", Vector3.new(4.6, 1.2, 4.6), pCF * CFrame.new(0, 14.5, 0), P.BronzeAged, Enum.Material.Metal)
			ArchKit.Part(model, "PylonCap", Vector3.new(5.2, 2.2, 5.2), pCF * CFrame.new(0, 17.0, 0), P.StoneLight, Enum.Material.Slate)
		end
	end

	local bestClass = if aStart.approved and aEnd.approved then aStart.class else "Classe3_EncostaIngreme"
	tagStructure(model, entry, biome, bestClass)
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- ============================================================================
-- 5. MOUNTAIN FORT (Fortalezas)
-- Pequena fortaleza de passagem/montanha com muralha externa, bastião central, contrafortes e portão
-- ============================================================================
local function buildMountainFort(folder: Folder, entry: StructureEntry): Model
	local yaw = hashSeed(entry.x, entry.z) * math.pi * 2
	local fortW, fortD = 76, 76
	local pos, analysis = resolveValidatedPlacement(entry, yaw, fortW, fortD, false)
	TopoValidator.RegisterFootprint(entry.name, pos.X, pos.Z, fortW, fortD)

	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(pos, yaw, fortW + 10, fortD + 10, floorY, Enum.Material.Cobblestone)

	local _, _, biome = TerrainMath.SamplePoint(pos.X, pos.Z)
	local stoneMain, stoneTrim, roofCol = stonePaletteForBiome(biome)

	local model = Instance.new("Model")
	model.Name = entry.name

	TopoValidator.BuildFoundationAndRetainingWall(model, pos, yaw, fortW + 4, fortD + 4, floorY, analysis.foundationBottomY, P.StoneDark)

	local lowDir = analysis.lowestEdgeDir
	local gateYaw = math.atan2(lowDir.X, lowDir.Z)
	local cf = CFrame.new(pos.X, floorY, pos.Z) * CFrame.Angles(0, gateYaw, 0)

	-- Pátio interno pavimentado
	ArchKit.Part(model, "CourtyardFloor", Vector3.new(fortW - 4, 1.6, fortD - 4), cf * CFrame.new(0, 0.8, 0), P.StoneMid, Enum.Material.Cobblestone)

	local wallH = 22
	local wallT = 5.5
	local halfW = fortW * 0.5 - wallT * 0.5
	local halfD = fortD * 0.5 - wallT * 0.5

	-- 3 muralhas contínuas (Norte, Leste, Oeste) + muralha frontal (+Z) com portão fortificado
	local solidWalls = {
		{ pos = Vector3.new(0, wallH * 0.5, -halfD), size = Vector3.new(fortW, wallH, wallT), ang = math.pi },
		{ pos = Vector3.new(-halfW, wallH * 0.5, 0), size = Vector3.new(fortD, wallH, wallT), ang = -math.pi * 0.5 },
		{ pos = Vector3.new(halfW, wallH * 0.5, 0),  size = Vector3.new(fortD, wallH, wallT), ang = math.pi * 0.5 },
	}
	for idx, w in ipairs(solidWalls) do
		local wCF = cf * CFrame.new(w.pos) * CFrame.Angles(0, w.ang, 0)
		ArchKit.Part(model, "OuterWall_" .. idx, w.size, wCF, stoneMain, Enum.Material.Cobblestone)
		ArchKit.Part(model, "WallWalk_" .. idx, Vector3.new(w.size.X, 1.4, w.size.Z + 1.6),
			cf * CFrame.new(w.pos.X, wallH + 0.7, w.pos.Z) * CFrame.Angles(0, w.ang, 0), stoneTrim, Enum.Material.Slate)
		-- Ameias ao longo do topo da muralha
		local count = 6
		for m = 0, count - 1 do
			local mx = -w.size.X * 0.4 + (m / (count - 1)) * (w.size.X * 0.8)
			ArchKit.Part(model, "Merlon", Vector3.new(4.8, 3.6, 2.2),
				cf * CFrame.new(w.pos.X, wallH + 3.2, w.pos.Z) * CFrame.Angles(0, w.ang, 0) * CFrame.new(mx, 0, w.size.Z * 0.5 - 1.1),
				stoneTrim, Enum.Material.Slate)
		end
		-- Contrafortes externos na muralha
		for _, bx in ipairs({ -w.size.X * 0.25, w.size.X * 0.25 }) do
			ArchKit.Wedge(model, "WallButtress", Vector3.new(4.0, wallH * 0.75, 5.5),
				cf * CFrame.new(w.pos.X, wallH * 0.375, w.pos.Z) * CFrame.Angles(0, w.ang, 0) * CFrame.new(bx, 0, w.size.Z * 0.5 + 2.75),
				P.StoneDark, Enum.Material.Slate)
		end
	end

	-- Muralha frontal (+Z) com portão central navegável e torres gêmeas de guarda
	local sideLen = (fortW - 18) * 0.5
	for _, sx in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "FrontWallWing", Vector3.new(sideLen, wallH, wallT),
			cf * CFrame.new(sx * (9 + sideLen * 0.5), wallH * 0.5, halfD), stoneMain, Enum.Material.Cobblestone)
		ArchKit.Part(model, "GateTower", Vector3.new(10.5, wallH + 14, 11.5),
			cf * CFrame.new(sx * 11.5, (wallH + 14) * 0.5, halfD + 1.5), stoneTrim, Enum.Material.Slate)
		ArchKit.Part(model, "GateTowerCrown", Vector3.new(12.0, 2.2, 13.0),
			cf * CFrame.new(sx * 11.5, wallH + 14.5, halfD + 1.5), P.StoneDark, Enum.Material.Slate)
	end
	ArchKit.Part(model, "GateLintel", Vector3.new(18, 9, wallT + 2.5), cf * CFrame.new(0, wallH - 3.0, halfD + 0.5), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "Portcullis", Vector3.new(13, 3.2, 1.0), cf * CFrame.new(0, 12.0, halfD + 0.5), P.IronDark, Enum.Material.Metal)

	-- 4 Torreões de esquina maciços
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			local cornerCF = cf * CFrame.new(sx * halfW, 0, sz * halfD)
			ArchKit.Part(model, "CornerBastion", Vector3.new(13, wallH + 12, 13), cornerCF * CFrame.new(0, (wallH + 12) * 0.5, 0), stoneTrim, Enum.Material.Slate)
			ArchKit.Part(model, "BastionCrown", Vector3.new(14.8, 2.2, 14.8), cornerCF * CFrame.new(0, wallH + 12.5, 0), P.StoneDark, Enum.Material.Slate)
		end
	end

	-- Bastião Central (Torre-Menagem de 2 pavimentos com contrafortes e telhado inclinado)
	local keepW, keepD, keepH = 26, 26, 38
	ArchKit.Part(model, "CentralKeep", Vector3.new(keepW, keepH, keepD), cf * CFrame.new(0, keepH * 0.5, -4), stoneMain:Lerp(P.StoneLight, 0.1), Enum.Material.Cobblestone)
	ArchKit.Part(model, "KeepCornice", Vector3.new(keepW + 2.8, 2.0, keepD + 2.8), cf * CFrame.new(0, keepH, -4), P.StoneDark, Enum.Material.Slate)
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "KeepButtress", Vector3.new(4.4, keepH * 0.65, 5.2),
			cf * CFrame.new(0, 0, -4) * CFrame.Angles(0, ang, 0) * CFrame.new(0, keepH * 0.325, keepW * 0.5 + 2.6), stoneTrim, Enum.Material.Slate)
	end
	ArchKit.BuildGableRoof(model, cf * CFrame.new(0, keepH + 1.0, -4), keepW, keepD, 11, roofCol, Enum.Material.Slate)

	-- Lanternas no portão e no pátio
	ArchKit.AddLantern(model, (cf * CFrame.new(-8.5, 1.5, halfD + 8.5)).Position, 11, false)
	ArchKit.AddLantern(model, (cf * CFrame.new(8.5, 1.5, halfD + 8.5)).Position, 11, false)
	ArchKit.AddLantern(model, (cf * CFrame.new(0, 1.5, 14)).Position, 11, false)

	model.PrimaryPart = model:FindFirstChild("CentralKeep") :: BasePart?
	tagStructure(model, entry, biome, analysis.class)
	model.Parent = folder
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- ============================================================================
-- 6. ISOLATED HOMESTEAD (Propriedades)
-- Casa rural/eremitério detalhado (ArchKit.BuildDetailedBuilding) + muro baixo, lenha/celeiro e lanterna
-- ============================================================================
local function buildIsolatedHomestead(folder: Folder, entry: StructureEntry): Model
	local yaw = hashSeed(entry.x, entry.z) * math.pi * 2
	local _, _, biome = TerrainMath.SamplePoint(entry.x, entry.z)

	-- Estilo adaptado ao bioma local
	local style: ArchKit.HouseStyle
	if biome == B.FLORESTA_DENSA or biome == B.VALES_FLUVIAIS then
		style = {
			wallColor = P.PlasterCold,
			wallMaterial = Enum.Material.SmoothPlastic,
			trimColor = P.WoodDark,
			roofColor = P.RoofTealOld,
			roofMaterial = Enum.Material.Slate,
			windowColor = P.WindowAmber,
			halfTimber = true,
			chimney = true,
		}
	elseif biome == B.MONTANHAS then
		style = {
			wallColor = P.StoneSlate,
			wallMaterial = Enum.Material.Cobblestone,
			trimColor = P.StoneDark,
			roofColor = P.RoofSlate,
			roofMaterial = Enum.Material.Slate,
			windowColor = P.WindowAmber,
			buttresses = true,
			chimney = true,
		}
	elseif biome == B.TERRAS_ANTIGAS then
		style = {
			wallColor = P.StoneAncient,
			wallMaterial = Enum.Material.Slate,
			trimColor = P.StoneDark,
			roofColor = P.RoofCharcoal,
			roofMaterial = Enum.Material.Basalt,
			windowColor = P.WindowSpirit,
			octagonalCap = false,
			buttresses = true,
			chimney = true,
		}
	else
		style = {
			wallColor = P.PlasterCold:Lerp(P.WoodWeathered, 0.2),
			wallMaterial = Enum.Material.Limestone,
			trimColor = P.WoodWeathered,
			roofColor = P.RoofCharcoal,
			roofMaterial = Enum.Material.WoodPlanks,
			windowColor = P.WindowAmber,
			halfTimber = true,
			chimney = true,
		}
	end

	local compound = Instance.new("Model")
	compound.Name = entry.name

	local houseW, houseD, stories = 28, 22, 2
	local desired = Vector3.new(entry.x, 0, entry.z)
	local houseModel, analysis = ArchKit.BuildDetailedBuilding(
		compound,
		entry.name .. "_Casa",
		desired,
		yaw,
		houseW,
		houseD,
		stories,
		style,
		{ allowSteepSlope = entry.allowSteep, preparePlateau = true }
	)

	-- Fallback em encosta acentuada caso a tentativa inicial rejeite
	if not houseModel then
		houseModel, analysis = ArchKit.BuildDetailedBuilding(
			compound,
			entry.name .. "_Casa",
			desired,
			yaw,
			houseW,
			houseD,
			stories,
			style,
			{ allowSteepSlope = true, preparePlateau = true }
		)
	end

	-- Determina origem real da propriedade (onde a casa foi aprovada pelo TopoValidator)
	local housePos = desired
	local floorY = analysis.recommendedFloorY
	if houseModel and houseModel.PrimaryPart then
		housePos = Vector3.new(houseModel.PrimaryPart.Position.X, 0, houseModel.PrimaryPart.Position.Z)
	else
		-- Se ainda assim não conseguiu casa (terreno extremo), força platô validado e constrói casa base
		local fPos, fAna = resolveValidatedPlacement(entry, yaw, houseW, houseD, false)
		housePos = fPos
		floorY = fAna.recommendedFloorY
		analysis = fAna
		TopoValidator.PrepareTerrainPlateau(fPos, yaw, houseW + 12, houseD + 12, floorY, Enum.Material.Cobblestone)
		houseModel, analysis = ArchKit.BuildDetailedBuilding(
			compound,
			entry.name .. "_Casa",
			fPos,
			yaw,
			houseW,
			houseD,
			1,
			style,
			{ allowSteepSlope = true, preparePlateau = true, ignoreOverlap = true }
		)
	end

	local cf = CFrame.new(housePos.X, floorY, housePos.Z) * CFrame.Angles(0, yaw, 0)

	-- Pequeno celeiro / abrigo de lenha ao lado da casa (ajustado à cota real do solo)
	local shedLocal = cf * CFrame.new(24, 0, 2)
	local shedY = TerrainMath.SamplePoint(shedLocal.Position.X, shedLocal.Position.Z)
	local shedCF = CFrame.new(shedLocal.Position.X, shedY, shedLocal.Position.Z) * CFrame.Angles(0, yaw, 0)
	-- Fundação do abrigo descendo 6 studs abaixo do solo
	ArchKit.Part(compound, "ShedFoundation", Vector3.new(13, 8, 11), shedCF * CFrame.new(0, -3.5, 0), P.StoneDark, Enum.Material.Cobblestone)
	for _, sx in ipairs({ -5.2, 5.2 }) do
		for _, sz in ipairs({ -4.2, 4.2 }) do
			local h = if sz > 0 then 9.2 else 7.6
			ArchKit.Part(compound, "ShedPost", Vector3.new(1.1, h, 1.1), shedCF * CFrame.new(sx, h * 0.5, sz), P.WoodDark, Enum.Material.Wood)
		end
	end
	-- Telhado inclinado de uma água do abrigo
	ArchKit.Wedge(compound, "ShedRoof", Vector3.new(13.8, 2.2, 11.2),
		shedCF * CFrame.new(0, 9.2, 0), style.roofColor, style.roofMaterial)
	-- Pilha de toras cilíndricas sob o abrigo
	for row = 0, 2 do
		for col = -2, 2 - row do
			ArchKit.Cylinder(compound, "FirewoodLog", Vector3.new(7.5, 1.6, 1.6),
				shedCF * CFrame.new(col * 1.65 + row * 0.82, 1.2 + row * 1.4, -0.5) * CFrame.Angles(0, math.pi * 0.5, 0),
				P.WoodWeathered, Enum.Material.Wood)
		end
	end

	-- Muro baixo de pedra seca cercando o quintal (cada segmento acompanha o relevo real)
	local wallPts = {
		Vector3.new(-22, 0, 18),
		Vector3.new(-22, 0, -18),
		Vector3.new(34,  0, -18),
		Vector3.new(34,  0, 18),
		Vector3.new(12,  0, 18), -- deixa abertura frontal de entrada no quintal!
	}
	for i = 1, #wallPts - 1 do
		local wA = (cf * CFrame.new(wallPts[i])).Position
		local wB = (cf * CFrame.new(wallPts[i + 1])).Position
		local segV = Vector3.new(wB.X - wA.X, 0, wB.Z - wA.Z)
		local segLen = segV.Magnitude
		local segYaw = math.atan2(segV.X, segV.Z)
		local pieces = math.max(1, math.ceil(segLen / 12))
		for p = 0, pieces - 1 do
			local t = (p + 0.5) / pieces
			local px = wA.X + (wB.X - wA.X) * t
			local pz = wA.Z + (wB.Z - wA.Z) * t
			local py = TerrainMath.SamplePoint(px, pz)
			ArchKit.Part(compound, "LowStoneWall", Vector3.new(2.2, 6.4, (segLen / pieces) + 0.8),
				CFrame.new(px, py + 0.4, pz) * CFrame.Angles(0, segYaw, 0), P.StoneMid, Enum.Material.Cobblestone)
		end
	end

	-- Lanterna de quintal junto ao caminho da porta
	local lanternXZ = (cf * CFrame.new(-7.5, 0, houseD * 0.5 + 8.0)).Position
	local lanternY = TerrainMath.SamplePoint(lanternXZ.X, lanternXZ.Z)
	ArchKit.AddLantern(compound, Vector3.new(lanternXZ.X, lanternY, lanternXZ.Z), 10, false)

	if houseModel and houseModel.PrimaryPart then
		compound.PrimaryPart = houseModel.PrimaryPart
	end
	tagStructure(compound, entry, biome, analysis.class)
	compound.Parent = folder
	WorkspaceOrganizer.OptimizeModel(compound, false, false)
	return compound
end

-- ============================================================================
-- 7. CAVERN PORTAL (Cavernas)
-- Portal de pedra esculpido e integrado à entrada da caverna natural na encosta + colunas de marcação
-- ============================================================================
local function buildCavernPortal(folder: Folder, entry: StructureEntry): Model
	-- Alinha exatamente com a direção da caverna esculpida em TerrainBuilder
	local caveDir = CAVE_DIRECTIONS[entry.id]
	if not caveDir then
		-- Fallback: aponta na direção de subida da encosta local
		local h0 = TerrainMath.SamplePoint(entry.x, entry.z)
		local hx = TerrainMath.SamplePoint(entry.x + 12, entry.z)
		local hz = TerrainMath.SamplePoint(entry.x, entry.z + 12)
		local grad = Vector3.new(hx - h0, 0, hz - h0)
		caveDir = if grad.Magnitude > 0.1 then grad.Unit else Vector3.new(0, 0, -1)
	end

	-- A fachada do portal olha para FORA da caverna (-caveDir)
	local outDir = -caveDir
	local yaw = math.atan2(outDir.X, outDir.Z)

	-- Analisa a soleira da entrada com TopoValidator (sem deslocar da boca da caverna!)
	local centerXZ = Vector3.new(entry.x, 0, entry.z)
	local analysis = TopoValidator.AnalyzeFootprint(entry.name, centerXZ, yaw, 34, 24, { allowSteepSlope = true, ignoreOverlap = true })
	TopoValidator.RegisterFootprint(entry.name, entry.x, entry.z, 34, 24)

	local baseY, _, biome = TerrainMath.SamplePoint(entry.x, entry.z)
	local stoneMain, stoneTrim, _ = stonePaletteForBiome(biome)

	-- Garante vestíbulo de entrada livre de terra bloqueando a passagem
	pcall(function()
		workspace.Terrain:FillBall(Vector3.new(entry.x, baseY + 10, entry.z) + outDir * 6, 15, Enum.Material.Air)
	end)

	local model = Instance.new("Model")
	model.Name = entry.name

	local cf = CFrame.new(entry.x, baseY, entry.z) * CFrame.Angles(0, yaw, 0)

	-- Soleira em lajes de pedra conduzindo para o interior da caverna
	for i = -2, 2 do
		ArchKit.Part(model, "CaveThreshold_" .. (i + 3), Vector3.new(20, 6.0, 6.5),
			cf * CFrame.new(0, -2.6, i * 5.8), P.StoneDark, Enum.Material.Cobblestone)
	end

	-- Dois pilares megalíticos laterais + contrafortes cravados na encosta
	local pillarH = 26
	for _, sx in ipairs({ -1, 1 }) do
		ArchKit.Part(model, "PortalPillar", Vector3.new(6.8, pillarH + 8, 9.0),
			cf * CFrame.new(sx * 12.2, pillarH * 0.5 - 4, 0), stoneMain, Enum.Material.Slate)
		ArchKit.Part(model, "PillarBase", Vector3.new(8.6, 5.0, 10.6),
			cf * CFrame.new(sx * 12.2, 0.5, 0), P.StoneDark, Enum.Material.Cobblestone)
		ArchKit.Part(model, "PillarCap", Vector3.new(8.4, 2.4, 10.4),
			cf * CFrame.new(sx * 12.2, pillarH + 0.2, 0), stoneTrim, Enum.Material.Slate)
		-- Contraforte lateral ancorado na montanha
		ArchKit.Wedge(model, "PortalButtress", Vector3.new(7.0, pillarH * 0.72, 8.0),
			cf * CFrame.new(sx * 19.6, pillarH * 0.36 - 2, 0) * CFrame.Angles(0, sx > 0 and -math.pi * 0.5 or math.pi * 0.5, 0),
			P.StoneDark, Enum.Material.Rock)
	end

	-- Dupla verga esculpida + frontão triangular ancestral + detalhes de bronze
	ArchKit.Part(model, "LowerLintel", Vector3.new(33, 4.4, 9.6), cf * CFrame.new(0, pillarH + 3.4, 0), stoneMain, Enum.Material.Cobblestone)
	ArchKit.Part(model, "BronzeRuneBand", Vector3.new(28, 1.1, 10.0), cf * CFrame.new(0, pillarH + 3.4, 0), P.BronzeAged, Enum.Material.Metal)
	ArchKit.Part(model, "UpperCornice", Vector3.new(36, 2.6, 11.2), cf * CFrame.new(0, pillarH + 6.6, 0), stoneTrim, Enum.Material.Slate)

	-- Frontão em duas cunhas inclinadas
	ArchKit.Wedge(model, "PedimentL", Vector3.new(9.2, 7.5, 16.0),
		cf * CFrame.new(-8.0, pillarH + 11.6, 0) * CFrame.Angles(0, math.pi * 0.5, 0), stoneMain, Enum.Material.Slate)
	ArchKit.Wedge(model, "PedimentR", Vector3.new(9.2, 7.5, 16.0),
		cf * CFrame.new(8.0, pillarH + 11.6, 0) * CFrame.Angles(0, -math.pi * 0.5, 0), stoneMain, Enum.Material.Slate)

	-- 2 Colunas de marcação externas + lanternas espirituais ciano guiando até a caverna
	for _, sx in ipairs({ -1, 1 }) do
		local markWorld = (cf * CFrame.new(sx * 15.5, 0, 22)).Position
		local markY = TerrainMath.SamplePoint(markWorld.X, markWorld.Z)
		local mCF = CFrame.new(markWorld.X, markY, markWorld.Z) * CFrame.Angles(0, yaw, 0)
		ArchKit.Part(model, "MarkerPlinth", Vector3.new(5.2, 8.0, 5.2), mCF * CFrame.new(0, -1.5, 0), P.StoneDark, Enum.Material.Cobblestone)
		ArchKit.Cylinder(model, "MarkerColumn", Vector3.new(14.0, 3.0, 3.0),
			mCF * CFrame.new(0, 9.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Limestone)
		ArchKit.Part(model, "MarkerRing", Vector3.new(3.6, 1.0, 3.6), mCF * CFrame.new(0, 15.2, 0), P.BronzeAged, Enum.Material.Metal)
		ArchKit.AddLantern(model, Vector3.new(markWorld.X, markY + 2.5, markWorld.Z) + outDir * 3.5, 10, true)
	end

	model.PrimaryPart = model:FindFirstChild("LowerLintel") :: BasePart?
	tagStructure(model, entry, biome, analysis.class)
	model.Parent = folder
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- ============================================================================
-- 8. OBELISK MONUMENT (Monumentos)
-- Plataforma escalonada, obelisco alto com faixas de bronze e 4 estelas menores ao redor
-- ============================================================================
local function buildObeliskMonument(folder: Folder, entry: StructureEntry): Model
	local yaw = hashSeed(entry.x, entry.z) * math.pi * 2
	local span = 44
	local pos, analysis = resolveValidatedPlacement(entry, yaw, span, span, false)
	TopoValidator.RegisterFootprint(entry.name, pos.X, pos.Z, span, span)

	local floorY = analysis.recommendedFloorY
	if analysis.class ~= "Classe1_Plano" then
		TopoValidator.PrepareTerrainPlateau(pos, yaw, span + 6, span + 6, floorY, Enum.Material.Slate)
	end

	local _, _, biome = TerrainMath.SamplePoint(pos.X, pos.Z)
	local stoneMain, stoneTrim, _ = stonePaletteForBiome(biome)

	local model = Instance.new("Model")
	model.Name = entry.name

	TopoValidator.BuildFoundationAndRetainingWall(model, pos, yaw, span - 2, span - 2, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(pos.X, floorY, pos.Z) * CFrame.Angles(0, yaw, 0)

	-- Plataforma escalonada em 3 degraus
	ArchKit.Part(model, "PlatformStep1", Vector3.new(38, 2.2, 38), cf * CFrame.new(0, 1.1, 0), P.StoneDark, Enum.Material.Cobblestone)
	ArchKit.Part(model, "PlatformStep2", Vector3.new(30, 2.2, 30), cf * CFrame.new(0, 3.3, 0), stoneMain, Enum.Material.Slate)
	ArchKit.Part(model, "PlatformStep3", Vector3.new(20, 2.2, 20), cf * CFrame.new(0, 5.5, 0), stoneTrim, Enum.Material.Basalt)

	local baseTopY = 6.6

	-- Pedestal do Obelisco
	ArchKit.Part(model, "ObeliskPedestal", Vector3.new(12, 6.5, 12), cf * CFrame.new(0, baseTopY + 3.25, 0), P.StoneDark, Enum.Material.Slate)
	local shaftStart = baseTopY + 6.5

	-- Obelisco alto afilado em 3 seções + 3 faixas de bronze envelhecido
	local sections = {
		{ h = 22, w = 8.4 },
		{ h = 22, w = 6.8 },
		{ h = 20, w = 5.2 },
	}
	local curY = shaftStart
	for idx, sec in ipairs(sections) do
		ArchKit.Part(model, "ObeliskShaft_" .. idx, Vector3.new(sec.w, sec.h, sec.w),
			cf * CFrame.new(0, curY + sec.h * 0.5, 0), P.StoneAncient:Lerp(P.StoneDark, (idx - 1) * 0.12), Enum.Material.Basalt)
		-- Faixa de bronze envelhecido envolvendo cada junta
		ArchKit.Part(model, "BronzeBand_" .. idx, Vector3.new(sec.w + 0.8, 1.6, sec.w + 0.8),
			cf * CFrame.new(0, curY + sec.h - 1.2, 0), P.BronzeAged, Enum.Material.Metal)
		curY += sec.h
	end

	-- Piramídio de topo em 4 cunhas de bronze/basalto
	local pyrH = 11.5
	local pyrW = 5.2
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "Pyramidion", Vector3.new(pyrW, pyrH, pyrW * 0.5),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, curY + pyrH * 0.5, pyrW * 0.25), P.BronzeAged, Enum.Material.Metal)
	end

	-- Núcleo espiritual sutil no topo do obelisco (discreto, sem neon saturado)
	local apexGem = ArchKit.Part(model, "LanternGlow", Vector3.new(2.2, 2.2, 2.2),
		cf * CFrame.new(0, curY + pyrH + 1.4, 0) * CFrame.Angles(math.pi * 0.25, math.pi * 0.25, 0), P.WindowSpirit, Enum.Material.Glass, 0.15)
	local pl = Instance.new("PointLight")
	pl.Color = P.WindowSpirit
	pl.Brightness = 0.85
	pl.Range = 36
	pl.Shadows = false
	pl.Parent = apexGem

	-- 4 Estelas menores ao redor voltadas para o centro
	for i = 0, 3 do
		local ang = (i / 4) * math.pi * 2 + math.pi * 0.25
		local dist = 16.5
		local sCF = cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, 4.4, dist)
		ArchKit.Part(model, "SteleBase_" .. (i + 1), Vector3.new(4.8, 2.4, 3.2), sCF * CFrame.new(0, 1.2, 0), P.StoneDark, Enum.Material.Slate)
		ArchKit.Part(model, "SteleBody_" .. (i + 1), Vector3.new(3.6, 12.5, 2.0), sCF * CFrame.new(0, 8.6, 0), stoneMain, Enum.Material.Basalt)
		ArchKit.Part(model, "SteleBronze_" .. (i + 1), Vector3.new(3.9, 0.8, 2.3), sCF * CFrame.new(0, 12.5, 0), P.BronzeAged, Enum.Material.Metal)
		ArchKit.Wedge(model, "SteleCap_" .. (i + 1), Vector3.new(2.0, 2.4, 3.6),
			sCF * CFrame.new(0, 16.0, 0) * CFrame.Angles(0, math.pi * 0.5, 0), P.StoneLight, Enum.Material.Slate)
	end

	-- 2 lanternas espirituais nas bordas da plataforma
	ArchKit.AddLantern(model, (cf * CFrame.new(0, 4.4, 14.5)).Position, 9, true)
	ArchKit.AddLantern(model, (cf * CFrame.new(0, 4.4, -14.5)).Position, 9, true)

	model.PrimaryPart = model:FindFirstChild("ObeliskPedestal") :: BasePart?
	tagStructure(model, entry, biome, analysis.class)
	model.Parent = folder
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- ============================================================================
-- CONSTRUTOR PRINCIPAL: IndependentStructures.Build()
-- ============================================================================

function IndependentStructures.Build(progressCallback: ((string, number) -> ())?): BuildSummary
	local folders = WorkspaceOrganizer.EnsureHierarchy()
	local indRoot = folders.Independent

	-- Garante subpastas limpas para regeneração idempotente
	local subFolders: { [string]: Folder } = {}
	for _, subName in pairs(KIND_TO_FOLDER) do
		local f = indRoot:FindFirstChild(subName) :: Folder?
		if not f then
			f = Instance.new("Folder")
			f.Name = subName
			f.Parent = indRoot
		else
			f:ClearAllChildren()
		end
		subFolders[subName] = f
	end

	local entries = WorldConfig.IndependentStructures
	local summary: BuildSummary = {
		totalExpected = #entries,
		totalBuilt = 0,
		byKind = {},
		byTile = {},
	}

	for idx, rawEntry in ipairs(entries) do
		local entry: StructureEntry = rawEntry
		local targetSubName = KIND_TO_FOLDER[entry.kind] or "Monumentos"
		local targetFolder = subFolders[targetSubName]

		local built: Model? = nil
		if entry.kind == "Watchtower" then
			built = buildWatchtower(targetFolder, entry)
		elseif entry.kind == "AncientRuins" then
			built = buildAncientRuins(targetFolder, entry)
		elseif entry.kind == "Sanctuary" then
			built = buildSanctuary(targetFolder, entry)
		elseif entry.kind == "MonumentalBridge" then
			built = buildMonumentalBridge(targetFolder, entry)
		elseif entry.kind == "MountainFort" then
			built = buildMountainFort(targetFolder, entry)
		elseif entry.kind == "IsolatedHomestead" then
			built = buildIsolatedHomestead(targetFolder, entry)
		elseif entry.kind == "CavernPortal" then
			built = buildCavernPortal(targetFolder, entry)
		elseif entry.kind == "ObeliskMonument" then
			built = buildObeliskMonument(targetFolder, entry)
		else
			warn(string.format("[IndependentStructures] Kind desconhecido '%s' em %s", entry.kind, entry.id))
		end

		if built then
			summary.totalBuilt += 1
			summary.byKind[entry.kind] = (summary.byKind[entry.kind] or 0) + 1
			summary.byTile[entry.tile] = (summary.byTile[entry.tile] or 0) + 1
		end

		if progressCallback then
			progressCallback(string.format("Estrutura %d/%d: %s", idx, #entries, entry.name), idx / math.max(1, #entries))
		end

		-- Yield suave a cada 4 estruturas para manter o Studio totalmente responsivo
		if idx % 4 == 0 then
			task.wait()
		end
	end

	print(string.format(
		"[IndependentStructures] Concluído: %d/%d estruturas construídas (NW=%d, NE=%d, SW=%d, SE=%d) | Torres=%d, Ruinas=%d, Santuarios=%d, Pontes=%d, Fortalezas=%d, Propriedades=%d, Cavernas=%d, Monumentos=%d",
		summary.totalBuilt,
		summary.totalExpected,
		summary.byTile["Tile_NW"] or 0,
		summary.byTile["Tile_NE"] or 0,
		summary.byTile["Tile_SW"] or 0,
		summary.byTile["Tile_SE"] or 0,
		summary.byKind["Watchtower"] or 0,
		summary.byKind["AncientRuins"] or 0,
		summary.byKind["Sanctuary"] or 0,
		summary.byKind["MonumentalBridge"] or 0,
		summary.byKind["MountainFort"] or 0,
		summary.byKind["IsolatedHomestead"] or 0,
		summary.byKind["CavernPortal"] or 0,
		summary.byKind["ObeliskMonument"] or 0
	))

	return summary
end

return IndependentStructures
