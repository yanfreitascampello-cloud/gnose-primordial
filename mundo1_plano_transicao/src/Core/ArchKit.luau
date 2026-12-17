--!strict
--[[
	GNOSE PRIMORDIAL — MUNDO 1
	Core/ArchKit.luau
	Biblioteca arquitetônica detalhada (NUNCA caixas ou cubos provisórios).
	Fornece construtores compostos com:
	- Embasamento e fundação escalonada via TopoValidator
	- Paredes com pilastras, cunhais, cornijas, vigas de madeira ou contrafortes
	- Telhados inclinados de duas águas (WedgePart), mansardas, cúpulas e pináculos
	- Janelas com molduras e vidro discreto, portas recuadas com batente e degraus
	- Catedrais monumentais, torres-farol, muralhas com ameias, pontes em arco,
	  escadarias funcionais, praças, fontes, estátuas monumentais e lanternas.
]]

local WorldConfig = require(script.Parent.WorldConfig)
local TerrainMath = require(script.Parent.TerrainMath)
local TopoValidator = require(script.Parent.TopoValidator)
local WorkspaceOrganizer = require(script.Parent.WorkspaceOrganizer)

local ArchKit = {}
local P = WorldConfig.Palette

export type HouseStyle = {
	wallColor: Color3,
	wallMaterial: Enum.Material,
	trimColor: Color3,
	roofColor: Color3,
	roofMaterial: Enum.Material,
	windowColor: Color3,
	halfTimber: boolean?,
	buttresses: boolean?,
	octagonalCap: boolean?,
	balcony: boolean?,
	chimney: boolean?,
}

-- Helpers básicos de construção ancorada
function ArchKit.Part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if transparency then
		p.Transparency = transparency
	end
	p.Parent = parent
	return p
end

function ArchKit.Wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = mat
	w.Parent = parent
	return w
end

function ArchKit.Cylinder(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transparency: number?): Part
	local c = ArchKit.Part(parent, name, size, cf, color, mat, transparency)
	c.Shape = Enum.PartType.Cylinder
	return c
end

function ArchKit.AddLantern(parent: Instance, pos: Vector3, height: number?, isSpiritTint: boolean?)
	local h = height or 11
	local model = Instance.new("Model")
	model.Name = "StreetLantern"

	ArchKit.Part(model, "Base", Vector3.new(2.2, 2.0, 2.2), CFrame.new(pos + Vector3.new(0, 1, 0)), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "Post", Vector3.new(0.7, h, 0.7), CFrame.new(pos + Vector3.new(0, 2 + h * 0.5, 0)), P.IronDark, Enum.Material.Metal)
	ArchKit.Part(model, "Arm", Vector3.new(0.45, 0.45, 2.4), CFrame.new(pos + Vector3.new(0, 2 + h - 0.4, 1.0)), P.IronDark, Enum.Material.Metal)

	local glowColor = if isSpiritTint then P.WindowSpirit else P.LanternWarm
	local bulb = ArchKit.Part(model, "LanternGlow", Vector3.new(1.1, 1.6, 1.1), CFrame.new(pos + Vector3.new(0, 2 + h - 1.3, 2.0)), glowColor, Enum.Material.SmoothPlastic, 0.15)
	bulb.CanCollide = false
	bulb.CanTouch = false
	bulb.CanQuery = false

	-- Luz quente/fria discreta (sem neon estourado)
	local pl = Instance.new("PointLight")
	pl.Color = glowColor
	pl.Brightness = 0.85
	pl.Range = 28
	pl.Shadows = false
	pl.Parent = bulb

	ArchKit.Part(model, "Cap", Vector3.new(1.7, 0.5, 1.7), CFrame.new(pos + Vector3.new(0, 2 + h - 0.35, 2.0)), P.IronDark, Enum.Material.Metal)
	model.Parent = parent
end

-- Telhado de duas águas com beirais e cumeeira
function ArchKit.BuildGableRoof(parent: Instance, baseCF: CFrame, width: number, depth: number, roofH: number, roofColor: Color3, roofMat: Enum.Material)
	local overhangX = 2.6
	local overhangZ = 2.2
	local halfW = (width + overhangX) * 0.5
	local fullD = depth + overhangZ

	-- Água esquerda e direita usando WedgePart
	ArchKit.Wedge(parent, "RoofSlope_L", Vector3.new(fullD, roofH, halfW),
		baseCF * CFrame.new(-halfW * 0.5, roofH * 0.5, 0) * CFrame.Angles(0, math.pi * 0.5, 0), roofColor, roofMat)
	ArchKit.Wedge(parent, "RoofSlope_R", Vector3.new(fullD, roofH, halfW),
		baseCF * CFrame.new(halfW * 0.5, roofH * 0.5, 0) * CFrame.Angles(0, -math.pi * 0.5, 0), roofColor, roofMat)

	-- Cumeeira superior de acabamento
	ArchKit.Part(parent, "RoofRidge", Vector3.new(1.2, 1.1, fullD + 0.6),
		baseCF * CFrame.new(0, roofH + 0.1, 0), P.StoneDark, Enum.Material.Slate)
