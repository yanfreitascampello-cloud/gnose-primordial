--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Cities/City4_TerrasAntigas.luau
	Cidade 4 — Cidade das Terras Antigas em (-6800, 178, +6600), porte 1.900 x 1.900 studs.

	Identidade arquitetônica e organização urbana (CONCÊNTRICA E RADIAL ARCAICA):
	- Completamente distinta de malhas retangulares ou cidades fluviais:
	  mandala urbana concêntrica em 3 anéis + 8 eixos radiais cerimoniais.
	- Pedra ancestral violácea e basalto escuro (StoneAncient, Basalt, RoofCharcoal),
	  coberturas escalonadas monolíticas (octagonalCap = true) e contrafortes arcaicos.
	- Templo/Mausoléu Central escalonado monumental (5 níveis monolíticos + 4 escadarias
	  axiais + colunata superior e anel astral de bronze).
	- Anel de 8 Obeliscos Monolíticos (R = 235) + Anel de 8 Torres Octogonais Antigas (R = 445).
	- 4 Galerias de Colunas Antigas ao longo das avenidas cardeais, 8 Arcos Parcialmente
	  Erosionados, 4 Praças de Contemplação (ArchKit.BuildMonumentalPlaza) e Muralha Externa
	  Arcaica de 16 lados (R = 885) com 4 portais monolíticos.
	- 45–55 construções históricas ancestrais detalhadas ao longo dos 3 anéis concêntricos.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local ArchKit = require(script.Parent.Parent.Core.ArchKit)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local City4_TerrasAntigas = {}

local P = WorldConfig.Palette
local CITY_CFG = WorldConfig.Cities.Cidade4_TerrasAntigas
local CX = CITY_CFG.center.X -- -6800
local CZ = CITY_CFG.center.Z -- +6600

