--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	WorldDetails/VegetationBuilder.luau
	Sistema de Vegetação Biomática Rica e Otimizada (Seções 7, 8, 29).

	Características obrigatórias:
	- 11 espécies vegetais distintas + 6 formações naturais (rochas, arbustos, monólitos) = 17 templates únicos.
	  PROIBIDO repetir uma única árvore: cada bioma possui espécies, proporções e paletas próprias.
	- Distribuição determinística cobrindo os 20.000 x 20.000 studs com clareiras preservadas na Floresta Densa
	  e horizontes abertos em Campos e Savanas.
	- Nunca spawna em cidades, vilarejos, estruturas independentes, estradas (roadDist < 28),
	  sobre água (waterY ~= nil) ou em penhascos (slope > 35°, e < 34° / Y < 860 nas montanhas).
	- Todo tronco e raiz desce 3 a 5 studs abaixo da elevação real do solo (zero árvores flutuantes em encostas).
	- Otimização para StreamingEnabled: CanCollide = false em copas/arbustos/juncos, CanTouch/CanQuery = false,
	  CastShadow seletivo e agrupamento hierárquico por Bioma e Setor de Tile.
]]

local WorldConfig = require(script.Parent.Parent.Core.WorldConfig)
local TerrainMath = require(script.Parent.Parent.Core.TerrainMath)
local WorkspaceOrganizer = require(script.Parent.Parent.Core.WorkspaceOrganizer)

local VegetationBuilder = {}

local P = WorldConfig.Palette
local B = WorldConfig.Biomes

export type BuildStats = {
	totalPlaced: number,
	speciesCount: number,
	templateCount: number,
	byBiome: { [string]: number },
	bySpecies: { [string]: number },
}

-- ============================================================================
-- UTILITÁRIOS DETERMINÍSTICOS E VALIDAÇÃO ESPACIAL
-- ============================================================================

local function hash2(x: number, z: number, seed: number): number
	local n = math.sin(x * 127.1 + z * 311.7 + seed * 74.7) * 43758.5453123
	return n - math.floor(n)
end

local function clearingNoise(x: number, z: number): number
	-- Ruído suave de baixa frequência (~320 studs) para abrir clareiras naturais na Floresta Densa
	local sx = x / 320
	local sz = z / 320
	local ix = math.floor(sx)
	local iz = math.floor(sz)
	local fx = sx - ix
	local fz = sz - iz
	fx = fx * fx * (3 - 2 * fx)
	fz = fz * fz * (3 - 2 * fz)

	local v00 = hash2(ix, iz, 419)
	local v10 = hash2(ix + 1, iz, 419)
	local v01 = hash2(ix, iz + 1, 419)
	local v11 = hash2(ix + 1, iz + 1, 419)
	local nx0 = v00 + (v10 - v00) * fx
	local nx1 = v01 + (v11 - v01) * fx
	return nx0 + (nx1 - nx0) * fz
end

-- Calcula declividade local (graus) usando amostras analíticas do terreno
local function sampleSlopeDeg(x: number, z: number, centerElev: number): number
	local step = 6
	local hx, _ = TerrainMath.SamplePoint(x + step, z)
	local hz, _ = TerrainMath.SamplePoint(x, z + step)
	local dx = (hx - centerElev) / step
	local dz = (hz - centerElev) / step
	local grad = math.sqrt(dx * dx + dz * dz)
	return math.deg(math.atan(grad))
end

-- Zonas de exclusão pré-calculadas (cidades, vilarejos e 52 estruturas independentes)
type ExclusionZone = { x: number, z: number, r2: number }

local function buildExclusionZones(): { ExclusionZone }
	local zones: { ExclusionZone } = {}

	for _, city in pairs(WorldConfig.Cities) do
		local r = city.plateauRadius * 1.12
		table.insert(zones, { x = city.center.X, z = city.center.Z, r2 = r * r })
	end

	for _, village in pairs(WorldConfig.Villages) do
		local r = village.plateauRadius * 1.15
		table.insert(zones, { x = village.center.X, z = village.center.Z, r2 = r * r })
	end

	for _, st in ipairs(WorldConfig.IndependentStructures) do
		local r = 68
		if st.kind == "MountainFort" or st.kind == "MonumentalBridge" then
			r = 120
		elseif st.kind == "AncientRuins" or st.kind == "Sanctuary" then
			r = 86
		end
		table.insert(zones, { x = st.x, z = st.z, r2 = r * r })
	end

	return zones
end

local function isInsideExclusion(x: number, z: number, zones: { ExclusionZone }): boolean
	for _, zItem in ipairs(zones) do
		local dx = x - zItem.x
		local dz = z - zItem.z
		if (dx * dx + dz * dz) < zItem.r2 then
			return true
		end
	end
	return false
end

