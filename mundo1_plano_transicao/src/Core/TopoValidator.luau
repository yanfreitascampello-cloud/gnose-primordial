--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Core/TopoValidator.luau
	Validador e Adaptador Topográfico PROPORCIONAL AO FOOTPRINT (Seção 28 revisada).
	- Nunca usa apenas 9 raycasts fixos: gera malha adaptativa (passo 4 a 16 studs)
	  proporcional a (W x D) + anel de margem externa (+8 / +16 studs) contra precipícios.
	- Calcula inclinação considerando distância horizontal real (thetaGlobal, thetaLocalMax, thetaNormalMax).
	- Detecta água indevida, precipícios, buracos e sobreposição com edifícios vizinhos.
	- Prepara platô/terraço e constrói fundações escalonadas/muros de contenção quando necessário.
	- Rejeita automaticamente lotes inviáveis para reposicionamento.
]]

local TerrainMath = require(script.Parent.TerrainMath)

local TopoValidator = {}

export type PlacementAnalysis = {
	approved: boolean,
	class: string, -- "Classe1_Plano" | "Classe2_EncostaModerada" | "Classe3_EncostaIngreme" | "Classe4_Rejeitado"
	reason: string,
	sampleCount: number,
	minY: number,
	maxY: number,
	avgY: number,
	deltaY: number,
	thetaGlobalDeg: number,
	thetaLocalMaxDeg: number,
	thetaNormalMaxDeg: number,
	hasCliffMargin: boolean,
	hasWaterConflict: boolean,
	hasOverlap: boolean,
	recommendedFloorY: number,
	foundationBottomY: number,
	lowestEdgeDir: Vector3,
}

export type ValidationOptions = {
	allowSteepSlope: boolean?,
	allowWater: boolean?,
	preparePlateau: boolean?,
	marginStuds: number?,
	ignoreOverlap: boolean?,
}

-- Registro de footprints já posicionados (impede sobreposição acidental de edifícios)
local placedFootprints: { { x: number, z: number, r: number, name: string } } = {}

-- Estatísticas globais de auditoria
TopoValidator.Stats = {
	totalChecked = 0,
	approvedFlat = 0,
	approvedModerate = 0,
	approvedSteep = 0,
	rejected = 0,
	rejectionLog = {} :: { string },
}

function TopoValidator.ResetSession()
	table.clear(placedFootprints)
	TopoValidator.Stats.totalChecked = 0
	TopoValidator.Stats.approvedFlat = 0
	TopoValidator.Stats.approvedModerate = 0
	TopoValidator.Stats.approvedSteep = 0
	TopoValidator.Stats.rejected = 0
	table.clear(TopoValidator.Stats.rejectionLog)
end

function TopoValidator.RegisterFootprint(name: string, x: number, z: number, width: number, depth: number)
	local radius = math.sqrt(width * width + depth * depth) * 0.46
	table.insert(placedFootprints, { x = x, z = z, r = radius, name = name })
end

function TopoValidator.CheckOverlap(x: number, z: number, width: number, depth: number, padding: number?): (boolean, string?)
	local pad = padding or 4
	local myR = math.sqrt(width * width + depth * depth) * 0.46 + pad
	for _, fp in ipairs(placedFootprints) do
		local dist = math.sqrt((x - fp.x) ^ 2 + (z - fp.z) ^ 2)
		if dist < (myR + fp.r) * 0.85 then
			return true, fp.name
		end
	end
	return false, nil
end

-- Dispara raycast real contra workspace.Terrain; se o Terrain ainda não existir no ponto, usa fallback analítico marcado
local function raycastTerrain(x: number, z: number): (boolean, number, Vector3, Enum.Material)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = false

	local origin = Vector3.new(x, 1800, z)
	local direction = Vector3.new(0, -2200, 0)
	local res = workspace:Raycast(origin, direction, params)
	if res then
		return true, res.Position.Y, res.Normal, res.Material
	end

	-- Fallback determinístico (caso chamado fora do Studio ou em área não carregada)
	local h, waterY = TerrainMath.SamplePoint(x, z)
	local hx, _ = TerrainMath.SamplePoint(x + 4, z)
	local hz, _ = TerrainMath.SamplePoint(x, z + 4)
	local normal = Vector3.new(-(hx - h) / 4, 1, -(hz - h) / 4).Unit
	if waterY ~= nil and waterY > h then
		return true, waterY, Vector3.yAxis, Enum.Material.Water
	end
	return true, h, normal, Enum.Material.Grass
end