end

-- Constrói um edifício/residência detalhado com validação topográfica obrigatória
function ArchKit.BuildDetailedBuilding(
	parent: Instance,
	name: string,
	centerXZ: Vector3,
	yawRad: number,
	width: number,
	depth: number,
	stories: number,
	style: HouseStyle,
	opts: TopoValidator.ValidationOptions?
): (Model?, TopoValidator.PlacementAnalysis)
	local validPos, analysis = TopoValidator.FindValidPlacement(name, centerXZ, yawRad, width, depth, opts, 80)
	if not validPos or not analysis.approved then
		return nil, analysis
	end

	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, width, depth)

	local floorY = analysis.recommendedFloorY
	if (analysis.class == "Classe2_EncostaModerada" or analysis.class == "Classe3_EncostaIngreme") and (opts == nil or opts.preparePlateau ~= false) then
		TopoValidator.PrepareTerrainPlateau(validPos, yawRad, width, depth, floorY, Enum.Material.Cobblestone)
	end

	local model = Instance.new("Model")
	model.Name = name

	-- Fundação escalonada / muro de contenção até abaixo do terreno mínimo
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, yawRad, width, depth, floorY, analysis.foundationBottomY, P.StoneDark)

	local storyH = 12
	local totalWallH = stories * storyH
	local originCF = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, yawRad, 0)

	-- Corpo principal por pavimento (com cornijas e pilastras entre andares)
	for s = 1, stories do
		local yMid = (s - 0.5) * storyH
		local inset = if s > 1 then 0.4 else 0
		local sw = width - inset * 2
		local sd = depth - inset * 2
		local mat = if s == 1 then Enum.Material.Cobblestone else style.wallMaterial
		local col = if s == 1 then style.wallColor:Lerp(P.StoneDark, 0.22) else style.wallColor

		ArchKit.Part(model, "Story_" .. s, Vector3.new(sw, storyH, sd), originCF * CFrame.new(0, yMid, 0), col, mat)

		-- Cornija entre pavimentos
		ArchKit.Part(model, "Trim", Vector3.new(sw + 1.4, 1.0, sd + 1.4), originCF * CFrame.new(0, s * storyH - 0.3, 0), style.trimColor, Enum.Material.Slate)

		-- Cunhais / pilastras nas 4 esquinas
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				ArchKit.Part(model, "Pilaster", Vector3.new(1.8, storyH, 1.8),
					originCF * CFrame.new(sx * (sw * 0.5), yMid, sz * (sd * 0.5)), style.trimColor, Enum.Material.Slate)
			end
		end

		-- Enxaimel (vigas de madeira aparentes em vilarejos/bairros antigos)
		if style.halfTimber and s >= 2 then
			for xOff = -sw * 0.3, sw * 0.3, math.max(8, sw * 0.3) do
				ArchKit.Part(model, "Trim", Vector3.new(0.8, storyH, sd + 0.5), originCF * CFrame.new(xOff, yMid, 0), P.WoodDark, Enum.Material.Wood)
			end
		end

		-- Janelas emolduradas na frente (+Z) e fundo (-Z)
		local winCount = math.max(2, math.floor(sw / 10))
		for i = 1, winCount do
			local wx = -sw * 0.36 + (i - 1) * (sw * 0.72 / math.max(1, winCount - 1))
			if not (s == 1 and math.abs(wx) < 4.5) then
				for _, side in ipairs({ 1, -1 }) do
					local wz = side * (sd * 0.5 + 0.15)
					-- Moldura de pedra
					ArchKit.Part(model, "Trim", Vector3.new(3.6, 5.2, 0.6), originCF * CFrame.new(wx, yMid + 0.6, wz), style.trimColor, Enum.Material.Slate)
					-- Vidraça discreta
					ArchKit.Part(model, "WindowGlass", Vector3.new(2.6, 4.2, 0.75), originCF * CFrame.new(wx, yMid + 0.6, wz), style.windowColor, Enum.Material.Glass, 0.25)
					-- Peitoril
					ArchKit.Part(model, "Trim", Vector3.new(4.2, 0.6, 1.2), originCF * CFrame.new(wx, yMid - 2.1, wz + side * 0.2), P.StoneDark, Enum.Material.Slate)
				end
			end
		end
	end

	-- Portal frontal detalhado (+Z) com arco, batente e degraus
	local doorZ = depth * 0.5
	ArchKit.Part(model, "DoorFrame", Vector3.new(7.4, 9.6, 1.4), originCF * CFrame.new(0, 4.8, doorZ + 0.2), style.trimColor, Enum.Material.Slate)
	ArchKit.Part(model, "DoorWood", Vector3.new(5.4, 8.2, 0.8), originCF * CFrame.new(0, 4.1, doorZ + 0.1), P.WoodDark, Enum.Material.WoodPlanks)
	ArchKit.Part(model, "DoorCanopy", Vector3.new(8.6, 1.0, 3.6), originCF * CFrame.new(0, 9.8, doorZ + 1.4), style.roofColor, style.roofMaterial)
	-- Degraus de entrada descendo até o terreno da frente
	for stepIdx = 1, 3 do
		ArchKit.Part(model, "EntryStep_" .. stepIdx, Vector3.new(8.0 + stepIdx * 0.8, 0.9, 1.6),
			originCF * CFrame.new(0, 0.45 - (stepIdx - 1) * 0.75, doorZ + 1.2 + (stepIdx - 1) * 1.4), P.StoneMid, Enum.Material.Cobblestone)
	end

	-- Varanda opcional no 2º pavimento
	if style.balcony and stories >= 2 then
		ArchKit.Part(model, "BalconySlab", Vector3.new(width * 0.52, 0.9, 4.2), originCF * CFrame.new(0, storyH + 0.3, doorZ + 2.0), style.trimColor, Enum.Material.Slate)
		ArchKit.Part(model, "BalconyRail", Vector3.new(width * 0.52, 2.8, 0.6), originCF * CFrame.new(0, storyH + 2.1, doorZ + 3.9), P.IronDark, Enum.Material.Metal)
	end

	-- Contrafortes laterais (estilo montanhês / ancestral)
	if style.buttresses then
		for _, sx in ipairs({ -1, 1 }) do
			for _, lz in ipairs({ -depth * 0.28, depth * 0.28 }) do
				ArchKit.Wedge(model, "Buttress", Vector3.new(2.2, totalWallH * 0.75, 4.2),
					originCF * CFrame.new(sx * (width * 0.5 + 2.1), totalWallH * 0.375, lz) * CFrame.Angles(0, sx > 0 and -math.pi * 0.5 or math.pi * 0.5, 0),
					style.trimColor, Enum.Material.Slate)
			end
		end
	end

	-- Telhado detalhado
	local roofBaseCF = originCF * CFrame.new(0, totalWallH, 0)
	if style.octagonalCap then
		-- Cobertura escalonada monolítica (Cidade das Terras Antigas)
		ArchKit.Part(model, "RoofTier1", Vector3.new(width + 1.6, 2.4, depth + 1.6), roofBaseCF * CFrame.new(0, 1.2, 0), style.roofColor, style.roofMaterial)
		ArchKit.Part(model, "RoofTier2", Vector3.new(width * 0.76, 3.2, depth * 0.76), roofBaseCF * CFrame.new(0, 4.0, 0), style.trimColor, Enum.Material.Slate)
		ArchKit.Part(model, "RoofCrown", Vector3.new(width * 0.44, 4.0, depth * 0.44), roofBaseCF * CFrame.new(0, 7.6, 0), style.roofColor, Enum.Material.Basalt)
	else
		ArchKit.BuildGableRoof(model, roofBaseCF, width, depth, math.clamp(width * 0.32, 7, 16), style.roofColor, style.roofMaterial)
	end

	-- Chaminé opcional
	if style.chimney ~= false then
		ArchKit.Part(model, "Chimney", Vector3.new(3.2, 12, 3.2),
			roofBaseCF * CFrame.new(width * 0.26, 6, -depth * 0.2), P.StoneDark, Enum.Material.Brick)
		ArchKit.Part(model, "ChimneyCap", Vector3.new(4.0, 0.9, 4.0),
			roofBaseCF * CFrame.new(width * 0.26, 12.2, -depth * 0.2), P.StoneMid, Enum.Material.Slate)
	end

	model.PrimaryPart = model:FindFirstChild("FoundationPlinth") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model, analysis
