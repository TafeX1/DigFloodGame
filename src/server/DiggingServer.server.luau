-- DiggingServer
-- Leaderstats, shovel tools, server-authoritative digging and the SellZone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

local DIG = Config.Digging
local TOOL_NAME = DIG.ToolName
local JUMP_POWER = 56 -- ~8 stud jump: lets players stair-step out of 6-stud blocks

----------------------------------------------------------------------
-- Remotes
----------------------------------------------------------------------
local remotesFolder = ReplicatedStorage:FindFirstChild(Config.Remotes.FolderName)
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = Config.Remotes.FolderName
	remotesFolder.Parent = ReplicatedStorage
end

local function getRemote(name: string): RemoteEvent
	local remote = remotesFolder:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotesFolder
	end
	return remote :: RemoteEvent
end

local DigRequest = getRemote(Config.Remotes.DigRequest)
local DigFeedback = getRemote(Config.Remotes.DigFeedback)
local SellFeedback = getRemote(Config.Remotes.SellFeedback)
local JetpackFX = getRemote(Config.Remotes.JetpackFX)

local gameHooks = ServerStorage:FindFirstChild("GameHooks")
if not gameHooks then
	gameHooks = Instance.new("BindableEvent")
	gameHooks.Name = "GameHooks"
	gameHooks.Parent = ServerStorage
end
local GameHooksEvent = gameHooks :: BindableEvent

local bossHitHook = ServerStorage:FindFirstChild("BossHitHook")
if not bossHitHook then
	bossHitHook = Instance.new("BindableEvent")
	bossHitHook.Name = "BossHitHook"
	bossHitHook.Parent = ServerStorage
end
local BossHitHookEvent = bossHitHook :: BindableEvent

local shaftHitHook = ServerStorage:FindFirstChild("ShaftHitHook")
if not shaftHitHook then
	shaftHitHook = Instance.new("BindableEvent")
	shaftHitHook.Name = "ShaftHitHook"
	shaftHitHook.Parent = ServerStorage
end
local ShaftHitHookEvent = shaftHitHook :: BindableEvent

local artifactDropHook = ServerStorage:FindFirstChild("ArtifactDropHook")
if not artifactDropHook then
	artifactDropHook = Instance.new("BindableEvent")
	artifactDropHook.Name = "ArtifactDropHook"
	artifactDropHook.Parent = ServerStorage
end
local ArtifactDropHookEvent = artifactDropHook :: BindableEvent

-- Dev / future Round Manager hook:  game.ServerStorage.ResetMine:Fire()
local resetEvent = Instance.new("BindableEvent")
resetEvent.Name = "ResetMine"
resetEvent.Parent = ServerStorage
resetEvent.Event:Connect(function()
	MineManager.ResetMine()
end)

----------------------------------------------------------------------
-- World
----------------------------------------------------------------------
MineManager.Init()

----------------------------------------------------------------------
-- Player data (temporary, no DataStore in Phase 1)
----------------------------------------------------------------------
local lastSwing: { [Player]: number } = {}
local lastSell: { [Player]: number } = {}

local function getStat(player: Player, name: string): NumberValue?
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(name)
	if stat and (stat:IsA("NumberValue") or stat:IsA("IntValue")) then
		return stat :: any
	end
	return nil
end

local function safeAddCurrency(player: Player, worldId: number, amount: number): number
	local attr = Config.GetCurrencyAttr(worldId)
	local curAttr = player:GetAttribute(attr)
	local cur = typeof(curAttr) == "number" and curAttr or 0
	local nextVal = math.clamp(math.floor(cur + amount), 0, 1e12)
	player:SetAttribute(attr, nextVal)
	if worldId == 1 then
		local cash = getStat(player, "Cash")
		if cash then
			cash.Value = nextVal
		end
	end
	return nextVal
end

local function getShovelLevel(player: Player): number
	local level = player:GetAttribute("EquippedShovelLevel") or player:GetAttribute("ShovelLevel")
	if typeof(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Config.Shovels)
end