-- Analisa toda a área de fundação + anel de margem externa proporcionalmente ao footprint (W x D)
function TopoValidator.AnalyzeFootprint(
	name: string,
	centerXZ: Vector3,
	yawRad: number,
	width: number,
	depth: number,
	opts: ValidationOptions?
): PlacementAnalysis
	local options: ValidationOptions = opts or {}
	local allowSteep = options.allowSteepSlope == true
	local allowWater = options.allowWater == true
	local margin = options.marginStuds or 10

	TopoValidator.Stats.totalChecked += 1

	-- Passo adaptativo proporcional ao footprint (mínimo 4 studs = 1 voxel, máximo 16 studs)
	local step = math.clamp(math.min(width, depth) / 6, 4, 16)
	local nx = math.max(3, math.ceil(width / step) + 1)
	local nz = math.max(3, math.ceil(depth / step) + 1)

	local cosY = math.cos(yawRad)
	local sinY = math.sin(yawRad)
	local function toWorld(lx: number, lz: number): (number, number)
		return centerXZ.X + lx * cosY - lz * sinY, centerXZ.Z + lx * sinY + lz * cosY
	end

	local gridY: { { number } } = {}
	local minY = math.huge
	local maxY = -math.huge
	local minPos = Vector3.zero
	local maxPos = Vector3.zero
	local sumY = 0
	local sampleCount = 0
	local thetaNormalMax = 0
	local hasWaterConflict = false
	local missingHit = false

	-- 1. Amostragem integral da área de fundação (nx x nz)
	for ix = 1, nx do
		gridY[ix] = {}
		local fx = (ix - 1) / (nx - 1) - 0.5
		local lx = fx * width
		for iz = 1, nz do
			local fz = (iz - 1) / (nz - 1) - 0.5
			local lz = fz * depth
			local wx, wz = toWorld(lx, lz)
			local hit, y, normal, mat = raycastTerrain(wx, wz)
			sampleCount += 1

			if not hit then
				missingHit = true
				gridY[ix][iz] = 0
			else
				gridY[ix][iz] = y
				sumY += y
				if y < minY then
					minY = y
					minPos = Vector3.new(wx, y, wz)
				end
				if y > maxY then
					maxY = y
					maxPos = Vector3.new(wx, y, wz)
				end
				local nAngle = math.deg(math.acos(math.clamp(normal.Y, -1, 1)))
				if nAngle > thetaNormalMax then
					thetaNormalMax = nAngle
				end
				if mat == Enum.Material.Water and not allowWater then
					hasWaterConflict = true
				end
			end
		end
	end

	-- 2. Cálculo de inclinação local máxima entre amostras vizinhas (considerando distância horizontal real!)
	local dxStep = width / (nx - 1)
	local dzStep = depth / (nz - 1)
	local diagStep = math.sqrt(dxStep * dxStep + dzStep * dzStep)
	local thetaLocalMax = 0

	for ix = 1, nx do
		for iz = 1, nz do
			local y0 = gridY[ix][iz]
			if ix < nx then
				local ang = math.deg(math.atan2(math.abs(gridY[ix + 1][iz] - y0), dxStep))
				if ang > thetaLocalMax then
					thetaLocalMax = ang
				end
			end
			if iz < nz then
				local ang = math.deg(math.atan2(math.abs(gridY[ix][iz + 1] - y0), dzStep))
				if ang > thetaLocalMax then
					thetaLocalMax = ang
				end
			end
			if ix < nx and iz < nz then
				local ang = math.deg(math.atan2(math.abs(gridY[ix + 1][iz + 1] - y0), diagStep))
				if ang > thetaLocalMax then
					thetaLocalMax = ang
				end
			end
		end
	end

	-- 3. Anel de margem externa (+margin studs) para detectar precipícios adjacentes
	local hasCliffMargin = false
	local marginMinY = minY
	local perimeterSamples = math.max(12, math.ceil((width + depth) / 16))
	for i = 0, perimeterSamples - 1 do
		local t = (i / perimeterSamples) * math.pi * 2
		local lx = math.cos(t) * (width * 0.5 + margin)
		local lz = math.sin(t) * (depth * 0.5 + margin)
		local wx, wz = toWorld(lx, lz)
		local hit, my, _, mmat = raycastTerrain(wx, wz)
		sampleCount += 1
		if not hit then
			hasCliffMargin = true
		else
			if my < marginMinY then
				marginMinY = my
			end
			local dropAngle = math.deg(math.atan2(math.max(0, minY - my), margin))
			if dropAngle > (allowSteep and 48 or 34) then
				hasCliffMargin = true
			end
			if mmat == Enum.Material.Water and not allowWater and (minY - my) > 8 then
				hasWaterConflict = true
			end
		end
	end

	-- 4. Inclinação global considerando distância horizontal entre P_min e P_max
	local horizDist = math.sqrt((maxPos.X - minPos.X) ^ 2 + (maxPos.Z - minPos.Z) ^ 2)
	local deltaY = maxY - minY
	local thetaGlobal = if horizDist > 0.5 then math.deg(math.atan2(deltaY, horizDist)) else 0
	local avgY = sumY / math.max(1, nx * nz)

	-- Direção do lado mais baixo (onde construir escadarias de acesso)
	local lowVec = Vector3.new(minPos.X - centerXZ.X, 0, minPos.Z - centerXZ.Z)
	local lowestEdgeDir = if lowVec.Magnitude > 0.1 then lowVec.Unit else Vector3.new(0, 0, 1)

	-- 5. Checagem de sobreposição com edifícios já colocados
	local hasOverlap = false
	local overlapTarget: string? = nil
	if not options.ignoreOverlap then
		hasOverlap, overlapTarget = TopoValidator.CheckOverlap(centerXZ.X, centerXZ.Z, width, depth, 4)
	end

	-- 6. Classificação final (Seção 4 revisada)
	local approved = false
	local class = "Classe4_Rejeitado"
	local reason = "OK"

	if missingHit then
		reason = "Ausência de terreno (raycast == nil) na base"
	elseif hasWaterConflict then
		reason = "Conflito com água em área não-fluvial"
	elseif hasOverlap then
		reason = "Sobreposição detectada com: " .. tostring(overlapTarget)
	elseif hasCliffMargin and not allowSteep then
		reason = "Precipício detectado na margem externa da fundação"
	elseif thetaLocalMax > (allowSteep and 32 or 18) then
		reason = string.format("Inclinação local excessiva (%.1f° > limite)", thetaLocalMax)
	elseif deltaY > (allowSteep and 48 or 24) then
		reason = string.format("Desnível excessivo na base (%.1f studs)", deltaY)
	else
		approved = true
		if thetaLocalMax <= 6 and thetaNormalMax <= 10 and deltaY <= 3.5 then
			class = "Classe1_Plano"
			TopoValidator.Stats.approvedFlat += 1
		elseif thetaLocalMax <= 18 and deltaY <= 24 then
			class = "Classe2_EncostaModerada"
			TopoValidator.Stats.approvedModerate += 1
		else
			class = "Classe3_EncostaIngreme"
			TopoValidator.Stats.approvedSteep += 1
		end
	end

	if not approved then
		TopoValidator.Stats.rejected += 1
		table.insert(TopoValidator.Stats.rejectionLog, string.format("[REJEITADO] %s @ (%.0f, %.0f): %s", name, centerXZ.X, centerXZ.Z, reason))
	end

	-- Piso recomendado acima do ponto mais alto da base (impede enterrar a casa no relevo!)
	-- E fundação descendo bem abaixo do ponto mais baixo da margem (impede flutuação!)
	local recommendedFloorY = maxY + 0.5
	if class == "Classe2_EncostaModerada" or class == "Classe3_EncostaIngreme" then
		-- Em encostas com preparo de terraço, usa cota intermediária-alta com muro de contenção completo
		recommendedFloorY = math.max(avgY + deltaY * 0.25, maxY - 2.0)
	end
	local foundationBottomY = math.min(minY, marginMinY) - 8.0

	return {
		approved = approved,
		class = class,
		reason = reason,
		sampleCount = sampleCount,
		minY = minY,
		maxY = maxY,
		avgY = avgY,
		deltaY = deltaY,
		thetaGlobalDeg = thetaGlobal,
		thetaLocalMaxDeg = thetaLocalMax,
		thetaNormalMaxDeg = thetaNormalMax,
		hasCliffMargin = hasCliffMargin,
		hasWaterConflict = hasWaterConflict,
		hasOverlap = hasOverlap,
		recommendedFloorY = recommendedFloorY,
		foundationBottomY = foundationBottomY,
		lowestEdgeDir = lowestEdgeDir,
	}