export type AncientCitySummary = {
	cityName: string,
	buildingsPlaced: number,
	ring1Count: number,
	ring2Count: number,
	ring3Count: number,
	obelisksBuilt: number,
	octagonalTowersBuilt: number,
	colonnadesBuilt: number,
	erodedArchesBuilt: number,
	plazasBuilt: number,
	hasCentralMausoleum: boolean,
	hasArchaicWall: boolean,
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

local function polarPos(radius: number, angleRad: number): Vector3
	return Vector3.new(CX + math.cos(angleRad) * radius, 0, CZ + math.sin(angleRad) * radius)
end

-- ============================================================================
-- 1. TEMPLO / MAUSOLÉU CENTRAL ESCALONADO MONUMENTAL (ANEL CENTRAL)
-- ============================================================================

local function buildCentralSteppedMausoleum(
	parent: Instance,
	opts: TopoValidator.ValidationOptions
): Model?
	local footW = 164
	local footD = 164
	local centerXZ = Vector3.new(CX, 0, CZ)
	local validPos, analysis = TopoValidator.FindValidPlacement("Mausoleu_Primordial", centerXZ, 0, footW, footD, opts, 48)
	if not validPos or not analysis.approved then
		-- Fallback seguro na cota analítica do centro do platô
		local fallbackY = TerrainMath.SamplePoint(CX, CZ)
		validPos = centerXZ
		analysis = TopoValidator.AnalyzeFootprint("Mausoleu_Primordial", centerXZ, 0, footW, footD, {
			allowSteepSlope = true,
			allowWater = false,
			ignoreOverlap = true,
		})
		if analysis.recommendedFloorY < fallbackY - 10 then
			analysis.recommendedFloorY = fallbackY + 1.0
		end
	end

	local pos = validPos :: Vector3
	TopoValidator.RegisterFootprint("Mausoleu_Primordial", pos.X, pos.Z, footW + 4, footD + 4)

	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(pos, 0, footW + 14, footD + 14, floorY, Enum.Material.Basalt)

	local model = Instance.new("Model")
	model.Name = "Mausoleu_Primordial"

	TopoValidator.BuildFoundationAndRetainingWall(model, pos, 0, footW, footD, floorY, analysis.foundationBottomY, P.StoneDark)

	local originCF = CFrame.new(pos.X, floorY, pos.Z)
	local ancientMid = P.StoneAncient
	local ancientDeep = P.StoneAncient:Lerp(P.RoofCharcoal, 0.35)
	local ancientPale = P.StoneAncient:Lerp(P.StoneLight, 0.22)

	-- 5 Níveis monolíticos escalonados (zigurate octogonal-cruciforme arcaico)
	local tiers = {
		{ size = 152, h = 18, col = ancientDeep, mat = Enum.Material.Basalt,      oct = true  },
		{ size = 122, h = 20, col = ancientMid,  mat = Enum.Material.Slate,       oct = true  },
		{ size = 94,  h = 22, col = ancientDeep, mat = Enum.Material.Basalt,      oct = false },
		{ size = 68,  h = 24, col = ancientMid,  mat = Enum.Material.Cobblestone, oct = true  },
		{ size = 46,  h = 20, col = ancientPale, mat = Enum.Material.Slate,       oct = true  },
	}

	local currentY = 0
	for idx, t in ipairs(tiers) do
		local midY = currentY + t.h * 0.5
		ArchKit.Part(model, "MausoleumTier_" .. idx, Vector3.new(t.size, t.h, t.size),
			originCF * CFrame.new(0, midY, 0), t.col, t.mat)
		if t.oct then
			ArchKit.Part(model, "MausoleumTierOct_" .. idx, Vector3.new(t.size * 0.96, t.h - 0.3, t.size * 0.96),
				originCF * CFrame.new(0, midY, 0) * CFrame.Angles(0, math.pi * 0.25, 0), t.col, t.mat)
		end

		-- Cornija de basalto + faixa estreita de bronze ancestral entre níveis
		ArchKit.Part(model, "Trim", Vector3.new(t.size + 3.5, 2.2, t.size + 3.5),
			originCF * CFrame.new(0, currentY + t.h, 0), P.RoofCharcoal, Enum.Material.Basalt)
		if idx == 2 or idx == 4 then
			ArchKit.Part(model, "Trim", Vector3.new(t.size + 4.2, 0.9, t.size + 4.2),
				originCF * CFrame.new(0, currentY + t.h - 2.0, 0), P.BronzeAged, Enum.Material.Metal)
		end

		-- Contrafortes monolíticos inclinados nos 4 cantos do nível inferior
		if idx <= 2 then
			for _, ang in ipairs({ math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75 }) do
				ArchKit.Wedge(model, "MausoleumButtress", Vector3.new(10, t.h * 0.9, 14),
					originCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, currentY + t.h * 0.45, t.size * 0.56),
					P.StoneDark, Enum.Material.Basalt)
			end
		end

		currentY += t.h
	end

	-- 4 Escadarias cerimoniais monumentais subindo pelos 4 lados cardeais até o 4º terraço
	local stairRise = 18 + 20 + 22
	local stairSteps = 24
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		local axisCF = originCF * CFrame.Angles(0, ang, 0)
		-- Guarda-corpos escalonados da escadaria
		for st = 1, stairSteps do
			local frac = st / stairSteps
			local sy = frac * stairRise
			local sz = 88 - frac * 42
			ArchKit.Part(model, "GrandStep", Vector3.new(24, 3.0, 4.4),
				axisCF * CFrame.new(0, sy - 1.2, sz), ancientPale, Enum.Material.Slate)
			if st % 4 == 0 then
				for _, side in ipairs({ -1, 1 }) do
					ArchKit.Part(model, "StairParapet", Vector3.new(3.2, 6.5, 10.5),
						axisCF * CFrame.new(side * 13.5, sy + 2.5, sz), P.StoneDark, Enum.Material.Basalt)
				end
			end
		end
		-- Portal recuado no topo da escadaria
		ArchKit.Part(model, "SanctumPortalFrame", Vector3.new(18, 18, 5),
			axisCF * CFrame.new(0, stairRise + 9, 34), P.RoofCharcoal, Enum.Material.Basalt)
		ArchKit.Part(model, "WindowGlass", Vector3.new(10, 14, 5.5),
			axisCF * CFrame.new(0, stairRise + 8, 34), P.WindowSpirit, Enum.Material.Glass, 0.25)
	end

	-- Santuário Superior a céu aberto: 8 colunas monolíticas + coroa octogonal + anel astral
	local sanctumY = currentY
	local colH = 34
	local colR = 17.5
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		local px = math.cos(a) * colR
		local pz = math.sin(a) * colR
		ArchKit.Part(model, "SanctumPillar_" .. i, Vector3.new(4.2, colH, 4.2),
			originCF * CFrame.new(px, sanctumY + colH * 0.5, pz) * CFrame.Angles(0, a, 0),
			ancientPale, Enum.Material.Slate)
		ArchKit.Part(model, "PillarCap_" .. i, Vector3.new(5.8, 2.2, 5.8),
			originCF * CFrame.new(px, sanctumY + colH + 1.1, pz) * CFrame.Angles(0, a, 0),
			P.RoofCharcoal, Enum.Material.Basalt)
	end

	-- Entablamento / Coroa escalonada aberta no topo
	for _, rot in ipairs({ 0, math.pi * 0.25 }) do
		ArchKit.Part(model, "CrownRing", Vector3.new(41, 4.2, 41),
			originCF * CFrame.new(0, sanctumY + colH + 4.0, 0) * CFrame.Angles(0, rot, 0),
			ancientDeep, Enum.Material.Basalt)
	end

	-- Altar Central Primordial + Monólito Espiritual e Anel Astral de Bronze
	ArchKit.Part(model, "CentralAltar", Vector3.new(12, 6, 12),
		originCF * CFrame.new(0, sanctumY + 3, 0), P.RoofCharcoal, Enum.Material.Basalt)
	local prism = ArchKit.Part(model, "GnosisPrism", Vector3.new(4.5, 22, 4.5),
		originCF * CFrame.new(0, sanctumY + 18, 0) * CFrame.Angles(0, math.pi * 0.25, 0),
		P.WindowSpirit, Enum.Material.Glass, 0.2)
	prism.CanCollide = false
	local altarLight = Instance.new("PointLight")
	altarLight.Color = P.WindowSpirit
	altarLight.Brightness = 1.3
	altarLight.Range = 60
	altarLight.Shadows = false
	altarLight.Parent = prism

	-- Anel Astral de bronze envelhecido coroando o topo (silhueta visível de longe em 360°)
	ArchKit.Part(model, "AstralSpireA", Vector3.new(2.2, 36, 2.2),
		originCF * CFrame.new(0, sanctumY + colH + 22, 0), P.BronzeAged, Enum.Material.Metal)
	ArchKit.Cylinder(model, "AstralHalo_X", Vector3.new(2.2, 28, 28),
		originCF * CFrame.new(0, sanctumY + colH + 24, 0),
		P.BronzeAged, Enum.Material.Metal)
	ArchKit.Cylinder(model, "AstralHalo_Z", Vector3.new(2.2, 28, 28),
		originCF * CFrame.new(0, sanctumY + colH + 24, 0) * CFrame.Angles(0, math.pi * 0.5, 0),
		P.BronzeAged, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("MausoleumTier_1") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- Pavimento cerimonial interno e parapeito arcaico interrompido nos 8 eixos radiais
local function buildInnerCeremonialRing(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "AnelCerimonial_Interno"

	local radius = 178
	local segs = 32
	for i = 0, segs - 1 do
		-- Deixa vãos livres nas 8 direções radiais (a cada 4 segmentos)
		if i % 4 ~= 0 then
			local a0 = (i / segs) * math.pi * 2
			local a1 = ((i + 1) / segs) * math.pi * 2
			local aMid = (a0 + a1) * 0.5
			local p0 = polarPos(radius, a0)
			local p1 = polarPos(radius, a1)
			local mx = (p0.X + p1.X) * 0.5
			local mz = (p0.Z + p1.Z) * 0.5
			local len = math.sqrt((p1.X - p0.X) ^ 2 + (p1.Z - p0.Z) ^ 2)
			local y = TerrainMath.SamplePoint(mx, mz)
			local yaw = math.atan2(p1.X - p0.X, p1.Z - p0.Z)

			ArchKit.Part(model, "CeremonialCurb", Vector3.new(5.5, 9.0, len + 1.5),
				CFrame.new(mx, y - 1.5, mz) * CFrame.Angles(0, yaw, 0), P.StoneAncient, Enum.Material.Basalt)
			ArchKit.Part(model, "Trim", Vector3.new(6.8, 1.2, len + 1.6),
				CFrame.new(mx, y + 3.4, mz) * CFrame.Angles(0, yaw, 0), P.RoofCharcoal, Enum.Material.Slate)

			if i % 4 == 2 then
				local lx = CX + math.cos(aMid) * (radius - 4)
				local lz = CZ + math.sin(aMid) * (radius - 4)
				ArchKit.AddLantern(model, Vector3.new(lx, y + 0.5, lz), 11, true)
			end
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
end

-- ============================================================================
-- 2. ANEL DE 8 OBELISCOS MONOLÍTICOS E 8 TORRES OCTOGONAIS ANTIGAS
-- ============================================================================

local function buildAncientObelisk(
	parent: Instance,
	name: string,
	posXZ: Vector3,
	facingAngle: number,
	height: number,
	opts: TopoValidator.ValidationOptions
): Model?
	local baseW = 20
	local validPos, analysis = TopoValidator.FindValidPlacement(name, posXZ, facingAngle, baseW, baseW, opts, 64)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, baseW + 2, baseW + 2)
	local floorY = analysis.recommendedFloorY

	local model = Instance.new("Model")
	model.Name = name
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, facingAngle, baseW, baseW, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, facingAngle, 0)
	local ancientDeep = P.StoneAncient:Lerp(P.RoofCharcoal, 0.35)

	-- Base escalonada octogonal
	for _, rot in ipairs({ 0, math.pi * 0.25 }) do
		ArchKit.Part(model, "ObeliskPlinth", Vector3.new(17, 6.5, 17), cf * CFrame.new(0, 3.25, 0) * CFrame.Angles(0, rot, 0), P.RoofCharcoal, Enum.Material.Basalt)
	end
	ArchKit.Part(model, "ObeliskPedestal", Vector3.new(13, 8.0, 13), cf * CFrame.new(0, 10.5, 0), P.StoneAncient, Enum.Material.Slate)

	-- Fuste monolítico em 4 blocos afilados com frisos de bronze ancestral
	local segs = 4
	local shaftH = height - 28
	local segH = shaftH / segs
	local yCursor = 14.5
	for s = 1, segs do
		local w = 10.2 - (s - 1) * 1.45
		ArchKit.Part(model, "ObeliskShaft_" .. s, Vector3.new(w, segH, w),
			cf * CFrame.new(0, yCursor + segH * 0.5, 0),
			if s % 2 == 1 then ancientDeep else P.StoneAncient,
			Enum.Material.Basalt)
		-- Faixa rúnica discreta em bronze
		ArchKit.Part(model, "Trim", Vector3.new(w + 0.6, 0.9, w + 0.6),
			cf * CFrame.new(0, yCursor + segH - 0.4, 0), P.BronzeAged, Enum.Material.Metal)
		yCursor += segH
	end

	-- Fenda vertical espiritual discreta na face voltada para o centro
	ArchKit.Part(model, "WindowGlass", Vector3.new(1.1, shaftH * 0.68, 0.6),
		cf * CFrame.new(0, 14.5 + shaftH * 0.5, 5.2), P.WindowSpirit, Enum.Material.Glass, 0.22)

	-- Piramídio superior (4 cunhas convergentes em bronze/basalto)
	local capW = 5.6
	local capH = 13.5
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "ObeliskPyramidion", Vector3.new(capW, capH, capW * 0.5),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, yCursor + capH * 0.5, capW * 0.25),
			P.BronzeAged, Enum.Material.Metal)
	end

	model.PrimaryPart = model:FindFirstChild("ObeliskPedestal") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model