end

-- Constrói uma Torre Monumental / Torre-Farol visível à longa distância (com pináculo e anéis de observação)
function ArchKit.BuildMonumentalTower(
	parent: Instance,
	name: string,
	centerXZ: Vector3,
	baseWidth: number,
	height: number,
	stoneColor: Color3,
	roofColor: Color3,
	isLandmark: boolean,
	opts: TopoValidator.ValidationOptions?
): (Model?, TopoValidator.PlacementAnalysis)
	local validPos, analysis = TopoValidator.FindValidPlacement(name, centerXZ, 0, baseWidth, baseWidth, opts, 96)
	if not validPos or not analysis.approved then
		return nil, analysis
	end

	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, baseWidth, baseWidth)

	local floorY = analysis.recommendedFloorY
	local model = Instance.new("Model")
	model.Name = name

	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, 0, baseWidth + 4, baseWidth + 4, floorY, analysis.foundationBottomY, P.StoneDark)

	local originCF = CFrame.new(validPos.X, floorY, validPos.Z)

	-- 3 segmentos telescópicos com cornijas e contrafortes
	local seg1H = height * 0.42
	local seg2H = height * 0.33
	local seg3H = height * 0.25

	ArchKit.Part(model, "TowerBase", Vector3.new(baseWidth, seg1H, baseWidth), originCF * CFrame.new(0, seg1H * 0.5, 0), stoneColor, Enum.Material.Cobblestone)
	ArchKit.Part(model, "Collar1", Vector3.new(baseWidth + 3.2, 2.2, baseWidth + 3.2), originCF * CFrame.new(0, seg1H, 0), P.StoneDark, Enum.Material.Slate)

	-- Contrafortes na base
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "TowerButtress", Vector3.new(baseWidth * 0.28, seg1H * 0.65, 8),
			originCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, seg1H * 0.325, baseWidth * 0.5 + 4), P.StoneDark, Enum.Material.Slate)
	end

	local w2 = baseWidth * 0.82
	ArchKit.Part(model, "TowerMid", Vector3.new(w2, seg2H, w2), originCF * CFrame.new(0, seg1H + seg2H * 0.5, 0), stoneColor:Lerp(P.StoneLight, 0.1), Enum.Material.Slate)
	ArchKit.Part(model, "Collar2", Vector3.new(w2 + 3.5, 2.4, w2 + 3.5), originCF * CFrame.new(0, seg1H + seg2H, 0), P.StoneDark, Enum.Material.Slate)

	local w3 = baseWidth * 0.68
	local topY = seg1H + seg2H
	ArchKit.Part(model, "TowerBelfry", Vector3.new(w3, seg3H, w3), originCF * CFrame.new(0, topY + seg3H * 0.5, 0), stoneColor:Lerp(P.StoneLight, 0.18), Enum.Material.Brick)

	-- Janelas lancetas verticais nas 4 faces do campanário
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		local faceCF = originCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, topY + seg3H * 0.5, w3 * 0.5 + 0.2)
		ArchKit.Part(model, "Trim", Vector3.new(w3 * 0.36, seg3H * 0.62, 0.8), faceCF, P.StoneDark, Enum.Material.Slate)
		ArchKit.Part(model, "WindowGlass", Vector3.new(w3 * 0.24, seg3H * 0.52, 0.9), faceCF, P.WindowSpirit, Enum.Material.Glass, 0.2)
	end

	-- Coroa de ameias + pináculo piramidal em 4 cunhas
	local crownY = topY + seg3H
	ArchKit.Part(model, "CrownPlatform", Vector3.new(w3 + 5, 2.5, w3 + 5), originCF * CFrame.new(0, crownY + 1.25, 0), P.StoneDark, Enum.Material.Slate)
	local spireH = math.clamp(height * 0.28, 28, 95)
	for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
		ArchKit.Wedge(model, "SpireFace", Vector3.new(w3 * 0.88, spireH, w3 * 0.44),
			originCF * CFrame.Angles(0, ang, 0) * CFrame.new(0, crownY + 2.5 + spireH * 0.5, w3 * 0.22), roofColor, Enum.Material.Slate)
	end
	-- Agulha final de ferro/bronze
	ArchKit.Part(model, "SpireNeedle", Vector3.new(1.4, spireH * 0.38, 1.4),
		originCF * CFrame.new(0, crownY + 2.5 + spireH + spireH * 0.16, 0), P.BronzeAged, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("TowerBase") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, isLandmark, false)
	return model, analysis
