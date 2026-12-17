--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	WorldDetails/WorldAuditor.luau
	Auditoria completa pós-construção no Roblox Studio (Etapas 7 e 8):
	1. Executa auditoria de costuras dos 4 tiles (SeamAuditor).
	2. Inspeciona TODOS os modelos arquitetônicos em Cidades, Vilarejos e Estruturas Independentes
	   verificando contato real da fundação com o terreno (detecta flutuação ou soterramento!).
	3. Executa SecurityScanner (Seção 26) sobre toda a árvore do Mundo 1.
	4. Valida StreamingEnabled, contagem de objetos/partes e cobertura nos 4 quadrantes.
]]

local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)
local SecurityScanner = require(script.Parent.Parent.Core.SecurityScanner)
local TopoValidator = require(script.Parent.Parent.Core.TopoValidator)
local SeamAuditor = require(script.Parent.Parent.Terrain.SeamAuditor)

local WorldAuditor = {}

export type AuditSummary = {
	seamsPassed: boolean,
	securityPassed: boolean,
	streamingEnabled: boolean,
	totalParts: number,
	totalModelsChecked: number,
	floatingIssues: number,
	buriedIssues: number,
	quadrantCounts: { NW: number, NE: number, SW: number, SE: number },
	issueLog: { string },
}

local function raycastGroundY(x: number, z: number): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local res = workspace:Raycast(Vector3.new(x, 1800, z), Vector3.new(0, -2200, 0), params)
	return if res then res.Position.Y else nil
end

function WorldAuditor.RunFullAudit(): AuditSummary
	print("==============================================================")
	print("  GNOSE PRIMORDIAL — AUDITORIA COMPLETA DO MUNDO 1 (ETAPA 7)  ")
	print("==============================================================")

	local folders = WorkspaceOrganizer.EnsureHierarchy()

	-- 1. Costuras dos 4 tiles (X = 0 e Z = 0)
	local seamReport = SeamAuditor.AuditAllSeams(16) -- Passo 16 st para auditoria rápida geral (use 8 para malha fina)

	-- 2. Segurança (Seção 26): zero scripts dentro do conteúdo ambiental do Mundo 1
	local secReport = SecurityScanner.ScanInstance(folders.Root, true)
	print(SecurityScanner.FormatReport(secReport))

	-- 3. Inspeção topográfica real de todos os modelos construídos (Cidades + Vilarejos + 52 Estruturas)
	local totalParts = 0
	for _, d in ipairs(folders.Root:GetDescendants()) do
		if d:IsA("BasePart") then
			totalParts += 1
		end
	end

	local modelsChecked = 0
	local floatingIssues = 0
	local buriedIssues = 0
	local quadrants = { NW = 0, NE = 0, SW = 0, SE = 0 }
	local issueLog: { string } = {}

	local auditRoots = { folders.Cities, folders.Villages, folders.Independent }
	for _, root in ipairs(auditRoots) do
		for _, desc in ipairs(root:GetDescendants()) do
			if desc:IsA("Model") and desc.Name ~= "StreetLantern" and desc:FindFirstChild("FoundationPlinth") then
				modelsChecked += 1
				local cf, size = desc:GetBoundingBox()
				local cx, cz = cf.Position.X, cf.Position.Z

				if cx < 0 and cz < 0 then
					quadrants.NW += 1
				elseif cx >= 0 and cz < 0 then
					quadrants.NE += 1
				elseif cx < 0 and cz >= 0 then
					quadrants.SW += 1
				else
					quadrants.SE += 1
				end

				local plinth = desc:FindFirstChild("FoundationPlinth") :: BasePart
				local plinthBottom = plinth.Position.Y - plinth.Size.Y * 0.5
				local plinthTop = plinth.Position.Y + plinth.Size.Y * 0.5

				-- Amostra os 4 cantos reais do plinto no terreno
				local halfW = plinth.Size.X * 0.45
				local halfD = plinth.Size.Z * 0.45
				local cornerFloating = false
				local cornerBuried = false

				for _, sx in ipairs({ -1, 1 }) do
					for _, sz in ipairs({ -1, 1 }) do
						local worldPt = (plinth.CFrame * CFrame.new(sx * halfW, 0, sz * halfD)).Position
						local groundY = raycastGroundY(worldPt.X, worldPt.Z)
						if groundY then
							-- Flutuando se a base do plinto estiver ACIMA do terreno
							if plinthBottom > groundY + 1.0 then
								cornerFloating = true
							end
							-- Enterrado se o terreno invadir acima do topo da fundação em mais de 4 studs
							if groundY > plinthTop + 4.5 then
								cornerBuried = true
							end
						end
					end
				end

				if cornerFloating then
					floatingIssues += 1
					if #issueLog < 30 then
						table.insert(issueLog, string.format("[FLUTUANDO] %s @ (%.0f, %.0f)", desc:GetFullName(), cx, cz))
					end
				end
				if cornerBuried then
					buriedIssues += 1
					if #issueLog < 30 then
						table.insert(issueLog, string.format("[ENTERRADO] %s @ (%.0f, %.0f)", desc:GetFullName(), cx, cz))
					end
				end

				if modelsChecked % 60 == 0 then
					task.wait()
				end
			end
		end
	end

	print("=== RELATÓRIO DE ENCAIXE TOPOGRÁFICO E DISTRIBUIÇÃO ===")
	print(string.format("StreamingEnabled: %s | Total BaseParts no Mundo 1: %d", tostring(workspace.StreamingEnabled), totalParts))
	print(string.format("Edifícios auditados com fundação: %d | Flutuando: %d | Enterrados: %d", modelsChecked, floatingIssues, buriedIssues))
	print(string.format("Distribuição por Tile -> NW: %d | NE: %d | SW: %d | SE: %d",
		quadrants.NW, quadrants.NE, quadrants.SW, quadrants.SE))
	print(string.format("TopoValidator sessão -> Checados: %d | Plano: %d | Moderado: %d | Íngreme: %d | Rejeitados: %d",
		TopoValidator.Stats.totalChecked, TopoValidator.Stats.approvedFlat,
		TopoValidator.Stats.approvedModerate, TopoValidator.Stats.approvedSteep, TopoValidator.Stats.rejected))

	for _, msg in ipairs(issueLog) do
		warn("  " .. msg)
	end

	return {
		seamsPassed = seamReport.passed,
		securityPassed = secReport.approved,
		streamingEnabled = workspace.StreamingEnabled,
		totalParts = totalParts,
		totalModelsChecked = modelsChecked,
		floatingIssues = floatingIssues,
		buriedIssues = buriedIssues,
		quadrantCounts = quadrants,
		issueLog = issueLog,
	}
end

return WorldAuditor
