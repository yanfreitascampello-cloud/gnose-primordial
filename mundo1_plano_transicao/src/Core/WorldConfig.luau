--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO
	Core/WorldConfig.luau
	Fonte única de verdade para dimensões, 4 tiles, biomas, rios, 4 cidades,
	3 vilarejos, 52 estruturas independentes, rotas e paletas visuais.
]]

local WorldConfig = {}

-- Dimensões oficiais aprovadas (Alternativa A — 20.000 x 20.000 studs)
WorldConfig.WORLD_NAME = "Mundo1_PlanoTransicao"
WorldConfig.WORLD_SIZE = 20000
WorldConfig.HALF_SIZE = 10000
WorldConfig.TILE_SIZE = 10000
WorldConfig.VOXEL_SIZE = 4

-- Faixa vertical global ÚNICA (mesma normalização para os 4 tiles — costura zero)
WorldConfig.Y_MIN = -128
WorldConfig.Y_MAX = 1536
WorldConfig.Y_RANGE = WorldConfig.Y_MAX - WorldConfig.Y_MIN -- 1664 studs = 416 voxels

-- Limite estrito de voxels por chamada ReadVoxels/WriteVoxels (teto Roblox = 4.194.304)
WorldConfig.ROBLOX_MAX_VOXELS_PER_OP = 4194304
WorldConfig.CHUNK_VOXELS_XZ = 64        -- 256 studs horizontais
WorldConfig.CHUNK_VOXELS_Y = 128        -- 512 studs verticais
WorldConfig.MAX_VOXELS_PER_CALL = 64 * 64 * 128 -- 524.288 voxels (12.5% do teto)

-- Definição exata dos 4 tiles contínuos (10.000 x 10.000 studs cada)
WorldConfig.Tiles = {
	{ id = "Tile_NW", minX = -10000, maxX = 0,     minZ = -10000, maxZ = 0,     center = Vector3.new(-5000, 0, -5000) },
	{ id = "Tile_NE", minX = 0,      maxX = 10000, minZ = -10000, maxZ = 0,     center = Vector3.new(5000,  0, -5000) },
	{ id = "Tile_SW", minX = -10000, maxX = 0,     minZ = 0,      maxZ = 10000, center = Vector3.new(-5000, 0, 5000)  },
	{ id = "Tile_SE", minX = 0,      maxX = 10000, minZ = 0,      maxZ = 10000, center = Vector3.new(5000,  0, 5000)  },
}

-- Biomas oficiais do Mundo 1
WorldConfig.Biomes = {
	FLORESTA_DENSA = "FlorestaDensa",
	CAMPOS_SAVANAS = "CamposSavanas",
	MONTANHAS      = "RegioesMontanhosas",
	VALES_FLUVIAIS = "ValesFluviais",
	TERRAS_ANTIGAS = "TerrasAntigas",
}

-- Paleta fria, ancestral e melancólica (sem cores neon exageradas)
WorldConfig.Palette = {
	-- Pedras e alvenaria
	StoneDark      = Color3.fromRGB(58, 63, 70),
	StoneMid       = Color3.fromRGB(92, 98, 105),
	StoneLight     = Color3.fromRGB(132, 138, 142),
	StoneSlate     = Color3.fromRGB(72, 82, 92),
	StoneAncient   = Color3.fromRGB(84, 78, 92),
	StoneMossy     = Color3.fromRGB(74, 90, 82),
	MarblePale     = Color3.fromRGB(168, 174, 178),
	-- Telhados e metais
	RoofSlate      = Color3.fromRGB(44, 52, 62),
	RoofTealOld    = Color3.fromRGB(48, 76, 80),
	RoofCharcoal   = Color3.fromRGB(38, 40, 46),
	IronDark       = Color3.fromRGB(36, 40, 44),
	BronzeAged     = Color3.fromRGB(110, 96, 72),
	-- Madeiras e detalhes
	WoodDark       = Color3.fromRGB(68, 52, 40),
	WoodWeathered  = Color3.fromRGB(96, 80, 64),
	PlasterCold    = Color3.fromRGB(154, 156, 152),
	-- Luzes discretas (sem neon saturado)
	LanternWarm    = Color3.fromRGB(224, 186, 124),
	WindowAmber    = Color3.fromRGB(198, 168, 118),
	WindowSpirit   = Color3.fromRGB(122, 194, 198),
	-- Água espiritual ciano/turquesa
	SpiritWater    = Color3.fromRGB(36, 178, 186),
	WaterFoam      = Color3.fromRGB(164, 224, 228),
	-- Folhagens variadas por bioma
	FoliageDeep    = Color3.fromRGB(34, 68, 52),
	FoliagePine    = Color3.fromRGB(38, 62, 58),
	FoliageSavanna = Color3.fromRGB(102, 114, 64),
	FoliageWillow  = Color3.fromRGB(54, 104, 92),
	FoliageTwisted = Color3.fromRGB(72, 66, 78),
	BarkDark       = Color3.fromRGB(58, 46, 38),
	BarkPale       = Color3.fromRGB(92, 86, 80),
	BarkTwisted    = Color3.fromRGB(48, 42, 46),
}