end

-- Constrói uma Catedral Monumental (nave central, transepto, torres gêmeas, contrafortes, rosácea e pináculo)
function ArchKit.BuildCathedral(
	parent: Instance,
	name: string,
	centerXZ: Vector3,
	yawRad: number,
	scale: number,
	stoneColor: Color3,
	roofColor: Color3,
	opts: TopoValidator.ValidationOptions?
): (Model?, TopoValidator.PlacementAnalysis)
	local w = 110 * scale
	local d = 170 * scale
	local validPos, analysis = TopoValidator.FindValidPlacement(name, centerXZ, yawRad, w, d, opts, 120)
	if not validPos or not analysis.approved then
		return nil, analysis
	end

	TopoValidator.RegisterFootprint(name, validPos.X, validPos.Z, w, d)
	local floorY = analysis.recommendedFloorY
	TopoValidator.PrepareTerrainPlateau(validPos, yawRad, w, d, floorY, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = name
	TopoValidator.BuildFoundationAndRetainingWall(model, validPos, yawRad, w + 8, d + 8, floorY, analysis.foundationBottomY, P.StoneDark)

	local cf = CFrame.new(validPos.X, floorY, validPos.Z) * CFrame.Angles(0, yawRad, 0)
	local naveW = 54 * scale
	local naveH = 68 * scale
	local naveD = 152 * scale

	-- Nave central + transepto cruzado
	ArchKit.Part(model, "MainNave", Vector3.new(naveW, naveH, naveD), cf * CFrame.new(0, naveH * 0.5, 0), stoneColor, Enum.Material.Cobblestone)
	ArchKit.Part(model, "Transept", Vector3.new(w, naveH * 0.88, 44 * scale), cf * CFrame.new(0, naveH * 0.44, -12 * scale), stoneColor, Enum.Material.Cobblestone)
	ArchKit.BuildGableRoof(model, cf * CFrame.new(0, naveH, 0), naveW, naveD, 26 * scale, roofColor, Enum.Material.Slate)

	-- Contrafortes góticos ao longo das laterais da nave
	for i = -3, 3 do
		local bz = i * 20 * scale
		for _, sx in ipairs({ -1, 1 }) do
			ArchKit.Wedge(model, "FlyingButtress", Vector3.new(5 * scale, naveH * 0.82, 16 * scale),
				cf * CFrame.new(sx * (naveW * 0.5 + 8 * scale), naveH * 0.41, bz) * CFrame.Angles(0, sx > 0 and -math.pi * 0.5 or math.pi * 0.5, 0),
				P.StoneDark, Enum.Material.Slate)
			-- Vitral lateral
			ArchKit.Part(model, "WindowGlass", Vector3.new(0.9, 26 * scale, 7 * scale),
				cf * CFrame.new(sx * (naveW * 0.5 + 0.2), naveH * 0.56, bz + 10 * scale), P.WindowSpirit, Enum.Material.Glass, 0.2)
		end
	end

	-- Duas torres frontais monumentais (+Z)
	local towerH = 165 * scale
	local towerW = 28 * scale
	for _, sx in ipairs({ -1, 1 }) do
		local tcf = cf * CFrame.new(sx * (naveW * 0.5 + 4 * scale), 0, naveD * 0.5 - 14 * scale)
		ArchKit.Part(model, "FrontTower", Vector3.new(towerW, towerH, towerW), tcf * CFrame.new(0, towerH * 0.5, 0), stoneColor:Lerp(P.StoneDark, 0.1), Enum.Material.Slate)
		ArchKit.Part(model, "TowerCrown", Vector3.new(towerW + 4, 3 * scale, towerW + 4), tcf * CFrame.new(0, towerH, 0), P.StoneDark, Enum.Material.Slate)
		-- Pináculo da torre
		local spH = 54 * scale
		for _, ang in ipairs({ 0, math.pi * 0.5, math.pi, math.pi * 1.5 }) do
			ArchKit.Wedge(model, "TowerSpire", Vector3.new(towerW * 0.86, spH, towerW * 0.43),
				tcf * CFrame.Angles(0, ang, 0) * CFrame.new(0, towerH + 1.5 * scale + spH * 0.5, towerW * 0.215), roofColor, Enum.Material.Slate)
		end
	end

	-- Rosácea e Portal Monumental frontal (+Z)
	ArchKit.Cylinder(model, "RoseWindowFrame", Vector3.new(2.2, 22 * scale, 22 * scale),
		cf * CFrame.new(0, naveH * 0.65, naveD * 0.5 + 0.5) * CFrame.Angles(0, math.pi * 0.5, 0), P.StoneDark, Enum.Material.Slate)
	ArchKit.Cylinder(model, "WindowGlass", Vector3.new(2.5, 17 * scale, 17 * scale),
		cf * CFrame.new(0, naveH * 0.65, naveD * 0.5 + 0.6) * CFrame.Angles(0, math.pi * 0.5, 0), P.WindowAmber, Enum.Material.Glass, 0.2)

	ArchKit.Part(model, "GrandPortal", Vector3.new(22 * scale, 26 * scale, 6 * scale),
		cf * CFrame.new(0, 13 * scale, naveD * 0.5 + 2.5 * scale), P.StoneDark, Enum.Material.Slate)
	ArchKit.Part(model, "PortalDoor", Vector3.new(14 * scale, 20 * scale, 2 * scale),
		cf * CFrame.new(0, 10 * scale, naveD * 0.5 + 4.5 * scale), P.WoodDark, Enum.Material.WoodPlanks)

	-- Escadaria monumental frontal
	for step = 1, 6 do
		ArchKit.Part(model, "CathedralStep_" .. step, Vector3.new((34 + step * 3) * scale, 1.4, 3.2 * scale),
			cf * CFrame.new(0, 0.7 - (step - 1) * 0.7, naveD * 0.5 + (6 + step * 3.0) * scale), P.StoneLight, Enum.Material.Cobblestone)
	end

	-- Pináculo central no cruzamento do transepto (visível de todo o horizonte!)
	local crossSpireBase = cf * CFrame.new(0, naveH + 18 * scale, -12 * scale)
	ArchKit.Part(model, "CrossingTower", Vector3.new(22 * scale, 72 * scale, 22 * scale), crossSpireBase * CFrame.new(0, 36 * scale, 0), stoneColor, Enum.Material.Slate)
	ArchKit.Part(model, "CrossingNeedle", Vector3.new(3 * scale, 64 * scale, 3 * scale), crossSpireBase * CFrame.new(0, 102 * scale, 0), P.BronzeAged, Enum.Material.Metal)

	model.PrimaryPart = model:FindFirstChild("MainNave") :: BasePart?
	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, true, false)
	return model, analysis
