--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Core/TerrainMath.luau
	Campo de elevação, biomas, rios espirituais, lagos e platôs urbanos 100% DETERMINÍSTICO.
	Usa a mesma formulação matemática global para os 4 tiles (garantindo costura zero
	nas bordas X = 0 e Z = 0, sem normalização separada por tile).
]]

local WorldConfig = require(script.Parent.WorldConfig)

local TerrainMath = {}

-- Hash determinístico rápido (sem dependência de estado global)
local function hash2(ix: number, iz: number, seed: number): number
	local n = math.sin(ix * 127.1 + iz * 311.7 + seed * 74.7) * 43758.5453123
	return n - math.floor(n)
end

local function smoothstep(t: number): number
	if t <= 0 then
		return 0
	elseif t >= 1 then
		return 1
	end
	return t * t * (3 - 2 * t)
end

local function valueNoise2D(x: number, z: number, scale: number, seed: number): number
	local ux = x / scale
	local uz = z / scale
	local ix = math.floor(ux)
	local iz = math.floor(uz)
	local fx = smoothstep(ux - ix)
	local fz = smoothstep(uz - iz)

	local v00 = hash2(ix, iz, seed)
	local v10 = hash2(ix + 1, iz, seed)
	local v01 = hash2(ix, iz + 1, seed)
	local v11 = hash2(ix + 1, iz + 1, seed)

	local nx0 = v00 + (v10 - v00) * fx
	local nx1 = v01 + (v11 - v01) * fx
	return nx0 + (nx1 - nx0) * fz
end

local function fbm(x: number, z: number, baseScale: number, octaves: number, seed: number): number
	local total = 0.0
	local amp = 0.55
	local scale = baseScale
	local norm = 0.0
	for i = 1, octaves do
		total += amp * valueNoise2D(x, z, scale, seed + i * 19)
		norm += amp
		amp *= 0.5
		scale *= 0.5
	end
	return total / norm
end

local function ridgedFbm(x: number, z: number, baseScale: number, octaves: number, seed: number): number
	local total = 0.0
	local amp = 0.55
	local scale = baseScale
	local norm = 0.0
	for i = 1, octaves do
		local n = valueNoise2D(x, z, scale, seed + i * 29)
		local r = 1.0 - math.abs(n * 2.0 - 1.0)
		total += amp * (r * r)
		norm += amp
		amp *= 0.48
		scale *= 0.5
	end
	return total / norm
end

-- Distância mínima até uma polilinha de rio, retornando também largura e nível d'água interpolados
local function sampleRiverNetwork(x: number, z: number): (number, number, number)
	local bestDist = 1e9
	local bestWidth = 150
	local bestWaterY = 30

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
					bestWidth = a.w + (b.w - a.w) * t
					bestWaterY = a.waterY + (b.waterY - a.waterY) * t
				end
			end
		end
	end

	-- Lagos
	for _, lake in ipairs(WorldConfig.Lakes) do
		local d = math.sqrt((x - lake.x) ^ 2 + (z - lake.z) ^ 2)
		if d < lake.radius then
			-- Dentro do lago: distância efetiva 0
			return 0, lake.radius, lake.waterY
		else
			local edgeDist = d - lake.radius + 140
			if edgeDist < bestDist then
				bestDist = edgeDist
				bestWidth = 140
				bestWaterY = lake.waterY
			end
		end
	end

	return bestDist, bestWidth, bestWaterY
end

-- Distância mínima até uma estrada caminhável (para suavizar e pintar trilhas)
function TerrainMath.GetRoadDistance(x: number, z: number): number
	local best = 1e9
	for _, pts in pairs(WorldConfig.Routes) do
		for i = 1, #pts - 1 do
			local ax, az = pts[i][1], pts[i][2]
			local bx, bz = pts[i + 1][1], pts[i + 1][2]
			local dx = bx - ax
			local dz = bz - az
			local l2 = dx * dx + dz * dz
			if l2 > 1 then
				local t = math.clamp(((x - ax) * dx + (z - az) * dz) / l2, 0, 1)
				local d = math.sqrt((x - (ax + t * dx)) ^ 2 + (z - (az + t * dz)) ^ 2)
				if d < best then
					best = d
				end
			end
		end
	end
	return best
end