-- Verifica se há água imediatamente adjacente (evita troncos dentro da linha d'água em margens inclinadas)
local function isSafeFromWater(x: number, z: number, elev: number, waterY: number?, minMarginAboveWater: number): boolean
	if waterY ~= nil then
		return false
	end
	-- Amostra cruz rápida de 10 studs para garantir margem seca real
	local offsets = { { 10, 0 }, { -10, 0 }, { 0, 10 }, { 0, -10 } }
	for _, off in ipairs(offsets) do
		local _, wy = TerrainMath.SamplePoint(x + off[1], z + off[2])
		if wy ~= nil and elev <= wy + minMarginAboveWater then
			return false
		end
	end
	return true
end

-- ============================================================================
-- CONSTRUTORES DE TEMPLATES (11 ESPÉCIES VEGETAIS + 5 PROPS NATURAIS = 16)
-- Todo template tem pivot no chão (Y = 0) e troncos/raízes descendo até Y = -4.5 / -5.0
-- ============================================================================

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	shape: Enum.PartType?,
	canCollide: boolean,
	castShadow: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.CanCollide = canCollide
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = castShadow
	p.Parent = parent
	return p
end

local function makeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	canCollide: boolean,
	castShadow: boolean
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = mat
	w.CanCollide = canCollide
	w.CanTouch = false
	w.CanQuery = false
	w.CastShadow = castShadow
	w.Parent = parent
	return w
end

local function finalizeTemplate(model: Model, pivotPart: BasePart): Model
	model.PrimaryPart = pivotPart
	model.WorldPivot = CFrame.new(0, 0, 0)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	return model
end

-- ---------- BIOMA 1: FLORESTA DENSA ----------

-- Espécie 01: Árvore Ancestral Gigante (5 raízes aparentes agarradas ao solo + copa volumosa multi-camada)
local function createTemplate_ArvoreAncestralGigante(): Model
	local m = Instance.new("Model")
	m.Name = "Especie01_ArvoreAncestralGigante"

	-- Tronco principal desce 5 studs abaixo de Y=0 para nunca flutuar em encostas
	local trunkBase = makePart(
		m, "TrunkBase",
		Vector3.new(24, 9.2, 9.2),
		CFrame.new(0, 7.0, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		P.BarkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	makePart(
		m, "TrunkUpper",
		Vector3.new(26, 6.8, 6.8),
		CFrame.new(0.4, 29.0, -0.3) * CFrame.Angles(0.03, 0, math.pi * 0.5 - 0.04),
		P.BarkDark:Lerp(P.BarkPale, 0.12), Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)

	-- 5 Raízes aparentes em cunha/cilindro agarradas ao solo (estendendo-se abaixo de Y = -4.5)
	for i = 1, 5 do
		local ang = ((i - 1) / 5) * math.pi * 2 + (i % 2) * 0.18
		local cfRoot = CFrame.Angles(0, ang, 0) * CFrame.new(0, 1.4, 5.8) * CFrame.Angles(0.12, 0, 0)
		makeWedge(m, "Root_" .. i, Vector3.new(3.2, 12.2, 9.6), cfRoot, P.BarkDark, Enum.Material.Wood, true, true)
		-- Garra subterrânea extra descendo até Y = -5.0
		makePart(
			m, "RootAnchor_" .. i,
			Vector3.new(2.8, 7.0, 5.5),
			CFrame.Angles(0, ang, 0) * CFrame.new(0, -2.2, 7.6),
			P.BarkDark, Enum.Material.Wood, Enum.PartType.Block, false, false
		)
	end

	-- 4 Galhos estruturais grossos sustentando a copa
	local branchAngles = { 0.3, 1.85, 3.4, 4.95 }
	for idx, ang in ipairs(branchAngles) do
		local bCF = CFrame.new(0, 36 + (idx % 2) * 3, 0)
			* CFrame.Angles(0, ang, 0)
			* CFrame.new(0, 4.5, 6.5)
			* CFrame.Angles(-0.55, 0, 0)
		makePart(m, "Branch_" .. idx, Vector3.new(3.2, 15, 3.2), bCF, P.BarkDark, Enum.Material.Wood, Enum.PartType.Block, false, true)
	end

	-- Copa volumosa multi-camada (6 massas orgânicas em verde profundo)
	local canopySpecs = {
		{ pos = Vector3.new(0, 48, 0),    size = Vector3.new(34, 18, 34), tint = 0.00 },
		{ pos = Vector3.new(11, 44, 6),   size = Vector3.new(24, 15, 22), tint = 0.12 },
		{ pos = Vector3.new(-12, 45, 5),  size = Vector3.new(23, 14, 24), tint = -0.08 },
		{ pos = Vector3.new(5, 43, -12),  size = Vector3.new(25, 14, 22), tint = 0.08 },
		{ pos = Vector3.new(-7, 46, -10), size = Vector3.new(22, 15, 22), tint = 0.16 },
		{ pos = Vector3.new(1, 56, -1),   size = Vector3.new(24, 14, 24), tint = 0.20 },
	}
	for idx, c in ipairs(canopySpecs) do
		local col = if c.tint >= 0
			then P.FoliageDeep:Lerp(P.FoliageWillow, c.tint)
			else P.FoliageDeep:Lerp(Color3.fromRGB(18, 38, 30), -c.tint)
		makePart(m, "Canopy", c.size, CFrame.new(c.pos), col, Enum.Material.Grass, Enum.PartType.Ball, false, idx <= 2)
	end

	return finalizeTemplate(m, trunkBase)
end

-- Espécie 02: Carvalho Frio Alto
local function createTemplate_CarvalhoFrioAlto(): Model
	local m = Instance.new("Model")
	m.Name = "Especie02_CarvalhoFrioAlto"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(30, 4.6, 4.6),
		CFrame.new(0, 10.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		P.BarkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	-- 3 raízes sutis na base descendo até Y = -4.5
	for i = 1, 3 do
		local ang = ((i - 1) / 3) * math.pi * 2 + 0.4
		makeWedge(m, "Root_" .. i, Vector3.new(2.0, 7.5, 5.2),
			CFrame.Angles(0, ang, 0) * CFrame.new(0, -0.5, 3.0), P.BarkDark, Enum.Material.Wood, false, false)
	end

	-- Copa assimétrica em 4 volumes
	local colMain = P.FoliageDeep:Lerp(P.FoliagePine, 0.35)
	makePart(m, "Canopy", Vector3.new(22, 16, 22), CFrame.new(0, 30, 0), colMain, Enum.Material.Grass, Enum.PartType.Ball, false, true)
	makePart(m, "Canopy", Vector3.new(17, 13, 16), CFrame.new(8, 27, 4), colMain:Lerp(P.FoliageWillow, 0.14), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Canopy", Vector3.new(16, 13, 17), CFrame.new(-7, 28, -5), colMain:Lerp(Color3.fromRGB(22, 46, 38), 0.15), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Canopy", Vector3.new(15, 11, 15), CFrame.new(1, 36, -1), colMain:Lerp(P.FoliageWillow, 0.2), Enum.Material.Grass, Enum.PartType.Ball, false, false)

	return finalizeTemplate(m, trunk)
end

-- Espécie 03: Cipreste Escuro (silhueta vertical esguia e melancólica)
local function createTemplate_CipresteEscuro(): Model
	local m = Instance.new("Model")
	m.Name = "Especie03_CipresteEscuro"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(34, 3.2, 3.2),
		CFrame.new(0, 12.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		P.BarkDark:Lerp(P.BarkTwisted, 0.4), Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)

	local colDeep = P.FoliageDeep:Lerp(P.RoofTealOld, 0.35)
	local tiers = {
		{ y = 14, w = 9.5,  h = 11.0 },
		{ y = 23, w = 8.2,  h = 11.5 },
		{ y = 32, w = 6.4,  h = 11.0 },
		{ y = 40, w = 4.2,  h = 9.5  },
	}
	for idx, t in ipairs(tiers) do
		for side = 0, 3 do
			local ang = side * math.pi * 0.5 + idx * 0.35
			makeWedge(
				m, "Canopy",
				Vector3.new(t.w, t.h, t.w * 0.5),
				CFrame.new(0, t.y, 0) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, t.w * 0.25),
				colDeep:Lerp(P.FoliagePine, (idx - 1) * 0.12),
				Enum.Material.Grass,
				false,
				idx <= 2
			)
		end
	end

	return finalizeTemplate(m, trunk)
end

-- Prop 01: Arbusto Denso de Floresta
local function createTemplate_ArbustoDenso(): Model
	local m = Instance.new("Model")
	m.Name = "Prop01_ArbustoDenso"

	local root = makePart(m, "Bush", Vector3.new(8.5, 5.2, 8.5), CFrame.new(0, 1.4, 0), P.FoliageDeep, Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Bush", Vector3.new(6.2, 4.2, 6.2), CFrame.new(3.4, 1.0, 2.0), P.FoliageDeep:Lerp(P.FoliageWillow, 0.15), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Bush", Vector3.new(5.8, 4.0, 5.8), CFrame.new(-3.1, 0.9, -2.2), P.FoliagePine, Enum.Material.Grass, Enum.PartType.Ball, false, false)
	return finalizeTemplate(m, root)
end

-- Prop 02: Rocha Musgosa
local function createTemplate_RochaMusgosa(): Model
	local m = Instance.new("Model")
	m.Name = "Prop02_RochaMusgosa"

	local base = makePart(m, "RockMain", Vector3.new(10.5, 7.6, 8.8), CFrame.new(0, 0.8, 0) * CFrame.Angles(0.08, 0.3, -0.06), P.StoneDark, Enum.Material.Rock, Enum.PartType.Block, true, true)
	makeWedge(m, "RockShoulder", Vector3.new(7.5, 6.2, 6.4), CFrame.new(4.2, 0.2, 2.2) * CFrame.Angles(0, 0.9, 0), P.StoneMid, Enum.Material.Slate, true, false)
	-- Capa de musgo no topo
	makePart(m, "Leaf", Vector3.new(9.2, 1.6, 7.6), CFrame.new(0, 4.4, 0) * CFrame.Angles(0.08, 0.3, -0.06), P.StoneMossy, Enum.Material.LeafyGrass, Enum.PartType.Block, false, false)
	return finalizeTemplate(m, base)
end

-- ---------- BIOMA 2: CAMPOS E SAVANAS ----------

-- Espécie 04: Acácia Ancestral (copa larga e achatada, preservando horizontes abertos)
local function createTemplate_AcaciaAncestral(): Model
	local m = Instance.new("Model")
	m.Name = "Especie04_AcaciaAncestral"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(20, 3.8, 3.8),
		CFrame.new(0, 5.5, 0) * CFrame.Angles(0.06, 0, math.pi * 0.5 - 0.08),
		P.BarkPale:Lerp(P.WoodWeathered, 0.4), Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	-- 3 ramos abertos em Y
	local arms = {
		{ ang = 0.4,  dist = 6.5, h = 16.5, len = 13.0 },
		{ ang = 2.5,  dist = 6.2, h = 15.8, len = 12.2 },
		{ ang = 4.6,  dist = 5.8, h = 17.0, len = 12.6 },
	}
	for i, a in ipairs(arms) do
		local cf = CFrame.Angles(0, a.ang, 0) * CFrame.new(0, a.h, a.dist) * CFrame.Angles(0.68, 0, 0)
		makePart(m, "Branch_" .. i, Vector3.new(2.0, a.len, 2.0), cf, P.WoodWeathered, Enum.Material.Wood, Enum.PartType.Block, false, false)
		-- Disco amplo e achatado de copa
		local topPos = (CFrame.Angles(0, a.ang, 0) * CFrame.new(0, a.h + 4.8, a.dist + 5.0)).Position
		makePart(
			m, "Canopy",
			Vector3.new(21, 5.2, 21),
			CFrame.new(topPos),
			P.FoliageSavanna:Lerp(P.FoliageDeep, (i - 1) * 0.1),
			Enum.Material.Grass, Enum.PartType.Ball, false, i == 1
		)
	end
	makePart(m, "Canopy", Vector3.new(24, 5.6, 24), CFrame.new(0, 23.0, 0), P.FoliageSavanna, Enum.Material.Grass, Enum.PartType.Ball, false, true)

	return finalizeTemplate(m, trunk)
end

-- Espécie 05: Oliva Solitária (tronco nodoso e copa ampla baixa)
local function createTemplate_OlivaSolitaria(): Model
	local m = Instance.new("Model")
	m.Name = "Especie05_OlivaSolitaria"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(15, 4.4, 4.4),
		CFrame.new(0, 3.0, 0) * CFrame.Angles(0, 0, math.pi * 0.5 + 0.08),
		P.BarkPale, Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	makePart(m, "TrunkFork", Vector3.new(10, 2.6, 2.6),
		CFrame.new(2.2, 11.0, 1.0) * CFrame.Angles(0.2, 0, math.pi * 0.5 - 0.35),
		P.BarkPale, Enum.Material.Wood, Enum.PartType.Cylinder, false, false)

	local col = P.FoliageSavanna:Lerp(P.StoneMossy, 0.35)
	makePart(m, "Canopy", Vector3.new(18, 9.5, 18), CFrame.new(0, 15.5, 0), col, Enum.Material.Grass, Enum.PartType.Ball, false, true)
	makePart(m, "Canopy", Vector3.new(14, 8.0, 14), CFrame.new(6.2, 13.8, 2.8), col:Lerp(P.FoliageSavanna, 0.25), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Canopy", Vector3.new(13, 7.5, 13), CFrame.new(-5.5, 14.2, -3.5), col:Lerp(P.FoliageDeep, 0.18), Enum.Material.Grass, Enum.PartType.Ball, false, false)

	return finalizeTemplate(m, trunk)
end

-- Prop 03: Arbusto Seco e Tufo de Pedra de Savana
local function createTemplate_ArbustoPedraSavana(): Model
	local m = Instance.new("Model")
	m.Name = "Prop03_ArbustoPedraSavana"

	local rock = makePart(m, "SavannaRock", Vector3.new(6.8, 4.6, 5.8), CFrame.new(0, 0.2, 0) * CFrame.Angles(0.05, 0.4, 0), P.StoneMid:Lerp(P.WoodWeathered, 0.2), Enum.Material.Rock, Enum.PartType.Block, true, false)
	makePart(m, "Bush", Vector3.new(6.2, 3.4, 6.2), CFrame.new(3.2, 0.8, 1.8), P.FoliageSavanna:Lerp(P.WoodWeathered, 0.28), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Bush", Vector3.new(4.8, 2.8, 4.8), CFrame.new(-2.8, 0.6, -1.6), P.FoliageSavanna, Enum.Material.Grass, Enum.PartType.Ball, false, false)
	return finalizeTemplate(m, rock)
end

-- ---------- BIOMA 3: REGIÕES MONTANHOSAS ----------

-- Espécie 06: Pinheiro Alpino em 4 camadas piramidais/cônicas
local function createTemplate_PinheiroAlpino(): Model
	local m = Instance.new("Model")
	m.Name = "Especie06_PinheiroAlpino"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(36, 3.6, 3.6),
		CFrame.new(0, 13.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5),
		P.BarkDark, Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)

	-- 4 camadas cônicas/piramidais escalonadas
	local layers = {
		{ y = 13.0, w = 18.0, h = 11.5 },
		{ y = 21.5, w = 14.5, h = 10.5 },
		{ y = 29.5, w = 11.0, h = 9.5  },
		{ y = 36.8, w = 7.2,  h = 8.5  },
	}
	for idx, layer in ipairs(layers) do
		local col = P.FoliagePine:Lerp(P.FoliageDeep, (idx - 1) * 0.08)
		for side = 0, 3 do
			local ang = side * math.pi * 0.5 + idx * 0.39
			makeWedge(
				m, "Canopy",
				Vector3.new(layer.w, layer.h, layer.w * 0.5),
				CFrame.new(0, layer.y, 0) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, layer.w * 0.25),
				col, Enum.Material.Grass, false, idx <= 2
			)
		end
	end

	return finalizeTemplate(m, trunk)
end

-- Espécie 07: Conífera Retorcida de Altitude (inclinada pelos ventos frios)
local function createTemplate_ConiferaRetorcidaAltitude(): Model
	local m = Instance.new("Model")
	m.Name = "Especie07_ConiferaRetorcidaAltitude"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(22, 3.2, 3.2),
		CFrame.new(0, 6.5, 0) * CFrame.Angles(0.14, 0, math.pi * 0.5 - 0.16),
		P.BarkDark:Lerp(P.StoneSlate, 0.25), Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	makePart(
		m, "TrunkTop",
		Vector3.new(12, 2.2, 2.2),
		CFrame.new(2.6, 19.5, 1.8) * CFrame.Angles(0.24, 0, math.pi * 0.5 - 0.28),
		P.BarkDark:Lerp(P.StoneSlate, 0.3), Enum.Material.Wood, Enum.PartType.Cylinder, false, false
	)

	-- 3 tufos assimétricos varridos pelo vento
	local col = P.FoliagePine:Lerp(P.StoneSlate, 0.18)
	makePart(m, "Canopy", Vector3.new(13, 6.5, 11), CFrame.new(3.2, 16.5, 2.2), col, Enum.Material.Grass, Enum.PartType.Ball, false, true)
	makePart(m, "Canopy", Vector3.new(11, 5.8, 10), CFrame.new(5.5, 22.0, 3.4), col:Lerp(P.FoliageDeep, 0.2), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Canopy", Vector3.new(8.5, 4.8, 8.5), CFrame.new(1.2, 25.2, 1.4), col:Lerp(P.MarblePale, 0.14), Enum.Material.Grass, Enum.PartType.Ball, false, false)

	return finalizeTemplate(m, trunk)
end

-- Prop 04: Formação Rochosa Alpina
local function createTemplate_FormacaoRochosaAlpina(): Model
	local m = Instance.new("Model")
	m.Name = "Prop04_FormacaoRochosaAlpina"

	local crag = makeWedge(m, "AlpineCrag", Vector3.new(12, 18, 10), CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0.25, 0.08), P.StoneSlate, Enum.Material.Slate, true, true)
	makeWedge(m, "AlpineSpur", Vector3.new(8.5, 12, 8.5), CFrame.new(-5.2, 1.5, 3.0) * CFrame.Angles(0, 2.1, -0.06), P.StoneDark, Enum.Material.Rock, true, false)
	makePart(m, "AlpineBase", Vector3.new(13, 7.5, 11), CFrame.new(0, -1.5, 0), P.StoneDark, Enum.Material.Rock, Enum.PartType.Block, true, false)
	return finalizeTemplate(m, crag)
end

-- ---------- BIOMA 4: VALES FLUVIAIS ----------

-- Espécie 08: Salgueiro Espiritual (copa pendente ciano-esverdeada)
local function createTemplate_SalgueiroEspiritual(): Model
	local m = Instance.new("Model")
	m.Name = "Especie08_SalgueiroEspiritual"

	local trunk = makePart(
		m, "Trunk",
		Vector3.new(22, 4.8, 4.8),
		CFrame.new(0, 6.5, 0) * CFrame.Angles(0.05, 0, math.pi * 0.5 - 0.1),
		P.BarkPale, Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	-- Coroa superior ciano-esverdeada
	local colWillow = P.FoliageWillow
	makePart(m, "Canopy", Vector3.new(25, 11.5, 25), CFrame.new(1.0, 22.0, 0.4), colWillow, Enum.Material.Grass, Enum.PartType.Ball, false, true)
	makePart(m, "Canopy", Vector3.new(18, 9.5, 18), CFrame.new(-5.5, 20.5, 4.0), colWillow:Lerp(P.SpiritWater, 0.16), Enum.Material.Grass, Enum.PartType.Ball, false, false)

	-- 8 cortinas pendentes de folhagem caindo ao redor do tronco (silhueta inconfundível de salgueiro)
	for i = 1, 8 do
		local ang = ((i - 1) / 8) * math.pi * 2
		local r = 8.2 + (i % 2) * 2.2
		local h = 13.5 + (i % 3) * 2.5
		local px = 1.0 + math.cos(ang) * r
		local pz = 0.4 + math.sin(ang) * r
		makePart(
			m, "Leaf",
			Vector3.new(2.2, h, 2.2),
			CFrame.new(px, 20.0 - h * 0.5, pz) * CFrame.Angles(0, ang, 0),
			colWillow:Lerp(P.SpiritWater, 0.12 + (i % 3) * 0.05),
			Enum.Material.Grass, Enum.PartType.Block, false, false
		)
	end

	return finalizeTemplate(m, trunk)
end

-- Espécie 09: Agrupamento de Juncos e Arbustos Ribeirinhos
local function createTemplate_JuncosRibeirinhos(): Model
	local m = Instance.new("Model")
	m.Name = "Especie09_JuncosRibeirinhos"

	local center = makePart(m, "Bush", Vector3.new(6.8, 3.6, 6.8), CFrame.new(0, 0.6, 0), P.FoliageWillow:Lerp(P.FoliageDeep, 0.35), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	for i = 1, 9 do
		local ang = ((i - 1) / 9) * math.pi * 2
		local dist = 1.4 + (i % 3) * 1.1
		local h = 6.5 + (i % 4) * 1.6
		local tilt = 0.14 + (i % 2) * 0.08
		makePart(
			m, "Leaf",
			Vector3.new(0.45, h, 0.45),
			CFrame.new(math.cos(ang) * dist, h * 0.5 - 1.8, math.sin(ang) * dist) * CFrame.Angles(math.sin(ang) * tilt, 0, -math.cos(ang) * tilt),
			P.FoliageWillow:Lerp(P.FoliageSavanna, 0.22),
			Enum.Material.Grass, Enum.PartType.Block, false, false
		)
	end
	return finalizeTemplate(m, center)
end

-- Prop 05 (também usado em margens fluviais): Pedras de Margem
local function createTemplate_PedrasMargem(): Model
	local m = Instance.new("Model")
	m.Name = "Prop05_PedrasMargem"

	local main = makePart(m, "RiverBoulder", Vector3.new(8.2, 4.8, 7.0), CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0.5, 0), P.StoneSlate, Enum.Material.Rock, Enum.PartType.Ball, true, false)
	makePart(m, "RiverStone2", Vector3.new(5.4, 3.2, 4.8), CFrame.new(4.2, -0.3, 2.4), P.StoneMid, Enum.Material.Slate, Enum.PartType.Ball, true, false)
	makePart(m, "RiverStone3", Vector3.new(4.0, 2.4, 3.8), CFrame.new(-3.6, -0.5, -2.0), P.StoneDark, Enum.Material.Rock, Enum.PartType.Ball, false, false)
	return finalizeTemplate(m, main)
end

-- ---------- BIOMA 5: TERRAS ANTIGAS ----------

-- Espécie 10: Árvore Retorcida Ancestral (troncos inclinados/ramificados sem simetria + folhagem cinza-violácea escassa)
local function createTemplate_ArvoreRetorcidaAncestral(): Model
	local m = Instance.new("Model")
	m.Name = "Especie10_ArvoreRetorcidaAncestral"

	-- 3 segmentos de tronco em ângulos assimétricos
	local base = makePart(
		m, "TrunkLower",
		Vector3.new(16, 4.4, 4.4),
		CFrame.new(0, 3.2, 0) * CFrame.Angles(0.18, 0.2, math.pi * 0.5 - 0.22),
		P.BarkTwisted, Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	makePart(
		m, "TrunkMid",
		Vector3.new(14, 3.2, 3.2),
		CFrame.new(2.8, 13.8, 1.8) * CFrame.Angles(-0.26, 0.5, math.pi * 0.5 + 0.25),
		P.BarkTwisted:Lerp(P.StoneAncient, 0.2), Enum.Material.Wood, Enum.PartType.Cylinder, true, true
	)
	makePart(
		m, "BranchAsym1",
		Vector3.new(12, 2.0, 2.0),
		CFrame.new(-2.2, 20.5, -1.8) * CFrame.Angles(0.35, -0.4, math.pi * 0.5 + 0.55),
		P.BarkTwisted, Enum.Material.Wood, Enum.PartType.Cylinder, false, false
	)
	makePart(
		m, "BranchAsym2",
		Vector3.new(11, 1.8, 1.8),
		CFrame.new(5.2, 18.8, -2.6) * CFrame.Angles(-0.4, 0.3, math.pi * 0.5 - 0.58),
		P.BarkTwisted, Enum.Material.Wood, Enum.PartType.Cylinder, false, false
	)

	-- Raízes retorcidas agarradas ao basalto
	for i = 1, 3 do
		local ang = i * 2.1
		makeWedge(m, "Root_" .. i, Vector3.new(2.2, 7.2, 6.0),
			CFrame.Angles(0, ang, 0) * CFrame.new(0, -1.2, 3.4), P.BarkTwisted, Enum.Material.Wood, false, false)
	end

	-- Folhagem cinza-violácea escassa e assimétrica
	makePart(m, "Canopy", Vector3.new(13, 6.2, 12), CFrame.new(-5.5, 24.0, -3.2), P.FoliageTwisted, Enum.Material.Grass, Enum.PartType.Ball, false, true)
	makePart(m, "Canopy", Vector3.new(10, 5.2, 11), CFrame.new(8.2, 21.8, -4.5), P.FoliageTwisted:Lerp(P.StoneAncient, 0.25), Enum.Material.Grass, Enum.PartType.Ball, false, false)
	makePart(m, "Canopy", Vector3.new(8.5, 4.5, 8.5), CFrame.new(0.8, 26.5, 2.5), P.FoliageTwisted:Lerp(P.BarkPale, 0.15), Enum.Material.Grass, Enum.PartType.Ball, false, false)

	return finalizeTemplate(m, base)
end

-- Espécie 11: Tronco Seco Petrificado
local function createTemplate_TroncoSecoPetrificado(): Model
	local m = Instance.new("Model")
	m.Name = "Especie11_TroncoSecoPetrificado"

	local trunk = makePart(
		m, "TrunkPetrified",
		Vector3.new(19, 3.8, 3.8),
		CFrame.new(0, 5.0, 0) * CFrame.Angles(0.12, 0, math.pi * 0.5 - 0.14),
		P.BarkTwisted:Lerp(P.StoneMid, 0.42), Enum.Material.Slate, Enum.PartType.Cylinder, true, true
	)
	makePart(
		m, "DeadBranch1",
		Vector3.new(9.5, 1.6, 1.6),
		CFrame.new(3.4, 14.5, 1.2) * CFrame.Angles(0.3, 0.2, math.pi * 0.5 - 0.65),
		P.StoneAncient, Enum.Material.Slate, Enum.PartType.Cylinder, false, false
	)
	makePart(
		m, "DeadBranch2",
		Vector3.new(8.2, 1.4, 1.4),
		CFrame.new(-2.4, 12.2, -1.6) * CFrame.Angles(-0.35, 0, math.pi * 0.5 + 0.72),
		P.StoneAncient, Enum.Material.Slate, Enum.PartType.Cylinder, false, false
	)
	return finalizeTemplate(m, trunk)
end

-- Prop 06: Monólito Natural de Basalto (Terras Antigas)
local function createTemplate_MonolitoNatural(): Model
	local m = Instance.new("Model")
	m.Name = "Prop06_MonolitoNatural"

	local slab = makePart(m, "MonolithSlab", Vector3.new(6.4, 21, 4.2), CFrame.new(0, 5.8, 0) * CFrame.Angles(0.1, 0.15, -0.14), P.StoneAncient, Enum.Material.Basalt, Enum.PartType.Block, true, true)
	makeWedge(m, "MonolithShard", Vector3.new(4.2, 12.5, 3.8), CFrame.new(4.4, 2.0, 1.2) * CFrame.Angles(0, 1.2, -0.1), P.StoneDark, Enum.Material.Slate, true, false)
	return finalizeTemplate(m, slab)
end

-- ============================================================================
-- CLONAGEM COM VARIAÇÃO DE ALTURA, ESPESSURA DE TRONCO, COPA E COLORAÇÃO
-- ============================================================================

local function spawnVariedInstance(
	template: Model,
	parent: Instance,
	pos: Vector3,
	yawRad: number,
	scaleXZ: number,
	scaleY: number,
	tintTarget: Color3?,
	tintAmount: number
): Model
	local clone = template:Clone()
	local targetCF = CFrame.new(pos) * CFrame.Angles(0, yawRad, 0)

	-- Escalonamento não-uniforme (varia altura e espessura de tronco/copa independentemente!)
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("BasePart") then
			local relCF = desc.CFrame -- template tem pivot na origem (0, 0, 0)
			local relPos = relCF.Position
			local scaledPos = Vector3.new(relPos.X * scaleXZ, relPos.Y * scaleY, relPos.Z * scaleXZ)
			local rotOnly = relCF - relPos

			local sz = desc.Size
			-- Cilindros no Roblox têm eixo principal no X local (quando rotacionados em Z = pi/2, X local é altura)
			if desc:IsA("Part") and desc.Shape == Enum.PartType.Cylinder then
				desc.Size = Vector3.new(sz.X * scaleY, sz.Y * scaleXZ, sz.Z * scaleXZ)
			else
				desc.Size = Vector3.new(sz.X * scaleXZ, sz.Y * scaleY, sz.Z * scaleXZ)
			end
			desc.CFrame = targetCF * CFrame.new(scaledPos) * rotOnly

			if tintTarget and tintAmount > 0 and (desc.Name == "Canopy" or desc.Name == "Leaf" or desc.Name == "Bush") then
				desc.Color = desc.Color:Lerp(tintTarget, tintAmount)
			end
		end
	end

	clone.WorldPivot = targetCF
	clone.Parent = parent
	return clone
end

-- ============================================================================
-- GERENCIADOR DE PASTAS POR BIOMA E SETOR DE TILE (PARA STREAMINGENABLED)
-- ============================================================================

local function getSectorFolder(biomeRoot: Folder, tileId: string, x: number, z: number, cache: { [string]: Folder }): Folder
	local sx = math.floor((x + 10000) / 2500)
	local sz = math.floor((z + 10000) / 2500)
	local key = string.format("%s_%s_S%d_%d", biomeRoot.Name, tileId, sx, sz)
	local existing = cache[key]
	if existing then
		return existing
	end

	local tileFolder = biomeRoot:FindFirstChild(tileId) :: Folder?
	if not tileFolder then
		tileFolder = Instance.new("Folder")
		tileFolder.Name = tileId
		tileFolder.Parent = biomeRoot
	end

	local secName = string.format("Setor_%d_%d", sx, sz)
	local secFolder = Instance.new("Folder")
	secFolder.Name = secName
	secFolder.Parent = tileFolder

	cache[key] = secFolder
	return secFolder
end

-- ============================================================================
-- CONSTRUTOR PRINCIPAL: VegetationBuilder.Build()
-- ============================================================================

function VegetationBuilder.Build(densityScale: number?, progressCallback: ((string, number) -> ())?): BuildStats
	local density = math.clamp(densityScale or 1.0, 0.15, 2.5)
	local folders = WorkspaceOrganizer.EnsureHierarchy()

	-- Limpa vegetação anterior para permitir regeneração limpa
	for _, biomeName in ipairs({ B.FLORESTA_DENSA, B.CAMPOS_SAVANAS, B.MONTANHAS, B.VALES_FLUVIAIS, B.TERRAS_ANTIGAS }) do
		local bf = folders.Vegetation:FindFirstChild(biomeName)
		if bf then
			bf:ClearAllChildren()
		end
	end

	-- Cria os 17 templates (11 espécies vegetais + 6 formações naturais)
	local templates = {
		-- Floresta Densa
		ArvoreAncestralGigante     = createTemplate_ArvoreAncestralGigante(),
		CarvalhoFrioAlto           = createTemplate_CarvalhoFrioAlto(),
		CipresteEscuro             = createTemplate_CipresteEscuro(),
		ArbustoDenso               = createTemplate_ArbustoDenso(),
		RochaMusgosa               = createTemplate_RochaMusgosa(),
		-- Campos e Savanas
		AcaciaAncestral            = createTemplate_AcaciaAncestral(),
		OlivaSolitaria             = createTemplate_OlivaSolitaria(),
		ArbustoPedraSavana         = createTemplate_ArbustoPedraSavana(),
		-- Regiões Montanhosas
		PinheiroAlpino             = createTemplate_PinheiroAlpino(),
		ConiferaRetorcidaAltitude  = createTemplate_ConiferaRetorcidaAltitude(),
		FormacaoRochosaAlpina      = createTemplate_FormacaoRochosaAlpina(),
		-- Vales Fluviais
		SalgueiroEspiritual        = createTemplate_SalgueiroEspiritual(),
		JuncosRibeirinhos          = createTemplate_JuncosRibeirinhos(),
		PedrasMargem               = createTemplate_PedrasMargem(),
		-- Terras Antigas
		ArvoreRetorcidaAncestral   = createTemplate_ArvoreRetorcidaAncestral(),
		TroncoSecoPetrificado      = createTemplate_TroncoSecoPetrificado(),
		MonolitoNatural            = createTemplate_MonolitoNatural(),
	}

	local exclusionZones = buildExclusionZones()
	local sectorCache: { [string]: Folder } = {}

	local stats: BuildStats = {
		totalPlaced = 0,
		speciesCount = 11,
		templateCount = 17,
		byBiome = {
			[B.FLORESTA_DENSA] = 0,
			[B.CAMPOS_SAVANAS] = 0,
			[B.MONTANHAS] = 0,
			[B.VALES_FLUVIAIS] = 0,
			[B.TERRAS_ANTIGAS] = 0,
		},
		bySpecies = {},
	}

	local function recordPlacement(biome: string, speciesName: string)
		stats.totalPlaced += 1
		stats.byBiome[biome] = (stats.byBiome[biome] or 0) + 1
		stats.bySpecies[speciesName] = (stats.bySpecies[speciesName] or 0) + 1
	end

	-- Passo de grade jittered cobrindo 20.000 x 20.000 studs
	local cellStep = math.clamp(math.floor(185 / math.sqrt(density)), 85, 380)
	local placedSinceYield = 0

	local function tryYield()
		placedSinceYield += 1
		if placedSinceYield >= 110 then
			placedSinceYield = 0
			task.wait()
		end
	end

	for tileIdx, tile in ipairs(WorldConfig.Tiles) do
		local xStart = tile.minX + 120
		local xEnd = tile.maxX - 120
		local zStart = tile.minZ + 120
		local zEnd = tile.maxZ - 120

		local ix = 0
		for gx = xStart, xEnd, cellStep do
			ix += 1
			for gz = zStart, zEnd, cellStep do
				local jx = (hash2(gx, gz, 11) - 0.5) * cellStep * 0.82
				local jz = (hash2(gx, gz, 23) - 0.5) * cellStep * 0.82
				local x = math.clamp(gx + jx, tile.minX + 40, tile.maxX - 40)
				local z = math.clamp(gz + jz, tile.minZ + 40, tile.maxZ - 40)

				-- Regras obrigatórias de exclusão (cidades, vilarejos, 52 POIs, estradas)
				if isInsideExclusion(x, z, exclusionZones) then
					continue
				end
				if TerrainMath.GetRoadDistance(x, z) < 28 then
					continue
				end

				local elev, waterY, biome, dRiver = TerrainMath.SamplePoint(x, z)
				if not isSafeFromWater(x, z, elev, waterY, 2.0) then
					continue
				end

				local slope = sampleSlopeDeg(x, z, elev)
				if slope > 35 then
					continue
				end

				local biomeFolder = folders.Vegetation:FindFirstChild(biome) :: Folder?
				if not biomeFolder then
					continue
				end

				local rPick = hash2(gx, gz, 37)
				local rScale = hash2(gx, gz, 53)
				local rWidth = hash2(gx, gz, 67)
				local rTint = hash2(gx, gz, 79)
				local yaw = hash2(gx, gz, 91) * math.pi * 2

				local chosen: Model? = nil
				local speciesKey = ""
				local scaleXZ = 0.85 + rWidth * 0.40
				local scaleY = 0.82 + rScale * 0.46
				local tintColor: Color3? = nil
				local tintAmt = rTint * 0.22

				if biome == B.FLORESTA_DENSA then
					local clr = clearingNoise(x, z)
					if clr > 0.72 then
						-- Clareira natural preservada: apenas arbustos discretos ou rocha na borda
						if rPick < 0.28 then
							chosen = templates.ArbustoDenso
							speciesKey = "ArbustoDenso"
							scaleXZ = 0.85 + rWidth * 0.55
							scaleY = 0.8 + rScale * 0.45
						elseif rPick < 0.36 then
							chosen = templates.RochaMusgosa
							speciesKey = "RochaMusgosa"
							scaleXZ = 0.8 + rWidth * 0.7
							scaleY = 0.75 + rScale * 0.55
						end
					else
						-- Floresta fechada: 3 espécies distintas + arbustos + rochas musgosas
						tintColor = P.FoliageWillow
						if rPick < 0.24 then
							chosen = templates.ArvoreAncestralGigante
							speciesKey = "ArvoreAncestralGigante"
							scaleXZ = 0.82 + rWidth * 0.48
							scaleY = 0.85 + rScale * 0.45
						elseif rPick < 0.54 then
							chosen = templates.CarvalhoFrioAlto
							speciesKey = "CarvalhoFrioAlto"
							scaleXZ = 0.8 + rWidth * 0.45
							scaleY = 0.85 + rScale * 0.50
						elseif rPick < 0.76 then
							chosen = templates.CipresteEscuro
							speciesKey = "CipresteEscuro"
							scaleXZ = 0.78 + rWidth * 0.38
							scaleY = 0.85 + rScale * 0.55
						elseif rPick < 0.89 then
							chosen = templates.ArbustoDenso
							speciesKey = "ArbustoDenso"
						elseif rPick < 0.96 then
							chosen = templates.RochaMusgosa
							speciesKey = "RochaMusgosa"
						end
					end

				elseif biome == B.CAMPOS_SAVANAS then
					-- Espaçamento aberto preservando grandes horizontes!
					tintColor = P.WoodWeathered
					if rPick < 0.14 then
						chosen = templates.AcaciaAncestral
						speciesKey = "AcaciaAncestral"
						scaleXZ = 0.90 + rWidth * 0.48
						scaleY = 0.82 + rScale * 0.38
					elseif rPick < 0.24 then
						chosen = templates.OlivaSolitaria
						speciesKey = "OlivaSolitaria"
						scaleXZ = 0.85 + rWidth * 0.42
						scaleY = 0.80 + rScale * 0.38
					elseif rPick < 0.40 then
						chosen = templates.ArbustoPedraSavana
						speciesKey = "ArbustoPedraSavana"
						scaleXZ = 0.75 + rWidth * 0.65
						scaleY = 0.75 + rScale * 0.50
					end

				elseif biome == B.MONTANHAS then
					-- Árvores somente abaixo da linha de neve (Y < 860) e declividade < 34°
					if elev < 860 and slope < 34 then
						tintColor = if elev > 640 then P.MarblePale else P.FoliageDeep
						tintAmt = if elev > 640 then 0.12 + rTint * 0.14 else rTint * 0.18
						if rPick < 0.42 then
							chosen = templates.PinheiroAlpino
							speciesKey = "PinheiroAlpino"
							scaleXZ = 0.78 + rWidth * 0.42
							scaleY = 0.82 + rScale * 0.52
						elseif rPick < 0.60 then
							chosen = templates.ConiferaRetorcidaAltitude
							speciesKey = "ConiferaRetorcidaAltitude"
							scaleXZ = 0.80 + rWidth * 0.40
							scaleY = 0.78 + rScale * 0.42
						elseif rPick < 0.72 then
							chosen = templates.FormacaoRochosaAlpina
							speciesKey = "FormacaoRochosaAlpina"
							scaleXZ = 0.85 + rWidth * 0.75
							scaleY = 0.80 + rScale * 0.75
						end
					else
						-- Acima da linha de neve ou encosta rochosa: apenas formações rochosas ocasionais
						if rPick < 0.18 then
							chosen = templates.FormacaoRochosaAlpina
							speciesKey = "FormacaoRochosaAlpina"
							scaleXZ = 0.90 + rWidth * 0.85
							scaleY = 0.85 + rScale * 0.85
						end
					end

				elseif biome == B.VALES_FLUVIAIS then
					tintColor = P.SpiritWater
					tintAmt = rTint * 0.15
					if dRiver < 360 then
						-- Margem próxima ao rio espiritual (elev > waterY + 2 garantido acima)
						if rPick < 0.34 then
							chosen = templates.SalgueiroEspiritual
							speciesKey = "SalgueiroEspiritual"
							scaleXZ = 0.85 + rWidth * 0.42
							scaleY = 0.85 + rScale * 0.40
						elseif rPick < 0.68 then
							chosen = templates.JuncosRibeirinhos
							speciesKey = "JuncosRibeirinhos"
							scaleXZ = 0.85 + rWidth * 0.60
							scaleY = 0.85 + rScale * 0.50
						elseif rPick < 0.84 then
							chosen = templates.PedrasMargem
							speciesKey = "PedrasMargem"
							scaleXZ = 0.80 + rWidth * 0.70
							scaleY = 0.75 + rScale * 0.45
						end
					else
						-- Parte mais aberta do vale fluvial
						if rPick < 0.22 then
							chosen = templates.SalgueiroEspiritual
							speciesKey = "SalgueiroEspiritual"
						elseif rPick < 0.34 then
							chosen = templates.CarvalhoFrioAlto
							speciesKey = "CarvalhoFrioAlto"
						elseif rPick < 0.46 then
							chosen = templates.JuncosRibeirinhos
							speciesKey = "JuncosRibeirinhos"
						elseif rPick < 0.54 then
							chosen = templates.PedrasMargem
							speciesKey = "PedrasMargem"
						end
					end

				elseif biome == B.TERRAS_ANTIGAS then
					tintColor = P.StoneAncient
					tintAmt = rTint * 0.25
					if rPick < 0.24 then
						chosen = templates.ArvoreRetorcidaAncestral
						speciesKey = "ArvoreRetorcidaAncestral"
						scaleXZ = 0.82 + rWidth * 0.48
						scaleY = 0.82 + rScale * 0.46
					elseif rPick < 0.40 then
						chosen = templates.TroncoSecoPetrificado
						speciesKey = "TroncoSecoPetrificado"
						scaleXZ = 0.85 + rWidth * 0.45
						scaleY = 0.80 + rScale * 0.50
					elseif rPick < 0.52 then
						chosen = templates.MonolitoNatural
						speciesKey = "MonolitoNatural"
						scaleXZ = 0.85 + rWidth * 0.70
						scaleY = 0.85 + rScale * 0.75
					end
				end

				if chosen then
					local secFolder = getSectorFolder(biomeFolder, tile.id, x, z, sectorCache)
					spawnVariedInstance(chosen, secFolder, Vector3.new(x, elev, z), yaw, scaleXZ, scaleY, tintColor, tintAmt)
					recordPlacement(biome, speciesKey)
					tryYield()

					-- Em Floresta Densa (fora de clareiras), adiciona um sub-bosque/arbusto complementar próximo
					if biome == B.FLORESTA_DENSA and (speciesKey == "ArvoreAncestralGigante" or speciesKey == "CarvalhoFrioAlto") and rTint > 0.52 then
						local ox = x + (hash2(gx, gz, 131) - 0.5) * 48
						local oz = z + (hash2(gx, gz, 149) - 0.5) * 48
						if TerrainMath.GetRoadDistance(ox, oz) >= 28 and not isInsideExclusion(ox, oz, exclusionZones) then
							local oElev, oWater = TerrainMath.SamplePoint(ox, oz)
							if oWater == nil and sampleSlopeDeg(ox, oz, oElev) <= 35 then
								local subTpl = if rTint > 0.78 then templates.RochaMusgosa else templates.ArbustoDenso
								local subKey = if rTint > 0.78 then "RochaMusgosa" else "ArbustoDenso"
								spawnVariedInstance(subTpl, secFolder, Vector3.new(ox, oElev, oz), yaw + 1.3, 0.8 + rWidth * 0.45, 0.8 + rScale * 0.4, P.FoliageDeep, 0.1)
								recordPlacement(biome, subKey)
								tryYield()
							end
						end
					end
				end
			end

			if progressCallback and ix % 6 == 0 then
				local tileFrac = (gx - xStart) / math.max(1, xEnd - xStart)
				local globalFrac = ((tileIdx - 1) + tileFrac) / #WorldConfig.Tiles
				progressCallback(string.format("Vegetacao %s", tile.id), math.clamp(globalFrac, 0, 1))
			end
		end
	end

	-- Destrói os templates em memória que nunca entraram no Workspace
	for _, tpl in pairs(templates) do
		tpl:Destroy()
	end

	print(string.format(
		"[VegetationBuilder] Concluído: %d instâncias (%d espécies vegetais + 6 props naturais) distribuídas nos 4 tiles | Floresta=%d, Campos=%d, Montanhas=%d, Vales=%d, TerrasAntigas=%d",
		stats.totalPlaced,
		stats.speciesCount,
		stats.byBiome[B.FLORESTA_DENSA] or 0,
		stats.byBiome[B.CAMPOS_SAVANAS] or 0,
		stats.byBiome[B.MONTANHAS] or 0,
		stats.byBiome[B.VALES_FLUVIAIS] or 0,
		stats.byBiome[B.TERRAS_ANTIGAS] or 0
	))

	return stats
end

return VegetationBuilder