end

-- Constrói muralha segmentada acompanhando o relevo real (sem atravessar montanhas nem flutuar)
function ArchKit.BuildWallRing(
	parent: Instance,
	name: string,
	points: { Vector3 },
	wallHeight: number,
	wallThickness: number,
	stoneColor: Color3,
	gateIndices: { [number]: boolean }?
)
	local model = Instance.new("Model")
	model.Name = name
	local gates = gateIndices or {}

	for i = 1, #points do
		local a = points[i]
		local b = points[(i % #points) + 1]
		local vec = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local totalLen = vec.Magnitude
		local segLen = 28
		local segCount = math.max(1, math.ceil(totalLen / segLen))
		local yaw = math.atan2(vec.X, vec.Z)

		for s = 0, segCount - 1 do
			local t0 = s / segCount
			local t1 = (s + 1) / segCount
			local midX = a.X + (b.X - a.X) * ((t0 + t1) * 0.5)
			local midZ = a.Z + (b.Z - a.Z) * ((t0 + t1) * 0.5)
			local len = totalLen / segCount

			-- Consulta elevação real nas duas pontas do segmento
			local yA = TerrainMath.SamplePoint(a.X + (b.X - a.X) * t0, a.Z + (b.Z - a.Z) * t0)
			local yB = TerrainMath.SamplePoint(a.X + (b.X - a.X) * t1, a.Z + (b.Z - a.Z) * t1)
			local minY = math.min(yA, yB) - 10
			local topY = math.max(yA, yB) + wallHeight
			local h = topY - minY

			local isGateMid = gates[i] and (s == math.floor(segCount / 2))
			local segCF = CFrame.new(midX, minY + h * 0.5, midZ) * CFrame.Angles(0, yaw, 0)

			if isGateMid then
				-- Portal fortificado com vão livre navegável e torres gêmeas
				local archTopH = math.max(10, wallHeight * 0.42)
				ArchKit.Part(model, "GateLintel", Vector3.new(wallThickness + 4, archTopH, len + 2),
					CFrame.new(midX, topY - archTopH * 0.5, midZ) * CFrame.Angles(0, yaw, 0), P.StoneDark, Enum.Material.Slate)
				for _, side in ipairs({ -1, 1 }) do
					ArchKit.Part(model, "GateTower", Vector3.new(wallThickness + 10, h + 22, 14),
						CFrame.new(midX, minY + (h + 22) * 0.5, midZ) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, side * (len * 0.5 + 5)),
						stoneColor:Lerp(P.StoneDark, 0.15), Enum.Material.Cobblestone)
				end
			else
				-- Corpo da muralha com fundação contínua abaixo do solo
				ArchKit.Part(model, "WallSegment", Vector3.new(wallThickness, h, len + 1.5), segCF, stoneColor, Enum.Material.Cobblestone)
				-- Parapeito e ameias
				ArchKit.Part(model, "Parapet", Vector3.new(wallThickness + 1.8, 1.8, len + 1.5),
					CFrame.new(midX, topY + 0.9, midZ) * CFrame.Angles(0, yaw, 0), P.StoneDark, Enum.Material.Slate)
				for m = -1, 1 do
					ArchKit.Part(model, "Merlon", Vector3.new(2.2, 3.6, 5.2),
						CFrame.new(midX, topY + 3.2, midZ) * CFrame.Angles(0, yaw, 0) * CFrame.new(wallThickness * 0.42, 0, m * (len * 0.32)),
						stoneColor, Enum.Material.Slate)
				end
			end
		end

		-- Torre de vigia nos vértices da muralha
		local vY = TerrainMath.SamplePoint(a.X, a.Z)
		local tH = wallHeight + 28
		ArchKit.Part(model, "CornerBastion", Vector3.new(wallThickness + 12, tH + 12, wallThickness + 12),
			CFrame.new(a.X, vY - 12 + (tH + 12) * 0.5, a.Z), stoneColor:Lerp(P.StoneDark, 0.15), Enum.Material.Slate)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói uma Ponte Monumental em Arco conectando duas margens com pilares descendo até o leito do rio/desfiladeiro
function ArchKit.BuildMonumentalBridge(
	parent: Instance,
	name: string,
	startPos: Vector3,
	endPos: Vector3,
	width: number,
	stoneColor: Color3
): Model
	local model = Instance.new("Model")
	model.Name = name

	local yA = TerrainMath.SamplePoint(startPos.X, startPos.Z)
	local yB = TerrainMath.SamplePoint(endPos.X, endPos.Z)
	local deckBaseY = math.max(yA, yB) + 8
	local vec = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z)
	local span = vec.Magnitude
	local yaw = math.atan2(vec.X, vec.Z)
	local midX = (startPos.X + endPos.X) * 0.5
	local midZ = (startPos.Z + endPos.Z) * 0.5

	local segCount = math.max(6, math.ceil(span / 24))
	local segLen = span / segCount

	for s = 0, segCount - 1 do
		local tMid = (s + 0.5) / segCount
		-- Arco suave elevado no centro da ponte
		local archLift = math.sin(tMid * math.pi) * math.clamp(span * 0.06, 4, 24)
		local sx = startPos.X + (endPos.X - startPos.X) * tMid
		local sz = startPos.Z + (endPos.Z - startPos.Z) * tMid
		local sy = (yA + (yB - yA) * tMid) + 4 + archLift
		if sy < deckBaseY - 4 then
			sy = deckBaseY - 4 + archLift
		end

		local cf = CFrame.new(sx, sy, sz) * CFrame.Angles(0, yaw, 0)
		-- Tabuleiro de pedra
		ArchKit.Part(model, "BridgeDeck", Vector3.new(width, 3.0, segLen + 2.5), cf, stoneColor, Enum.Material.Cobblestone)
		-- Guarda-corpos laterais
		for _, side in ipairs({ -1, 1 }) do
			ArchKit.Part(model, "BridgeParapet", Vector3.new(2.0, 4.2, segLen + 2.0),
				cf * CFrame.new(side * (width * 0.5 - 1.0), 3.4, 0), P.StoneDark, Enum.Material.Slate)
		end

		-- Pilares estruturais descendo até 12 studs abaixo do leito real do rio/abismo
		if s % 2 == 0 or s == segCount - 1 then
			local bedY = TerrainMath.SamplePoint(sx, sz)
			local pBottom = bedY - 12
			local pH = math.max(12, sy - 1.5 - pBottom)
			ArchKit.Part(model, "BridgePier", Vector3.new(width * 0.86, pH, 8.0),
				CFrame.new(sx, pBottom + pH * 0.5, sz) * CFrame.Angles(0, yaw, 0), stoneColor:Lerp(P.StoneDark, 0.2), Enum.Material.Slate)
			-- Lanternas nos pilares
			if s % 4 == 0 then
				ArchKit.AddLantern(model, (cf * CFrame.new(width * 0.5 - 1.2, 5.2, 0)).Position, 8, true)
				ArchKit.AddLantern(model, (cf * CFrame.new(-width * 0.5 + 1.2, 5.2, 0)).Position, 8, true)
			end
		end
	end

	-- Cabeceiras maciças de ancoragem nas duas margens (impede ponte desconectada!)
	for _, endPt in ipairs({ { startPos.X, startPos.Z, yA }, { endPos.X, endPos.Z, yB } }) do
		local abH = 26
		ArchKit.Part(model, "BridgeAbutment", Vector3.new(width + 6, abH, 16),
			CFrame.new(endPt[1], endPt[3] + 4 - abH * 0.5, endPt[2]) * CFrame.Angles(0, yaw, 0), P.StoneDark, Enum.Material.Cobblestone)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Constrói uma Praça Monumental com pavimento em pedra, fonte ou estátua ancestral e lanternas