end

-- Busca espiral controlada quando um lote inicial é rejeitado, tentando encontrar terreno válido próximo
function TopoValidator.FindValidPlacement(
	name: string,
	desiredXZ: Vector3,
	yawRad: number,
	width: number,
	depth: number,
	opts: ValidationOptions?,
	maxSearchRadius: number?
): (Vector3?, PlacementAnalysis)
	local first = TopoValidator.AnalyzeFootprint(name, desiredXZ, yawRad, width, depth, opts)
	if first.approved then
		return desiredXZ, first
	end

	local maxR = maxSearchRadius or 96
	local stepR = 16
	for r = stepR, maxR, stepR do
		for i = 0, 7 do
			local ang = (i / 8) * math.pi * 2
			local cand = Vector3.new(desiredXZ.X + math.cos(ang) * r, 0, desiredXZ.Z + math.sin(ang) * r)
			local analysis = TopoValidator.AnalyzeFootprint(name, cand, yawRad, width, depth, opts)
			if analysis.approved then
				return cand, analysis
			end
		end
	end

	return nil, first
end

-- Prepara platô/terraço controlado no Smooth Terrain (corte acima do piso e aterro sob o terraço)
function TopoValidator.PrepareTerrainPlateau(center: Vector3, yawRad: number, width: number, depth: number, floorY: number, material: Enum.Material?)
	local terrain = workspace.Terrain
	local mat = material or Enum.Material.Cobblestone
	local padW = width + 10
	local padD = depth + 10

	-- 1. Escava excesso de terreno acima da cota do piso (evita montanha invadindo a parede traseira!)
	local cutCF = CFrame.new(center.X, floorY + 18, center.Z) * CFrame.Angles(0, yawRad, 0)
	terrain:FillBlock(cutCF, Vector3.new(padW, 34, padD), Enum.Material.Air)

	-- 2. Aterra base sólida abaixo do piso para dar apoio firme
	local fillCF = CFrame.new(center.X, floorY - 10, center.Z) * CFrame.Angles(0, yawRad, 0)
	terrain:FillBlock(fillCF, Vector3.new(padW + 6, 20, padD + 6), mat)
