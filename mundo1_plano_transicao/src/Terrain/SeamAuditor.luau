--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Terrain/SeamAuditor.luau
	Teste REAL de alinhamento e continuidade dos 4 tiles montados juntos no Roblox Studio.
	Dispara 5.000 pares de raycasts paralelos ao longo das costuras X = 0 e Z = 0,
	verificando ausência de buracos, degraus artificiais, descontinuidades de água
	e a interseção quádrupla (0, 0).
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)

local SeamAuditor = {}

export type SeamReport = {
	passed: boolean,
	totalPairsChecked: number,
	holeCount: number,
	stepAnomalyCount: number,
	waterDiscontinuityCount: number,
	maxResidualErrorStuds: number,
	quadIntersectionOK: boolean,
	anomalies: { string },
}

function SeamAuditor.AuditAllSeams(sampleStepStuds: number?): SeamReport
	local step = sampleStepStuds or 8 -- 20.000 / 8 = 2.500 pares em X=0 + 2.500 pares em Z=0 = 5.000 pares
	local half = WorldConfig.HALF_SIZE
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = false

	local totalPairs = 0
	local holeCount = 0
	local stepAnomalies = 0
	local waterDiscontinuities = 0
	local maxResidual = 0
	local anomalies: { string } = {}

	local function checkPair(ax: number, az: number, bx: number, bz: number, seamLabel: string)
		totalPairs += 1
		local rA = workspace:Raycast(Vector3.new(ax, 1800, az), Vector3.new(0, -2200, 0), params)
		local rB = workspace:Raycast(Vector3.new(bx, 1800, bz), Vector3.new(0, -2200, 0), params)

		if not rA or not rB then
			holeCount += 1
			if #anomalies < 40 then
				table.insert(anomalies, string.format("[BURACO] %s @ (%.0f, %.0f) vs (%.0f, %.0f)", seamLabel, ax, az, bx, bz))
			end
			return
		end

		-- Compara diferença real medida com a diferença esperada pela declividade natural do relevo
		local expA, waterA = TerrainMath.SamplePoint(ax, az)
		local expB, waterB = TerrainMath.SamplePoint(bx, bz)
		local expectedDiff = math.abs((waterA or expA) - (waterB or expB))
		local measuredDiff = math.abs(rA.Position.Y - rB.Position.Y)
		local residual = math.max(0, measuredDiff - expectedDiff)

		if residual > maxResidual then
			maxResidual = residual
		end
		if residual > 2.2 then
			stepAnomalies += 1
			if #anomalies < 40 then
				table.insert(anomalies, string.format("[DEGRAU %.2fst] %s @ (%.0f, %.0f): medido=%.2f esperado=%.2f",
					residual, seamLabel, ax, az, measuredDiff, expectedDiff))
			end
		end

		if (rA.Material == Enum.Material.Water) ~= (rB.Material == Enum.Material.Water) then
			-- Só conta anomalia se ambos deveriam ser água
			if (waterA ~= nil) and (waterB ~= nil) then
				waterDiscontinuities += 1
				if #anomalies < 40 then
					table.insert(anomalies, string.format("[AGUA] %s @ (%.0f, %.0f): %s vs %s",
						seamLabel, ax, az, rA.Material.Name, rB.Material.Name))
				end
			end
		end
	end

	-- 1. Costura Vertical X = 0 (Tile_NW/SW vs Tile_NE/SE)
	for z = -half + 16, half - 16, step do
		checkPair(-4, z, 4, z, "Costura_X=0")
		if totalPairs % 400 == 0 then
			task.wait()
		end
	end

	-- 2. Costura Horizontal Z = 0 (Tile_NW/NE vs Tile_SW/SE)
	for x = -half + 16, half - 16, step do
		checkPair(x, -4, x, 4, "Costura_Z=0")
		if totalPairs % 400 == 0 then
			task.wait()
		end
	end

	-- 3. Teste específico da interseção quádrupla (0, 0) nos 4 quadrantes
	local qHits = {}
	for _, pt in ipairs({ { -4, -4 }, { 4, -4 }, { -4, 4 }, { 4, 4 } }) do
		local r = workspace:Raycast(Vector3.new(pt[1], 1800, pt[2]), Vector3.new(0, -2200, 0), params)
		if r then
			table.insert(qHits, r.Position.Y)
		end
	end
	local quadOK = (#qHits == 4)
	if quadOK then
		local qMin = math.min(qHits[1], qHits[2], qHits[3], qHits[4])
		local qMax = math.max(qHits[1], qHits[2], qHits[3], qHits[4])
		if (qMax - qMin) > 4.5 then
			quadOK = false
			table.insert(anomalies, string.format("[ORIGEM 0,0] Desnível anômalo na interseção quádrupla: %.2f st", qMax - qMin))
		end
	else
		table.insert(anomalies, "[ORIGEM 0,0] Buraco detectado na interseção quádrupla dos 4 tiles!")
	end

	local passed = (holeCount == 0) and (stepAnomalies == 0) and (waterDiscontinuities == 0) and quadOK

	print("=== AUDITORIA REAL DE COSTURAS DOS 4 TILES (X=0 e Z=0) ===")
	print(string.format("Pares verificados: %d | Buracos: %d | Degraus anômalos: %d | Águas descontínuas: %d",
		totalPairs, holeCount, stepAnomalies, waterDiscontinuities))
	print(string.format("Erro residual máximo: %.2f studs | Interseção (0,0): %s",
		maxResidual, if quadOK then "OK" else "FALHA"))
	print("Veredito:", if passed then "APROVADO — COSTURA ZERO CONFIRMADA" else "REPROVADO — VERIFICAR ANOMALIAS")
	for _, a in ipairs(anomalies) do
		warn("  " .. a)
	end

	return {
		passed = passed,
		totalPairsChecked = totalPairs,
		holeCount = holeCount,
		stepAnomalyCount = stepAnomalies,
		waterDiscontinuityCount = waterDiscontinuities,
		maxResidualErrorStuds = maxResidual,
		quadIntersectionOK = quadOK,
		anomalies = anomalies,
	}
end

return SeamAuditor
