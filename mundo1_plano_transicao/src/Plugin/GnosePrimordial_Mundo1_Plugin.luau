--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Plugin/GnosePrimordial_Mundo1_Plugin.luau

	Plugin oficial para o Roblox Studio (instale em Plugins locais e abra a NOVA Experience vazia).
	Permite executar o Mundo 1 COMPLETO (20.000 x 20.000 studs) em 1 clique ou etapa por etapa:
	  [0] Diagnóstico & Teste 16-bit
	  [1] Construir Terreno 20k×20k (4 Tiles)
	  [2] Auditar Costuras (X=0, Z=0)
	  [3] Construir 4 Cidades + 3 Vilarejos
	  [4] Construir Vegetação + 52 Estruturas
	  [5] Iluminação, Água & Otimização
	  [6] Auditoria Final Completa
	  [ALL] CONSTRUIR MUNDO 1 COMPLETO
]]

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local RootModules = script.Parent:FindFirstChild("Modules") or script.Parent.Parent
local Core = RootModules:WaitForChild("Core")
local TerrainMod = RootModules:WaitForChild("Terrain")
local CitiesMod = RootModules:WaitForChild("Cities")
local VillagesMod = RootModules:WaitForChild("Villages")
local DetailsMod = RootModules:WaitForChild("WorldDetails")

local WorkspaceOrganizer = require(Core:WaitForChild("WorkspaceOrganizer"))
local TopoValidator = require(Core:WaitForChild("TopoValidator"))
local StudioDiagnostics = require(TerrainMod:WaitForChild("StudioDiagnostics"))
local TerrainBuilder = require(TerrainMod:WaitForChild("TerrainBuilder"))
local SeamAuditor = require(TerrainMod:WaitForChild("SeamAuditor"))

local City1_Despertar = require(CitiesMod:WaitForChild("City1_Despertar"))
local City2_Montanhas = require(CitiesMod:WaitForChild("City2_Montanhas"))
local City3_Rios = require(CitiesMod:WaitForChild("City3_Rios"))
local City4_TerrasAntigas = require(CitiesMod:WaitForChild("City4_TerrasAntigas"))

local Village1_Floresta = require(VillagesMod:WaitForChild("Village1_Floresta"))
local Village2_Campos = require(VillagesMod:WaitForChild("Village2_Campos"))
local Village3_Encostas = require(VillagesMod:WaitForChild("Village3_Encostas"))

local VegetationBuilder = require(DetailsMod:WaitForChild("VegetationBuilder"))
local IndependentStructures = require(DetailsMod:WaitForChild("IndependentStructures"))
local AtmosphereLighting = require(DetailsMod:WaitForChild("AtmosphereLighting"))
local WorldAuditor = require(DetailsMod:WaitForChild("WorldAuditor"))

local isBusy = false

local function runSafely(label: string, fn: () -> ())
	if isBusy then
		warn("[GnosePrimordial] Já existe uma etapa em execução. Aguarde a conclusão.")
		return
	end
	isBusy = true
	print(string.format(">>> [GnosePrimordial] Iniciando: %s <<<", label))
	local t0 = os.clock()
	local ok, err = pcall(function()
		WorkspaceOrganizer.ConfigureStreamingAndOptimization()
		WorkspaceOrganizer.EnsureHierarchy()
		fn()
		pcall(function()
			ChangeHistoryService:SetWaypoint("GnosePrimordial_" .. label)
		end)
	end)
	local dt = os.clock() - t0
	if ok then
		print(string.format(">>> [GnosePrimordial] CONCLUÍDO: %s (%.1fs) <<<", label, dt))
	else
		warn(string.format(">>> [GnosePrimordial] ERRO em %s (%.1fs): %s <<<", label, dt, tostring(err)))
	end
	isBusy = false
end

local function buildSettlements()
	TopoValidator.ResetSession()
	City1_Despertar.Build()
	task.wait(0.1)
	City2_Montanhas.Build()
	task.wait(0.1)
	City3_Rios.Build()
	task.wait(0.1)
	City4_TerrasAntigas.Build()
	task.wait(0.1)
	Village1_Floresta.Build()
	task.wait(0.1)
	Village2_Campos.Build()
	task.wait(0.1)
	Village3_Encostas.Build()
end

local function buildNatureAndPOIs()
	IndependentStructures.Build()
	task.wait(0.1)
	VegetationBuilder.Build(1.0)
end