end

-- Constrói uma Torre Octogonal Antiga monolítica (geometria octogonal verdadeira 0° + 45°)
local function buildAncientOctagonalTower(
	parent: Instance,
	name: string,
	posXZ: Vector3,
	baseWidth: number,
	height: number,
	isLandmark: boolean,
	opts: TopoValidator.ValidationOptions
): Model?
	local validPos, analysis = TopoValidator.FindValidPlacement(name, posXZ, 0, baseWidth, baseWidth, opts, 72)
	if not validPos or not analysis.approved then
		return nil
	end

	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, baseWidth + 3, baseWidth + 3)
	local floorY = analysis.recommendedFloorY

	local model = Instance.new("Model")
	model.Name = name
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, 0, baseWidth + 4, baseWidth + 4, floorY, analysis.foundationBottomY, P.StoneDark)

	local originCF = CFrame.new(validPos.X, floorY, validPos.Z)
	local ancientDeep = P.StoneAncient:Lerp(P.RoofCharcoal, 0.3)

	-- Helper local para prismas octogonais verdadeiros
	local function addOctPrism(pName: string, w: number, h: number, yCenter: number, col: Color3, mat: Enum.Material)
		ArchKit.Part(model, pName .. "_A", Vector3.new(w, h, w), originCF * CFrame.new(0, yCenter, 0), col, mat)
		ArchKit.Part(model, pName .. "_B", Vector3.new(w, h - 0.12, w),
			originCF * CFrame.new(0, yCenter, 0) * CFrame.Angles(0, math.pi * 0.25, 0), col, mat)
	end

	local h1 = height * 0.36
	local h2 = height * 0.34
	local h3 = height * 0.20

	-- 3 segmentos octogonais escalonados
	addOctPrism("OctBase", baseWidth, h1, h1 * 0.5, ancientDeep, Enum.Material.Basalt)
	addOctPrism("OctCollar1", baseWidth + 3.2, 2.6, h1, P.RoofCharcoal, Enum.Material.Slate)

	local w2 = baseWidth * 0.84
	addOctPrism("OctMid", w2, h2, h1 + h2 * 0.5, P.StoneAncient, Enum.Material.Slate)
	addOctPrism("OctCollar2", w2 + 3.2, 2.4, h1 + h2, P.BronzeAged, Enum.Material.Metal)

	local w3 = baseWidth * 0.72
	local yTop = h1 + h2
	addOctPrism("OctGallery", w3, h3, yTop + h3 * 0.5, P.StoneAncient:Lerp(P.StoneLight, 0.12), Enum.Material.Cobblestone)

	-- 8 frestas verticais iluminadas nas 8 faces da galeria superior
	for i = 0, 7 do
		local a = (i / 8) * math.pi * 2
		local faceCF = originCF * CFrame.Angles(0, a, 0) * CFrame.new(0, yTop + h3 * 0.5, w3 * 0.52)
		ArchKit.Part(model, "Trim", Vector3.new(3.2, h3 * 0.62, 0.9), faceCF, P.RoofCharcoal, Enum.Material.Basalt)
		ArchKit.Part(model, "WindowGlass", Vector3.new(1.8, h3 * 0.52, 1.0), faceCF, P.WindowSpirit, Enum.Material.Glass, 0.22)
	end

	-- Cobertura escalonada monolítica octogonal (identidade das Terras Antigas!)
	local capBaseY = yTop + h3
	addOctPrism("OctCap1", w3 + 4.4, 3.6, capBaseY + 1.8, P.RoofCharcoal, Enum.Material.Basalt)
	addOctPrism("OctCap2", w3 * 0.78, 5.5, capBaseY + 6.3, P.StoneAncient, Enum.Material.Slate)
	addOctPrism("OctCap3", w3 * 0.50, 7.0, capBaseY + 12.5, P.RoofCharcoal, Enum.Material.Basalt)
	ArchKit.Part(model, "OctFinial", Vector3.new(2.2, 14, 2.2),
		originCF * CFrame.new(0, capBaseY + 22, 0), P.BronzeAged, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("OctBase_A") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, isLandmark, false)
	return model