local function getBackpackLevel(player: Player): number
	local level = player:GetAttribute("EquippedBackpackLevel")
	if typeof(level) ~= "number" then
		level = player:GetAttribute("BackpackLevel")
	end
	if typeof(level) ~= "number" then
		return 0
	end
	return math.clamp(math.floor(level), 0, #Config.Backpacks)
end

local function getDigGlovesLevel(player: Player): number
	local level = player:GetAttribute("DigGlovesLevel")
	if typeof(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Config.DigGloves)
end

local function getLuckyLevel(player: Player): number
	local level = player:GetAttribute("LuckyLevel")
	if typeof(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Config.LuckyUpgrades)
end

local function getJetpackLevel(player: Player): number
	local level = player:GetAttribute("JetpackLevel")
	if typeof(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Config.Jetpacks)
end

local function hasTempDigBoost(player: Player): boolean
	local endTime = player:GetAttribute("TempDigBoostEnd")
	return typeof(endTime) == "number" and endTime > os.time()
end

local function getMultiplierLevel(player: Player): number
	local level = player:GetAttribute("MultiplierLevel")
	if typeof(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Config.Multipliers)
end

local function getSpeedLevel(player: Player): number
	local level = player:GetAttribute("SpeedLevel")
	if typeof(level) ~= "number" then
		return 1
	end
	return math.clamp(math.floor(level), 1, #Config.SpeedBoots)
end

local function getBackpackItems(player: Player): number
	local items = player:GetAttribute("BackpackItems")
	if typeof(items) ~= "number" then
		return 0
	end
	return math.max(0, math.floor(items))
end

local function getEquippedShovelSkin(player: Player): string
	local s = player:GetAttribute("EquippedShovelSkin")
	return typeof(s) == "string" and s or "Classic"
end

local function getActiveEvent(): Config.SpecialEventDef
	local key = ReplicatedStorage:GetAttribute("ActiveEvent")
	return Config.GetSpecialEvent(typeof(key) == "string" and key or "Normal")
end

local function hasTempBoost(player: Player): boolean
	local endTime = player:GetAttribute("TempBoostEnd")
	return typeof(endTime) == "number" and endTime > os.time()
end

local function addTempBoost(player: Player, seconds: number)
	local now = os.time()
	local cur = player:GetAttribute("TempBoostEnd")
	local base = typeof(cur) == "number" and math.max(now, cur) or now
	player:SetAttribute("TempBoostEnd", base + seconds)
end

-- Custom 3D AI Mesh Folder Structure (drop Meshy/Tripo .fbx/.glb Models here with zero code changes!)
local customModelsFolder = ReplicatedStorage:FindFirstChild("CustomModels")
if not customModelsFolder then
	customModelsFolder = Instance.new("Folder")
	customModelsFolder.Name = "CustomModels"
	customModelsFolder.Parent = ReplicatedStorage
end
local customShovelsFolder = customModelsFolder:FindFirstChild("Shovels")
if not customShovelsFolder then
	customShovelsFolder = Instance.new("Folder")
	customShovelsFolder.Name = "Shovels"
	customShovelsFolder.Parent = customModelsFolder
end
if not customModelsFolder:FindFirstChild("Pets") then
	local pf = Instance.new("Folder")
	pf.Name = "Pets"
	pf.Parent = customModelsFolder
end

local function applyWalkSpeed(player: Player, humanoid: Humanoid?)
	local hum = humanoid
	if not hum and player.Character then
		hum = player.Character:FindFirstChildOfClass("Humanoid")
	end
	if hum then
		local baseSpeed = Config.GetSpeedBoots(getSpeedLevel(player)).WalkSpeed
		local vipMult = player:GetAttribute("GP_VIP") == true and 1.20 or 1.0
		local petBonusAttr = player:GetAttribute("PetSpeedBonus")
		local traitSpdAttr = player:GetAttribute("PetTraitSpeed")
		local petBonus = (typeof(petBonusAttr) == "number" and petBonusAttr or 0) + (typeof(traitSpdAttr) == "number" and traitSpdAttr or 0)
		local inRace = player:GetAttribute("InRace") == true
		if inRace then
			local racePetBonus = math.clamp(petBonus, 0, Config.PetUpgrades.MaxRaceSpeedBonus)
			local stripBoost = player:GetAttribute("RaceStripBoost") == true and Config.Race.SpeedStripBoost or 0
			hum.WalkSpeed = (baseSpeed * vipMult + Config.Race.BaseRaceSpeedBonus) * (1 + racePetBonus) + stripBoost
		else
			hum.WalkSpeed = baseSpeed * vipMult * (1 + math.clamp(petBonus, 0, Config.PetUpgrades.MaxTotalSpeedBonus))
		end
	end
end

----------------------------------------------------------------------
-- Shovel tool (with progressive Visual Flex across all 5 tiers)
----------------------------------------------------------------------
local function makeToolPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	cframe: CFrame,
	parent: Instance,
	weldTo: BasePart
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = cframe
	part.Parent = parent

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = weldTo
	weld.Part1 = part
	weld.Parent = weldTo

	return part
end

local function addSwingTrail(part: BasePart, color: Color3, width: number)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(-width * 0.5, 0, -0.4)
	a0.Parent = part

	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(width * 0.5, 0, -0.4)
	a1.Parent = part

	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.LightEmission = 0.65
	trail.Lifetime = 0.14
	trail.MinLength = 0.25
	trail.Parent = part
end

local function buildShovelTool(level: number, skinId: string): Tool
	local shovel = Config.GetShovel(level)
	local skin = Config.GetShovelSkin(skinId)
	local useSkin = skin.Id ~= "Classic"

	-- Check ReplicatedStorage.CustomModels.Shovels first for drop-in Meshy/Tripo 3D assets!
	local customAsset = customShovelsFolder:FindFirstChild(shovel.Name) or customShovelsFolder:FindFirstChild("Shovel_" .. tostring(shovel.Level))
	if customAsset then
		if customAsset:IsA("Tool") then
			local clone = customAsset:Clone()
			clone.Name = TOOL_NAME
			clone.ToolTip = shovel.Name
			clone.CanBeDropped = false
			clone:SetAttribute("ShovelLevel", shovel.Level)
			clone:SetAttribute("ShovelName", shovel.Name)
			clone:SetAttribute("ShovelSkin", skin.Id)
			return clone
		elseif customAsset:IsA("BasePart") or customAsset:IsA("Model") then
			local tool = Instance.new("Tool")
			tool.Name = TOOL_NAME
			tool.ToolTip = shovel.Name
			tool.CanBeDropped = false
			tool.RequiresHandle = true
			tool:SetAttribute("ShovelLevel", shovel.Level)
			tool:SetAttribute("ShovelName", shovel.Name)
			tool:SetAttribute("ShovelSkin", skin.Id)
			local clone = customAsset:Clone()
			clone.Parent = tool
			local handlePart = clone:IsA("BasePart") and clone or clone:FindFirstChild("Handle") or clone:FindFirstChildWhichIsA("BasePart", true)
			if handlePart and handlePart:IsA("BasePart") then
				handlePart.Name = "Handle"
				handlePart.CanCollide = false
				handlePart.Massless = true
				handlePart.Parent = tool
			end
			return tool
		end
	end

	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = shovel.Name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = CFrame.new(0, 0, 1.45)
	tool:SetAttribute("ShovelLevel", shovel.Level)
	tool:SetAttribute("ShovelName", shovel.Name)
	tool:SetAttribute("ShovelSkin", skin.Id)

	local bladeColor = useSkin and skin.PrimaryColor or shovel.Color
	local accentColor = useSkin and skin.AccentColor or shovel.Color:Lerp(Color3.new(1, 1, 1), 0.3)

	local handleColor = Color3.fromRGB(115, 78, 45)
	local handleMat = Enum.Material.Wood
	local gripColor = Color3.fromRGB(70, 48, 30)
	local handleLen = 4.0
	if level == 2 then
		handleColor = Color3.fromRGB(88, 60, 38)
		gripColor = Color3.fromRGB(52, 52, 58)
	elseif level == 3 then
		handleColor = Color3.fromRGB(72, 78, 90)
		handleMat = Enum.Material.Metal
		gripColor = Color3.fromRGB(35, 38, 46)
		handleLen = 4.2
	elseif level == 4 then
		handleColor = Color3.fromRGB(42, 35, 30)
		handleMat = Enum.Material.SmoothPlastic
		gripColor = Color3.fromRGB(165, 30, 45)
		handleLen = 4.4
	elseif level >= 5 then
		handleColor = Color3.fromRGB(28, 30, 42)
		handleMat = Enum.Material.Metal
		gripColor = Color3.fromRGB(18, 20, 28)
		handleLen = 4.5
	end
	if useSkin then
		handleColor = skin.HandleColor
		handleMat = Enum.Material.Metal
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.3, handleLen)
	handle.Color = handleColor
	handle.Material = handleMat
	handle.CanCollide = false
	handle.Massless = true
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	local tipZ = -(handleLen * 0.5)
	local backZ = handleLen * 0.5

	makeToolPart("GripWrap", Vector3.new(0.38, 0.38, 1.35), gripColor, Enum.Material.Fabric, handle.CFrame * CFrame.new(0, 0, backZ - 0.85), tool, handle)
	makeToolPart("Pommel", Vector3.new(0.46, 0.46, 0.32), (useSkin or level >= 4) and accentColor or Color3.fromRGB(85, 90, 100), (useSkin and skin.NeonAccent or level >= 5) and Enum.Material.Neon or Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0, backZ + 0.08), tool, handle)

	local primaryHead: BasePart
	if level == 1 then
		makeToolPart("Band", Vector3.new(0.42, 0.42, 0.3), useSkin and accentColor or Color3.fromRGB(85, 85, 90), Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0, tipZ + 0.05), tool, handle)
		primaryHead = makeToolPart("Head", Vector3.new(1.35, 0.18, 1.45), bladeColor, useSkin and skin.Material or Enum.Material.WoodPlanks, handle.CFrame * CFrame.new(0, -0.06, tipZ - 0.72) * CFrame.Angles(math.rad(-6), 0, 0), tool, handle)
		makeToolPart("SideL", Vector3.new(0.14, 0.34, 1.35), bladeColor:Lerp(Color3.new(0, 0, 0), 0.12), useSkin and skin.Material or Enum.Material.Wood, handle.CFrame * CFrame.new(-0.65, 0.06, tipZ - 0.68), tool, handle)
		makeToolPart("SideR", Vector3.new(0.14, 0.34, 1.35), bladeColor:Lerp(Color3.new(0, 0, 0), 0.12), useSkin and skin.Material or Enum.Material.Wood, handle.CFrame * CFrame.new(0.65, 0.06, tipZ - 0.68), tool, handle)
		addSwingTrail(primaryHead, useSkin and accentColor or Color3.fromRGB(220, 195, 160), 1.1)
	elseif level == 2 then
		makeToolPart("Guard", Vector3.new(0.95, 0.46, 0.35), useSkin and accentColor or Color3.fromRGB(95, 98, 105), Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0, tipZ + 0.02), tool, handle)
		primaryHead = makeToolPart("Head", Vector3.new(1.55, 0.24, 1.6), bladeColor, useSkin and skin.Material or Enum.Material.Slate, handle.CFrame * CFrame.new(0, -0.05, tipZ - 0.8) * CFrame.Angles(math.rad(-7), 0, 0), tool, handle)
		makeToolPart("BevelTip", Vector3.new(1.1, 0.18, 0.55), accentColor, useSkin and skin.Material or Enum.Material.Cobblestone, handle.CFrame * CFrame.new(0, -0.13, tipZ - 1.72) * CFrame.Angles(math.rad(-7), 0, 0), tool, handle)
		addSwingTrail(primaryHead, useSkin and accentColor or Color3.fromRGB(190, 195, 205), 1.3)
	elseif level == 3 then
		makeToolPart("Guard", Vector3.new(1.2, 0.42, 0.4), accentColor, Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0, tipZ), tool, handle)
		primaryHead = makeToolPart("Head", Vector3.new(1.72, 0.22, 1.75), bladeColor, useSkin and skin.Material or Enum.Material.Metal, handle.CFrame * CFrame.new(0, -0.05, tipZ - 0.9) * CFrame.Angles(math.rad(-8), 0, 0), tool, handle)
		makeToolPart("Spine", Vector3.new(0.32, 0.36, 1.4), accentColor, (useSkin and skin.NeonAccent) and Enum.Material.Neon or Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0.06, tipZ - 0.72) * CFrame.Angles(math.rad(-8), 0, 0), tool, handle)
		makeToolPart("Tip", Vector3.new(1.12, 0.18, 0.65), accentColor, useSkin and skin.Material or Enum.Material.Metal, handle.CFrame * CFrame.new(0, -0.16, tipZ - 1.95) * CFrame.Angles(math.rad(-8), 0, 0), tool, handle)
		addSwingTrail(primaryHead, useSkin and accentColor or Color3.fromRGB(220, 235, 255), 1.5)
	elseif level == 4 then
		makeToolPart("Ring1", Vector3.new(0.46, 0.46, 0.22), bladeColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0, tipZ + 0.65), tool, handle)
		makeToolPart("Guard", Vector3.new(1.45, 0.48, 0.45), bladeColor, Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0, tipZ), tool, handle)
		primaryHead = makeToolPart("Head", Vector3.new(1.9, 0.24, 1.95), bladeColor, useSkin and skin.Material or Enum.Material.Foil, handle.CFrame * CFrame.new(0, -0.06, tipZ - 1.0) * CFrame.Angles(math.rad(-8), 0, 0), tool, handle)
		makeToolPart("Spine", Vector3.new(0.38, 0.38, 1.55), accentColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0.08, tipZ - 0.85) * CFrame.Angles(math.rad(-8), 0, 0), tool, handle)
		local edge = makeToolPart("NeonEdge", Vector3.new(1.5, 0.16, 0.65), accentColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, -0.18, tipZ - 2.1) * CFrame.Angles(math.rad(-8), 0, 0), tool, handle)
		addSwingTrail(edge, bladeColor, 1.8)
	else
		makeToolPart("Chassis", Vector3.new(1.05, 1.05, 1.45), Color3.fromRGB(26, 28, 38), Enum.Material.Metal, handle.CFrame * CFrame.new(0, 0, tipZ - 0.55), tool, handle)
		makeToolPart("CoreStrip", Vector3.new(1.16, 0.24, 1.2), bladeColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0, tipZ - 0.55), tool, handle)
		makeToolPart("FinL", Vector3.new(0.22, 0.72, 1.25), Color3.fromRGB(45, 48, 64), Enum.Material.Metal, handle.CFrame * CFrame.new(-0.68, 0, tipZ - 0.6) * CFrame.Angles(0, 0, math.rad(15)), tool, handle)
		makeToolPart("FinR", Vector3.new(0.22, 0.72, 1.25), Color3.fromRGB(45, 48, 64), Enum.Material.Metal, handle.CFrame * CFrame.new(0.68, 0, tipZ - 0.6) * CFrame.Angles(0, 0, math.rad(-15)), tool, handle)
		makeToolPart("LaserRing1", Vector3.new(1.38, 1.38, 0.3), bladeColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0, tipZ - 1.4) * CFrame.Angles(0, 0, math.rad(45)), tool, handle)
		makeToolPart("LaserRing2", Vector3.new(1.02, 1.02, 0.3), accentColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0, tipZ - 1.85), tool, handle)
		makeToolPart("LaserRing3", Vector3.new(0.7, 0.7, 0.28), accentColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0, tipZ - 2.25) * CFrame.Angles(0, 0, math.rad(45)), tool, handle)
		primaryHead = makeToolPart("LaserTip", Vector3.new(0.42, 0.42, 1.15), accentColor, Enum.Material.Neon, handle.CFrame * CFrame.new(0, 0, tipZ - 2.75), tool, handle)
		addSwingTrail(primaryHead, bladeColor, 1.5)
	end

	-- Glow & Sparkles on Tier 4/5 OR any Neon skin
	if level >= 4 or (useSkin and skin.NeonAccent) then
		local light = Instance.new("PointLight")
		light.Color = bladeColor
		light.Range = level >= 5 and 18 or 12
		light.Brightness = level >= 5 and 2.5 or 1.7
		light.Parent = primaryHead

		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Color = ColorSequence.new(accentColor, bladeColor)
		sparkles.LightEmission = 0.95
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, level >= 5 and 0.55 or 0.38),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Lifetime = NumberRange.new(0.28, 0.65)
		sparkles.Rate = level >= 5 and 22 or 12
		sparkles.Speed = NumberRange.new(1.5, 5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = primaryHead
	end

	return tool
end

local function removeShovels(player: Player)
	local containers: { Instance? } = { player:FindFirstChildOfClass("Backpack"), player.Character }
	for _, container in containers do
		if container then
			for _, child in container:GetChildren() do
				if child:IsA("Tool") and child.Name == TOOL_NAME then
					child:Destroy()
				end
			end
		end
	end
end

local function giveShovel(player: Player, autoEquip: boolean)
	local character = player.Character
	if not character then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
	if not backpack then
		return
	end

	removeShovels(player)
	local tool = buildShovelTool(getShovelLevel(player), getEquippedShovelSkin(player))
	tool.Parent = backpack

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if autoEquip and humanoid and humanoid.Health > 0 and character:IsDescendantOf(Workspace) then
		humanoid:EquipTool(tool)
	end
end

----------------------------------------------------------------------
-- Visible 3D Jetpack Model welded to Player's Back (tier + skin aware)
----------------------------------------------------------------------
local function attachJetpackModel(player: Player, character: Model?)
	local char = character or player.Character
	if not char then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end

	local old = char:FindFirstChild("JetpackModel")
	if old then
		old:Destroy()
	end

	local jpTier = Config.GetJetpack(getJetpackLevel(player))
	local skinId = player:GetAttribute("EquippedJetpackSkin")
	local useSkin = typeof(skinId) == "string" and skinId ~= "Classic"
	local skin = useSkin and Config.GetJetpackSkin(skinId :: string) or nil

	local frameCol = skin and skin.FrameColor or jpTier.FrameColor
	local flameCol = skin and skin.FlameColor or jpTier.FlameColor
	local coreCol = skin and skin.CoreColor or jpTier.CoreColor

	local model = Instance.new("Model")
	model.Name = "JetpackModel"

	local function makeJPPart(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.CFrame = torso.CFrame * offset
		p.Parent = model

		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- Central chassis & glowing fuel gauge strip
	makeJPPart("Chassis", Vector3.new(1.5, 1.45, 0.55), CFrame.new(0, 0.05, 0.72), frameCol, Enum.Material.Metal, nil)
	makeJPPart("FuelStrip", Vector3.new(0.28, 1.05, 0.12), CFrame.new(0, 0.08, 1.02), flameCol, Enum.Material.Neon, nil)
	makeJPPart("TopBar", Vector3.new(1.8, 0.25, 0.45), CFrame.new(0, 0.72, 0.76), Color3.fromRGB(45, 50, 62), Enum.Material.Metal, nil)

	-- Twin thruster cylinders + bands + twin nozzles (NozzleL & NozzleR used by JetpackClient FX!)
	for _, side in { { Name = "L", X = -0.62 }, { Name = "R", X = 0.62 } } do
		makeJPPart("Tank" .. side.Name, Vector3.new(1.65, 0.62, 0.62), CFrame.new(side.X, 0.05, 0.92) * CFrame.Angles(0, 0, math.rad(90)), frameCol:Lerp(Color3.new(1, 1, 1), 0.12), Enum.Material.Metal, Enum.PartType.Cylinder)
		makeJPPart("Band" .. side.Name, Vector3.new(0.22, 0.68, 0.68), CFrame.new(side.X, 0.25, 0.92) * CFrame.Angles(0, 0, math.rad(90)), flameCol, Enum.Material.Neon, Enum.PartType.Cylinder)
		makeJPPart("Cap" .. side.Name, Vector3.new(0.32, 0.58, 0.58), CFrame.new(side.X, 0.9, 0.92) * CFrame.Angles(0, 0, math.rad(90)), coreCol, jpTier.Level >= 4 and Enum.Material.Neon or Enum.Material.Metal, Enum.PartType.Cylinder)
		makeJPPart("Nozzle" .. side.Name, Vector3.new(0.45, 0.45, 0.45), CFrame.new(side.X, -0.88, 0.92), Color3.fromRGB(32, 34, 42), Enum.Material.Metal, nil)
	end

	model.Parent = char
end

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end

	local timeout = os.clock() + 5
	while not character:IsDescendantOf(Workspace) and os.clock() < timeout do
		task.wait()
	end
	if player.Character ~= character then
		return
	end

	humanoid.UseJumpPower = true
	humanoid.JumpPower = JUMP_POWER
	applyWalkSpeed(player, humanoid)

	giveShovel(player, true)
	attachJetpackModel(player, character)
end

local function onPlayerAdded(player: Player)
	-- Wait briefly for DataManager to finish loading saved stats/attributes
	local waitDeadline = os.clock() + 4
	while player.Parent and player:GetAttribute("DataLoaded") ~= true and os.clock() < waitDeadline do
		task.wait(0.05)
	end
	if not player.Parent then
		return
	end

	-- Fallback in case leaderstats wasn't created yet
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end
	for _, statName in { "Cash", "Diamonds", "Backpack", "Rebirths", "Escapes" } do
		if not leaderstats:FindFirstChild(statName) then
			local s = Instance.new("NumberValue")
			s.Name = statName
			s.Value = 0
			s.Parent = leaderstats
		end
	end

	for _, attr in {
		"OwnedShovelLevel",
		"EquippedShovelLevel",
		"ShovelLevel",
		"OwnedBackpackLevel",
		"EquippedBackpackLevel",
		"BackpackLevel",
		"JetpackLevel",
		"MultiplierLevel",
		"SpeedLevel",
		"DigGlovesLevel",
		"LuckyLevel",
	} do
		if player:GetAttribute(attr) == nil then
			player:SetAttribute(attr, 1)
		end
	end
	if player:GetAttribute("BackpackItems") == nil then
		player:SetAttribute("BackpackItems", 0)
	end
	if player:GetAttribute("EquippedShovelSkin") == nil then
		player:SetAttribute("EquippedShovelSkin", "Classic")
	end

	-- Upgrades & Skins apply immediately.
	player:GetAttributeChangedSignal("EquippedShovelLevel"):Connect(function()
		giveShovel(player, true)
	end)
	player:GetAttributeChangedSignal("ShovelLevel"):Connect(function()
		giveShovel(player, true)
	end)
	player:GetAttributeChangedSignal("EquippedShovelSkin"):Connect(function()
		giveShovel(player, true)
	end)
	player:GetAttributeChangedSignal("JetpackLevel"):Connect(function()
		attachJetpackModel(player, nil)
	end)
	player:GetAttributeChangedSignal("EquippedJetpackSkin"):Connect(function()
		attachJetpackModel(player, nil)
	end)
	player:GetAttributeChangedSignal("SpeedLevel"):Connect(function()
		applyWalkSpeed(player, nil)
	end)
	player:GetAttributeChangedSignal("PetSpeedBonus"):Connect(function()
		applyWalkSpeed(player, nil)
	end)
	player:GetAttributeChangedSignal("PetTraitSpeed"):Connect(function()
		applyWalkSpeed(player, nil)
	end)
	player:GetAttributeChangedSignal("InRace"):Connect(function()
		applyWalkSpeed(player, nil)
	end)
	player:GetAttributeChangedSignal("RaceStripBoost"):Connect(function()
		applyWalkSpeed(player, nil)
	end)
	player:GetAttributeChangedSignal("GP_VIP"):Connect(function()
		applyWalkSpeed(player, nil)
	end)

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	lastSwing[player] = nil
	lastSell[player] = nil
end)

----------------------------------------------------------------------
-- Digging
----------------------------------------------------------------------
DigRequest.OnServerEvent:Connect(function(player: Player, block: any)
	-- validate payload (supports MineBlocks, Leviathan Core BossNodes, and Collapsed Mine Shaft targets!)
	if typeof(block) ~= "Instance" or not block:IsA("BasePart") then
		return
	end
	local isBossNode = block:GetAttribute("BossNode") == true
	local isShaftTarget = block:GetAttribute("ShaftRock") == true or block:GetAttribute("ShaftCrystal") == true
	if not isBossNode and not isShaftTarget and not MineManager.IsBlock(block) then
		return
	end

	-- rate limit (accounts for Mega Dig Frenzy x Shovel Speed x Dig Gloves x 2x Dig Boost x Fever Overdrive x Pet Dig Bonus)
	local evt = getActiveEvent()
	local shovelPre = Config.GetShovel(getShovelLevel(player))
	local shovelSpdMult = shovelPre.SpeedMult or 1.0
	local gloveMult = Config.GetDigGloves(getDigGlovesLevel(player)).SpeedMult
	local tempDigMult = hasTempDigBoost(player) and 2.0 or 1.0
	local feverEnd = player:GetAttribute("FeverOverdriveEnd")
	local feverMult = (typeof(feverEnd) == "number" and feverEnd > os.time()) and Config.Fever.OverdriveSpeedMult or 1.0
	local petDigAttr = player:GetAttribute("PetDigBonus")
	local traitDigAttr = player:GetAttribute("PetTraitDig")
	local artDigAttr = player:GetAttribute("ArtifactDigBonus")
	local petDigMult = 1 + math.clamp((typeof(petDigAttr) == "number" and petDigAttr or 0) + (typeof(traitDigAttr) == "number" and traitDigAttr or 0) + (typeof(artDigAttr) == "number" and artDigAttr or 0), 0, Config.PetUpgrades.MaxTotalDigBonus)
	local totalDigSpeed = evt.DigSpeedMult * shovelSpdMult * gloveMult * tempDigMult * feverMult * petDigMult
	local now = os.clock()
	if now - (lastSwing[player] or 0) < math.max(0.05, DIG.ServerCooldown / totalDigSpeed) then
		return
	end
	lastSwing[player] = now

	-- alive, holding the shovel, within reach
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	local tool = character:FindFirstChild(TOOL_NAME)
	if not tool or not tool:IsA("Tool") then
		return
	end
	local maxReach = isBossNode and (DIG.ServerReach + 16) or DIG.ServerReach
	if (root.Position - block.Position).Magnitude > maxReach then
		return
	end

	-- Route Leviathan Core Boss Node & Collapsed Shaft hits cleanly
	if isBossNode or isShaftTarget then
		local shovel = Config.GetShovel(getShovelLevel(player))
		local rebStat = getStat(player, "Rebirths")
		local rebDmgMult = 1 + (rebStat and rebStat.Value or 0) * Config.Rebirth.DamagePerRebirth
		local dmg = math.max(1, math.round(shovel.Damage * rebDmgMult))
		if isBossNode then
			BossHitHookEvent:Fire(player, block, dmg)
		else
			ShaftHitHookEvent:Fire(player, block, dmg)
		end
		return
	end

	local layer = MineManager.GetBlockLayer(block)
	if not layer then
		return
	end

	-- Enforce Backpack capacity limit using logical Block Weight (scales by depth & island)
	local bpTier = Config.GetBackpack(getBackpackLevel(player))
	local currentItems = getBackpackItems(player)
	local blockWorldAttr = block:GetAttribute("WorldId")
	local blockWorldId = typeof(blockWorldAttr) == "number" and math.floor(blockWorldAttr) or 1
	local blockWeight = Config.GetBlockWeight(blockWorldId, layer.Index)
	if currentItems >= bpTier.Capacity or (currentItems > 0 and currentItems + blockWeight > bpTier.Capacity) then
		DigFeedback:FireClient(player, "BackpackFull", {
			Position = block.Position,
			Items = currentItems,
			Capacity = bpTier.Capacity,
			Weight = blockWeight,
		})
		return
	end

	-- Island-Locked Block Access:
	-- Entering Island N with Island (N-1)'s shovel allows digging ONLY Layer 1 (top surface)
	-- so players can earn initial Island N currency to buy Island N's first shovel & backpack.
	-- Deeper layers (Layer 2+) strictly require an Island N shovel!
	local shovel = Config.GetShovel(getShovelLevel(player))
	if DIG.RequireTierForLayer then
		if shovel.WorldId < blockWorldId then
			local canSurfaceMine = (layer.Index == 1 and shovel.WorldId >= blockWorldId - 1)
			if not canSurfaceMine then
				local needed = Config.GetFirstShovelForWorld(blockWorldId)
				DigFeedback:FireClient(player, "Locked", {
					Position = block.Position,
					LayerName = layer.Name,
					Needed = needed.Name,
				})
				return
			end
		elseif shovel.WorldId == blockWorldId and layer.Index > shovel.UnlocksLayer then
			local needed = Config.GetShovelForLayer(layer.Index, blockWorldId)
			DigFeedback:FireClient(player, "Locked", {
				Position = block.Position,
				LayerName = layer.Name,
				Needed = needed and needed.Name or "a better shovel",
			})
			return
		end
	end

	-- Apply Rebirth Damage Bonus (+35% per Rebirth) & Crit Mastery Perk (+5% Crit per level)
	local rebStat = getStat(player, "Rebirths")
	local rebDmgMult = 1 + (rebStat and rebStat.Value or 0) * Config.Rebirth.DamagePerRebirth
	local critPerkAttr = player:GetAttribute("Perk_CritChance")
	local critPerk = typeof(critPerkAttr) == "number" and math.max(0, math.floor(critPerkAttr)) or 0
	local totalCritChance = math.min(0.65, (DIG.CritChance or 0.14) + critPerk * 0.05)
	local isCrit = math.random() < totalCritChance
	local baseDamage = math.max(1, math.round(shovel.Damage * rebDmgMult))
	local dealDamage = isCrit and (baseDamage * (DIG.CritMultiplier or 2)) or baseDamage

	local result = MineManager.DamageBlock(block, dealDamage)
	if not result then
		return
	end

	if result.Broken then
		local worldDef = Config.GetWorld(result.WorldId)
		-- Flood Fever Risk/Reward (2x) + Golden/Rare Ore Vein (3x)!
		local floodPhase = ReplicatedStorage:GetAttribute("FloodPhase")
		local isFloodFever = (floodPhase == "Warning" or floodPhase == "Flood")
		local riskMult = isFloodFever and 2.0 or 1.0
		local veinMult = result.IsVein and 3.0 or 1.0
		local ocEnd = player:GetAttribute("OverchargeEnd")
		local ocAttr = player:GetAttribute("OverchargeMult")
		local overchargeMult = (typeof(ocEnd) == "number" and ocEnd > os.time() and typeof(ocAttr) == "number") and ocAttr or 1.0
		local blockVal = math.max(1, math.round(result.Value * worldDef.ValueMult * evt.ValueMult * riskMult * veinMult * overchargeMult))
		GameHooksEvent:Fire(player, "BlockValue", blockVal)

		local backpackStat = getStat(player, "Backpack")
		if backpackStat then
			backpackStat.Value += blockVal
		end
		local newItems = math.min(bpTier.Capacity, currentItems + blockWeight)
		player:SetAttribute("BackpackItems", newItems)
		GameHooksEvent:Fire(player, "DigBlocks", 1)

		-- Auto-Sell Gamepass: auto-bank full backpack in the current island's currency!
		if newItems >= bpTier.Capacity and player:GetAttribute("GP_AutoSell") == true and player:GetAttribute("AutoSellEnabled") == true then
			task.defer(function()
				local bp = getStat(player, "Backpack")
				if bp and bp.Value > 0 then
					local rawAmt = bp.Value
					local shopMult = Config.GetMultiplier(getMultiplierLevel(player)).Multiplier
					local rebS = getStat(player, "Rebirths")
					local rebM = 1 + (rebS and rebS.Value or 0) * Config.Rebirth.MultiplierPerRebirth
					local tempM = hasTempBoost(player) and 2.0 or 1.0
					local gpCashM = player:GetAttribute("GP_Cash2xForever") == true and 2.0 or 1.0
					local fBoostAttr = player:GetAttribute("FriendBoost")
					local friendM = 1 + (typeof(fBoostAttr) == "number" and math.clamp(fBoostAttr, 0, 0.5) or 0)
					local petSellA = player:GetAttribute("PetSellBonus")
					local petSellM = 1 + (typeof(petSellA) == "number" and math.clamp(petSellA, 0, Config.PetUpgrades.MaxTotalSellBonus) or 0)
					local payout = math.max(1, math.round(rawAmt * shopMult * rebM * tempM * gpCashM * friendM * petSellM))
					bp.Value = 0
					player:SetAttribute("BackpackItems", 0)
					local newBal = safeAddCurrency(player, blockWorldId, payout)
					GameHooksEvent:Fire(player, "SellCash", payout)
					SellFeedback:FireClient(player, payout, newBal, blockWorldId)
				end
			end)
		end

		if result.IsLucky then
			GameHooksEvent:Fire(player, "LuckyBlocks", 1)
			local luckMult = Config.GetLuckyUpgrade(getLuckyLevel(player)).BonusMult
			local rebStatL = getStat(player, "Rebirths")
			if rebStatL and rebStatL.Value > 0 then
				luckMult *= (1 + rebStatL.Value * Config.Rebirth.LuckPerRebirth)
			end
			local tempLuckEnd = player:GetAttribute("TempLuckBoostEnd")
			if typeof(tempLuckEnd) == "number" and tempLuckEnd > os.time() then
				luckMult *= 2.0
			end
			if player:GetAttribute("GP_VIP") == true then
				luckMult *= 1.15
			end
			local serverLuckEnd = ReplicatedStorage:GetAttribute("ServerLuckEnd")
			if typeof(serverLuckEnd) == "number" and serverLuckEnd > os.time() then
				luckMult *= 2.0
			end
			local rewardText: string
			if math.random() < 0.65 then
				local rebStat = getStat(player, "Rebirths")
				local rebMult = 1 + (rebStat and rebStat.Value or 0) * Config.Rebirth.MultiplierPerRebirth
				local bonusCash = math.max(20, math.round(blockVal * 6 * rebMult * luckMult))
				safeAddCurrency(player, blockWorldId, bonusCash)
				rewardText = "+" .. tostring(bonusCash) .. " " .. worldDef.CurrencyName:upper() .. "!"
			else
				local secs = math.round(30 * luckMult)
				addTempBoost(player, secs)
				rewardText = tostring(secs) .. "s 2x PAYOUT BOOST!"
			end
			DigFeedback:FireAllClients("LuckyBreak", {
				Position = result.Position,
				Color = result.Color,
				Value = blockVal,
				RewardText = rewardText,
				DiggerId = player.UserId,
			})
		elseif result.IsChest then
			-- Buried Treasure Chest: grants Diamonds (+4..+12) OR 45s 2x Dig / 2x Luck burst!
			local rewardText: string
			local r = math.random()
			if r < 0.55 then
				local diaAmt = math.random(4, 12)
				local diaStat = getStat(player, "Diamonds")
				if diaStat then
					diaStat.Value += diaAmt
				end
				rewardText = "+" .. tostring(diaAmt) .. " 💎 DIAMONDS!"
			elseif r < 0.78 then
				local nowT = os.time()
				local cur = player:GetAttribute("TempDigBoostEnd")
				player:SetAttribute("TempDigBoostEnd", (typeof(cur) == "number" and math.max(nowT, cur) or nowT) + 45)
				rewardText = "45s 2x DIG SPEED!"
			else
				local nowT = os.time()
				local cur = player:GetAttribute("TempLuckBoostEnd")
				player:SetAttribute("TempLuckBoostEnd", (typeof(cur) == "number" and math.max(nowT, cur) or nowT) + 45)
				rewardText = "45s 2x LUCK BURST!"
			end
			ArtifactDropHookEvent:Fire(player, "Chest")
			DigFeedback:FireAllClients("ChestBreak", {
				Position = result.Position,
				Color = Color3.fromRGB(255, 210, 55),
				Value = blockVal,
				RewardText = rewardText,
				DiggerId = player.UserId,
			})
		else
			if result.IsVein then
				ArtifactDropHookEvent:Fire(player, "Vein")
			end
			DigFeedback:FireAllClients("Break", {
				Position = result.Position,
				Color = result.Color,
				Value = blockVal,
				Weight = blockWeight,
				LayerIndex = result.LayerIndex,
				LayerName = result.LayerName,
				IsCrit = isCrit,
				IsFloodFever = isFloodFever,
				IsVein = result.IsVein,
				DiggerId = player.UserId,
			})
		end
	else
		DigFeedback:FireAllClients("Hit", {
			Block = block,
			Position = result.Position,
			Color = result.Color,
			HP = result.HP,
			MaxHP = result.MaxHP,
			IsCrit = isCrit,
			DiggerId = player.UserId,
		})
	end
end)

----------------------------------------------------------------------
-- Sell Zones (all 3 worlds; applies Shop Mult x Rebirth Bonus x Temp 2x Boost)
----------------------------------------------------------------------
local function hookSellZone(sellZone: BasePart)
	sellZone.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end

		local now = os.clock()
		if now - (lastSell[player] or 0) < DIG.SellDebounce then
			return
		end

		local backpackStat = getStat(player, "Backpack")
		if not backpackStat or backpackStat.Value <= 0 then
			return
		end
		lastSell[player] = now

		local sellWorldId = MineManager.GetNearestWorldId(sellZone.Position)
		local rawAmount = backpackStat.Value
		local shopMult = Config.GetMultiplier(getMultiplierLevel(player)).Multiplier
		local rebStat = getStat(player, "Rebirths")
		local rebMult = 1 + (rebStat and rebStat.Value or 0) * Config.Rebirth.MultiplierPerRebirth
		local tempMult = hasTempBoost(player) and 2.0 or 1.0
		local gpCashMult = player:GetAttribute("GP_Cash2xForever") == true and 2.0 or 1.0
		local friendAttr = player:GetAttribute("FriendBoost")
		local friendMult = 1 + (typeof(friendAttr) == "number" and math.clamp(friendAttr, 0, 0.5) or 0)
		local petSellAttr = player:GetAttribute("PetSellBonus")
		local traitSellAttr = player:GetAttribute("PetTraitSell")
		local artSellAttr = player:GetAttribute("ArtifactSellBonus")
		local petSellMult = 1 + math.clamp((typeof(petSellAttr) == "number" and petSellAttr or 0) + (typeof(traitSellAttr) == "number" and traitSellAttr or 0) + (typeof(artSellAttr) == "number" and artSellAttr or 0), 0, Config.PetUpgrades.MaxTotalSellBonus)
		local payout = math.max(1, math.round(rawAmount * shopMult * rebMult * tempMult * gpCashMult * friendMult * petSellMult))

		backpackStat.Value = 0
		player:SetAttribute("BackpackItems", 0)
		local newBal = safeAddCurrency(player, sellWorldId, payout)
		GameHooksEvent:Fire(player, "SellCash", payout)
		SellFeedback:FireClient(player, payout, newBal, sellWorldId)
	end)
end

local hookedSellZones: { [BasePart]: boolean } = {}
local function hookAllSellZones()
	for _, sz in MineManager.GetSellZones() do
		if not hookedSellZones[sz] then
			hookedSellZones[sz] = true
			hookSellZone(sz)
		end
	end
end

hookAllSellZones()
local worldBuiltEv = ServerStorage:FindFirstChild("WorldBuilt")
if worldBuiltEv and worldBuiltEv:IsA("BindableEvent") then
	worldBuiltEv.Event:Connect(hookAllSellZones)
end

----------------------------------------------------------------------
-- Jetpack FX replication (syncs boosting attribute so other players see fire/smoke)
----------------------------------------------------------------------
JetpackFX.OnServerEvent:Connect(function(player: Player, boosting: any)
	if typeof(boosting) ~= "boolean" then
		return
	end
	local character = player.Character
	if character then
		character:SetAttribute("JetpackBoosting", boosting)
	end
end)

print("[DiggingServer] Digging & Tool system ready")
