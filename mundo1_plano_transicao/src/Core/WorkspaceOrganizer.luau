--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Core/WorkspaceOrganizer.luau
	Organiza a hierarquia limpa do Workspace (Seção 30), aplica StreamingEnabled
	e regras de otimização de colisões/renderização (Seção 29).
]]

local WorkspaceOrganizer = {}

export type WorldFolders = {
	Root: Folder,
	TerrainMeta: Folder,
	Cities: Folder,
	Villages: Folder,
	Independent: Folder,
	Vegetation: Folder,
	WaterFX: Folder,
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

function WorkspaceOrganizer.EnsureHierarchy(): WorldFolders
	local root = ensureFolder(workspace, "GnosePrimordial_Mundo1")
	local terrainMeta = ensureFolder(root, "01_Terrain_Metadata")
	local cities = ensureFolder(root, "02_Cidades")
	local villages = ensureFolder(root, "03_Vilarejos")
	local independent = ensureFolder(root, "04_Estruturas_Independentes")
	local vegetation = ensureFolder(root, "05_Vegetacao")
	local waterFX = ensureFolder(root, "06_Agua_Cachoeiras_FX")

	-- Subpastas organizadas para estruturas independentes
	for _, sub in ipairs({ "Torres", "Ruinas", "Santuarios", "Pontes", "Fortalezas", "Propriedades", "Cavernas", "Monumentos" }) do
		ensureFolder(independent, sub)
	end

	-- Subpastas organizadas por bioma para vegetação
	for _, b in ipairs({ "FlorestaDensa", "CamposSavanas", "RegioesMontanhosas", "ValesFluviais", "TerrasAntigas" }) do
		ensureFolder(vegetation, b)
	end

	return {
		Root = root,
		TerrainMeta = terrainMeta,
		Cities = cities,
		Villages = villages,
		Independent = independent,
		Vegetation = vegetation,
		WaterFX = waterFX,
	}
end

function WorkspaceOrganizer.ConfigureStreamingAndOptimization()
	-- Configuração segura para mundo aberto de 20.000 x 20.000 studs (Seção 29)
	workspace.StreamingEnabled = true
	pcall(function()
		workspace.StreamingMinRadius = 256
		workspace.StreamingTargetRadius = 1536
		workspace.StreamOutBehavior = Enum.StreamOutBehavior.Opportunistic
		workspace.StreamingIntegrityMode = Enum.StreamingIntegrityMode.MinimumRadiusPause
	end)

	-- Desativa queda infinita muito rasa (nosso vale mais baixo chega a Y = -128)
	workspace.FallenPartsDestroyHeight = -400
end

-- Otimiza um modelo arquitetônico ou de vegetação para desempenho em escala 20k
function WorkspaceOrganizer.OptimizeModel(model: Model, isLandmark: boolean, isFoliage: boolean)
	pcall(function()
		if isLandmark then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		else
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		end
	end)

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CastShadow = not isFoliage or (desc.Size.Y > 10)
			if isFoliage then
				desc.CanTouch = false
				desc.CanQuery = false
				if desc.Name == "Canopy" or desc.Name == "Leaf" or desc.Name == "Bush" then
					desc.CanCollide = false
				end
			else
				-- Props puramente visuais não precisam de CanTouch
				if desc.Name == "WindowGlass" or desc.Name == "Trim" or desc.Name == "LanternGlow" then
					desc.CanTouch = false
					desc.CanQuery = false
					desc.CanCollide = false
				end
			end
		end
	end
end

return WorkspaceOrganizer