-- Rios Espirituais Ciano (polilinhas em {x, z, largura, nivelAgua})
-- Atravessam naturalmente as divisões X = 0 e Z = 0 entre os 4 tiles
WorldConfig.Rivers = {
	RioPrincipalNorteSul = {
		{ x = -2900, z = -8900, w = 130, waterY = 390 },
		{ x = -1800, z = -6800, w = 150, waterY = 260 },
		{ x = -1500, z = -4500, w = 165, waterY = 140 },
		{ x = -300,  z = -2400, w = 180, waterY = 82  },
		{ x = 550,   z = -600,  w = 195, waterY = 56  }, -- Cruza X=0 e Z=0
		{ x = 650,   z = 900,   w = 210, waterY = 44  },
		{ x = 150,   z = 2300,  w = 225, waterY = 36  }, -- Cruza X=0 novamente
		{ x = -750,  z = 3900,  w = 230, waterY = 30  },
		{ x = -1400, z = 5700,  w = 235, waterY = 26  },
		{ x = -2400, z = 7700,  w = 245, waterY = 24  },
		{ x = -2900, z = 9800,  w = 260, waterY = 24  },
	},
	RioLesteCidades = {
		{ x = 4600, z = -8200, w = 120, waterY = 340 },
		{ x = 5400, z = -5400, w = 145, waterY = 170 },
		{ x = 4700, z = -2500, w = 170, waterY = 74  },
		{ x = 5400, z = 600,   w = 210, waterY = 42  }, -- Atravessa Cidade 3 (Cidade dos Rios)
		{ x = 4200, z = 2100,  w = 200, waterY = 38  },
		{ x = 2100, z = 2400,  w = 195, waterY = 36  },
		{ x = 150,  z = 2300,  w = 210, waterY = 36  }, -- Confluência no Rio Principal
	},
	RioOesteFloresta = {
		{ x = -7600, z = -4800, w = 110, waterY = 220 },
		{ x = -6400, z = -1400, w = 135, waterY = 92  }, -- Borda do Vilarejo da Floresta
		{ x = -4500, z = -100,  w = 155, waterY = 66  }, -- Cruza Z=0
		{ x = -2600, z = 1100,  w = 170, waterY = 50  },
		{ x = -800,  z = 1600,  w = 160, waterY = 46  }, -- Canal da Cidade do Despertar
		{ x = 650,   z = 900,   w = 185, waterY = 44  },
	},
}

-- Lagos Espirituais
WorldConfig.Lakes = {
	{ name = "Lago_ConfluenciaLeste", x = 4900,  z = 900,  radius = 560, waterY = 42 },
	{ name = "Lago_ReflexosSul",      x = -1100, z = 4400, radius = 430, waterY = 28 },
}