-- Aplica suavização orgânica de platô/terraço para cidades e vilarejos (zero anéis circulares artificiais!)
local function applySettlementPlateaus(x: number, z: number, elev: number): number
	local result = elev
	local edgeNoise = (fbm(x, z, 950, 3, 613) - 0.5)

	for _, city in pairs(WorldConfig.Cities) do
		local dx = x - city.center.X
		local dz = z - city.center.Z
		local d = math.sqrt(dx * dx + dz * dz) + edgeNoise * (city.plateauRadius * 0.42)
		local rInner = city.plateauRadius * 0.85
		local rOuter = city.plateauRadius * 2.25
		if d < rOuter then
			local w = 1.0 - smoothstep((d - rInner) / (rOuter - rInner))
			if city.allowSteepSlope then
				local targetY = city.plateauY + math.clamp(-dz * 0.20, -90, 210) + edgeNoise * 24
				result = result * (1 - w * 0.62) + targetY * (w * 0.62)
			else
				local gentle = (fbm(x, z, 480, 2, 777) - 0.5) * 10.0
				result = result * (1 - w * 0.84) + (city.plateauY + gentle) * (w * 0.84)
			end
		end
	end

	for _, v in pairs(WorldConfig.Villages) do
		local dx = x - v.center.X
		local dz = z - v.center.Z
		local d = math.sqrt(dx * dx + dz * dz) + edgeNoise * (v.plateauRadius * 0.45)
		local rInner = v.plateauRadius * 0.85
		local rOuter = v.plateauRadius * 2.35
		if d < rOuter then
			local w = 1.0 - smoothstep((d - rInner) / (rOuter - rInner))
			if v.allowSteepSlope then
				local targetY = v.plateauY + math.clamp(-dz * 0.16, -48, 85) + edgeNoise * 16
				result = result * (1 - w * 0.58) + targetY * (w * 0.58)
			else
				local gentle = (fbm(x, z, 360, 2, 888) - 0.5) * 8.0
				result = result * (1 - w * 0.78) + (v.plateauY + gentle) * (w * 0.78)
			end
		end
	end

	return result
end

-- Retorna: elevação do solo sólido (Y), nível da água (ou nil), bioma, distância do rio
function TerrainMath.SamplePoint(x: number, z: number): (number, number?, string, number)
	local warpX = x + (fbm(x, z, 4200, 3, 107) - 0.5) * 3400
	local warpZ = z + (fbm(x, z, 4200, 3, 113) - 0.5) * 3400

	local nBase = fbm(x, z, 3200, 5, 101)
	local nRidge = ridgedFbm(x, z, 2400, 4, 303)
	local nDetail = fbm(x, z, 520, 3, 505)

	-- Cordilheira Norte (atravessa NW e NE continuamente sobre X = 0)
	local northBand = math.exp(-((warpZ + 7800) / 2450) ^ 2)
	local mtnNorth = northBand * (460 + 520 * nBase + 380 * nRidge)

	local mtnNW = math.exp(-((warpX + 8400) / 1950) ^ 2 - ((warpZ + 5800) / 2600) ^ 2) * (320 + 220 * nRidge)
	local mtnNE = math.exp(-((warpX - 8400) / 1950) ^ 2 - ((warpZ + 4800) / 2800) ^ 2) * (300 + 210 * nRidge)

	-- Colinas rochosas das Terras Antigas (SW)
	local ancientHills = math.exp(-((warpX + 6800) / 3600) ^ 2 - ((warpZ - 6400) / 3400) ^ 2) * (150 + 190 * nBase + 75 * nRidge)

	-- Moldura periférica natural nas bordas extremas (deformada organicamente por ruído)
	local edgeDist = math.max(math.abs(x), math.abs(z)) + (nBase - 0.5) * 420
	local rimLift = 0.0
	if edgeDist > 9300 then
		rimLift = smoothstep((edgeDist - 9300) / 700) * (140 + 120 * nRidge)
	end

	local elev = 62 + 135 * nBase + 22 * (nDetail - 0.5) + mtnNorth + mtnNW + mtnNE + ancientHills + rimLift

	-- Aplica platôs orgânicos suaves para assentamentos antes de esculpir o leito do rio
	elev = applySettlementPlateaus(x, z, elev)

	-- Rede fluvial espiritual com meandro orgânico contínuo (sem linhas retas artificiais)
	local rx = x + (fbm(x, z, 1500, 2, 404) - 0.5) * 420
	local rz = z + (fbm(x, z, 1500, 2, 409) - 0.5) * 420
	local dRiver, riverWidth, waterY = sampleRiverNetwork(rx, rz)
	local valleyFactor = math.exp(-(dRiver / 1150) ^ 2)
	elev = elev * (1.0 - 0.45 * valleyFactor) + math.max(waterY + 14, elev * 0.55) * (0.45 * valleyFactor)

	local activeWaterY: number? = nil
	if dRiver < riverWidth * 1.85 then
		local tBank = smoothstep(dRiver / (riverWidth * 1.85))
		local bedY = waterY - 22 * (1.0 - tBank * tBank)
		elev = bedY * (1.0 - tBank) + elev * tBank
		if dRiver < riverWidth * 1.05 and elev < waterY then
			activeWaterY = waterY
		end
	end

	elev = math.clamp(elev, WorldConfig.Y_MIN + 8, WorldConfig.Y_MAX - 16)

	-- Classificação orgânica dos 5 biomas (sem bordas quadradas!)
	local biome = WorldConfig.Biomes.FLORESTA_DENSA
	local seeds = {
		{ WorldConfig.Biomes.FLORESTA_DENSA, -5600, -1400, 1.15 },
		{ WorldConfig.Biomes.FLORESTA_DENSA, -1800, -1600, 0.90 },
		{ WorldConfig.Biomes.CAMPOS_SAVANAS,  4800,  5400, 1.25 },
		{ WorldConfig.Biomes.CAMPOS_SAVANAS,  6600,  -400, 1.05 },
		{ WorldConfig.Biomes.TERRAS_ANTIGAS, -6400,  6200, 1.15 },
		{ WorldConfig.Biomes.TERRAS_ANTIGAS, -3600,  7600, 0.85 },
	}
	local bestScore = 1e18
	for _, s in ipairs(seeds) do
		local sc = math.sqrt((warpX - s[2]) ^ 2 + (warpZ - s[3]) ^ 2) / s[4]
		if sc < bestScore then
			bestScore = sc
			biome = s[1]
		end
	end

	if dRiver < 940 then
		biome = WorldConfig.Biomes.VALES_FLUVIAIS
	end
	if elev > 385 then
		biome = WorldConfig.Biomes.MONTANHAS
	end

	return elev, activeWaterY, biome, dRiver
