-- MineManager
-- Builds 20 large themed Islands, each with a generous Safe Zone plaza, tall invisible
-- boundary walls, all 6 physical 3D Shop Booths, a SellZone + archway, a WORLDS selector gate,
-- and a 12x12 pit (7 layers / 28 rows deep) with on-demand per-world block & tough Lucky Block spawning.
-- Island 1 Hub also includes the 6-Egg Pet Hatchery, 8 Player Land Plots, Rebirth Pedestal, and 3D Leaderboard.
-- All 3D BillboardGuis use fixed stud-based sizing (MaxDistance = 85) so text never overlaps or balloons.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local MINE = Config.Mine
local GRID = MINE.GridSize
local BLOCK = MINE.BlockSize
local ROWS = MINE.RowsPerLayer * #Config.Layers
local SURFACE = MINE.SurfaceY
local HALF = GRID * BLOCK / 2 -- 36 studs
local DEPTH = ROWS * BLOCK
local BOTTOM = SURFACE - DEPTH
local WALL = MINE.WallThickness

local TRIM_STONE = Color3.fromRGB(115, 120, 130)
local LADDER_COLOR = Color3.fromRGB(255, 205, 60)

local NEIGHBORS = {
	Vector3.new(1, 0, 0),
	Vector3.new(-1, 0, 0),
	Vector3.new(0, 1, 0),
	Vector3.new(0, -1, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(0, 0, -1),
}

type BlockData = {
	WorldId: number,
	Key: number,
	X: number,
	Row: number,
	Z: number,
	HP: number,
	MaxHP: number,
	Layer: Config.MineLayer,
	BaseColor: Color3,
	IsLucky: boolean,
	IsVein: boolean,
	IsChest: boolean,
}

type WorldState = {
	Def: Config.WorldDef,
	Folder: Folder,
	BlocksFolder: Folder,
	SpawnCFrame: CFrame,
	SellZone: BasePart,
	BlockParts: { [number]: BasePart },
	MinedCells: { [number]: boolean },
	PitSpawned: boolean,
}

export type DamageResult = {
	Broken: boolean,
	Value: number,
	WorldId: number,
	LayerIndex: number,
	LayerName: string,
	HP: number,
	MaxHP: number,
	Position: Vector3,
	Color: Color3,
	IsLucky: boolean,
	IsVein: boolean,
	IsChest: boolean,
}

export type ShopPadEntry = {
	Tab: string,
	Pad: BasePart,
	WorldId: number,
}

export type LandPlotInfo = {
	Index: number,
	Folder: Folder,
	PetsFolder: Folder,
	OwnerLabel: TextLabel,
	CollectPad: BasePart,
	CollectLabel: TextLabel,
	UpgradePad: BasePart,
	UpgradeLabel: TextLabel,
	PetPositions: { Vector3 },
	TeleportCF: CFrame,
	CenterPos: Vector3,
}

export type RaceArenaInfo = {
	Origin: Vector3,
	StartPositions: { CFrame },
	StartGate: BasePart,
	FinishZ: number,
	FinishPart: BasePart,
	SpeedStrips: { BasePart },
}

local MineManager = {}

local worldBuiltEvent = ServerStorage:FindFirstChild("WorldBuilt")
if not worldBuiltEvent then
	worldBuiltEvent = Instance.new("BindableEvent")
	worldBuiltEvent.Name = "WorldBuilt"
	worldBuiltEvent.Parent = ServerStorage
end
local WorldBuiltEvent = worldBuiltEvent :: BindableEvent

local initialized = false
local mapFolder: Folder
local worldStates: { [number]: WorldState } = {}
local blockData: { [BasePart]: BlockData } = {}

local allShopPads: { ShopPadEntry } = {}
local overchargePads: { { Pad: BasePart, WorldId: number } } = {}
local airPockets: { [number]: { Vector3 } } = {}
local worldGates: { BasePart } = {}
local eggZones: { [string]: BasePart } = {}
local landPlots: { LandPlotInfo } = {}
local watchtowerBoards: { { Title: TextLabel, Sub: TextLabel, Beacon: BasePart } } = {}
local watchtowerOverride = false
local raceArena: RaceArenaInfo
local rebirthZone: BasePart
local leaderboardSurface: SurfaceGui
local currentLuckyChance = Config.SpecialEvents.Normal.LuckyChance

----------------------------------------------------------------------
-- Geometry & Stud-Based Sign Helpers
----------------------------------------------------------------------
local function cellKey(x: number, row: number, z: number): number
	return x + (z - 1) * GRID + (row - 1) * GRID * GRID
end

local function inBounds(x: number, row: number, z: number): boolean
	return x >= 1 and x <= GRID and z >= 1 and z <= GRID and row >= 1 and row <= ROWS
end

local function cellCenter(origin: Vector3, x: number, row: number, z: number): Vector3
	return origin + Vector3.new(-HALF + (x - 0.5) * BLOCK, SURFACE - (row - 0.5) * BLOCK, -HALF + (z - 0.5) * BLOCK)
end

local function makeBox(
	name: string,
	origin: Vector3,
	x1: number,
	y1: number,
	z1: number,
	x2: number,
	y2: number,
	z2: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local minV = Vector3.new(math.min(x1, x2), math.min(y1, y2), math.min(z1, z2))
	local maxV = Vector3.new(math.max(x1, x2), math.max(y1, y2), math.max(z1, z2))
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = maxV - minV
	part.Position = origin + (minV + maxV) / 2
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makePartCF(
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Fixed stud-based BillboardGui (never balloons in size at distance; MaxDistance = 85)
local function addStudSign(
	parent: BasePart,
	text: string,
	color: Color3,
	yOffset: number,
	widthStuds: number,
	heightStuds: number
): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(widthStuds, 0, heightStuds, 0)
	bb.StudsOffset = Vector3.new(0, yOffset, 0)
	bb.MaxDistance = 85
	bb.LightInfluence = 0
	bb.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextScaled = true
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.TextStrokeTransparency = 0
	lbl.Parent = bb
	return lbl
end

local function makeLadder(name: string, origin: Vector3, x: number, z: number, parent: Instance)
	local height = DEPTH + 4
	local truss = Instance.new("TrussPart")
	truss.Name = name
	truss.Anchored = true
	truss.Size = Vector3.new(2, height, 2)
	truss.Position = origin + Vector3.new(x, BOTTOM + height / 2, z)
	truss.Color = LADDER_COLOR
	truss.Material = Enum.Material.Metal
	truss.Parent = parent
end

----------------------------------------------------------------------
-- Reusable Structures: Booth, SellZone, World Gate, Egg Pedestal, Land Plot
----------------------------------------------------------------------
local function buildShopBooth(
	tabName: string,
	title: string,
	accent: Color3,
	basePos: Vector3,
	lookTarget: Vector3,
	parent: Instance
): BasePart
	local booth = Instance.new("Folder")
	booth.Name = tabName .. "Booth"
	booth.Parent = parent

	local cf = CFrame.lookAt(basePos, Vector3.new(lookTarget.X, basePos.Y, lookTarget.Z))

	-- Stepped stone foundation + detailed back wall with display shelves
	makePartCF("Base", Vector3.new(15.2, 0.8, 11.2), cf * CFrame.new(0, 0.4, 0), TRIM_STONE, Enum.Material.Cobblestone, booth)
	makePartCF("InnerFloor", Vector3.new(13.6, 0.3, 9.6), cf * CFrame.new(0, 0.9, 0), Color3.fromRGB(72, 78, 92), Enum.Material.SmoothPlastic, booth)
	makePartCF("BackWall", Vector3.new(13.2, 8.2, 1.0), cf * CFrame.new(0, 4.9, 4.4), Color3.fromRGB(36, 42, 56), Enum.Material.SmoothPlastic, booth)
	makePartCF("Shelf", Vector3.new(10.6, 0.35, 1.4), cf * CFrame.new(0, 5.2, 3.2), Color3.fromRGB(110, 78, 50), Enum.Material.WoodPlanks, booth)
	-- Decorative sample props on the shop shelf
	makePartCF("DisplayProp1", Vector3.new(1.5, 1.5, 1.5), cf * CFrame.new(-3.2, 6.1, 3.2) * CFrame.Angles(0, math.rad(25), 0), accent, Enum.Material.Neon, booth)
	makePartCF("DisplayProp2", Vector3.new(1.8, 1.2, 1.2), cf * CFrame.new(0, 6.0, 3.2), Color3.fromRGB(255, 215, 65), Enum.Material.Metal, booth)
	makePartCF("DisplayProp3", Vector3.new(1.4, 1.6, 1.4), cf * CFrame.new(3.2, 6.2, 3.2) * CFrame.Angles(0, math.rad(-20), 0), accent:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Glass, booth)

	-- Polished wooden counter with marble top & side trim
	makePartCF("Counter", Vector3.new(12.2, 3.3, 2.3), cf * CFrame.new(0, 2.5, -1.6), Color3.fromRGB(108, 76, 48), Enum.Material.WoodPlanks, booth)
	makePartCF("CounterTop", Vector3.new(12.8, 0.38, 2.9), cf * CFrame.new(0, 4.3, -1.6), Color3.fromRGB(230, 236, 245), Enum.Material.Marble, booth)
	makePartCF("CounterGlow", Vector3.new(11.8, 0.28, 0.25), cf * CFrame.new(0, 2.6, -2.8), accent, Enum.Material.Neon, booth)

	for _, sx in { -6.0, 6.0 } do
		for _, sz in { -4.0, 4.0 } do
			makePartCF("PostFoot", Vector3.new(1.5, 0.8, 1.5), cf * CFrame.new(sx, 1.2, sz), Color3.fromRGB(78, 86, 102), Enum.Material.Metal, booth)
			makePartCF("Post", Vector3.new(0.95, 8.6, 0.95), cf * CFrame.new(sx, 5.4, sz), Color3.fromRGB(52, 58, 72), Enum.Material.Metal, booth)
		end
	end

	-- Roof + Colorful Striped Awning Canopy + Warm Interior Shop Light
	makePartCF("Roof", Vector3.new(15.8, 1.1, 11.8), cf * CFrame.new(0, 9.8, 0), Color3.fromRGB(28, 34, 48), Enum.Material.SmoothPlastic, booth)
	for sIdx = -2, 2 do
		local stripeCol = (sIdx % 2 == 0) and accent or Color3.fromRGB(240, 244, 252)
		makePartCF("AwningStripe", Vector3.new(2.9, 0.45, 3.4), cf * CFrame.new(sIdx * 3.0, 8.6, -6.4) * CFrame.Angles(math.rad(-22), 0, 0), stripeCol, Enum.Material.SmoothPlastic, booth)
	end
	local trim = makePartCF("RoofNeon", Vector3.new(16.0, 0.48, 0.5), cf * CFrame.new(0, 9.6, -5.9), accent, Enum.Material.Neon, booth)
	local shopLight = Instance.new("PointLight")
	shopLight.Color = Color3.fromRGB(255, 242, 215)
	shopLight.Range = 22
	shopLight.Brightness = 1.2
	shopLight.Parent = trim

	-- Framed Glowing Shop Pad
	makePartCF("PadFrame", Vector3.new(11.4, 0.45, 7.0), cf * CFrame.new(0, 0.22, -7.6), Color3.fromRGB(40, 46, 62), Enum.Material.Metal, booth)
	local pad = makePartCF("ShopPad_" .. tabName, Vector3.new(10.5, 0.65, 6.2), cf * CFrame.new(0, 0.34, -7.6), accent, Enum.Material.Neon, booth)
	pad.CanTouch = true

	addStudSign(trim, title, accent:Lerp(Color3.new(1, 1, 1), 0.35), 3.0, 12.5, 2.8)
	return pad
end

local function buildSellZone(pos: Vector3, parent: Instance): BasePart
	local pad = Instance.new("Part")
	pad.Name = "SellZone"
	pad.Anchored = true
	pad.CanCollide = true
	pad.CanTouch = true
	pad.Size = Vector3.new(16, 0.8, 16)
	pad.Position = pos + Vector3.new(0, 0.4, 0)
	pad.Color = Color3.fromRGB(40, 255, 90)
	pad.Material = Enum.Material.Neon
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.Parent = parent

	makePartCF("SellPillarL", Vector3.new(1.5, 11, 1.5), CFrame.new(pos + Vector3.new(-8.4, 5.5, 0)), Color3.fromRGB(40, 48, 60), Enum.Material.Metal, parent)
	makePartCF("SellPillarR", Vector3.new(1.5, 11, 1.5), CFrame.new(pos + Vector3.new(8.4, 5.5, 0)), Color3.fromRGB(40, 48, 60), Enum.Material.Metal, parent)
	makePartCF("SellArchTop", Vector3.new(19, 1.6, 2.0), CFrame.new(pos + Vector3.new(0, 11.6, 0)), Color3.fromRGB(32, 38, 52), Enum.Material.SmoothPlastic, parent)
	makePartCF("SellArchNeon", Vector3.new(18, 0.5, 2.3), CFrame.new(pos + Vector3.new(0, 10.9, 0)), Color3.fromRGB(65, 255, 115), Enum.Material.Neon, parent)

	addStudSign(pad, "SELL $", Color3.fromRGB(120, 255, 140), 13.5, 12, 3.2)
	return pad
end

local function buildWorldSelectorGate(accent: Color3, basePos: Vector3, lookTarget: Vector3, parent: Instance): BasePart
	local folder = Instance.new("Folder")
	folder.Name = "WorldsGate"
	folder.Parent = parent

	local cf = CFrame.lookAt(basePos, Vector3.new(lookTarget.X, basePos.Y, lookTarget.Z))
	makePartCF("Base", Vector3.new(17, 1.0, 6), cf * CFrame.new(0, 0.5, 0), TRIM_STONE, Enum.Material.Concrete, folder)
	makePartCF("PillarL", Vector3.new(2.0, 14, 2.4), cf * CFrame.new(-7.0, 7.5, 0), Color3.fromRGB(35, 40, 55), Enum.Material.Metal, folder)
	makePartCF("PillarR", Vector3.new(2.0, 14, 2.4), cf * CFrame.new(7.0, 7.5, 0), Color3.fromRGB(35, 40, 55), Enum.Material.Metal, folder)
	makePartCF("Arch", Vector3.new(17, 2.2, 2.8), cf * CFrame.new(0, 15.0, 0), Color3.fromRGB(30, 34, 48), Enum.Material.Metal, folder)

	local portal = makePartCF("WorldsPad", Vector3.new(11.8, 12.5, 1.4), cf * CFrame.new(0, 7.2, 0), accent, Enum.Material.Neon, folder)
	portal.Transparency = 0.25
	portal.CanCollide = false
	portal.CanTouch = true

	addStudSign(portal, "WORLDS (10)", Color3.fromRGB(145, 235, 255), 9.6, 15, 3.2)
	return portal
end

local function buildDirectionalSign(text: string, accent: Color3, pos: Vector3, parent: Instance)
	makePartCF("SignPost", Vector3.new(0.8, 7.2, 0.8), CFrame.new(pos + Vector3.new(0, 3.6, 0)), Color3.fromRGB(48, 54, 68), Enum.Material.Metal, parent)
	local cap = makePartCF("SignCap", Vector3.new(1.2, 0.8, 1.2), CFrame.new(pos + Vector3.new(0, 7.5, 0)), accent, Enum.Material.Neon, parent)
	addStudSign(cap, text, accent:Lerp(Color3.new(1, 1, 1), 0.35), 2.4, 14, 2.6)
end

local function buildOverchargeAltar(origin: Vector3, worldId: number, accent: Color3, parent: Instance): BasePart
	local folder = Instance.new("Folder")
	folder.Name = "OverchargeAltar"
	folder.Parent = parent

	local pos = origin + Vector3.new(32, SURFACE, -74)
	makePartCF("AltarBase", Vector3.new(13, 1.0, 13), CFrame.new(pos + Vector3.new(0, 0.5, 0)), Color3.fromRGB(28, 22, 40), Enum.Material.Basalt, folder)
	makePartCF("AltarStep", Vector3.new(9.5, 0.9, 9.5), CFrame.new(pos + Vector3.new(0, 1.45, 0)), Color3.fromRGB(48, 28, 72), Enum.Material.Metal, folder)
	local pad = makePartCF("OverchargePad", Vector3.new(8.2, 0.5, 8.2), CFrame.new(pos + Vector3.new(0, 2.1, 0)), Color3.fromRGB(255, 85, 220), Enum.Material.Neon, folder)
	pad.CanTouch = true
	pad:SetAttribute("WorldId", worldId)

	local rune = makePartCF("AltarRune", Vector3.new(2.8, 4.2, 2.8), CFrame.new(pos + Vector3.new(0, 6.4, 0)) * CFrame.Angles(math.rad(25), math.rad(45), 0), accent:Lerp(Color3.fromRGB(255, 85, 220), 0.6), Enum.Material.Neon, folder)
	rune.CanCollide = false
	addStudSign(rune, "⚡ OVERCHARGE ALTAR\n2x / 3x RISK!", Color3.fromRGB(255, 145, 240), 3.8, 14, 3.2)
	return pad
end

local function buildCollapsedShaft(origin: Vector3, def: Config.WorldDef, parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "CollapsedMineShaft"
	folder.Parent = parent

	local base = origin + Vector3.new(-62, SURFACE, 56)
	local cf = CFrame.lookAt(base, origin + Vector3.new(0, SURFACE, 56))
	local timber = Color3.fromRGB(108, 72, 42)
	-- Timbered side-alcove tunnel shell
	makePartCF("ShaftFloor", Vector3.new(14, 0.6, 16), cf * CFrame.new(0, 0.3, 0), def.WallColor, Enum.Material.Slate, folder)
	makePartCF("ShaftBack", Vector3.new(14, 11, 1.5), cf * CFrame.new(0, 5.5, 7.5), def.WallColor, Enum.Material.Rock, folder)
	makePartCF("ShaftWallL", Vector3.new(1.5, 11, 16), cf * CFrame.new(-6.5, 5.5, 0), def.WallColor, Enum.Material.Rock, folder)
	makePartCF("ShaftWallR", Vector3.new(1.5, 11, 16), cf * CFrame.new(6.5, 5.5, 0), def.WallColor, Enum.Material.Rock, folder)
	makePartCF("ShaftRoof", Vector3.new(15, 1.5, 16.5), cf * CFrame.new(0, 11.2, 0), timber, Enum.Material.WoodPlanks, folder)
	makePartCF("BeamL", Vector3.new(1.4, 10.5, 1.4), cf * CFrame.new(-5.5, 5.2, -7.2), timber, Enum.Material.WoodPlanks, folder)
	makePartCF("BeamR", Vector3.new(1.4, 10.5, 1.4), cf * CFrame.new(5.5, 5.2, -7.2), timber, Enum.Material.WoodPlanks, folder)
	local arch = makePartCF("BeamTop", Vector3.new(13, 1.4, 1.6), cf * CFrame.new(0, 10.6, -7.2), timber, Enum.Material.WoodPlanks, folder)
	addStudSign(arch, "⛏ COLLAPSED SHAFT\nDIG TO UNLOCK!", Color3.fromRGB(255, 215, 85), 3.0, 14, 3.0)

	-- Breakable Rubble Barrier blocking the entrance
	local rockHP = math.max(12, math.round(Config.MineShaft.RockHPBase * def.HPMult))
	local rubble = makePartCF("ShaftRock", Vector3.new(10.5, 9.2, 3.2), cf * CFrame.new(0, 4.8, -5.0), def.WallColor:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Rock, folder)
	rubble:SetAttribute("ShaftRock", true)
	rubble:SetAttribute("WorldId", def.Id)
	rubble:SetAttribute("MaxHP", rockHP)
	rubble:SetAttribute("HP", rockHP)

	-- Glowing Secret Crystal Vein hidden inside the alcove
	local crystal = makePartCF("ShaftCrystal", Vector3.new(4.2, 6.2, 4.2), cf * CFrame.new(0, 3.6, 3.2) * CFrame.Angles(0, math.rad(30), math.rad(8)), Color3.fromRGB(85, 240, 255), Enum.Material.Neon, folder)
	crystal:SetAttribute("ShaftCrystal", true)
	crystal:SetAttribute("WorldId", def.Id)
	addStudSign(crystal, "💎 SECRET CRYSTAL VEIN\n(DIG FOR 💎!)", Color3.fromRGB(130, 245, 255), 4.6, 11, 2.8)
end

local function buildFloodWatchtower(origin: Vector3, accent: Color3, parent: Instance)
	local wt = Instance.new("Folder")
	wt.Name = "FloodWatchtower"
	wt.Parent = parent

	local pos = origin + Vector3.new(58, SURFACE, -58)
	local cf = CFrame.lookAt(pos, origin + Vector3.new(0, SURFACE, -76))

	makePartCF("WTBase", Vector3.new(12, 1.0, 12), cf * CFrame.new(0, 0.5, 0), TRIM_STONE, Enum.Material.Concrete, wt)
	for _, sx in { -4.6, 4.6 } do
		for _, sz in { -4.6, 4.6 } do
			makePartCF("Strut", Vector3.new(1.0, 15, 1.0), cf * CFrame.new(sx, 8.2, sz), Color3.fromRGB(46, 52, 66), Enum.Material.Metal, wt)
		end
	end
	makePartCF("LookoutDeck", Vector3.new(13.5, 1.2, 13.5), cf * CFrame.new(0, 16.0, 0), Color3.fromRGB(34, 40, 54), Enum.Material.SmoothPlastic, wt)
	local beacon = makePartCF("FloodBeacon", Vector3.new(3.2, 3.2, 3.2), cf * CFrame.new(0, 19.2, 0), accent, Enum.Material.Neon, wt)
	beacon.Shape = Enum.PartType.Ball

	local board = makePartCF("EventBoard", Vector3.new(12.2, 6.2, 0.8), cf * CFrame.new(0, 9.2, -5.2), Color3.fromRGB(16, 20, 32), Enum.Material.SmoothPlastic, wt)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 36
	sg.LightInfluence = 0
	sg.Parent = board

	local titleLbl = Instance.new("TextLabel")
	titleLbl.BackgroundTransparency = 1
	titleLbl.Position = UDim2.fromScale(0.05, 0.08)
	titleLbl.Size = UDim2.fromScale(0.9, 0.42)
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Text = "FLOOD WATCH"
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.fromRGB(70, 235, 130)
	titleLbl.Parent = sg

	local subLbl = Instance.new("TextLabel")
	subLbl.BackgroundTransparency = 1
	subLbl.Position = UDim2.fromScale(0.05, 0.52)
	subLbl.Size = UDim2.fromScale(0.9, 0.38)
	subLbl.Font = Enum.Font.GothamBold
	subLbl.Text = "DIGGING • 60s"
	subLbl.TextScaled = true
	subLbl.TextColor3 = Color3.fromRGB(235, 242, 255)
	subLbl.Parent = sg

	table.insert(watchtowerBoards, { Title = titleLbl, Sub = subLbl, Beacon = beacon })
end

local function buildAmbientProps(origin: Vector3, def: Config.WorldDef, parent: Instance)
	local props = Instance.new("Folder")
	props.Name = "WalkwayProps"
	props.Parent = parent

	-- Pit warning barriers along the forward approach rim
	for _, bx in { -18, 18 } do
		makePartCF("BarrierBase", Vector3.new(7.5, 2.0, 1.2), CFrame.new(origin + Vector3.new(bx, SURFACE + 1.0, -54)), Color3.fromRGB(48, 52, 62), Enum.Material.Metal, props)
		makePartCF("BarrierStripe", Vector3.new(7.6, 0.55, 1.3), CFrame.new(origin + Vector3.new(bx, SURFACE + 1.45, -54)), Color3.fromRGB(255, 200, 40), Enum.Material.Neon, props)
	end

	-- Themed crates / pipes along left & right walkways
	local propMat = if def.DecorType == "Crystal" then Enum.Material.Glass elseif def.DecorType == "Magma" then Enum.Material.Basalt else Enum.Material.WoodPlanks
	local propCol = if def.DecorType == "Crystal" then def.AccentColor:Lerp(Color3.new(1, 1, 1), 0.2) elseif def.DecorType == "Magma" then Color3.fromRGB(45, 30, 32) else Color3.fromRGB(132, 92, 54)
	for _, pOff in {
		Vector3.new(-26, SURFACE + 1.5, -96),
		Vector3.new(-58, SURFACE + 1.5, -72),
		Vector3.new(26, SURFACE + 1.5, -96),
		Vector3.new(66, SURFACE + 1.5, -72),
	} do
		makePartCF("ThemeCrate", Vector3.new(3.2, 3.0, 3.2), CFrame.new(origin + pOff) * CFrame.Angles(0, math.rad(18), 0), propCol, propMat, props)
	end

	-- Industrial accent pipes along left shop wing
	for _, pz in { -68, -98 } do
		local pipe = makePartCF("AccentPipe", Vector3.new(18, 1.1, 1.1), CFrame.new(origin + Vector3.new(-46, SURFACE + 0.65, pz)), Color3.fromRGB(68, 76, 92), Enum.Material.Metal, props)
		pipe.Shape = Enum.PartType.Cylinder
	end
end

local function buildRebirthPedestal(basePos: Vector3, lookTarget: Vector3, parent: Instance): BasePart
	local folder = Instance.new("Folder")
	folder.Name = "RebirthPedestal"
	folder.Parent = parent

	local cf = CFrame.lookAt(basePos, Vector3.new(lookTarget.X, basePos.Y, lookTarget.Z))
	local gold = Color3.fromRGB(255, 200, 45)
	makePartCF("Step1", Vector3.new(15, 0.8, 15), cf * CFrame.new(0, 0.4, 0), Color3.fromRGB(45, 48, 62), Enum.Material.SmoothPlastic, folder)
	makePartCF("Step2", Vector3.new(11, 0.8, 11), cf * CFrame.new(0, 1.2, 0), Color3.fromRGB(65, 58, 42), Enum.Material.Metal, folder)
	local pad = makePartCF("RebirthPad", Vector3.new(8.5, 0.5, 8.5), cf * CFrame.new(0, 1.85, 0), gold, Enum.Material.Neon, folder)
	pad.CanTouch = true

	local crystal = makePartCF("FloatingCrystal", Vector3.new(3.0, 3.0, 3.0), cf * CFrame.new(0, 7.2, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), Color3.fromRGB(255, 225, 95), Enum.Material.Neon, folder)
	crystal.CanCollide = false

	addStudSign(crystal, "★ REBIRTH ★", Color3.fromRGB(255, 225, 85), 3.6, 13, 3.0)
	return pad
end

local function buildLeaderboardBoard(origin: Vector3, parent: Instance): SurfaceGui
	local boardFolder = Instance.new("Folder")
	boardFolder.Name = "PlazaLeaderboard"
	boardFolder.Parent = parent

	local pos = origin + Vector3.new(36, SURFACE, -58)
	local lookCF = CFrame.lookAt(pos, origin + Vector3.new(0, SURFACE, -40))

	makePartCF("Base", Vector3.new(25, 1.4, 4), lookCF * CFrame.new(0, 0.7, 0), TRIM_STONE, Enum.Material.Concrete, boardFolder)
	for _, sx in { -11, 11 } do
		makePartCF("Pillar", Vector3.new(1.5, 13, 2.2), lookCF * CFrame.new(sx, 7.2, 0), Color3.fromRGB(45, 52, 68), Enum.Material.Metal, boardFolder)
	end
	makePartCF("TopTrim", Vector3.new(24, 0.6, 2.6), lookCF * CFrame.new(0, 14.0, 0), Color3.fromRGB(255, 205, 55), Enum.Material.Neon, boardFolder)

	local screen = makePartCF("Screen", Vector3.new(21, 11.8, 1.2), lookCF * CFrame.new(0, 7.6, 0), Color3.fromRGB(16, 20, 30), Enum.Material.SmoothPlastic, boardFolder)

	local surfaceGui = Instance.new("SurfaceGui")
	surfaceGui.Name = "LeaderboardSurface"
	surfaceGui.Face = Enum.NormalId.Front
	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surfaceGui.PixelsPerStud = 42
	surfaceGui.LightInfluence = 0
	surfaceGui.Parent = screen

	return surfaceGui
end

local function buildEggPedestal(egg: Config.EggDef, pos: Vector3, lookTarget: Vector3, parent: Instance): BasePart
	local folder = Instance.new("Folder")
	folder.Name = "Pedestal_" .. egg.Id
	folder.Parent = parent

	local cf = CFrame.lookAt(pos, Vector3.new(lookTarget.X, pos.Y, lookTarget.Z))

	makePartCF("Base", Vector3.new(8.5, 1.1, 8.5), cf * CFrame.new(0, 0.55, 0), TRIM_STONE, Enum.Material.Concrete, folder)
	makePartCF("NeonRing", Vector3.new(7.0, 0.35, 7.0), cf * CFrame.new(0, 1.25, 0), egg.AccentColor, Enum.Material.Neon, folder)

	local eggCore = makePartCF("EggBody", Vector3.new(3.8, 5.0, 3.8), cf * CFrame.new(0, 3.9, 0), egg.EggColor, egg.Id == "BasicEgg" and Enum.Material.SmoothPlastic or Enum.Material.Neon, folder)
	eggCore.Shape = Enum.PartType.Ball
	local eggBand = makePartCF("EggBand", Vector3.new(4.0, 0.9, 4.0), cf * CFrame.new(0, 3.8, 0), egg.AccentColor, Enum.Material.Neon, folder)
	eggBand.CanCollide = false

	local pad = makePartCF("EggPad_" .. egg.Id, Vector3.new(7.5, 0.55, 5.2), cf * CFrame.new(0, 0.28, -6.8), egg.EggColor, Enum.Material.Neon, folder)
	pad.CanTouch = true

	local signText = string.format("%s\n$%d", egg.Name, egg.Price)
	addStudSign(eggCore, signText, egg.EggColor:Lerp(Color3.new(1, 1, 1), 0.35), 4.2, 10, 3.0)
	return pad
end

local function buildLandPlot(index: number, centerPos: Vector3, parent: Instance): LandPlotInfo
	local folder = Instance.new("Folder")
	folder.Name = "PlayerLand_" .. tostring(index)
	folder.Parent = parent

	local petsFolder = Instance.new("Folder")
	petsFolder.Name = "PlacedPets"
	petsFolder.Parent = folder

	local w = 24
	local d = 24
	local hw = w / 2
	local hd = d / 2

	local turf = makePartCF("Turf", Vector3.new(w, 0.5, d), CFrame.new(centerPos + Vector3.new(0, 0.25, 0)), Color3.fromRGB(82, 168, 76), Enum.Material.Grass, folder)
	local fenceColor = Color3.fromRGB(130, 92, 58)

	makePartCF("FenceS", Vector3.new(w, 2.6, 0.8), CFrame.new(centerPos + Vector3.new(0, 1.5, hd - 0.4)), fenceColor, Enum.Material.WoodPlanks, folder)
	makePartCF("FenceW", Vector3.new(0.8, 2.6, d), CFrame.new(centerPos + Vector3.new(-hw + 0.4, 1.5, 0)), fenceColor, Enum.Material.WoodPlanks, folder)
	makePartCF("FenceE", Vector3.new(0.8, 2.6, d), CFrame.new(centerPos + Vector3.new(hw - 0.4, 1.5, 0)), fenceColor, Enum.Material.WoodPlanks, folder)
	makePartCF("PostNW", Vector3.new(1.2, 4.5, 1.2), CFrame.new(centerPos + Vector3.new(-hw + 0.6, 2.25, -hd + 0.6)), TRIM_STONE, Enum.Material.Cobblestone, folder)
	makePartCF("PostNE", Vector3.new(1.2, 4.5, 1.2), CFrame.new(centerPos + Vector3.new(hw - 0.6, 2.25, -hd + 0.6)), TRIM_STONE, Enum.Material.Cobblestone, folder)

	local ownerLabel = addStudSign(turf, "Unclaimed Land", Color3.fromRGB(220, 230, 245), 8.2, 14, 2.6)

	local collectPad = makePartCF("CollectPad", Vector3.new(7.5, 0.6, 5.5), CFrame.new(centerPos + Vector3.new(-6, 0.5, -hd + 3.5)), Color3.fromRGB(50, 240, 105), Enum.Material.Neon, folder)
	collectPad.CanTouch = true
	local collectLabel = addStudSign(collectPad, "COLLECT\n$0", Color3.fromRGB(120, 255, 150), 3.4, 8, 2.6)

	local upgradePad = makePartCF("UpgradePad", Vector3.new(7.5, 0.6, 5.5), CFrame.new(centerPos + Vector3.new(6, 0.5, -hd + 3.5)), Color3.fromRGB(65, 190, 255), Enum.Material.Neon, folder)
	upgradePad.CanTouch = true
	local upgradeLabel = addStudSign(upgradePad, "SLOTS: 4/8", Color3.fromRGB(145, 225, 255), 3.4, 8, 2.4)

	local petPositions: { Vector3 } = {}
	for row = 0, 1 do
		for col = 0, 3 do
			local px = centerPos.X - 7.5 + col * 5.0
			local pz = centerPos.Z + 1.0 + row * 6.5
			table.insert(petPositions, Vector3.new(px, SURFACE + 1.55, pz))
		end
	end

	local teleportCF = CFrame.lookAt(centerPos + Vector3.new(0, 4, -hd - 4.5), centerPos + Vector3.new(0, 4, 0))

	return {
		Index = index,
		Folder = folder,
		PetsFolder = petsFolder,
		OwnerLabel = ownerLabel,
		CollectPad = collectPad,
		CollectLabel = collectLabel,
		UpgradePad = upgradePad,
		UpgradeLabel = upgradeLabel,
		PetPositions = petPositions,
		TeleportCF = teleportCF,
		CenterPos = centerPos,
	}
end

----------------------------------------------------------------------
-- Decor Helpers
----------------------------------------------------------------------
local function buildDecor(decorType: string, pos: Vector3, accent: Color3, parent: Instance)
	if decorType == "Tree" then
		makePartCF("Trunk", Vector3.new(2.0, 8.2, 2.0), CFrame.new(pos + Vector3.new(0, 4.1, 0)), Color3.fromRGB(108, 72, 42), Enum.Material.Wood, parent)
		local c1 = makePartCF("Canopy1", Vector3.new(10, 5.2, 10), CFrame.new(pos + Vector3.new(0, 9.5, 0)), Color3.fromRGB(58, 148, 56), Enum.Material.Grass, parent)
		c1.Shape = Enum.PartType.Ball
		local c2 = makePartCF("Canopy2", Vector3.new(7.4, 4.6, 7.4), CFrame.new(pos + Vector3.new(1.4, 12.6, -0.8)), Color3.fromRGB(82, 178, 72), Enum.Material.Grass, parent)
		c2.Shape = Enum.PartType.Ball
		local rock = makePartCF("BaseRock", Vector3.new(3.2, 1.8, 2.8), CFrame.new(pos + Vector3.new(-2.4, 0.9, 1.8)) * CFrame.Angles(0, math.rad(25), 0), Color3.fromRGB(110, 114, 122), Enum.Material.Rock, parent)
		rock.Shape = Enum.PartType.Ball
	elseif decorType == "Crystal" then
		makePartCF("CrystalBase", Vector3.new(5.5, 1.8, 5.5), CFrame.new(pos + Vector3.new(0, 0.9, 0)), Color3.fromRGB(48, 42, 72), Enum.Material.Slate, parent)
		makePartCF("Crystal1", Vector3.new(3.0, 13, 3.0), CFrame.new(pos + Vector3.new(0, 6.5, 0)) * CFrame.Angles(math.rad(8), math.rad(20), math.rad(-6)), accent, Enum.Material.Neon, parent)
		makePartCF("Crystal2", Vector3.new(2.1, 8.2, 2.1), CFrame.new(pos + Vector3.new(2.5, 4.0, 1.4)) * CFrame.Angles(math.rad(-14), math.rad(55), math.rad(16)), accent:Lerp(Color3.new(1, 1, 1), 0.28), Enum.Material.Neon, parent)
	elseif decorType == "Magma" then
		makePartCF("Basalt", Vector3.new(4.6, 11, 4.6), CFrame.new(pos + Vector3.new(0, 5.5, 0)), Color3.fromRGB(35, 28, 32), Enum.Material.Basalt, parent)
		makePartCF("LavaRing", Vector3.new(5.2, 1.0, 5.2), CFrame.new(pos + Vector3.new(0, 5.5, 0)), accent, Enum.Material.Neon, parent)
		makePartCF("LavaCap", Vector3.new(3.4, 1.6, 3.4), CFrame.new(pos + Vector3.new(0, 11.4, 0)), accent, Enum.Material.Neon, parent)
	else
		makePartCF("ObeliskBase", Vector3.new(5.4, 2.0, 5.4), CFrame.new(pos + Vector3.new(0, 1.0, 0)), TRIM_STONE, Enum.Material.Sandstone, parent)
		makePartCF("Obelisk", Vector3.new(3.6, 11.5, 3.6), CFrame.new(pos + Vector3.new(0, 6.8, 0)), TRIM_STONE, Enum.Material.Sandstone, parent)
		makePartCF("ObeliskTrim", Vector3.new(4.2, 1.0, 4.2), CFrame.new(pos + Vector3.new(0, 12.8, 0)), accent, Enum.Material.Neon, parent)
	end
end

----------------------------------------------------------------------
-- Build One Island World (Full Shops + SellZone + Worlds Gate + Pit)
----------------------------------------------------------------------
local SHOP_BOOTHS = {
	{ Tab = "Shovels", Title = "SHOVELS", Color = Color3.fromRGB(55, 185, 255) },
	{ Tab = "Backpacks", Title = "BACKPACKS", Color = Color3.fromRGB(55, 220, 145) },
	{ Tab = "Diamonds", Title = "💎 DIAMONDS", Color = Color3.fromRGB(95, 225, 255) },
	{ Tab = "Jetpacks", Title = "JETPACKS", Color = Color3.fromRGB(255, 135, 35) },
	{ Tab = "Upgrades", Title = "UPGRADES", Color = Color3.fromRGB(185, 80, 255) },
	{ Tab = "Skins", Title = "SKINS", Color = Color3.fromRGB(255, 70, 165) },
	{ Tab = "Boosts", Title = "BOOSTS", Color = Color3.fromRGB(255, 210, 45) },
}

local function buildWorld(def: Config.WorldDef): WorldState
	local origin = def.Origin
	local zoneHalf = def.SafeZoneSize / 2
	local outer = HALF + WALL
	local groundBottom = SURFACE - 4

	local worldFolder = Instance.new("Folder")
	worldFolder.Name = "World_" .. tostring(def.Id) .. "_" .. def.Name
	worldFolder.Parent = mapFolder

	local zone = Instance.new("Folder")
	zone.Name = "SafeZone"
	zone.Parent = worldFolder

	local blocksFolder = Instance.new("Folder")
	blocksFolder.Name = "Blocks"
	blocksFolder.Parent = worldFolder

	-- Large Ground Platform around Pit
	makeBox("Ground_PX", origin, outer, groundBottom, -zoneHalf, zoneHalf, SURFACE, zoneHalf, def.GroundColor, def.GroundMaterial, zone)
	makeBox("Ground_NX", origin, -zoneHalf, groundBottom, -zoneHalf, -outer, SURFACE, zoneHalf, def.GroundColor, def.GroundMaterial, zone)
	makeBox("Ground_PZ", origin, -outer, groundBottom, outer, outer, SURFACE, zoneHalf, def.GroundColor, def.GroundMaterial, zone)
	makeBox("Ground_NZ", origin, -outer, groundBottom, -zoneHalf, outer, SURFACE, -outer, def.GroundColor, def.GroundMaterial, zone)

	-- Rim Walkways + Branching Hub Paths (Forward Pit | Left Gear & Diamonds | Right Hatchery)
	local rim = outer + 14
	local walkTop = SURFACE + 0.12
	local walkDark = def.WalkwayColor:Lerp(Color3.new(0, 0, 0), 0.08)
	makeBox("RimWalk_PX", origin, outer, SURFACE - 0.2, -rim, rim, walkTop, rim, def.WalkwayColor, Enum.Material.Concrete, zone)
	makeBox("RimWalk_NX", origin, -rim, SURFACE - 0.2, -rim, -outer, walkTop, rim, def.WalkwayColor, Enum.Material.Concrete, zone)
	makeBox("RimWalk_PZ", origin, -outer, SURFACE - 0.2, outer, outer, walkTop, rim, def.WalkwayColor, Enum.Material.Concrete, zone)
	makeBox("RimWalk_NZ", origin, -outer, SURFACE - 0.2, -rim, outer, walkTop, -outer, def.WalkwayColor, Enum.Material.Concrete, zone)

	-- Central Hub Crossroads Pad + Glowing Edge Strips
	makeBox("CentralHub", origin, -18, SURFACE - 0.2, -100, 18, walkTop + 0.06, -68, walkDark, Enum.Material.Concrete, zone)
	-- Forward Branch (Hub -> Pit)
	makeBox("Branch_Forward", origin, -10, SURFACE - 0.2, -68, 10, walkTop, -outer, def.WalkwayColor, Enum.Material.Concrete, zone)
	makeBox("Glow_ForwardL", origin, -10.5, walkTop - 0.05, -68, -9.8, walkTop + 0.08, -outer, def.AccentColor, Enum.Material.Neon, zone)
	makeBox("Glow_ForwardR", origin, 9.8, walkTop - 0.05, -68, 10.5, walkTop + 0.08, -outer, def.AccentColor, Enum.Material.Neon, zone)
	-- Left Branch (Hub -> Gear & Diamond Shops + Worlds Gate)
	makeBox("Branch_Left", origin, -124, SURFACE - 0.2, -94, -18, walkTop, -74, def.WalkwayColor, Enum.Material.Concrete, zone)
	makeBox("ShopPromenade", origin, -126, SURFACE - 0.2, -134, -22, walkTop, -94, walkDark, Enum.Material.Concrete, zone)
	makeBox("Glow_Left", origin, -118, walkTop - 0.05, -84.5, -18, walkTop + 0.08, -83.5, Color3.fromRGB(55, 195, 255), Enum.Material.Neon, zone)
	makeBox("Branch_WorldsSpur", origin, -118, SURFACE - 0.2, -74, -92, walkTop, -6, walkDark, Enum.Material.Concrete, zone)
	-- Right Branch (Hub -> Hatchery & Pets + Rebirth/Watchtower)
	makeBox("Branch_Right", origin, 18, SURFACE - 0.2, -94, 118, walkTop, -74, def.WalkwayColor, Enum.Material.Concrete, zone)
	makeBox("Glow_Right", origin, 18, walkTop - 0.05, -84.5, 112, walkTop + 0.08, -83.5, Color3.fromRGB(255, 205, 55), Enum.Material.Neon, zone)
	makeBox("Branch_HatcheryPath", origin, 82, SURFACE - 0.2, -74, 118, walkTop, 6, walkDark, Enum.Material.Concrete, zone)

	-- Directional Signposts at Hub Crossroads
	buildDirectionalSign("← GEAR & 💎 SHOPS", Color3.fromRGB(55, 195, 255), origin + Vector3.new(-22, SURFACE, -84), zone)
	buildDirectionalSign("HATCHERY & PETS →", Color3.fromRGB(255, 205, 55), origin + Vector3.new(22, SURFACE, -84), zone)

	-- Enclosed Perimeter: 56-stud solid themed cliff + tall invisible anti-bypass barrier
	-- (Players can jetpack up to 78 studs to peek over the rim toward the next island, without crossing!)
	local wallH = 160
	local wallT = 10
	local wallMat = if def.DecorType == "Crystal"
		then Enum.Material.Slate
		elseif def.DecorType == "Magma" then Enum.Material.Basalt
		elseif def.DecorType == "Pillar" then Enum.Material.Sandstone
		else Enum.Material.Rock
	local lowerColor = def.WallColor

	local function makeEnclosedWall(name: string, x1: number, z1: number, x2: number, z2: number)
		-- Solid 56-stud themed cliff/wall
		makeBox(name .. "_Low", origin, x1, SURFACE - 4, z1, x2, SURFACE + 56, z2, lowerColor, wallMat, zone)
		-- Tall invisible anti-bypass collision barrier above the rim
		local inv = makeBox(name .. "_High", origin, x1, SURFACE + 56, z1, x2, SURFACE + wallH, z2, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, zone)
		inv.Transparency = 1
		inv.CanCollide = true
		inv.CanQuery = false
		inv.CanTouch = false
		inv.CastShadow = false
	end
	makeEnclosedWall("Enclosure_PX", zoneHalf, -zoneHalf - wallT, zoneHalf + wallT, zoneHalf + wallT)
	makeEnclosedWall("Enclosure_NX", -zoneHalf - wallT, -zoneHalf - wallT, -zoneHalf, zoneHalf + wallT)
	makeEnclosedWall("Enclosure_PZ", -zoneHalf, zoneHalf, zoneHalf, zoneHalf + wallT)
	makeEnclosedWall("Enclosure_NZ", -zoneHalf, -zoneHalf - wallT, zoneHalf, -zoneHalf)

	-- Glowing themed accent trim band along inner cliff face
	makeBox("Trim_PX", origin, zoneHalf - 0.8, SURFACE + 18, -zoneHalf, zoneHalf, SURFACE + 19.8, zoneHalf, def.AccentColor, Enum.Material.Neon, zone)
	makeBox("Trim_NX", origin, -zoneHalf, SURFACE + 18, -zoneHalf, -zoneHalf + 0.8, SURFACE + 19.8, zoneHalf, def.AccentColor, Enum.Material.Neon, zone)
	makeBox("Trim_PZ", origin, -zoneHalf, SURFACE + 18, zoneHalf - 0.8, zoneHalf, SURFACE + 19.8, zoneHalf, def.AccentColor, Enum.Material.Neon, zone)
	makeBox("Trim_NZ", origin, -zoneHalf, SURFACE + 18, -zoneHalf, zoneHalf, SURFACE + 19.8, -zoneHalf + 0.8, def.AccentColor, Enum.Material.Neon, zone)

	-- Invisible sky ceiling cap so Jetpacks can never fly above the enclosure walls
	local ceilCap = makeBox("SkyCap", origin, -zoneHalf - wallT, SURFACE + wallH - 4, -zoneHalf - wallT, zoneHalf + wallT, SURFACE + wallH, zoneHalf + wallT, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, zone)
	ceilCap.Transparency = 1
	ceilCap.CanCollide = true
	ceilCap.CanQuery = false
	ceilCap.CanTouch = false
	ceilCap.CastShadow = false

	-- Spawn Pad at Central Hub Crossroads
	local spawnCF = CFrame.lookAt(origin + Vector3.new(0, SURFACE + 0.5, -84), origin + Vector3.new(0, SURFACE + 0.5, 0))
	if def.Id == 1 then
		local sl = Instance.new("SpawnLocation")
		sl.Name = "SafeZoneSpawn"
		sl.Anchored = true
		sl.Neutral = true
		sl.Duration = 0
		sl.Size = Vector3.new(12, 1, 12)
		sl.CFrame = spawnCF
		sl.Color = Color3.fromRGB(70, 135, 255)
		sl.Material = Enum.Material.SmoothPlastic
		sl.TopSurface = Enum.SurfaceType.Smooth
		sl.Parent = zone
	else
		local sp = makePartCF("WorldSpawnPad", Vector3.new(12, 0.8, 12), spawnCF, def.AccentColor, Enum.Material.SmoothPlastic, zone)
		addStudSign(sp, string.format("%s (%gx)", def.Name, def.ValueMult), def.AccentColor:Lerp(Color3.new(1, 1, 1), 0.35), 7, 16, 3)
	end

	-- SellZone on Forward Branch (right beside Pit approach!)
	local sellZone = buildSellZone(origin + Vector3.new(-32, SURFACE, -74), zone)

	-- Overcharge Altar (Risk vs Reward) opposite SellZone beside Pit rim
	local ocPad = buildOverchargeAltar(origin, def.Id, def.AccentColor, zone)
	table.insert(overchargePads, { Pad = ocPad, WorldId = def.Id })

	-- Collapsed Mine Shaft Side-Alcove (breakable entrance + Secret Crystal Vein)
	buildCollapsedShaft(origin, def, zone)

	-- WORLDS (10) Selector Portal Gate on Southwest Spur
	local gate = buildWorldSelectorGate(def.AccentColor, origin + Vector3.new(-106, SURFACE, -14), origin + Vector3.new(0, SURFACE, -14), zone)
	table.insert(worldGates, gate)

	-- ALL 7 Shop Booths along the Left Branch Gear & Diamond Promenade
	local boothLayout = {
		{ Pos = Vector3.new(-42, SURFACE, -116), Look = Vector3.new(-42, SURFACE, -84) }, -- Shovels
		{ Pos = Vector3.new(-68, SURFACE, -116), Look = Vector3.new(-68, SURFACE, -84) }, -- Backpacks
		{ Pos = Vector3.new(-94, SURFACE, -116), Look = Vector3.new(-94, SURFACE, -84) }, -- Diamonds
		{ Pos = Vector3.new(-118, SURFACE, -104), Look = Vector3.new(-80, SURFACE, -84) }, -- Jetpacks
		{ Pos = Vector3.new(-118, SURFACE, -74), Look = Vector3.new(-74, SURFACE, -74) }, -- Upgrades
		{ Pos = Vector3.new(-82, SURFACE, -54), Look = Vector3.new(-82, SURFACE, -84) }, -- Skins
		{ Pos = Vector3.new(-56, SURFACE, -54), Look = Vector3.new(-56, SURFACE, -84) }, -- Boosts
	}
	for i, b in SHOP_BOOTHS do
		local slot = boothLayout[i]
		local pad = buildShopBooth(b.Tab, b.Title, b.Color, origin + slot.Pos, origin + slot.Look, zone)
		table.insert(allShopPads, { Tab = b.Tab, Pad = pad, WorldId = def.Id })
	end

	-- Side Corner: Flood Watchtower & Live Event Board
	buildFloodWatchtower(origin, def.AccentColor, zone)
	-- Ambient Walkway Props (barriers, crates, pipes)
	buildAmbientProps(origin, def, zone)

	-- 3 Multi-Tier Egg Pedestals (Budget / Rare / Mythic) on EVERY Island's Hatchery Deck
	local worldEggs = Config.GetEggsForWorld(def.Id)
	local hatcheryFolder = Instance.new("Folder")
	hatcheryFolder.Name = "PetHatchery"
	hatcheryFolder.Parent = zone
	makeBox("HatcheryDeck", origin, 80, SURFACE - 0.2, 2, 126, walkTop, 78, def.WalkwayColor:Lerp(Color3.new(0, 0, 0), 0.05), Enum.Material.Concrete, hatcheryFolder)
	local eggZs = { 16, 40, 64 }
	for i, egg in worldEggs do
		local ez = eggZs[i] or (16 + (i - 1) * 24)
		eggZones[egg.Id] = buildEggPedestal(egg, origin + Vector3.new(102, SURFACE, ez), origin + Vector3.new(0, SURFACE, ez), hatcheryFolder)
	end

	-- Island 1 Hub Extras: Leaderboard, Rebirth Pedestal, 8 Player Land Plots
	if def.Id == 1 then
		leaderboardSurface = buildLeaderboardBoard(origin + Vector3.new(10, 0, -52), zone)
		rebirthZone = buildRebirthPedestal(origin + Vector3.new(102, SURFACE, -44), origin + Vector3.new(0, SURFACE, -44), zone)

		-- 8 Personal Player Land Plots along the spacious South Lawn (Z = 142)
		local landsFolder = Instance.new("Folder")
		landsFolder.Name = "PlayerLands"
		landsFolder.Parent = zone
		makeBox("LandsWalkway", origin, -124, SURFACE - 0.2, 114, 124, walkTop, 126, def.WalkwayColor, Enum.Material.Concrete, landsFolder)

		landPlots = {}
		for i = 1, 8 do
			local px = -105 + (i - 1) * 30
			table.insert(landPlots, buildLandPlot(i, origin + Vector3.new(px, SURFACE, 142), landsFolder))
		end
	end

	-- Glowing Lantern Pillars along Plaza Rim for richer lighting & atmosphere
	for _, lpos in {
		Vector3.new(-rim, SURFACE, -rim),
		Vector3.new(rim, SURFACE, -rim),
		Vector3.new(-rim, SURFACE, rim),
		Vector3.new(rim, SURFACE, rim),
	} do
		makePartCF("LanternPost", Vector3.new(1.4, 9.5, 1.4), CFrame.new(origin + lpos + Vector3.new(0, 4.75, 0)), Color3.fromRGB(42, 46, 58), Enum.Material.Metal, zone)
		local orb = makePartCF("LanternOrb", Vector3.new(2.2, 2.2, 2.2), CFrame.new(origin + lpos + Vector3.new(0, 10.4, 0)), def.AccentColor, Enum.Material.Neon, zone)
		orb.Shape = Enum.PartType.Ball
		local pl = Instance.new("PointLight")
		pl.Color = def.AccentColor
		pl.Range = 28
		pl.Brightness = 1.4
		pl.Parent = orb
	end

	-- Distinct Low-Part-Count Themed Landmark beside each island's Pit Rim (4-6 parts per island!)
	local lm = Instance.new("Folder")
	lm.Name = "IslandLandmark"
	lm.Parent = zone
	local lmBase = origin + Vector3.new(0, SURFACE, rim + 12)
	if def.Id == 1 then
		-- Classic Mine: Wooden Minehead Crane Arch
		makePartCF("PostL", Vector3.new(2, 18, 2), CFrame.new(lmBase + Vector3.new(-10, 9, 0)), Color3.fromRGB(115, 78, 45), Enum.Material.WoodPlanks, lm)
		makePartCF("PostR", Vector3.new(2, 18, 2), CFrame.new(lmBase + Vector3.new(10, 9, 0)), Color3.fromRGB(115, 78, 45), Enum.Material.WoodPlanks, lm)
		makePartCF("CrossBeam", Vector3.new(24, 2.2, 2.4), CFrame.new(lmBase + Vector3.new(0, 18.5, 0)), Color3.fromRGB(95, 62, 35), Enum.Material.WoodPlanks, lm)
		makePartCF("Lantern", Vector3.new(2.2, 2.6, 2.2), CFrame.new(lmBase + Vector3.new(0, 15.8, 0)), Color3.fromRGB(255, 215, 85), Enum.Material.Neon, lm)
	elseif def.Id == 4 or def.Id == 5 then
		-- Crystal / Frozen: Giant Glowing Crystal / Ice Spire Cluster
		makePartCF("SpireMain", Vector3.new(5, 26, 5), CFrame.new(lmBase + Vector3.new(0, 12, 0)) * CFrame.Angles(math.rad(6), math.rad(15), math.rad(-5)), def.AccentColor, def.Id == 5 and Enum.Material.Ice or Enum.Material.Neon, lm)
		makePartCF("SpireL", Vector3.new(3.5, 16, 3.5), CFrame.new(lmBase + Vector3.new(-6, 7.5, 1.5)) * CFrame.Angles(math.rad(-10), 0, math.rad(18)), def.AccentColor:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon, lm)
		makePartCF("SpireR", Vector3.new(3.5, 14, 3.5), CFrame.new(lmBase + Vector3.new(6, 6.5, -1)) * CFrame.Angles(math.rad(10), 0, math.rad(-18)), def.AccentColor:Lerp(Color3.new(1, 1, 1), 0.2), Enum.Material.Neon, lm)
	elseif def.Id == 6 or def.Id == 10 then
		-- Magma Core / Omega: Twin Basalt Pillars + Glowing Energy Core
		makePartCF("PillarL", Vector3.new(4.5, 22, 4.5), CFrame.new(lmBase + Vector3.new(-9, 11, 0)), Color3.fromRGB(32, 22, 28), Enum.Material.Basalt, lm)
		makePartCF("PillarR", Vector3.new(4.5, 22, 4.5), CFrame.new(lmBase + Vector3.new(9, 11, 0)), Color3.fromRGB(32, 22, 28), Enum.Material.Basalt, lm)
		local orb = makePartCF("CoreOrb", Vector3.new(6.5, 6.5, 6.5), CFrame.new(lmBase + Vector3.new(0, 17, 0)), def.AccentColor, Enum.Material.Neon, lm)
		orb.Shape = Enum.PartType.Ball
	elseif def.Id == 8 or def.Id == 9 then
		-- Neon Cyber / Void Rift: Glowing Neon Cyber Archway
		makePartCF("ArchL", Vector3.new(2.6, 22, 2.6), CFrame.new(lmBase + Vector3.new(-11, 11, 0)), Color3.fromRGB(28, 34, 52), Enum.Material.Metal, lm)
		makePartCF("ArchR", Vector3.new(2.6, 22, 2.6), CFrame.new(lmBase + Vector3.new(11, 11, 0)), Color3.fromRGB(28, 34, 52), Enum.Material.Metal, lm)
		makePartCF("NeonTop", Vector3.new(25, 2.2, 2.2), CFrame.new(lmBase + Vector3.new(0, 22.5, 0)), def.AccentColor, Enum.Material.Neon, lm)
		makePartCF("NeonSub", Vector3.new(19, 1.2, 1.2), CFrame.new(lmBase + Vector3.new(0, 19.2, 0)), Color3.fromRGB(255, 75, 210), Enum.Material.Neon, lm)
	else
		-- Mossy / Sandstone / Emerald: Tiered Monument Obelisk
		makePartCF("Base", Vector3.new(10, 3, 10), CFrame.new(lmBase + Vector3.new(0, 1.5, 0)), def.WallColor, Enum.Material.Sandstone, lm)
		makePartCF("Shaft", Vector3.new(5.5, 18, 5.5), CFrame.new(lmBase + Vector3.new(0, 12, 0)), def.WallColor:Lerp(Color3.new(1, 1, 1), 0.12), Enum.Material.Slate, lm)
		makePartCF("Cap", Vector3.new(6.5, 2.4, 6.5), CFrame.new(lmBase + Vector3.new(0, 22.2, 0)), def.AccentColor, Enum.Material.Neon, lm)
	end

	-- Richer Themed Decor & Landmarks around the bigger plaza
	local decor = Instance.new("Folder")
	decor.Name = "WorldDecor"
	decor.Parent = zone
	local dOff = zoneHalf - 28
	for _, offset in {
		Vector3.new(-dOff, SURFACE, 56),
		Vector3.new(-dOff, SURFACE, -58),
		Vector3.new(-dOff, SURFACE, 112),
		Vector3.new(dOff, SURFACE, -66),
		Vector3.new(dOff, SURFACE, -112),
		Vector3.new(-dOff + 36, SURFACE, -dOff + 18),
		Vector3.new(dOff - 36, SURFACE, -dOff + 18),
	} do
		buildDecor(def.DecorType, origin + offset, def.AccentColor, decor)
	end

	-- Pit Shell (Walls, Emergency Ladders, Bedrock)
	local shell = Instance.new("Folder")
	shell.Name = "PitShell"
	shell.Parent = worldFolder

	local notch = 1
	local notchDepth = HALF + 2
	for _, s in { 1, -1 } do
		local tag = s > 0 and "PX" or "NX"
		makeBox("Wall_" .. tag .. "_A", origin, s * HALF, BOTTOM, -outer, s * outer, SURFACE, -notch, def.WallColor, Enum.Material.Slate, shell)
		makeBox("Wall_" .. tag .. "_B", origin, s * HALF, BOTTOM, notch, s * outer, SURFACE, outer, def.WallColor, Enum.Material.Slate, shell)
		makeBox("Wall_" .. tag .. "_Back", origin, s * notchDepth, BOTTOM, -notch, s * outer, SURFACE, notch, def.WallColor, Enum.Material.Slate, shell)
		makeLadder("Ladder_" .. tag, origin, s * (HALF + 1), 0, shell)
	end
	for _, s in { 1, -1 } do
		local tag = s > 0 and "PZ" or "NZ"
		makeBox("Wall_" .. tag .. "_A", origin, -HALF, BOTTOM, s * HALF, -notch, SURFACE, s * outer, def.WallColor, Enum.Material.Slate, shell)
		makeBox("Wall_" .. tag .. "_B", origin, notch, BOTTOM, s * HALF, HALF, SURFACE, s * outer, def.WallColor, Enum.Material.Slate, shell)
		makeBox("Wall_" .. tag .. "_Back", origin, -notch, BOTTOM, s * notchDepth, notch, SURFACE, s * outer, def.WallColor, Enum.Material.Slate, shell)
		makeLadder("Ladder_" .. tag, origin, 0, s * (HALF + 1), shell)
	end

	makeBox("Bedrock", origin, -outer, BOTTOM - 4, -outer, outer, BOTTOM, outer, Color3.fromRGB(26, 22, 30), Enum.Material.Basalt, shell)

	return {
		Def = def,
		Folder = worldFolder,
		BlocksFolder = blocksFolder,
		SpawnCFrame = spawnCF + Vector3.new(0, 4, 0),
		SellZone = sellZone,
		BlockParts = {},
		MinedCells = {},
		PitSpawned = false,
	}
end

----------------------------------------------------------------------
-- On-Demand Block & Tough Lucky Block Spawning
----------------------------------------------------------------------
local function addLuckyFace(part: BasePart, face: Enum.NormalId)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.LightInfluence = 0
	sg.Parent = part

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = "?"
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextStrokeColor3 = Color3.fromRGB(120, 65, 0)
	lbl.TextStrokeTransparency = 0
	lbl.Parent = sg
end

local function spawnBlock(worldId: number, x: number, row: number, z: number)
	local ws = worldStates[worldId]
	if not ws then
		return
	end
	local key = cellKey(x, row, z)
	if ws.BlockParts[key] or ws.MinedCells[key] then
		return
	end

	local baseLayer = Config.GetLayerForRow(row)
	local layer = Config.GetWorldLayer(worldId, baseLayer.Index)
	local roll = math.random()
	local isLucky = row >= 2 and roll < currentLuckyChance
	local isChest = (not isLucky) and row >= 6 and roll < (currentLuckyChance + 0.018)
	local isVein = (not isLucky) and (not isChest) and row >= 3 and roll < (currentLuckyChance + 0.068)

	local baseColor = if isLucky
		then Color3.fromRGB(255, 210, 35)
		elseif isChest then Color3.fromRGB(165, 98, 42)
		elseif isVein then layer.Color:Lerp(Color3.fromRGB(255, 225, 85), 0.55)
		else layer.Color:Lerp(Color3.new(0, 0, 0), math.random() * 0.08)

	local hp = if isLucky
		then (layer.HP * Config.Mine.LuckyHPMultiplier)
		elseif isChest then math.max(4, math.round(layer.HP * 2.5))
		elseif isVein then math.max(3, math.round(layer.HP * 1.6))
		else layer.HP

	local part = Instance.new("Part")
	part.Name = if isLucky then "LuckyBlock" elseif isChest then "TreasureChest" elseif isVein then "RareVein" else "Block"
	part.Anchored = true
	part.Size = Vector3.one * BLOCK
	part.CFrame = CFrame.new(cellCenter(ws.Def.Origin, x, row, z))
	part.Color = baseColor
	part.Material = if isLucky or isVein then Enum.Material.Neon elseif isChest then Enum.Material.WoodPlanks else layer.Material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("MineBlock", true)
	part:SetAttribute("WorldId", worldId)
	part:SetAttribute("Layer", layer.Index)
	part:SetAttribute("LayerName", layer.Name)
	if isLucky then
		part:SetAttribute("LuckyBlock", true)
		addLuckyFace(part, Enum.NormalId.Top)
		addLuckyFace(part, Enum.NormalId.Front)
		addLuckyFace(part, Enum.NormalId.Back)
	elseif isChest then
		part:SetAttribute("TreasureChest", true)
		local hl = Instance.new("Highlight")
		hl.FillColor = Color3.fromRGB(255, 200, 45)
		hl.FillTransparency = 0.65
		hl.OutlineColor = Color3.fromRGB(255, 235, 110)
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = part
	elseif isVein then
		part:SetAttribute("RareVein", true)
		local hl = Instance.new("Highlight")
		hl.FillColor = Color3.fromRGB(255, 225, 85)
		hl.FillTransparency = 0.78
		hl.OutlineColor = Color3.fromRGB(255, 240, 140)
		hl.OutlineTransparency = 0.1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = part
	end
	part.Parent = ws.BlocksFolder

	ws.BlockParts[key] = part
	blockData[part] = {
		WorldId = worldId,
		Key = key,
		X = x,
		Row = row,
		Z = z,
		HP = hp,
		MaxHP = hp,
		Layer = layer,
		BaseColor = baseColor,
		IsLucky = isLucky,
		IsVein = isVein,
		IsChest = isChest,
	}
end

local function revealNeighbors(worldId: number, x: number, row: number, z: number)
	for _, offset in NEIGHBORS do
		local nx, nrow, nz = x + offset.X, row + offset.Y, z + offset.Z
		if inBounds(nx, nrow, nz) then
			spawnBlock(worldId, nx, nrow, nz)
		end
	end
end

local function spawnAirPockets(worldId: number)
	local ws = worldStates[worldId]
	if not ws then
		return
	end
	local pockets: { Vector3 } = {}
	for _, row in { 12, 24 } do
		local gx = math.random(4, GRID - 3)
		local gz = math.random(4, GRID - 3)
		local center = cellCenter(ws.Def.Origin, gx, row, gz)
		table.insert(pockets, center)

		local bubble = Instance.new("Part")
		bubble.Name = "AirPocketBubble"
		bubble.Anchored = true
		bubble.CanCollide = false
		bubble.CanQuery = false
		bubble.CanTouch = false
		bubble.Shape = Enum.PartType.Ball
		bubble.Size = Vector3.one * (Config.AirPocket.Radius * 1.65)
		bubble.Position = center
		bubble.Color = Color3.fromRGB(110, 245, 255)
		bubble.Material = Enum.Material.ForceField
		bubble.Transparency = 0.45
		bubble.Parent = ws.BlocksFolder

		addStudSign(bubble, "🫧 AIR POCKET\n(SAFE BREATH + VEINS)", Color3.fromRGB(145, 245, 255), 7.5, 11, 2.6)

		-- Spawn 2 glowing bonus Rare Veins right beside the Air Pocket!
		for _, dx in { -1, 1 } do
			local vx = math.clamp(gx + dx, 1, GRID)
			spawnBlock(worldId, vx, row, gz)
			local vKey = cellKey(vx, row, gz)
			local vPart = ws.BlockParts[vKey]
			local vData = vPart and blockData[vPart]
			if vPart and vData then
				vData.IsVein = true
				vData.BaseColor = vData.Layer.Color:Lerp(Color3.fromRGB(255, 225, 85), 0.6)
				vPart.Name = "RareVein"
				vPart.Color = vData.BaseColor
				vPart.Material = Enum.Material.Neon
				vPart:SetAttribute("RareVein", true)
			end
		end
	end
	airPockets[worldId] = pockets
end

local function spawnTopRow(worldId: number)
	local ws = worldStates[worldId]
	if not ws then
		return
	end
	ws.PitSpawned = true
	for x = 1, GRID do
		for z = 1, GRID do
			spawnBlock(worldId, x, 1, z)
		end
	end
	spawnAirPockets(worldId)
end

----------------------------------------------------------------------
-- Stylized Speed Race Track Arena
----------------------------------------------------------------------
local function buildRaceArena(parent: Instance): RaceArenaInfo
	local r = Config.Race
	local origin = r.Origin
	local len = r.TrackLength
	local wid = r.TrackWidth
	local hw = wid / 2

	local folder = Instance.new("Folder")
	folder.Name = "RaceArena"
	folder.Parent = parent

	-- Main track deck (starts at Z = 0, runs in +Z direction to Z = len + 30)
	makeBox("TrackDeck", origin, -hw, -3, -24, hw, 0, len + 34, Color3.fromRGB(32, 36, 48), Enum.Material.SmoothPlastic, folder)

	-- Glowing cyan/gold lane dividers
	for lane = -2, 2 do
		local lx = lane * (wid / 6)
		makeBox("LaneLine", origin, lx - 0.18, 0.02, -10, lx + 0.18, 0.12, len, Color3.fromRGB(70, 195, 255), Enum.Material.Neon, folder)
	end

	-- Visible side curbs + tall invisible side walls
	for _, s in { -1, 1 } do
		makeBox("Curb", origin, s * hw - 1.2, 0, -24, s * hw + 1.2, 2.2, len + 34, Color3.fromRGB(255, 195, 45), Enum.Material.Neon, folder)
		local inv = makeBox("SideWall", origin, s * (hw + 2) - 1, 0, -24, s * (hw + 2) + 1, 60, len + 34, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, folder)
		inv.Transparency = 1
		inv.CanCollide = true
		inv.CanQuery = false
		inv.CastShadow = false
	end
	-- Back wall behind start + end wall behind finish
	local backWall = makeBox("BackWall", origin, -hw - 2, 0, -26, hw + 2, 60, -24, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, folder)
	backWall.Transparency = 1
	local endWall = makeBox("EndWall", origin, -hw - 2, 0, len + 34, hw + 2, 60, len + 36, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, folder)
	endWall.Transparency = 1

	-- Start Line & Retractable Start Gate (at Z = 0)
	makeBox("StartStrip", origin, -hw, 0.02, -1, hw, 0.14, 1, Color3.new(1, 1, 1), Enum.Material.Neon, folder)
	local startGate = makeBox("RaceStartGate", origin, -hw, 0, -0.6, hw, 12, 0.6, Color3.fromRGB(255, 65, 75), Enum.Material.Neon, folder)
	startGate.Transparency = 0.35

	-- 4 Neon Checkpoints & Glowing Speed Strips along the punchy 600-stud sprint track
	local speedStrips: { BasePart } = {}
	for i = 1, 4 do
		local cz = len * (i / 5)
		makeBox("CheckL", origin, -hw - 1, 0, cz - 1, -hw + 1, 16, cz + 1, Color3.fromRGB(45, 50, 68), Enum.Material.Metal, folder)
		makeBox("CheckR", origin, hw - 1, 0, cz - 1, hw + 1, 16, cz + 1, Color3.fromRGB(45, 50, 68), Enum.Material.Metal, folder)
		makeBox("CheckTop", origin, -hw - 1, 15, cz - 1, hw + 1, 16.6, cz + 1, Color3.fromRGB(55, 220, 255), Enum.Material.Neon, folder)
		local strip = makeBox("SpeedStrip", origin, -hw + 4, 0.03, cz - 6, hw - 4, 0.14, cz + 6, Color3.fromRGB(65, 255, 130), Enum.Material.Neon, folder)
		strip:SetAttribute("RaceSpeedStrip", true)
		table.insert(speedStrips, strip)
	end

	-- Finish Line Arch (at Z = len)
	local finishPart = makeBox("FinishStrip", origin, -hw, 0.03, len - 2, hw, 0.16, len + 2, Color3.fromRGB(255, 215, 55), Enum.Material.Neon, folder)
	makeBox("FinPillarL", origin, -hw - 1.5, 0, len - 1.5, -hw + 1.5, 18, len + 1.5, Color3.fromRGB(40, 46, 62), Enum.Material.Metal, folder)
	makeBox("FinPillarR", origin, hw - 1.5, 0, len - 1.5, hw + 1.5, 18, len + 1.5, Color3.fromRGB(40, 46, 62), Enum.Material.Metal, folder)
	local finArch = makeBox("FinArch", origin, -hw - 1.5, 17, len - 1.8, hw + 1.5, 19.5, len + 1.8, Color3.fromRGB(255, 210, 45), Enum.Material.Neon, folder)
	addStudSign(finArch, "🏁 FINISH LINE 🏁", Color3.fromRGB(255, 235, 110), 4.5, 20, 4.2)

	-- 12 Starting Lane CFrames facing +Z (toward Finish Line)
	local startPositions: { CFrame } = {}
	for i = 1, 12 do
		local row = math.floor((i - 1) / 6)
		local col = (i - 1) % 6
		local sx = -hw + 4 + col * ((wid - 8) / 5)
		local sz = -8 - row * 6
		local pos = origin + Vector3.new(sx, 3.5, sz)
		table.insert(startPositions, CFrame.lookAt(pos, origin + Vector3.new(sx, 3.5, len)))
	end

	return {
		Origin = origin,
		StartPositions = startPositions,
		StartGate = startGate,
		FinishZ = origin.Z + len,
		FinishPart = finishPart,
		SpeedStrips = speedStrips,
	}
end

----------------------------------------------------------------------
-- Public API (On-Demand 40-Island Building for Instant Startup & 60 FPS)
----------------------------------------------------------------------
function MineManager.EnsureWorldBuilt(worldId: number)
	local id = math.clamp(math.floor(worldId), 1, #Config.Worlds)
	if worldStates[id] then
		return
	end
	local ws = buildWorld(Config.GetWorld(id))
	worldStates[id] = ws
	spawnTopRow(id)
	WorldBuiltEvent:Fire(id)
end

function MineManager.Init()
	if initialized then
		return
	end
	initialized = true

	local oldBaseplate = Workspace:FindFirstChild("Baseplate")
	if oldBaseplate then
		oldBaseplate:Destroy()
	end
	local existing = Workspace:FindFirstChild("Mine")
	if existing then
		existing:Destroy()
	end

	-- Setup Rich 3D Volumetric Clouds + Atmosphere + Bloom + ColorCorrection + SunRays!
	if not Workspace.Terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.58
		clouds.Density = 0.62
		clouds.Color = Color3.fromRGB(245, 248, 255)
		clouds.Parent = Workspace.Terrain
	end
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.26
		atmo.Offset = 0.25
		atmo.Color = Color3.fromRGB(195, 220, 245)
		atmo.Decay = Color3.fromRGB(120, 145, 175)
		atmo.Glare = 0.15
		atmo.Haze = 0.65
		atmo.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.32
		bloom.Size = 18
		bloom.Threshold = 1.65
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.14
		cc.Contrast = 0.06
		cc.Brightness = 0.02
		cc.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.08
		rays.Spread = 0.75
		rays.Parent = Lighting
	end

	mapFolder = Instance.new("Folder")
	mapFolder.Name = "Mine"

	-- Build Island 1 (Hub) + Race Arena immediately; Islands 2..40 build on-demand when visited!
	local ws1 = buildWorld(Config.Worlds[1])
	worldStates[1] = ws1
	spawnTopRow(1)
	raceArena = buildRaceArena(mapFolder)

	mapFolder.Parent = Workspace

	-- Deterministic integrity check on startup (verifies 10 islands, 30 eggs, 50 shovels, 30 backpacks)
	if #Config.Worlds ~= 10 or #Config.Eggs ~= 30 or #Config.Shovels ~= 50 or #Config.Backpacks ~= 30 then
		warn(string.format(
			"[MineManager] Config count mismatch: Worlds=%d Eggs=%d Shovels=%d Backpacks=%d",
			#Config.Worlds,
			#Config.Eggs,
			#Config.Shovels,
			#Config.Backpacks
		))
	end
end

function MineManager.EnsureWorldPitSpawned(worldId: number)
	MineManager.EnsureWorldBuilt(worldId)
	local ws = worldStates[worldId]
	if ws and not ws.PitSpawned then
		spawnTopRow(worldId)
	end
end

function MineManager.SetWatchtowerOverride(active: boolean, title: string?, sub: string?, color: Color3?)
	watchtowerOverride = active
	if active and title and sub and color then
		for _, entry in watchtowerBoards do
			if entry.Title.Parent then
				entry.Title.Text = title
				entry.Title.TextColor3 = color
				entry.Sub.Text = sub
				entry.Beacon.Color = color
			end
		end
	end
end

function MineManager.UpdateWatchtowers(title: string, sub: string, color: Color3)
	if watchtowerOverride then
		return
	end
	for _, entry in watchtowerBoards do
		if entry.Title.Parent then
			entry.Title.Text = title
			entry.Title.TextColor3 = color
			entry.Sub.Text = sub
			entry.Beacon.Color = color
		end
	end
end

function MineManager.GetActivePitBlocks(worldId: number): { BasePart }
	local ws = worldStates[worldId]
	if not ws or not ws.PitSpawned then
		return {}
	end
	local list: { BasePart } = {}
	for _, part in ws.BlockParts do
		if part.Parent then
			table.insert(list, part)
		end
	end
	return list
end

-- Collapses a cracked fault-line tile, carves 1 extra block deeper, and exposes a guaranteed Rare Vein pocket!
function MineManager.CollapseFaultTile(part: BasePart): (Vector3?, number?)
	local data = blockData[part]
	if not data then
		return nil, nil
	end
	local ws = worldStates[data.WorldId]
	if not ws then
		return nil, nil
	end
	local worldId = data.WorldId
	local bx, brow, bz = data.X, data.Row, data.Z
	local pos = part.Position

	ws.MinedCells[data.Key] = true
	ws.BlockParts[data.Key] = nil
	blockData[part] = nil
	part:Destroy()
	revealNeighbors(worldId, bx, brow, bz)

	-- Collapse 1 additional tile directly beneath if within bounds
	local deepRow = brow + 1
	if inBounds(bx, deepRow, bz) then
		local deepKey = cellKey(bx, deepRow, bz)
		local deepPart = ws.BlockParts[deepKey]
		if deepPart then
			ws.MinedCells[deepKey] = true
			ws.BlockParts[deepKey] = nil
			blockData[deepPart] = nil
			deepPart:Destroy()
			revealNeighbors(worldId, bx, deepRow, bz)
		end
	end

	-- Upgrade the newly exposed floor tile directly underneath into a guaranteed glowing Rare Vein!
	local veinRow = brow + 2
	if inBounds(bx, veinRow, bz) then
		local vKey = cellKey(bx, veinRow, bz)
		local vPart = ws.BlockParts[vKey]
		local vData = vPart and blockData[vPart]
		if vPart and vData and not vData.IsLucky and not vData.IsChest then
			vData.IsVein = true
			vData.BaseColor = vData.Layer.Color:Lerp(Color3.fromRGB(255, 225, 85), 0.6)
			vPart.Name = "RareVein"
			vPart.Color = vData.BaseColor
			vPart.Material = Enum.Material.Neon
			vPart:SetAttribute("RareVein", true)
			if not vPart:FindFirstChildOfClass("Highlight") then
				local hl = Instance.new("Highlight")
				hl.FillColor = Color3.fromRGB(255, 225, 85)
				hl.FillTransparency = 0.72
				hl.OutlineColor = Color3.fromRGB(255, 240, 140)
				hl.OutlineTransparency = 0.05
				hl.DepthMode = Enum.HighlightDepthMode.Occluded
				hl.Parent = vPart
			end
		end
	end

	return pos, worldId
end

function MineManager.SetLuckyChance(chance: number)
	currentLuckyChance = math.clamp(chance, 0, 0.35)
end

function MineManager.IsBlock(part: Instance): boolean
	return part:IsA("BasePart") and blockData[part] ~= nil
end

function MineManager.GetBlockLayer(part: BasePart): Config.MineLayer?
	local data = blockData[part]
	return data and data.Layer
end

function MineManager.DamageBlock(part: BasePart, damage: number): DamageResult?
	local data = blockData[part]
	if not data then
		return nil
	end
	local ws = worldStates[data.WorldId]
	if not ws then
		return nil
	end

	data.HP = math.max(data.HP - damage, 0)
	local position = part.Position
	local result: DamageResult = {
		Broken = data.HP <= 0,
		Value = 0,
		WorldId = data.WorldId,
		LayerIndex = data.Layer.Index,
		LayerName = data.Layer.Name,
		HP = data.HP,
		MaxHP = data.MaxHP,
		Position = position,
		Color = data.BaseColor,
		IsLucky = data.IsLucky,
		IsVein = data.IsVein,
		IsChest = data.IsChest,
	}

	if result.Broken then
		result.Value = data.Layer.Value
		ws.MinedCells[data.Key] = true
		ws.BlockParts[data.Key] = nil
		blockData[part] = nil
		revealNeighbors(data.WorldId, data.X, data.Row, data.Z)
		part:Destroy()
	else
		local damageAlpha = 1 - data.HP / data.MaxHP
		part.Color = data.BaseColor:Lerp(Color3.new(0, 0, 0), damageAlpha * 0.55)
		result.Color = part.Color
	end

	return result
end

function MineManager.GetSellZones(): { BasePart }
	local list: { BasePart } = {}
	for _, ws in worldStates do
		table.insert(list, ws.SellZone)
	end
	return list
end

function MineManager.GetAllShopPads(): { ShopPadEntry }
	return allShopPads
end

function MineManager.GetOverchargePads(): { { Pad: BasePart, WorldId: number } }
	return overchargePads
end

function MineManager.IsInAirPocket(worldId: number, pos: Vector3): boolean
	local list = airPockets[worldId]
	if not list then
		return false
	end
	local r = Config.AirPocket.Radius
	for _, center in list do
		if (pos - center).Magnitude <= r then
			return true
		end
	end
	return false
end

function MineManager.GetWorldGates(): { BasePart }
	return worldGates
end

function MineManager.GetEggZones(): { [string]: BasePart }
	return eggZones
end

function MineManager.GetLandPlots(): { LandPlotInfo }
	return landPlots
end

function MineManager.GetRaceArena(): RaceArenaInfo
	return raceArena
end

function MineManager.GetRebirthZone(): BasePart
	return rebirthZone
end

function MineManager.GetLeaderboardSurface(): SurfaceGui
	return leaderboardSurface
end

function MineManager.GetMapFolder(): Folder
	return mapFolder
end

function MineManager.GetWorldSpawnCFrame(worldId: number): CFrame
	MineManager.EnsureWorldBuilt(worldId)
	local ws = worldStates[worldId] or worldStates[1]
	return ws.SpawnCFrame
end

function MineManager.GetSpawnCFrame(): CFrame
	return worldStates[1].SpawnCFrame
end

function MineManager.GetPitBounds(): { Half: number, SurfaceY: number, BottomY: number, Depth: number }
	return {
		Half = HALF,
		SurfaceY = SURFACE,
		BottomY = BOTTOM,
		Depth = DEPTH,
	}
end

function MineManager.GetNearestWorldId(position: Vector3): number
	local bestId = 1
	local bestDist = math.huge
	for _, def in Config.Worlds do
		local d = (position - def.Origin).Magnitude
		if d < bestDist then
			bestDist = d
			bestId = def.Id
		end
	end
	return bestId
end

function MineManager.ResetMine()
	if not initialized then
		MineManager.Init()
		return
	end

	-- Only reset worlds that have actually been spawned/visited for zero lag across 20 islands
	for id, ws in worldStates do
		if ws.PitSpawned then
			for _, part in ws.BlockParts do
				blockData[part] = nil
			end
			ws.BlocksFolder:ClearAllChildren()
			table.clear(ws.BlockParts)
			table.clear(ws.MinedCells)
			spawnTopRow(id)
		end
	end

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if character and root and root:IsA("BasePart") and root.Position.Y < SURFACE - 1 then
			local worldId = MineManager.GetNearestWorldId(root.Position)
			character:PivotTo(MineManager.GetWorldSpawnCFrame(worldId))
		end
	end
end

return MineManager