-- Cachoeiras principais (quedas d'água entre degraus fluviais)
WorldConfig.Waterfalls = {
	{ name = "Cachoeira_NorteAlta",   x = -2250, z = -7600, topY = 360, bottomY = 250, width = 120, facing = Vector3.new(0.4, 0, 0.9) },
	{ name = "Cachoeira_ValeNorte",   x = -1600, z = -5400, topY = 235, bottomY = 140, width = 140, facing = Vector3.new(0.2, 0, 0.98) },
	{ name = "Cachoeira_LesteSerra",  x = 5100,  z = -6600, topY = 310, bottomY = 175, width = 110, facing = Vector3.new(0.25, 0, 0.96) },
	{ name = "Cachoeira_FlorestaNW",  x = -7050, z = -3200, topY = 205, bottomY = 105, width = 95,  facing = Vector3.new(0.35, 0, 0.93) },
}

-- 4 Cidades Principais
WorldConfig.Cities = {
	Cidade1_Despertar = {
		name = "Cidade1_Despertar",
		displayName = "Cidade do Despertar",
		center = Vector3.new(-800, 112, 1600),
		sizeX = 2600,
		sizeZ = 2400,
		plateauRadius = 1150,
		plateauY = 112,
		biome = "ValesFluviais",
		allowSteepSlope = false,
	},
	Cidade2_Montanhas = {
		name = "Cidade2_Montanhas",
		displayName = "Cidade das Montanhas",
		center = Vector3.new(-2600, 560, -6800),
		sizeX = 2000,
		sizeZ = 1800,
		plateauRadius = 820,
		plateauY = 560,
		biome = "RegioesMontanhosas",
		allowSteepSlope = true,
	},
	Cidade3_Rios = {
		name = "Cidade3_Rios",
		displayName = "Cidade dos Rios",
		center = Vector3.new(5400, 62, 600),
		sizeX = 2200,
		sizeZ = 2000,
		plateauRadius = 960,
		plateauY = 62,
		biome = "ValesFluviais",
		allowSteepSlope = false,
	},
	Cidade4_TerrasAntigas = {
		name = "Cidade4_TerrasAntigas",
		displayName = "Cidade das Terras Antigas",
		center = Vector3.new(-6800, 178, 6600),
		sizeX = 1900,
		sizeZ = 1900,
		plateauRadius = 860,
		plateauY = 178,
		biome = "TerrasAntigas",
		allowSteepSlope = false,
	},
}

-- 3 Vilarejos Principais
WorldConfig.Villages = {
	Vilarejo1_Floresta = {
		name = "Vilarejo1_Floresta",
		displayName = "Vilarejo da Floresta",
		center = Vector3.new(-6400, 118, -1400),
		sizeX = 900,
		sizeZ = 850,
		plateauRadius = 420,
		plateauY = 118,
		biome = "FlorestaDensa",
		allowSteepSlope = false,
	},
	Vilarejo2_Campos = {
		name = "Vilarejo2_Campos",
		displayName = "Vilarejo dos Campos",
		center = Vector3.new(3400, 76, 6200),
		sizeX = 950,
		sizeZ = 850,
		plateauRadius = 450,
		plateauY = 76,
		biome = "CamposSavanas",
		allowSteepSlope = false,
	},
	Vilarejo3_Encostas = {
		name = "Vilarejo3_Encostas",
		displayName = "Vilarejo das Encostas",
		center = Vector3.new(2800, 380, -5600),
		sizeX = 850,
		sizeZ = 800,
		plateauRadius = 380,
		plateauY = 380,
		biome = "RegioesMontanhosas",
		allowSteepSlope = true,
	},
}

-- Rotas Caminháveis Principais (usadas para pintar estradas e posicionar pontes/marcos)
WorldConfig.Routes = {
	Despertar_Floresta = {
		{-800, 1600}, {-1900, 1900}, {-3100, 1300}, {-3900, 200}, {-5100, -100}, {-5800, -900}, {-6400, -1400},
	},
	Despertar_Rios = {
		{-800, 1600}, {450, 1400}, {1400, 2300}, {2600, 2500}, {3900, 1800}, {4800, 1400}, {5400, 600},
	},
	Despertar_Campos = {
		{-800, 1600}, {200, 2800}, {1500, 3400}, {1900, 4800}, {2800, 5400}, {3400, 6200},
	},
	Despertar_TerrasAntigas = {
		{-800, 1600}, {-1500, 3200}, {-2900, 3600}, {-3600, 4900}, {-5100, 5300}, {-6000, 6300}, {-6800, 6600},
	},
	Despertar_Montanhas = {
		{-800, 1600}, {-200, 100}, {-1200, -1400}, {-600, -2900}, {-1900, -4100}, {-1400, -5500}, {-2900, -6100}, {-2600, -6800},
	},
	Montanhas_Encostas = {
		{-2600, -6800}, {-1300, -5700}, {100, -6300}, {1400, -5200}, {2800, -5600},
	},
	Encostas_Rios = {
		{2800, -5600}, {3900, -4600}, {3600, -3000}, {4700, -1800}, {4400, -300}, {5400, 600},
	},
	Floresta_TerrasAntigas = {
		{-6400, -1400}, {-7400, 400}, {-6800, 2200}, {-7900, 3900}, {-7300, 5400}, {-6800, 6600},
	},
	Rios_Campos = {
		{5400, 600}, {6500, 2100}, {5600, 3700}, {6200, 5100}, {4800, 5900}, {3400, 6200},
	},
}

-- 52 Estruturas Independentes distribuídas pelos 4 tiles (13 por quadrante)
-- Tipos: Watchtower, AncientRuins, Sanctuary, MonumentalBridge, MountainFort, IsolatedHomestead, CavernPortal, ObeliskMonument
WorldConfig.IndependentStructures = {
	-- TILE NW (13 estruturas)
	{ id = "NW_01", name = "Forte_CristaOeste",      kind = "MountainFort",      x = -8600, z = -7800, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_02", name = "Torre_ObservacaoNW",     kind = "Watchtower",        x = -6200, z = -7400, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_03", name = "Santuario_GeleiraNorte", kind = "Sanctuary",         x = -4500, z = -8200, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_04", name = "Caverna_RaizesNorte",    kind = "CavernPortal",      x = -8200, z = -4800, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_05", name = "Ruinas_BosqueSombrio",   kind = "AncientRuins",      x = -5100, z = -4500, tile = "Tile_NW", allowSteep = false },
	{ id = "NW_06", name = "Torre_ClareiraOeste",    kind = "Watchtower",        x = -3600, z = -2800, tile = "Tile_NW", allowSteep = false },
	{ id = "NW_07", name = "Propriedade_LenhadorNW", kind = "IsolatedHomestead", x = -8400, z = -2200, tile = "Tile_NW", allowSteep = false },
	{ id = "NW_08", name = "Santuario_Musgo",        kind = "Sanctuary",         x = -4200, z = -1200, tile = "Tile_NW", allowSteep = false },
	{ id = "NW_09", name = "Ponte_DesfiladeiroNW",   kind = "MonumentalBridge",  x = -1500, z = -4500, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_10", name = "Forte_PassagemNorte",    kind = "MountainFort",      x = -600,  z = -7800, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_11", name = "Obelisco_SerraOeste",    kind = "ObeliskMonument",   x = -7400, z = -6100, tile = "Tile_NW", allowSteep = true },
	{ id = "NW_12", name = "Propriedade_MargemNW",   kind = "IsolatedHomestead", x = -3100, z = -600,  tile = "Tile_NW", allowSteep = false },
	{ id = "NW_13", name = "Ruinas_VigiaBosque",     kind = "AncientRuins",      x = -5800, z = -3200, tile = "Tile_NW", allowSteep = false },

	-- TILE NE (13 estruturas)
	{ id = "NE_01", name = "Torre_PicoNorte",        kind = "Watchtower",        x = 1200,  z = -8200, tile = "Tile_NE", allowSteep = true },
	{ id = "NE_02", name = "Santuario_NascenteNE",   kind = "Sanctuary",         x = 4200,  z = -8400, tile = "Tile_NE", allowSteep = true },
	{ id = "NE_03", name = "Forte_CordilheiraLeste", kind = "MountainFort",      x = 7400,  z = -7600, tile = "Tile_NE", allowSteep = true },
	{ id = "NE_04", name = "Caverna_EcosLeste",      kind = "CavernPortal",      x = 8600,  z = -4800, tile = "Tile_NE", allowSteep = true },
	{ id = "NE_05", name = "Ruinas_BastiaoNE",       kind = "AncientRuins",      x = 6200,  z = -4200, tile = "Tile_NE", allowSteep = false },
	{ id = "NE_06", name = "Propriedade_ColinaNE",   kind = "IsolatedHomestead", x = 1800,  z = -3400, tile = "Tile_NE", allowSteep = false },
	{ id = "NE_07", name = "Torre_EstradaLeste",     kind = "Watchtower",        x = 3500,  z = -2200, tile = "Tile_NE", allowSteep = false },
	{ id = "NE_08", name = "Obelisco_PlanicieNE",    kind = "ObeliskMonument",   x = 7900,  z = -1600, tile = "Tile_NE", allowSteep = false },
	{ id = "NE_09", name = "Ponte_RioNorteNE",       kind = "MonumentalBridge",  x = 550,   z = -600,  tile = "Tile_NE", allowSteep = false },
	{ id = "NE_10", name = "Propriedade_SavanaNE",   kind = "IsolatedHomestead", x = 6800,  z = -2600, tile = "Tile_NE", allowSteep = false },
	{ id = "NE_11", name = "Santuario_AltoLeste",    kind = "Sanctuary",         x = 8800,  z = -7200, tile = "Tile_NE", allowSteep = true },
	{ id = "NE_12", name = "Torre_PassoEncosta",     kind = "Watchtower",        x = 500,   z = -4400, tile = "Tile_NE", allowSteep = true },
	{ id = "NE_13", name = "Ponte_RioLesteAlto",     kind = "MonumentalBridge",  x = 4800,  z = -2500, tile = "Tile_NE", allowSteep = false },

	-- TILE SW (13 estruturas)
	{ id = "SW_01", name = "Propriedade_OrlaOeste",  kind = "IsolatedHomestead", x = -8800, z = 1200,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_02", name = "Ruinas_PortalAntigo",    kind = "AncientRuins",      x = -7800, z = 3600,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_03", name = "Santuario_BosqueSul",    kind = "Sanctuary",         x = -5200, z = 2400,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_04", name = "Torre_EstradaAntiga",    kind = "Watchtower",        x = -3200, z = 2800,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_05", name = "Obelisco_Crepusculo",    kind = "ObeliskMonument",   x = -4800, z = 4400,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_06", name = "Caverna_PedraAntiga",    kind = "CavernPortal",      x = -8600, z = 5800,  tile = "Tile_SW", allowSteep = true },
	{ id = "SW_07", name = "Ruinas_MonolitoSW",      kind = "AncientRuins",      x = -8200, z = 8400,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_08", name = "Santuario_TerrasSul",    kind = "Sanctuary",         x = -4400, z = 8200,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_09", name = "Ponte_RioSulOeste",      kind = "MonumentalBridge",  x = -1400, z = 5700,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_10", name = "Torre_EstuarioSul",      kind = "Watchtower",        x = -1200, z = 8600,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_11", name = "Ruinas_AquedutoSW",      kind = "AncientRuins",      x = -3800, z = 5800,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_12", name = "Propriedade_ErmitaoSW",  kind = "IsolatedHomestead", x = -6200, z = 4200,  tile = "Tile_SW", allowSteep = false },
	{ id = "SW_13", name = "Obelisco_MargemSul",     kind = "ObeliskMonument",   x = -2400, z = 6800,  tile = "Tile_SW", allowSteep = false },

	-- TILE SE (13 estruturas)
	{ id = "SE_01", name = "Ponte_ConfluenciaLeste", kind = "MonumentalBridge",  x = 2100,  z = 2400,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_02", name = "Propriedade_PradoLeste", kind = "IsolatedHomestead", x = 3600,  z = 2800,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_03", name = "Torre_HorizonteSE",      kind = "Watchtower",        x = 7800,  z = 1400,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_04", name = "Ruinas_SavanaLeste",     kind = "AncientRuins",      x = 8400,  z = 3800,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_05", name = "Santuario_VentoSE",      kind = "Sanctuary",         x = 6600,  z = 4800,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_06", name = "Obelisco_EstrelaSul",    kind = "ObeliskMonument",   x = 8200,  z = 6800,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_07", name = "Propriedade_CamposSE",   kind = "IsolatedHomestead", x = 6200,  z = 7800,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_08", name = "Torre_FronteiraSul",     kind = "Watchtower",        x = 3600,  z = 8400,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_09", name = "Ruinas_CapelaSul",       kind = "AncientRuins",      x = 1200,  z = 7600,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_10", name = "Santuario_BaciaSul",     kind = "Sanctuary",         x = 800,   z = 4600,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_11", name = "Propriedade_ColheitaSE", kind = "IsolatedHomestead", x = 4600,  z = 3600,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_12", name = "Forte_PedraSudeste",     kind = "MountainFort",      x = 7400,  z = 8400,  tile = "Tile_SE", allowSteep = false },
	{ id = "SE_13", name = "Obelisco_CaminhoCampos", kind = "ObeliskMonument",   x = 2200,  z = 3400,  tile = "Tile_SE", allowSteep = false },
}

return WorldConfig