end

-- Escolhe o Enum.Material coerente com bioma, altitude, declividade e estradas
function TerrainMath.GetSurfaceMaterial(x: number, z: number, elev: number, slopeDeg: number, biome: string, dRiver: number, waterY: number?): Enum.Material
	if waterY ~= nil and elev <= waterY + 2 then
		return Enum.Material.Mud
	end
	if dRiver < 240 and elev < (waterY or 50) + 12 then
		return Enum.Material.Ground
	end

	local roadDist = TerrainMath.GetRoadDistance(x, z)
	if roadDist < 22 and slopeDeg < 26 and waterY == nil then
		return Enum.Material.Cobblestone
	end

	if slopeDeg > 36 then
		return Enum.Material.Slate
	elseif slopeDeg > 24 then
		return Enum.Material.Rock
	end

	if biome == WorldConfig.Biomes.MONTANHAS then
		if elev > 920 then
			return Enum.Material.Snow
		elseif elev > 620 then
			return Enum.Material.Slate
		else
			return Enum.Material.Rock
		end
	elseif biome == WorldConfig.Biomes.FLORESTA_DENSA then
		return Enum.Material.LeafyGrass
	elseif biome == WorldConfig.Biomes.CAMPOS_SAVANAS then
		if fbm(x, z, 600, 2, 912) > 0.58 then
			return Enum.Material.Ground
		end
		return Enum.Material.Grass
	elseif biome == WorldConfig.Biomes.TERRAS_ANTIGAS then
		if fbm(x, z, 500, 2, 955) > 0.55 then
			return Enum.Material.Basalt
		end
		return Enum.Material.CrackedLava -- substituído abaixo para evitar brilho laranja: usar Slate/Limestone!
	else
		return Enum.Material.Grass
	end
end

-- Correção segura: Terras Antigas usa pedra ancestral fria (sem material emissivo de lava)
function TerrainMath.GetCleanSurfaceMaterial(x: number, z: number, elev: number, slopeDeg: number, biome: string, dRiver: number, waterY: number?): Enum.Material
	local mat = TerrainMath.GetSurfaceMaterial(x, z, elev, slopeDeg, biome, dRiver, waterY)
	if mat == Enum.Material.CrackedLava then
		return Enum.Material.Slate
	end
	return mat
end

return TerrainMath