end

-- ============================================================================
-- 3. GALERIAS DE COLUNAS ANTIGAS, ARCOS EROSIONADOS E ESTELAS DE CONTEMPLAÇÃO
-- ============================================================================

-- Constrói uma galeria radial de colunas antigas flanqueando uma avenida cardeal (com desgaste natural)
local function buildAncientColonnadeGallery(
	parent: Instance,
	name: string,
	axisAngle: number,
	rStart: number,
	rEnd: number,
	avenueHalfWidth: number
): Model
	local model = Instance.new("Model")
	model.Name = name

	local dirX = math.cos(axisAngle)
	local dirZ = math.sin(axisAngle)
	local perpX = -dirZ
	local perpZ = dirX
	local yaw = math.atan2(dirX, dirZ)

	local spacing = 34
	local count = math.floor((rEnd - rStart) / spacing)

	for _, side in ipairs({ -1, 1 }) do
		for i = 0, count do
			local r = rStart + i * spacing
			-- Pula exatamente onde ficam os arcos erosionados (R ~ 405 e R ~ 665)
			if math.abs(r - 405) > 22 and math.abs(r - 665) > 22 then
				local px = CX + dirX * r + perpX * (side * avenueHalfWidth)
				local pz = CZ + dirZ * r + perpZ * (side * avenueHalfWidth)
				local y = TerrainMath.SamplePoint(px, pz)
				local colCF = CFrame.new(px, y, pz) * CFrame.Angles(0, yaw, 0)

				-- Determina deterministicamente se a coluna está intacta ou parcialmente erodida
				local isBroken = ((i * 7 + (side > 0 and 3 or 1)) % 5 == 0)
				local colH = if isBroken then (11 + (i % 4) * 2.5) else 22

				-- Base da coluna cravada no solo
				ArchKit.Part(model, "ColBase", Vector3.new(6.2, 6.5, 6.2),
					colCF * CFrame.new(0, 0.25, 0), P.RoofCharcoal, Enum.Material.Basalt)
				-- Fuste estriado/octogonal
				ArchKit.Part(model, "ColShaft", Vector3.new(4.2, colH, 4.2),
					colCF * CFrame.new(0, 3.5 + colH * 0.5, 0), P.StoneAncient, Enum.Material.Slate)

				if not isBroken then
					ArchKit.Part(model, "ColCapital", Vector3.new(6.4, 2.4, 6.4),
						colCF * CFrame.new(0, 3.5 + colH + 1.2, 0), P.StoneAncient:Lerp(P.StoneLight, 0.18), Enum.Material.Slate)

					-- Arquitrave ligando à coluna anterior se ambas intactas e sem vão de arco
					local prevBroken = (((i - 1) * 7 + (side > 0 and 3 or 1)) % 5 == 0)
					local prevR = r - spacing
					if i > 0 and not prevBroken and math.abs(prevR - 405) > 22 and math.abs(prevR - 665) > 22 then
						local mx = px - dirX * (spacing * 0.5)
						local mz = pz - dirZ * (spacing * 0.5)
						local my = (y + TerrainMath.SamplePoint(px - dirX * spacing, pz - dirZ * spacing)) * 0.5
						ArchKit.Part(model, "Architrave", Vector3.new(4.6, 3.6, spacing + 2.5),
							CFrame.new(mx, my + 28.2, mz) * CFrame.Angles(0, yaw, 0), P.StoneAncient:Lerp(P.RoofCharcoal, 0.25), Enum.Material.Basalt)
					end
				else
					-- Tambor de coluna tombado próximo ao solo (detalhe histórico erosionado)
					local dropX = px + perpX * (side * 6.5)
					local dropZ = pz + perpZ * (side * 6.5)
					local dropY = TerrainMath.SamplePoint(dropX, dropZ)
					ArchKit.Cylinder(model, "FallenColumnDrum", Vector3.new(7.5, 4.2, 4.2),
						CFrame.new(dropX, dropY + 1.4, dropZ) * CFrame.Angles(0.12, yaw + 0.5, 0.08),
						P.StoneAncient, Enum.Material.Slate)
				end

				-- Lanterna espiritual periódica ao longo da galeria
				if i % 3 == 1 and not isBroken then
					local lx = px - perpX * (side * 4.5)
					local lz = pz - perpZ * (side * 4.5)
					ArchKit.AddLantern(model, Vector3.new(lx, y + 0.4, lz), 10, true)
				end
			end
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói um Arco Monumental Parcialmente Erosionado sobre as avenidas radiais
local function buildPartiallyErodedArch(
	parent: Instance,
	name: string,
	centerXZ: Vector3,
	axisAngle: number,
	span: number,
	erodeRightSide: boolean
): Model
	local model = Instance.new("Model")
	model.Name = name

	local y = TerrainMath.SamplePoint(centerXZ.X, centerXZ.Z)
	local yaw = math.atan2(math.cos(axisAngle), math.sin(axisAngle))
	local cf = CFrame.new(centerXZ.X, y, centerXZ.Z) * CFrame.Angles(0, yaw, 0)
	local halfSpan = span * 0.5
	local pierH = 38

	-- Pilares laterais robustos cravados 12 studs abaixo do terreno
	for _, side in ipairs({ -1, 1 }) do
		local isErodedSide = (side > 0 and erodeRightSide) or (side < 0 and not erodeRightSide)
		local pH = if isErodedSide then pierH - 5 else pierH + 6
		local pCF = cf * CFrame.new(side * halfSpan, 0, 0)
		ArchKit.Part(model, "ArchPier", Vector3.new(12, pH + 12, 14),
			pCF * CFrame.new(0, (pH - 12) * 0.5, 0), P.StoneAncient:Lerp(P.RoofCharcoal, 0.28), Enum.Material.Basalt)
		ArchKit.Part(model, "PierBase", Vector3.new(15, 7, 17),
			pCF * CFrame.new(0, 1.5, 0), P.RoofCharcoal, Enum.Material.Slate)

		-- Contraforte externo
		ArchKit.Wedge(model, "ArchButtress", Vector3.new(8, pH * 0.65, 10),
			pCF * CFrame.new(side * 9.5, pH * 0.32, 0) * CFrame.Angles(0, side > 0 and -math.pi * 0.5 or math.pi * 0.5, 0),
			P.StoneDark, Enum.Material.Basalt)
	end

	-- Aduelas (voussoirs) formando o arco parcialmente erodido (falta um trecho irregular no topo!)
	local segs = 9
	local segW = (span - 8) / segs
	for i = 0, segs - 1 do
		-- Deixa brecha erodida em 2 aduelas assimétricas para silhueta de ruína ancestral real
		local isGap = (erodeRightSide and (i == 6 or i == 7)) or ((not erodeRightSide) and (i == 1 or i == 2))
		if not isGap then
			local t = (i + 0.5) / segs
			local lx = -halfSpan + 4 + t * (span - 8)
			local lift = math.sin(t * math.pi) * 14
			local tilt = (0.5 - t) * 0.38
			local hBlock = if i == 4 then 8.5 else 6.8
			ArchKit.Part(model, "ErodedVoussoir_" .. i, Vector3.new(segW + 1.8, hBlock, 11.5),
				cf * CFrame.new(lx, pierH - 3 + lift, 0) * CFrame.Angles(0, 0, tilt),
				if i % 2 == 0 then P.StoneAncient else P.RoofCharcoal,
				Enum.Material.Slate)
		end
	end

	-- Escombros de pedra ancestral caídos na lateral erodida (sem bloquear o centro da avenida!)
	local rubbleSide = if erodeRightSide then 1 else -1
	for rIdx = 1, 4 do
		local rx = rubbleSide * (halfSpan - 6 + rIdx * 2.2)
		local rz = ((rIdx % 2) * 2 - 1) * (5.5 + rIdx * 1.4)
		local worldPos = (cf * CFrame.new(rx, 0, rz)).Position
		local ry = TerrainMath.SamplePoint(worldPos.X, worldPos.Z)
		ArchKit.Part(model, "ErodedRubble_" .. rIdx, Vector3.new(4.2 + rIdx * 0.8, 3.0 + (rIdx % 2), 4.5),
			CFrame.new(worldPos.X, ry + 1.0, worldPos.Z) * CFrame.Angles(0.15 * rIdx, rIdx * 0.9, -0.1),
			P.StoneAncient:Lerp(P.StoneDark, 0.3), Enum.Material.Basalt)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Nicho de estelas monolíticas de contemplação nos eixos diagonais
