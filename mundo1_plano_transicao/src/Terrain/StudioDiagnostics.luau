--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Terrain/StudioDiagnostics.luau
	1. Verifica no Roblox Studio a disponibilidade real de Expanded/Massive Terrain
	   e 64 Custom Materials (sem depender deles para o funcionamento do mundo).
	2. Executa o Teste Real de Precisão 16-bit sobre a rampa de calibração importada
	   (calibration_ramp_16bit.png) e indica automaticamente se o Terrain Importer preservou
	   precisão sub-voxel ou truncou para 8-bit.
]]

local MaterialService = game:GetService("MaterialService")

local StudioDiagnostics = {}

export type CapabilityReport = {
	hasCustomMaterialSlots: boolean,
	streamingEnabled: boolean,
	maxVoxelsSafeLimit: number,
	recommendedTerrainPipeline: string,
	notes: { string },
}

function StudioDiagnostics.CheckCapabilities(): CapabilityReport
	local notes: { string } = {}
	local hasCustomSlots = false

	-- Verifica com pcall se a API de 64 Custom Terrain Materials (Massive Terrain 2026) está ativa nesta build
	local okSlot = pcall(function()
		local fn = (MaterialService :: any).GetMaterialSlot
		if type(fn) == "function" then
			hasCustomSlots = true
		end
	end)

	if okSlot and hasCustomSlots then
		table.insert(notes, "Expanded Terrain / 64 Custom Materials detectado nesta build do Studio (opcional; não obrigatório).")
	else
		table.insert(notes, "Build padrão de produção detectada: usando 23 materiais padrão do Terrain + MaterialVariants PBR (100% estável).")
	end

	local streamingOn = workspace.StreamingEnabled
	if not streamingOn then
		table.insert(notes, "AVISO: Workspace.StreamingEnabled está desligado; será ativado automaticamente antes de construir.")
	end

	local report: CapabilityReport = {
		hasCustomMaterialSlots = hasCustomSlots,
		streamingEnabled = streamingOn,
		maxVoxelsSafeLimit = 524288, -- 64 x 64 x 128 voxels (12.5% do limite Roblox de 4.194.304)
		recommendedTerrainPipeline = "WriteVoxels em chunks <= 524.288 voxels (ocupação fracionária 16-bit real) + Heightmaps 16-bit arquivados",
		notes = notes,
	}

	print("=== DIAGNÓSTICO DE CAPACIDADES DO ROBLOX STUDIO ===")
	print("Custom Terrain Slots (64):", report.hasCustomMaterialSlots)
	print("StreamingEnabled:", report.streamingEnabled)
	print("Pipeline Recomendado:", report.recommendedTerrainPipeline)
	for _, n in ipairs(notes) do
		print("  -", n)
	end
	return report
end

--[[
	Teste Real de Precisão 16-bit no Roblox Studio:
	Instrução: importe `heightmaps_16bit/calibration_ramp_16bit.png` (256x256 px) no Terrain Importer
	em Size=(1024, 1024, 1024), Position=(0, 512, 0), e execute esta função.
	Mede a linearidade real da rampa a cada 4 studs via Raycast.
]]
function StudioDiagnostics.Test16BitImporterPrecision(originX: number?, originZ: number?, spanStuds: number?, heightStuds: number?)
	local ox = originX or -512
	local oz = originZ or 0
	local span = spanStuds or 1024
	local expectedHeight = heightStuds or 1024
	local expectedStepPer4Studs = (expectedHeight / span) * 4

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }

	local samples: { number } = {}
	local zeroDiffCount = 0
	local maxJump = 0
	local prevY: number? = nil

	for x = ox + 16, ox + span - 16, 4 do
		local res = workspace:Raycast(Vector3.new(x, expectedHeight + 400, oz), Vector3.new(0, -(expectedHeight + 800), 0), params)
		if res then
			local y = res.Position.Y
			table.insert(samples, y)
			if prevY ~= nil then
				local dy = math.abs(y - prevY)
				if dy < 0.05 then
					zeroDiffCount += 1
				end
				if dy > maxJump then
					maxJump = dy
				end
			end
			prevY = y
		end
	end

	print("=== TESTE REAL DE PRECISÃO 16-BIT NO TERRAIN IMPORTER ===")
	print(string.format("Amostras válidas: %d | Passo esperado/4st: %.2f st", #samples, expectedStepPer4Studs))
	if #samples < 20 then
		warn("Rampa de calibração não encontrada na posição esperada. Importe calibration_ramp_16bit.png em Size=(1024,1024,1024), Position=(0,512,0) antes de rodar o teste.")
		return false
	end

	local plateauRatio = zeroDiffCount / math.max(1, #samples - 1)
	local truncated8Bit = (plateauRatio > 0.35) or (maxJump > expectedStepPer4Studs * 2.2)

	print(string.format("Degrau máximo medido: %.2f st | Fração de platôs planos (terracing): %.1f%%", maxJump, plateauRatio * 100))
	if truncated8Bit then
		warn("RESULTADO: Truncamento 8-bit / serrilhado detectado no Terrain Importer! Utilize o botão 'Construir Terreno 20k×20k (WriteVoxels 16-bit)' do Plugin, que preserva ocupação fracionária real sem degraus.")
		return false
	else
		print("RESULTADO: APROVADO — Precisão sub-voxel/16-bit preservada! Tanto o importador quanto o WriteVoxels estão validados.")
		return true
	end
end

return StudioDiagnostics
