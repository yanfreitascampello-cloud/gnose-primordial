--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Terrain/TerrainBuilder.luau
	Constrói o Smooth Terrain contínuo de 20.000 x 20.000 studs dividido nos 4 tiles
	(Tile_NW, Tile_NE, Tile_SW, Tile_SE de 10.000 x 10.000 studs cada).
	- Respeita rigorosamente o limite de 4.194.304 voxels por operação:
	  cada chamada WriteVoxels processa no máximo 64 x 64 x 128 = 524.288 voxels (12.5% do teto!).
	- Calcula ocupação fracionária precisa (equivalente a 16-bit contínuo) no voxel de superfície.
	- Aplica a água espiritual ciano/turquesa, esculpe cavernas naturais e cria efeitos de cachoeiras.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local TerrainBuilder = {}

local VOXEL = WorldConfig.VOXEL_SIZE -- 4 studs
local CHUNK_XZ = WorldConfig.CHUNK_VOXELS_XZ -- 64 voxels = 256 studs
local CHUNK_Y = WorldConfig.CHUNK_VOXELS_Y   -- 128 voxels = 512 studs

-- Garante que nunca ultrapassamos o limite de 4.194.304 voxels por operação
local function assertVoxelBudget(sx: number, sy: number, sz: number)
	local total = sx * sy * sz
	assert(total <= WorldConfig.ROBLOX_MAX_VOXELS_PER_OP,
		string.format("ERRO CRÍTICO: Chunk de %d voxels excede o limite Roblox de %d!", total, WorldConfig.ROBLOX_MAX_VOXELS_PER_OP))
end

-- Configura a identidade visual da água espiritual ciano/turquesa (Seção 9)
function TerrainBuilder.ConfigureSpiritualWater()
	local terrain = workspace.Terrain
	terrain.WaterColor = WorldConfig.Palette.SpiritWater -- Ciano/turquesa sobrenatural (RGB 36, 178, 186)
	terrain.WaterTransparency = 0.28
	terrain.WaterReflectance = 0.72
	terrain.WaterWaveSize = 0.14
	terrain.WaterWaveSpeed = 9
end

-- Escreve um único chunk horizontal [vx0..vx1, vz0..vz1] em fatias verticais <= 524.288 voxels
local function writeHorizontalChunk(vx0: number, vx1: number, vz0: number, vz1: number)
	local terrain = workspace.Terrain
	local sx = vx1 - vx0 + 1
	local sz = vz1 - vz0 + 1

	-- Pré-amostra a superfície 2D do chunk (sx x sz) uma única vez
	local elevGrid: { { number } } = {}
	local waterGrid: { { number? } } = {}
	local matGrid: { { Enum.Material } } = {}

	local chunkMinY = WorldConfig.Y_MAX
	local chunkMaxY = WorldConfig.Y_MIN

	for ix = 1, sx do
		elevGrid[ix] = {}
		waterGrid[ix] = {}
		matGrid[ix] = {}
		local wx = (vx0 + ix - 1) * VOXEL + VOXEL * 0.5
		for iz = 1, sz do
			local wz = (vz0 + iz - 1) * VOXEL + VOXEL * 0.5
			local h, waterY, biome, dRiver = TerrainMath.SamplePoint(wx, wz)
			local hx = TerrainMath.SamplePoint(wx + VOXEL, wz)
			local hz = TerrainMath.SamplePoint(wx, wz + VOXEL)
			local slope = math.deg(math.atan(math.sqrt((hx - h) ^ 2 + (hz - h) ^ 2) / VOXEL))

			elevGrid[ix][iz] = h
			waterGrid[ix][iz] = waterY
			matGrid[ix][iz] = TerrainMath.GetCleanSurfaceMaterial(wx, wz, h, slope, biome, dRiver, waterY)

			local topH = if waterY ~= nil and waterY > h then waterY else h
			if h - 24 < chunkMinY then chunkMinY = h - 24 end
			if topH + 12 > chunkMaxY then chunkMaxY = topH + 12 end
		end
	end

	-- Limita banda vertical ao necessário (com fundo sólido de 24 studs abaixo da menor cota do chunk)
	local vyStart = math.max(math.floor(WorldConfig.Y_MIN / VOXEL), math.floor(chunkMinY / VOXEL))
	local vyEnd = math.min(math.floor(WorldConfig.Y_MAX / VOXEL) - 1, math.ceil(chunkMaxY / VOXEL))

	-- Subdivide verticalmente em bandas de no máximo CHUNK_Y (128 voxels) -> <= 524.288 voxels/chamada
	for vy0 = vyStart, vyEnd, CHUNK_Y do
		local vy1 = math.min(vy0 + CHUNK_Y - 1, vyEnd)
		local sy = vy1 - vy0 + 1
		assertVoxelBudget(sx, sy, sz)

		local materials = table.create(sx)
		local occupancies = table.create(sx)

		for ix = 1, sx do
			local matX = table.create(sy)
			local occX = table.create(sy)
			materials[ix] = matX
			occupancies[ix] = occX

			for iy = 1, sy do
				local matY = table.create(sz)
				local occY = table.create(sz)
				matX[iy] = matY
				occX[iy] = occY

				local voxelBottomY = (vy0 + iy - 1) * VOXEL
				local voxelTopY = voxelBottomY + VOXEL

				for iz = 1, sz do
					local h = elevGrid[ix][iz]
					local waterY = waterGrid[ix][iz]
					local surfMat = matGrid[ix][iz]

					if h >= voxelTopY then
						-- Solo sólido abaixo da superfície (subsolo rochoso > 12 studs abaixo)
						occY[iz] = 1
						matY[iz] = if (h - voxelTopY) > 12 then Enum.Material.Rock else surfMat
					elseif h > voxelBottomY then
						-- Voxel de transição de superfície: ocupação fracionária precisa (suavidade real de 16 bits!)
						local frac = math.clamp((h - voxelBottomY) / VOXEL, 0.02, 1.0)
						occY[iz] = frac
						matY[iz] = surfMat
					elseif waterY ~= nil and waterY > voxelBottomY then
						-- Volume de água espiritual ciano acima do leito
						local wFrac = math.clamp((waterY - voxelBottomY) / VOXEL, 0.05, 1.0)
						occY[iz] = wFrac
						matY[iz] = Enum.Material.Water
					else
						occY[iz] = 0
						matY[iz] = Enum.Material.Air
					end
				end
			end
		end

		local region = Region3.new(
			Vector3.new(vx0 * VOXEL, vy0 * VOXEL, vz0 * VOXEL),
			Vector3.new((vx1 + 1) * VOXEL, (vy1 + 1) * VOXEL, (vz1 + 1) * VOXEL)
		)
		terrain:WriteVoxels(region, VOXEL, materials, occupancies)
	end