local function buildContemplationSteleNiche(parent: Instance, name: string, posXZ: Vector3, axisAngle: number): Model
	local model = Instance.new("Model")
	model.Name = name

	local y = TerrainMath.SamplePoint(posXZ.X, posXZ.Z)
	local yaw = math.atan2(-math.cos(axisAngle), -math.sin(axisAngle))
	local cf = CFrame.new(posXZ.X, y, posXZ.Z) * CFrame.Angles(0, yaw, 0)

	ArchKit.Cylinder(model, "NichePlatform", Vector3.new(4.2, 34, 34),
		cf * CFrame.new(0, -1.2, 0) * CFrame.Angles(0, 0, math.pi * 0.5), P.RoofCharcoal, Enum.Material.Basalt)
	-- 3 Estelas verticais gravadas em arco
	for i = -1, 1 do
		local ang = i * 0.45
		local sh = if i == 0 then 24 else 17
		ArchKit.Part(model, "AncientStele_" .. (i + 2), Vector3.new(4.6, sh, 2.2),
			cf * CFrame.Angles(0, ang, 0) * CFrame.new(0, sh * 0.5 + 0.5, -11),
			P.StoneAncient, Enum.Material.Slate)
	end
	ArchKit.AddLantern(model, (cf * CFrame.new(0, 1.0, 10)).Position, 9, true)

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- ============================================================================
-- 4. ESTILOS ARQUITETÔNICOS ANCESTRAIS (STONEANCIENT + OCTAGONALCAP = TRUE)
-- ============================================================================