local function buildEverything()
	StudioDiagnostics.CheckCapabilities()
	AtmosphereLighting.ApplyPreset("LuzFriaAncestral")
	TerrainBuilder.BuildAllTiles(true, function(tileId, pct)
		if math.floor(pct * 100) % 25 == 0 then
			print(string.format("[Progresso Terreno] %s: %d%%", tileId, math.floor(pct * 100)))
		end
	end)
	SeamAuditor.AuditAllSeams(8)
	buildSettlements()
	buildNatureAndPOIs()
	AtmosphereLighting.ApplyPreset("LuzFriaAncestral")
	WorldAuditor.RunFullAudit()
end

-- Se estiver rodando como Plugin do Roblox Studio, cria Toolbar dedicada
if plugin then
	local toolbar = plugin:CreateToolbar("Gnose Primordial — Mundo 1")

	local btnAll = toolbar:CreateButton("BuildAll", "Constrói o Mundo 1 COMPLETO (20k×20k, 4 cidades, 3 vilarejos, 52 POIs, vegetação e iluminação)", "rbxassetid://4458901886", "CONSTRUIR TUDO")
	local btnDiag = toolbar:CreateButton("Diag16Bit", "Verifica Expanded Terrain e testa rampa 16-bit no Terrain Importer", "rbxassetid://4458901886", "0. Diag / 16-bit")
	local btnTerr = toolbar:CreateButton("BuildTerrain", "Constrói Smooth Terrain 20.000×20.000 em 4 tiles contínuos (chunks <=524k voxels)", "rbxassetid://4458901886", "1. Terreno 4 Tiles")
	local btnSeam = toolbar:CreateButton("AuditSeams", "Audita costuras X=0 e Z=0 (5.000 pares de raycast)", "rbxassetid://4458901886", "2. Auditar Costura")
	local btnCities = toolbar:CreateButton("BuildSettlements", "Constrói as 4 Cidades + Casa Inicial + 3 Vilarejos", "rbxassetid://4458901886", "3. Cidades/Vilarejos")
	local btnNature = toolbar:CreateButton("BuildNaturePOIs", "Constrói Vegetação Biomática + 52 Estruturas Independentes", "rbxassetid://4458901886", "4. Vegetação/52 POIs")
	local btnAtmo = toolbar:CreateButton("ApplyLighting", "Aplica Iluminação Fria Ancestral, Água Ciano e StreamingEnabled", "rbxassetid://4458901886", "5. Atmosfera/Luz")
	local btnAudit = toolbar:CreateButton("FullAudit", "Executa Auditoria Completa (Costura, Topografia, Segurança Seção 26)", "rbxassetid://4458901886", "6. Auditoria Final")

	btnAll.Click:Connect(function()
		runSafely("MUNDO_1_COMPLETO", buildEverything)
	end)
	btnDiag.Click:Connect(function()
		runSafely("DIAGNOSTICO_E_16BIT", function()
			StudioDiagnostics.CheckCapabilities()
			StudioDiagnostics.Test16BitImporterPrecision()
		end)
	end)
	btnTerr.Click:Connect(function()
		runSafely("TERRENO_20K_4TILES", function()
			TerrainBuilder.BuildAllTiles(true)
		end)
	end)
	btnSeam.Click:Connect(function()
		runSafely("AUDITORIA_COSTURAS", function()
			SeamAuditor.AuditAllSeams(8)
		end)
	end)
	btnCities.Click:Connect(function()
		runSafely("CIDADES_E_VILAREJOS", buildSettlements)
	end)
	btnNature.Click:Connect(function()
		runSafely("VEGETACAO_E_52_POIS", buildNatureAndPOIs)
	end)
	btnAtmo.Click:Connect(function()
		runSafely("ATMOSFERA_E_OTIMIZACAO", function()
			AtmosphereLighting.ApplyPreset("LuzFriaAncestral")
			WorkspaceOrganizer.ConfigureStreamingAndOptimization()
		end)
	end)
	btnAudit.Click:Connect(function()
		runSafely("AUDITORIA_FINAL", function()
			WorldAuditor.RunFullAudit()
		end)
	end)
end

-- Também exporta API para execução direta via Command Bar do Studio
return {
	BuildAll = buildEverything,
	BuildTerrain = function() TerrainBuilder.BuildAllTiles(true) end,
	AuditSeams = function() return SeamAuditor.AuditAllSeams(8) end,
	BuildSettlements = buildSettlements,
	BuildNatureAndPOIs = buildNatureAndPOIs,
	ApplyLighting = function(preset: string?) AtmosphereLighting.ApplyPreset(preset) end,
	RunFullAudit = function() return WorldAuditor.RunFullAudit() end,
	CheckCapabilities = function() return StudioDiagnostics.CheckCapabilities() end,
	Test16Bit = function() return StudioDiagnostics.Test16BitImporterPrecision() end,
}