end

-- Constrói 1 dos 4 tiles (10.000 x 10.000 studs = 2.500 x 2.500 voxels) com yield cooperativo
function TerrainBuilder.BuildTile(tileIndex: number, progressCallback: ((string, number) -> ())?)
	local tile = WorldConfig.Tiles[tileIndex]
	assert(tile ~= nil, "Índice de tile inválido (use 1..4): " .. tostring(tileIndex))

	TerrainBuilder.ConfigureSpiritualWater()

	local vxMin = math.floor(tile.minX / VOXEL)
	local vxMax = math.floor(tile.maxX / VOXEL) - 1 -- Exclusivo no limite superior -> sem sobreposição duplicada com tile vizinho!
	local vzMin = math.floor(tile.minZ / VOXEL)
	local vzMax = math.floor(tile.maxZ / VOXEL) - 1

	local totalChunksX = math.ceil((vxMax - vxMin + 1) / CHUNK_XZ)
	local totalChunksZ = math.ceil((vzMax - vzMin + 1) / CHUNK_XZ)
	local totalChunks = totalChunksX * totalChunksZ
	local done = 0

	print(string.format("[TerrainBuilder] Iniciando %s (%d..%d, %d..%d) — %d chunks (<= %d voxels/op)",
		tile.id, tile.minX, tile.maxX, tile.minZ, tile.maxZ, totalChunks, WorldConfig.MAX_VOXELS_PER_CALL))

	for vx0 = vxMin, vxMax, CHUNK_XZ do
		local vx1 = math.min(vx0 + CHUNK_XZ - 1, vxMax)
		for vz0 = vzMin, vzMax, CHUNK_XZ do
			local vz1 = math.min(vz0 + CHUNK_XZ - 1, vzMax)
			writeHorizontalChunk(vx0, vx1, vz0, vz1)
			done += 1
			if done % 8 == 0 then
				task.wait() -- Mantém Studio responsivo
				if progressCallback then
					progressCallback(tile.id, done / totalChunks)
				end
			end
		end
	end

	-- Registra marcador de metadados do tile (sem interferir em colisão)
	local folders = WorkspaceOrganizer.EnsureHierarchy()
	local meta = folders.TerrainMeta:FindFirstChild(tile.id .. "_Meta") or Instance.new("Configuration")
	meta.Name = tile.id .. "_Meta"
	meta:SetAttribute("MinX", tile.minX)
	meta:SetAttribute("MaxX", tile.maxX)
	meta:SetAttribute("MinZ", tile.minZ)
	meta:SetAttribute("MaxZ", tile.maxZ)
	meta:SetAttribute("VoxelSize", VOXEL)
	meta:SetAttribute("ChunkMaxVoxels", WorldConfig.MAX_VOXELS_PER_CALL)
	meta:SetAttribute("Status", "Built")
	meta.Parent = folders.TerrainMeta

	print(string.format("[TerrainBuilder] %s concluído (%d chunks).", tile.id, totalChunks))