function ArchKit.BuildMonumentalPlaza(parent: Instance, name: string, centerXZ: Vector3, radius: number, hasStatue: boolean, spiritWater: boolean)
	local y = TerrainMath.SamplePoint(centerXZ.X, centerXZ.Z)
	TopoValidator.PrepareTerrainPlateau(centerXZ, 0, radius * 2, radius * 2, y, Enum.Material.Cobblestone)

	local model = Instance.new("Model")
	model.Name = name

	-- Pavimento octogonal/circular escalonado
	ArchKit.Cylinder(model, "PlazaBase", Vector3.new(6, radius * 2, radius * 2),
		CFrame.new(centerXZ.X, y - 2.5, centerXZ.Z) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneMid, Enum.Material.Cobblestone)
	ArchKit.Cylinder(model, "PlazaInner", Vector3.new(1.2, radius * 1.4, radius * 1.4),
		CFrame.new(centerXZ.X, y + 0.6, centerXZ.Z) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Slate)

	if hasStatue then
		-- Pedestal escalonado + Estátua Ancestral Monumental (silhueta esculpida em pedra/bronze)
		ArchKit.Part(model, "Pedestal1", Vector3.new(22, 5, 22), CFrame.new(centerXZ.X, y + 3.5, centerXZ.Z), P.StoneDark, Enum.Material.Slate)
		ArchKit.Part(model, "Pedestal2", Vector3.new(15, 14, 15), CFrame.new(centerXZ.X, y + 13, centerXZ.Z), P.StoneMid, Enum.Material.Cobblestone)
		ArchKit.Part(model, "StatueRobe", Vector3.new(9, 24, 8), CFrame.new(centerXZ.X, y + 32, centerXZ.Z), P.MarblePale, Enum.Material.Limestone)
		ArchKit.Part(model, "StatueShoulders", Vector3.new(13, 6, 7), CFrame.new(centerXZ.X, y + 43, centerXZ.Z), P.MarblePale, Enum.Material.Limestone)
		ArchKit.Part(model, "StatueHead", Vector3.new(5.5, 6.5, 5.5), CFrame.new(centerXZ.X, y + 49, centerXZ.Z), P.MarblePale, Enum.Material.Limestone)
		-- Halo/arco ancestral em bronze atrás da estátua
		ArchKit.Part(model, "StatueStaff", Vector3.new(1.4, 38, 1.4), CFrame.new(centerXZ.X + 7.2, y + 39, centerXZ.Z), P.BronzeAged, Enum.Material.Metal)
	elseif spiritWater then
		-- Fonte Espiritual com água ciano
		ArchKit.Cylinder(model, "FountainBasin", Vector3.new(4.5, 26, 26),
			CFrame.new(centerXZ.X, y + 2.8, centerXZ.Z) * CFrame.Angles(0, 0, math.pi * 0.5), P.StoneLight, Enum.Material.Slate)
		local waterDisc = ArchKit.Cylinder(model, "FountainWater", Vector3.new(3.6, 22, 22),
			CFrame.new(centerXZ.X, y + 3.2, centerXZ.Z) * CFrame.Angles(0, 0, math.pi * 0.5), P.SpiritWater, Enum.Material.Glass, 0.25)
		waterDisc.CanCollide = false
		ArchKit.Part(model, "FountainSpire", Vector3.new(4, 18, 4), CFrame.new(centerXZ.X, y + 10, centerXZ.Z), P.MarblePale, Enum.Material.Limestone)
	end

	-- Anel de colunas e lanternas ao redor da praça
	local count = 8
	for i = 0, count - 1 do
		local ang = (i / count) * math.pi * 2
		local px = centerXZ.X + math.cos(ang) * (radius * 0.82)
		local pz = centerXZ.Z + math.sin(ang) * (radius * 0.82)
		ArchKit.AddLantern(model, Vector3.new(px, y + 0.5, pz), 12, spiritWater)
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