local ANCIENT_STYLES: { ArchKit.HouseStyle } = {
	-- 1. Santuário monolítico de pedra ancestral violácea e cobertura escalonada de basalto
	{
		wallColor = P.StoneAncient,
		wallMaterial = Enum.Material.Slate,
		trimColor = P.RoofCharcoal,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Basalt,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		buttresses = true,
		octagonalCap = true,
		balcony = false,
		chimney = false,
	},
	-- 2. Casa de arquivos em basalto escuro e molduras violáceas com brilho âmbar discreto
	{
		wallColor = P.StoneAncient:Lerp(P.StoneDark, 0.35),
		wallMaterial = Enum.Material.Basalt,
		trimColor = P.StoneAncient:Lerp(P.StoneLight, 0.2),
		roofColor = P.StoneDark,
		roofMaterial = Enum.Material.Basalt,
		windowColor = P.WindowAmber,
		halfTimber = false,
		buttresses = true,
		octagonalCap = true,
		balcony = false,
		chimney = false,
	},
	-- 3. Claustro ancestral em pedra violácea clara com terraço escalonado monolítico
	{
		wallColor = P.StoneAncient:Lerp(P.StoneLight, 0.18),
		wallMaterial = Enum.Material.Cobblestone,
		trimColor = P.StoneDark,
		roofColor = P.RoofCharcoal,
		roofMaterial = Enum.Material.Slate,
		windowColor = P.WindowSpirit,
		halfTimber = false,
		buttresses = false,
		octagonalCap = true,
		balcony = true,
		chimney = false,
	},
}

-- ============================================================================
-- CONSTRUTOR PRINCIPAL: City4_TerrasAntigas.Build()
-- ============================================================================