end

-- Esculpe cavernas naturais reais nas montanhas e Terras Antigas + cria quedas d'água visuais
function TerrainBuilder.BuildCavesAndWaterfalls()
	local terrain = workspace.Terrain
	local folders = WorkspaceOrganizer.EnsureHierarchy()

	-- 1. Cavernas naturais esculpidas nos 3 portais de caverna das 52 estruturas
	local caveSites = {
		{ x = -8200, z = -4800, dir = Vector3.new(0.7, -0.15, -0.7), len = 180, radius = 22 },
		{ x = 8600,  z = -4800, dir = Vector3.new(-0.7, -0.15, -0.7), len = 170, radius = 20 },
		{ x = -8600, z = 5800,  dir = Vector3.new(0.6, -0.12, 0.8), len = 160, radius = 18 },
	}
	for _, c in ipairs(caveSites) do
		local baseY = TerrainMath.SamplePoint(c.x, c.z)
		for step = 0, 12 do
			local p = Vector3.new(c.x, baseY + 6, c.z) + c.dir.Unit * (step * (c.len / 12))
			terrain:FillBall(p, c.radius + math.sin(step * 0.7) * 4, Enum.Material.Air)
		end
	end

	-- 2. Cachoeiras espirituais ciano/turquesa com queda d'água e névoa na base
	local wfFolder = folders.WaterFX:FindFirstChild("Cachoeiras") or Instance.new("Folder")
	wfFolder.Name = "Cachoeiras"
	wfFolder.Parent = folders.WaterFX
	wfFolder:ClearAllChildren()

	for _, wf in ipairs(WorldConfig.Waterfalls) do
		local model = Instance.new("Model")
		model.Name = wf.name

		local fallH = math.max(30, wf.topY - wf.bottomY)
		local yaw = math.atan2(wf.facing.X, wf.facing.Z)
		local cf = CFrame.new(wf.x, wf.bottomY + fallH * 0.5, wf.z) * CFrame.Angles(0, yaw, 0)

		-- Cortina principal de água espiritual
		local sheet = Instance.new("Part")
		sheet.Name = "WaterfallSheet"
		sheet.Anchored = true
		sheet.CanCollide = false
		sheet.CanTouch = false
		sheet.CanQuery = false
		sheet.Material = Enum.Material.Glass
		sheet.Color = WorldConfig.Palette.SpiritWater
		sheet.Transparency = 0.25
		sheet.Size = Vector3.new(wf.width, fallH, 10)
		sheet.CFrame = cf
		sheet.Parent = model

		-- Névoa de espuma na base da cachoeira (discreta, sem exagero neon)
		local mistAnchor = Instance.new("Part")
		mistAnchor.Name = "MistEmitter"
		mistAnchor.Anchored = true
		mistAnchor.CanCollide = false
		mistAnchor.CanTouch = false
		mistAnchor.CanQuery = false
		mistAnchor.Transparency = 1
		mistAnchor.Size = Vector3.new(wf.width * 1.15, 6, 26)
		mistAnchor.CFrame = CFrame.new(wf.x, wf.bottomY + 4, wf.z) * CFrame.Angles(0, yaw, 0)
		mistAnchor.Parent = model

		local pe = Instance.new("ParticleEmitter")
		pe.Name = "WaterfallMist"
		pe.Color = ColorSequence.new(WorldConfig.Palette.WaterFoam)
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.6, 0.72),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 12),
			NumberSequenceKeypoint.new(1, 28),
		})
		pe.Lifetime = NumberRange.new(2.2, 3.8)
		pe.Rate = 18
		pe.Speed = NumberRange.new(6, 14)
		pe.SpreadAngle = Vector2.new(35, 35)
		pe.Parent = mistAnchor

		-- Piscina de água na base da queda
		terrain:FillBall(Vector3.new(wf.x, wf.bottomY - 6, wf.z), wf.width * 0.65, Enum.Material.Water)
		model.Parent = wfFolder
	end
end

-- Constrói todos os 4 tiles em sequência (20.000 x 20.000 studs contínuos) + cavernas e cachoeiras
function TerrainBuilder.BuildAllTiles(clearFirst: boolean?, progressCallback: ((string, number) -> ())?)
	if clearFirst then
		workspace.Terrain:Clear()
	end
	for i = 1, #WorldConfig.Tiles do
		TerrainBuilder.BuildTile(i, progressCallback)
	end
	TerrainBuilder.BuildCavesAndWaterfalls()
	print("[TerrainBuilder] MUNDO 1 — 20.000 x 20.000 studs (4 tiles contínuos) FINALIZADO.")
end

return TerrainBuilder