-- Escadaria monumental conectando dois pontos de altitudes diferentes (sem terminar em rocha ou vazio)
function ArchKit.BuildMonumentalStaircase(parent: Instance, name: string, bottomXZ: Vector3, topXZ: Vector3, width: number, stoneColor: Color3)
	local yBot = TerrainMath.SamplePoint(bottomXZ.X, bottomXZ.Z)
	local yTop = TerrainMath.SamplePoint(topXZ.X, topXZ.Z)
	if yTop < yBot then
		bottomXZ, topXZ = topXZ, bottomXZ
		yBot, yTop = yTop, yBot
	end

	local model = Instance.new("Model")
	model.Name = name
	local vec = Vector3.new(topXZ.X - bottomXZ.X, 0, topXZ.Z - bottomXZ.Z)
	local horiz = math.max(12, vec.Magnitude)
	local yaw = math.atan2(vec.X, vec.Z)
	local rise = math.max(4, yTop - yBot)
	local steps = math.clamp(math.ceil(rise / 1.4), 6, 90)
	local stepDepth = horiz / steps
	local stepRise = rise / steps

	for i = 0, steps - 1 do
		local t = (i + 0.5) / steps
		local sx = bottomXZ.X + (topXZ.X - bottomXZ.X) * t
		local sz = bottomXZ.Z + (topXZ.Z - bottomXZ.Z) * t
		local sy = yBot + (i + 1) * stepRise
		local terrainY = TerrainMath.SamplePoint(sx, sz)
		local supportBot = math.min(terrainY, sy - 6) - 4
		local h = math.max(3, sy - supportBot)

		local cf = CFrame.new(sx, supportBot + h * 0.5, sz) * CFrame.Angles(0, yaw, 0)
		ArchKit.Part(model, "StairStep", Vector3.new(width, h, stepDepth + 1.2), cf, stoneColor, Enum.Material.Cobblestone)
		if i % 4 == 0 then
			for _, side in ipairs({ -1, 1 }) do
				ArchKit.Part(model, "StairRail", Vector3.new(2.0, 4.2, stepDepth * 4 + 1.5),
					CFrame.new(sx, sy + 2.1, sz) * CFrame.Angles(0, yaw, 0) * CFrame.new(side * (width * 0.5 + 0.8), 0, 0),
					P.StoneDark, Enum.Material.Slate)
			end
		end
	end

	model.Parent = parent
	WorkspaceOrganizer.OptimizeModel(model, false, false)
	return model
end

return ArchKit