function City4_TerrasAntigas.Build(): AncientCitySummary
	local folders = WorkspaceOrganizer.EnsureHierarchy()
	local cityFolder = ensureFolder(folders.Cities, "Cidade4_TerrasAntigas")

	local fAnelCentral = ensureFolder(cityFolder, "AnelCentral")
	local fAneisUrbanos = ensureFolder(cityFolder, "AneisUrbanos")
	local fTorresObeliscos = ensureFolder(cityFolder, "TorresObeliscos")
	local fMuralhaArcaica = ensureFolder(cityFolder, "MuralhaArcaica")
	local fMonumentosHistoricos = ensureFolder(cityFolder, "MonumentosHistoricos")

	local summary: AncientCitySummary = {
		cityName = CITY_CFG.displayName,
		buildingsPlaced = 0,
		ring1Count = 0,
		ring2Count = 0,
		ring3Count = 0,
		obelisksBuilt = 0,
		octagonalTowersBuilt = 0,
		colonnadesBuilt = 0,
		erodedArchesBuilt = 0,
		plazasBuilt = 0,
		hasCentralMausoleum = false,
		hasArchaicWall = false,
	}

	print("[City4_TerrasAntigas] Iniciando construção da Cidade das Terras Antigas em (-6800, +6600)...")

	local ancientOpts: TopoValidator.ValidationOptions = {
		allowSteepSlope = false,
		allowWater = false,
		preparePlateau = true,
		marginStuds = 10,
	}

	-- ------------------------------------------------------------------------
	-- ETAPA 1: ANEL CENTRAL — TEMPLO / MAUSOLÉU ESCALONADO MONUMENTAL
	-- ------------------------------------------------------------------------
	local mausoleum = buildCentralSteppedMausoleum(fAnelCentral, ancientOpts)
	summary.hasCentralMausoleum = (mausoleum ~= nil)
	buildInnerCeremonialRing(fAnelCentral)
	task.wait()

	-- ------------------------------------------------------------------------
	-- ETAPA 2: ANEL DE 8 OBELISCOS MONOLÍTICOS + 8 TORRES OCTOGONAIS ANTIGAS
	-- ------------------------------------------------------------------------
	-- 8 Obeliscos no anel interno (R = 235) nos 8 eixos radiais (0°, 45°, ..., 315°)
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local pos = polarPos(235, ang)
		local facingToCenter = math.atan2(CX - pos.X, CZ - pos.Z)
		local obH = if i % 2 == 0 then 86 else 74
		local ob = buildAncientObelisk(fTorresObeliscos, string.format("Obelisco_Arcaico_%02d", i + 1), pos, facingToCenter, obH, ancientOpts)
		if ob then
			summary.obelisksBuilt += 1
		end
		if i % 2 == 1 then
			task.wait()
		end
	end

	-- 8 Torres Octogonais Antigas no anel intermediário (R = 445) nos eixos intercalados (22.5° + i*45°)
	for i = 0, 7 do
		local ang = math.rad(22.5 + i * 45)
		local pos = polarPos(445, ang)
		local isPrimary = (i % 2 == 0)
		local baseW = if isPrimary then 28 else 24
		local tH = if isPrimary then 128 else 108
		local tower = buildAncientOctagonalTower(fTorresObeliscos, string.format("TorreOctogonal_%02d", i + 1), pos, baseW, tH, isPrimary, ancientOpts)
		if tower then
			summary.octagonalTowersBuilt += 1
		end
		if i % 2 == 1 then
			task.wait()
		end
	end

	-- ------------------------------------------------------------------------
	-- ETAPA 3: PRAÇAS DE CONTEMPLAÇÃO, GALERIAS DE COLUNAS E ARCOS EROSIONADOS
	-- ------------------------------------------------------------------------
	-- 4 Praças de Contemplação nos eixos diagonais (R = 625)
	local plazaLabels = { "SE", "SO", "NO", "NE" }
	for i = 0, 3 do
		local ang = math.rad(45 + i * 90)
		local pos = polarPos(625, ang)
		local useStatue = (i % 2 == 0)
		local pName = "PracaContemplacao_" .. plazaLabels[i + 1]
		ArchKit.BuildMonumentalPlaza(fMonumentosHistoricos, pName, pos, 46, useStatue, not useStatue)
		TopoValidator.RegisterFootprint(pName, pos.X, pos.Z, 98, 98)
		summary.plazasBuilt += 1
		task.wait()
	end

	-- 4 Nichos de Estelas nos eixos diagonais internos (R = 390)
	for i = 0, 3 do
		local ang = math.rad(45 + i * 90)
		local pos = polarPos(390, ang)
		buildContemplationSteleNiche(fMonumentosHistoricos, string.format("NichoEstelas_%02d", i + 1), pos, ang)
		TopoValidator.RegisterFootprint(string.format("NichoEstelas_%02d", i + 1), pos.X, pos.Z, 38, 38)
	end
	task.wait()

	-- 4 Galerias de Colunas Antigas + 8 Arcos Parcialmente Erosionados ao longo das 4 avenidas cardeais
	local cardinalNames = { "Leste", "Sul", "Oeste", "Norte" }
	for i = 0, 3 do
		local ang = math.rad(i * 90)
		local label = cardinalNames[i + 1]

		buildAncientColonnadeGallery(fMonumentosHistoricos, "GaleriaColunas_" .. label, ang, 265, 815, 24)
		summary.colonnadesBuilt += 1

		-- Arco interno erosionado (R = 405) e arco externo erosionado (R = 665)
		buildPartiallyErodedArch(fMonumentosHistoricos, "ArcoErosionado_Interno_" .. label, polarPos(405, ang), ang, 46, i % 2 == 0)
		buildPartiallyErodedArch(fMonumentosHistoricos, "ArcoErosionado_Externo_" .. label, polarPos(665, ang), ang, 50, i % 2 == 1)
		summary.erodedArchesBuilt += 2
		task.wait()
	end

	-- ------------------------------------------------------------------------
	-- ETAPA 4: MURALHA EXTERNA ARCAICA CONCÊNTRICA (16 LADOS, R = 885)
	-- ------------------------------------------------------------------------
	local wallPts: { Vector3 } = {}
	local wallSides = 16
	local wallRadius = 885
	for i = 0, wallSides - 1 do
		-- Desloca meio segmento (-11.25°) para que o meio dos segmentos 1, 5, 9, 13 caia exatamente nos 4 eixos cardeais!
		local ang = math.rad(i * (360 / wallSides) - (180 / wallSides))
		table.insert(wallPts, polarPos(wallRadius, ang))
	end
	local gateIndices: { [number]: boolean } = {
		[1] = true,  -- Portal Leste (rota Despertar -> Terras Antigas)
		[5] = true,  -- Portal Sul
		[9] = true,  -- Portal Oeste
		[13] = true, -- Portal Norte (rota Floresta -> Terras Antigas)
	}
	ArchKit.BuildWallRing(fMuralhaArcaica, "Muralha_Externa_Arcaica", wallPts, 32, 12, P.StoneAncient, gateIndices)
	summary.hasArchaicWall = true

	-- Pílon monolítico externo flanqueando cada um dos 4 portais cardeais
	for i = 0, 3 do
		local ang = math.rad(i * 90)
		local pPos = polarPos(wallRadius + 28, ang)
		local yaw = math.atan2(math.cos(ang), math.sin(ang))
		local py = TerrainMath.SamplePoint(pPos.X, pPos.Z)
		local portalModel = Instance.new("Model")
		portalModel.Name = "PortalMonolitico_" .. cardinalNames[i + 1]
		local pCF = CFrame.new(pPos.X, py, pPos.Z) * CFrame.Angles(0, yaw, 0)
		for _, side in ipairs({ -1, 1 }) do
			ArchKit.Part(portalModel, "GatePylon", Vector3.new(11, 44, 14),
				pCF * CFrame.new(side * 22, 16, 0), P.StoneAncient:Lerp(P.RoofCharcoal, 0.3), Enum.Material.Basalt)
			ArchKit.Part(portalModel, "PylonCap", Vector3.new(13, 3.2, 16),
				pCF * CFrame.new(side * 22, 39.5, 0), P.BronzeAged, Enum.Material.Metal)
			ArchKit.AddLantern(portalModel, (pCF * CFrame.new(side * 22, 41.2, 0)).Position, 6, true)
		end
		portalModel.Parent = fMuralhaArcaica
		WorkspaceOrganizer.OptimizeModel(portalModel, false, false)
	end
	task.wait()

	-- ------------------------------------------------------------------------
	-- ETAPA 5: 3 ANÉIS CONCÊNTRICOS URBANOS (45–55 CONSTRUÇÕES ANCESTRAIS)
	-- ------------------------------------------------------------------------
	type RingSpec = {
		ringId: number,
		radius: number,
		quadrantOffsetsDeg: { number },
		baseW: number,
		baseD: number,
		minStories: number,
		maxStories: number,
	}

	local ringSpecs: { RingSpec } = {
		-- Anel 1 (R = 325): 12 Santuários e Casas de Sacerdotes (3 por quadrante)
		{
			ringId = 1,
			radius = 325,
			quadrantOffsetsDeg = { 20, 45, 70 },
			baseW = 34,
			baseD = 26,
			minStories = 2,
			maxStories = 3,
		},
		-- Anel 2 (R = 545): 16 Claustros e Residências de Eruditos (4 por quadrante, respeitando praças diagonais)
		{
			ringId = 2,
			radius = 545,
			quadrantOffsetsDeg = { 14, 29, 61, 76 },
			baseW = 32,
			baseD = 26,
			minStories = 2,
			maxStories = 3,
		},
		-- Anel 3 (R = 745): 24 Moradias Arcaicas e Criptas de Guarda (6 por quadrante)
		{
			ringId = 3,
			radius = 745,
			quadrantOffsetsDeg = { 10, 23, 36, 54, 67, 80 },
			baseW = 30,
			baseD = 24,
			minStories = 1,
			maxStories = 3,
		},
	}

	local serial = 0
	for _, spec in ipairs(ringSpecs) do
		for q = 0, 3 do
			for idxInQ, degOff in ipairs(spec.quadrantOffsetsDeg) do
				serial += 1
				local ang = math.rad(q * 90 + degOff)
				-- Pequena variação radial orgânica para evitar aspecto mecânico artificial
				local rJitter = ((serial * 17) % 19) - 9
				local pos = polarPos(spec.radius + rJitter, ang)

				-- Todas as construções olham radialmente para o Templo/Mausoléu Central
				local yawToCenter = math.atan2(CX - pos.X, CZ - pos.Z)
				local w = spec.baseW + (serial % 3) * 3
				local d = spec.baseD + ((serial + 1) % 3) * 2
				local stories = spec.minStories + ((serial + idxInQ) % (spec.maxStories - spec.minStories + 1))
				local style = ANCIENT_STYLES[(serial % #ANCIENT_STYLES) + 1]
				local bName = string.format("Construcao_Anel%d_%02d", spec.ringId, serial)

				local model = ArchKit.BuildDetailedBuilding(
					fAneisUrbanos,
					bName,
					pos,
					yawToCenter,
					w,
					d,
					stories,
					style,
					ancientOpts
				)
				if model then
					summary.buildingsPlaced += 1
					if spec.ringId == 1 then
						summary.ring1Count += 1
					elseif spec.ringId == 2 then
						summary.ring2Count += 1
					else
						summary.ring3Count += 1
					end
				end

				if serial % 3 == 0 then
					task.wait()
				end
			end
		end
	end

	print(string.format(
		"[City4_TerrasAntigas] Concluída! Construções: %d (Anel1=%d, Anel2=%d, Anel3=%d) | Obeliscos: %d | Torres Octogonais: %d | Galerias: %d | Arcos Erosionados: %d | Praças: %d",
		summary.buildingsPlaced,
		summary.ring1Count,
		summary.ring2Count,
		summary.ring3Count,
		summary.obelisksBuilt,
		summary.octagonalTowersBuilt,
		summary.colonnadesBuilt,
		summary.erodedArchesBuilt,
		summary.plazasBuilt
	))

	return summary
end

return City4_TerrasAntigas