end

-- Constrói fundação de pedra escalonada, muro de contenção e contrafortes descendo até foundationBottomY
function TopoValidator.BuildFoundationAndRetainingWall(
	parent: Instance,
	centerXZ: Vector3,
	yawRad: number,
	width: number,
	depth: number,
	floorY: number,
	bottomY: number,
	stoneColor: Color3
)
	local h = math.max(6, floorY - bottomY)
	local baseCF = CFrame.new(centerXZ.X, bottomY + h * 0.5, centerXZ.Z) * CFrame.Angles(0, yawRad, 0)

	-- Plinto principal de fundação
	local plinth = Instance.new("Part")
	plinth.Name = "FoundationPlinth"
	plinth.Anchored = true
	plinth.Material = Enum.Material.Cobblestone
	plinth.Color = stoneColor
	plinth.Size = Vector3.new(width + 3, h, depth + 3)
	plinth.CFrame = baseCF
	plinth.Parent = parent

	-- Moldura superior de acabamento (beiral da fundação)
	local cap = Instance.new("Part")
	cap.Name = "FoundationCap"
	cap.Anchored = true
	cap.Material = Enum.Material.Slate
	cap.Color = stoneColor:Lerp(Color3.new(0.85, 0.85, 0.85), 0.15)
	cap.Size = Vector3.new(width + 4.4, 1.4, depth + 4.4)
	cap.CFrame = CFrame.new(centerXZ.X, floorY - 0.5, centerXZ.Z) * CFrame.Angles(0, yawRad, 0)
	cap.Parent = parent

	-- Se houver desnível significativo (encosta), adiciona contrafortes de pedra nas 4 esquinas e laterais
	if h > 10 then
		local buttressOffsets = {
			Vector3.new(-width * 0.5 - 1.5, 0, -depth * 0.5 - 1.5),
			Vector3.new( width * 0.5 + 1.5, 0, -depth * 0.5 - 1.5),
			Vector3.new(-width * 0.5 - 1.5, 0,  depth * 0.5 + 1.5),
			Vector3.new( width * 0.5 + 1.5, 0,  depth * 0.5 + 1.5),
		}
		for idx, off in ipairs(buttressOffsets) do
			local b = Instance.new("Part")
			b.Name = "RetainingButtress_" .. tostring(idx)
			b.Anchored = true
			b.Material = Enum.Material.Slate
			b.Color = stoneColor:Lerp(Color3.new(0, 0, 0), 0.12)
			b.Size = Vector3.new(3.6, h * 0.92, 3.6)
			b.CFrame = (CFrame.new(centerXZ.X, bottomY + h * 0.46, centerXZ.Z) * CFrame.Angles(0, yawRad, 0)) * CFrame.new(off)
			b.Parent = parent
		end
	end
end

return TopoValidator
