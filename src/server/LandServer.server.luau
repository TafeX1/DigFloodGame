-- LandServer
-- Manages Personal Player Land plot assignment, stylized 3D bobbing mini-pet models,
-- Online/AFK per-second income, Offline earnings calculation on rejoin, Collect & Upgrade pads,
-- and Pet Inventory actions (Place, Remove, Delete, TeleportLand).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

----------------------------------------------------------------------
-- Remotes & Internal PetHooks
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

local PetAction = getRemote(Config.Remotes.PetAction)
local UpgradePet = getRemote(Config.Remotes.UpgradePet)
local FusePets = getRemote(Config.Remotes.FusePets)
local PetSync = getRemote(Config.Remotes.PetSync)
local OfflineEarnings = getRemote(Config.Remotes.OfflineEarnings)
local LandCollectFX = getRemote(Config.Remotes.LandCollectFX)

local petHooks = ServerStorage:FindFirstChild("PetHooks")
if not petHooks then
	petHooks = Instance.new("BindableEvent")
	petHooks.Name = "PetHooks"
	petHooks.Parent = ServerStorage
end
local PetHooksEvent = petHooks :: BindableEvent

----------------------------------------------------------------------
-- State per player & plot
----------------------------------------------------------------------
type OwnedPet = {
	uid: string,
	petId: string,
	sellLvl: number,
	speedLvl: number,
	digLvl: number,
	fusionTier: number?,
}

type BobbingPet = {
	Model: Model,
	BasePos: Vector3,
	Phase: number,
}

type PlayerLandState = {
	Player: Player,
	Plot: MineManager.LandPlotInfo?,
	OwnedPets: { OwnedPet },
	PlacedUIDs: { string },
	LandSlots: number,
	StoredCash: number,
	SpawnedModels: { BobbingPet },
}

local plots = MineManager.GetLandPlots()
local plotOwners: { [number]: Player } = {} -- plotIndex -> owner
local playerStates: { [Player]: PlayerLandState } = {}
local lastPadTouch: { [Player]: number } = {}
local lastPetRemote: { [Player]: number } = {}

local function formatCash(n: number): string
	local str = tostring(math.floor(n))
	local formatted = str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. formatted
end

local function getCash(player: Player): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Cash")
	if c and (c:IsA("NumberValue") or c:IsA("IntValue")) then
		return c :: any
	end
	return nil
end

local function getDiamonds(player: Player): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local d = ls and ls:FindFirstChild("Diamonds")
	if d and (d:IsA("NumberValue") or d:IsA("IntValue")) then
		return d :: any
	end
	return nil
end

local function findOwnedPet(state: PlayerLandState, uid: string): OwnedPet?
	for _, pet in state.OwnedPets do
		if pet.uid == uid then
			return pet
		end
	end
	return nil
end

local function getEffectiveLandSlots(state: PlayerLandState): number
	local perkAttr = state.Player:GetAttribute("Perk_ExtraPetSlots")
	local perkSlots = typeof(perkAttr) == "number" and math.max(0, math.floor(perkAttr)) or 0
	return math.clamp(state.LandSlots + perkSlots, Config.PetSystem.BaseLandSlots, Config.PetSystem.MaxLandSlots)
end

local function recalcPetBuffs(state: PlayerLandState)
	local upg = Config.PetUpgrades
	local sellBonus = 0
	local speedBonus = 0
	local digBonus = 0
	local placedIds: { string } = {}

	for _, uid in state.PlacedUIDs do
		local entry = findOwnedPet(state, uid)
		if entry then
			local def = Config.GetPet(entry.petId)
			local fTier = typeof(entry.fusionTier) == "number" and math.clamp(math.floor(entry.fusionTier), 0, 2) or 0
			local fMult = Config.PetFusion.TierMultipliers[fTier] or 1.0
			local baseSell = (def and def.BaseSellBonus or 0) * fMult
			local baseSpd = (def and def.BaseSpeedBonus or 0) * (1 + (fMult - 1) * 0.5)
			local baseDig = (def and def.BaseDigBonus or 0) * fMult
			sellBonus += baseSell + (entry.sellLvl or 0) * upg.SellBonusPerLevel
			speedBonus += baseSpd + (entry.speedLvl or 0) * upg.SpeedBonusPerLevel
			digBonus += baseDig + (entry.digLvl or 0) * upg.DigBonusPerLevel
			table.insert(placedIds, entry.petId)
		end
	end

	-- Find highest-income pet for Race companion fallback
	local topId = ""
	local topVal = -1
	for _, entry in state.OwnedPets do
		local def = Config.GetPet(entry.petId)
		if def and def.CashPerSec > topVal then
			topVal = def.CashPerSec
			topId = def.Id
		end
	end

	state.Player:SetAttribute("PetSellBonus", math.min(upg.MaxTotalSellBonus, sellBonus))
	state.Player:SetAttribute("PetSpeedBonus", math.min(upg.MaxRaceSpeedBonus, speedBonus))
	state.Player:SetAttribute("PetDigBonus", math.min(upg.MaxTotalDigBonus, digBonus))
	state.Player:SetAttribute("TopPetId", topId)
	state.Player:SetAttribute("PlacedPetIds", table.concat(placedIds, ","))
end

local function savePetAttributes(player: Player, state: PlayerLandState)
	local ok1, j1 = pcall(function()
		return HttpService:JSONEncode(state.OwnedPets)
	end)
	if ok1 and typeof(j1) == "string" then
		player:SetAttribute("OwnedPetsJson", j1)
	end
	local ok2, j2 = pcall(function()
		return HttpService:JSONEncode(state.PlacedUIDs)
	end)
	if ok2 and typeof(j2) == "string" then
		player:SetAttribute("PlacedPetsJson", j2)
	end
	player:SetAttribute("LandSlots", state.LandSlots)
	player:SetAttribute("LandStoredCash", math.floor(state.StoredCash))
end

local function calcTotalIncomePerSec(state: PlayerLandState): number
	local sum = 0
	for _, uid in state.PlacedUIDs do
		local entry = findOwnedPet(state, uid)
		local def = entry and Config.GetPet(entry.petId)
		if entry and def then
			local fTier = typeof(entry.fusionTier) == "number" and math.clamp(math.floor(entry.fusionTier), 0, 2) or 0
			local fMult = Config.PetFusion.TierMultipliers[fTier] or 1.0
			sum += math.max(1, math.round(def.CashPerSec * fMult))
		end
	end
	return sum
end

local function updatePlotSigns(state: PlayerLandState)
	local plot = state.Plot
	if not plot then
		return
	end
	plot.OwnerLabel.Text = state.Player.Name .. "'s Land"
	plot.CollectLabel.Text = "COLLECT\n" .. formatCash(state.StoredCash)

	local nextSlot = state.LandSlots + 1
	local nextCost = Config.PetSystem.SlotUpgradeCosts[nextSlot]
	if nextCost then
		plot.UpgradeLabel.Text = string.format("SLOTS: %d/%d\n+$1 (%s)", state.LandSlots, Config.PetSystem.MaxLandSlots, formatCash(nextCost))
	else
		plot.UpgradeLabel.Text = string.format("SLOTS: %d/%d\nMAXED!", state.LandSlots, Config.PetSystem.MaxLandSlots)
	end
end

local function syncClient(state: PlayerLandState, toast: string?)
	recalcPetBuffs(state)
	PetSync:FireClient(state.Player, {
		OwnedPets = state.OwnedPets,
		PlacedUIDs = state.PlacedUIDs,
		LandSlots = getEffectiveLandSlots(state),
		LandStoredCash = math.floor(state.StoredCash),
		IncomePerSec = calcTotalIncomePerSec(state),
		SellBonus = state.Player:GetAttribute("PetSellBonus") or 0,
		SpeedBonus = state.Player:GetAttribute("PetSpeedBonus") or 0,
		DigBonus = state.Player:GetAttribute("PetDigBonus") or 0,
		Toast = toast,
	})
end

----------------------------------------------------------------------
-- Real, Recognizable Species-Specific 3D Multi-Part Pet Model Builder
-- + CustomModels.Pets Drop-In AI 3D Mesh Support (Meshy / Tripo)
----------------------------------------------------------------------
local function createMiniPetModel(def: Config.PetDef, basePos: Vector3, parent: Instance): Model
	local customFolder = ReplicatedStorage:FindFirstChild("CustomModels")
	local customPets = customFolder and customFolder:FindFirstChild("Pets")
	local customAsset = customPets and (customPets:FindFirstChild(def.Id) or customPets:FindFirstChild(def.Name))
	if customAsset and (customAsset:IsA("Model") or customAsset:IsA("BasePart")) then
		local m = Instance.new("Model")
		m.Name = "Pet_" .. def.Id
		local clone = customAsset:Clone()
		clone.Parent = m
		local primary = clone:IsA("BasePart") and clone or (clone:IsA("Model") and (clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart", true)))
		if primary and primary:IsA("BasePart") then
			for _, desc in m:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
				end
			end
			m.PrimaryPart = primary
			m:PivotTo(CFrame.new(basePos))
			m.Parent = parent
			return m
		else
			m:Destroy()
		end
	end

	local model = Instance.new("Model")
	model.Name = "Pet_" .. def.Id

	local mainMat = def.NeonGlow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local accMat = def.NeonGlow and Enum.Material.Neon or Enum.Material.SmoothPlastic
	local eyeCol = Color3.fromRGB(18, 20, 28)

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.Color = def.BodyColor
	body.Material = mainMat
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.CFrame = CFrame.new(basePos)
	if def.Species == "Slime" or def.Species == "Bird" or def.Species == "Mole" then
		body.Shape = Enum.PartType.Ball
	end

	if def.Species == "Crab" then
		body.Size = Vector3.new(2.6, 1.1, 2.0)
	elseif def.Species == "Turtle" then
		body.Size = Vector3.new(2.3, 1.3, 2.5)
	elseif def.Species == "Slime" then
		body.Size = Vector3.new(2.4, 2.0, 2.4)
		body.Transparency = 0.35
	elseif def.Species == "Fox" then
		body.Size = Vector3.new(1.7, 1.4, 2.6)
	elseif def.Species == "Bird" then
		body.Size = Vector3.new(1.7, 1.9, 1.7)
	elseif def.Species == "Dragon" then
		body.Size = Vector3.new(1.9, 1.7, 2.7)
	elseif def.Species == "Golem" then
		body.Size = Vector3.new(2.4, 2.3, 1.9)
	else -- Mole
		body.Size = Vector3.new(2.0, 1.8, 2.3)
	end
	body.Parent = model

	local function addPart(name: string, size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.Size = size
		p.Color = color
		p.Material = mat
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.CFrame = body.CFrame * offset
		p.Parent = model
	end

	local sp = def.Species
	if sp == "Mole" then
		-- Snout nose, whiskers/digging claws, cute eyes
		addPart("Snout", Vector3.new(0.8, 0.55, 0.65), CFrame.new(0, -0.1, -1.35), def.AccentColor, Enum.Material.SmoothPlastic, nil)
		addPart("Nose", Vector3.new(0.36, 0.32, 0.3), CFrame.new(0, 0.02, -1.68), Color3.fromRGB(255, 130, 150), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		addPart("EyeL", Vector3.new(0.28, 0.32, 0.14), CFrame.new(-0.46, 0.32, -1.16), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("EyeR", Vector3.new(0.28, 0.32, 0.14), CFrame.new(0.46, 0.32, -1.16), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("ClawL", Vector3.new(0.55, 0.35, 0.9), CFrame.new(-1.12, -0.55, -0.95) * CFrame.Angles(math.rad(15), math.rad(18), 0), def.AccentColor, accMat, nil)
		addPart("ClawR", Vector3.new(0.55, 0.35, 0.9), CFrame.new(1.12, -0.55, -0.95) * CFrame.Angles(math.rad(15), math.rad(-18), 0), def.AccentColor, accMat, nil)
	elseif sp == "Crab" then
		-- Eyestalks, big twin pincers, side legs
		addPart("StalkL", Vector3.new(0.22, 0.75, 0.22), CFrame.new(-0.55, 0.85, -0.75), def.BodyColor, mainMat, nil)
		addPart("StalkR", Vector3.new(0.22, 0.75, 0.22), CFrame.new(0.55, 0.85, -0.75), def.BodyColor, mainMat, nil)
		addPart("EyeL", Vector3.new(0.32, 0.32, 0.32), CFrame.new(-0.55, 1.25, -0.82), eyeCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		addPart("EyeR", Vector3.new(0.32, 0.32, 0.32), CFrame.new(0.55, 1.25, -0.82), eyeCol, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		addPart("ClawL", Vector3.new(0.8, 0.75, 1.15), CFrame.new(-1.55, 0.35, -1.1) * CFrame.Angles(0, math.rad(25), 0), def.AccentColor, accMat, nil)
		addPart("ClawR", Vector3.new(0.8, 0.75, 1.15), CFrame.new(1.55, 0.35, -1.1) * CFrame.Angles(0, math.rad(-25), 0), def.AccentColor, accMat, nil)
		for _, sx in { -1.45, 1.45 } do
			addPart("Leg1", Vector3.new(0.65, 0.24, 0.24), CFrame.new(sx, -0.45, -0.2), def.BodyColor, mainMat, nil)
			addPart("Leg2", Vector3.new(0.65, 0.24, 0.24), CFrame.new(sx, -0.45, 0.5), def.BodyColor, mainMat, nil)
		end
	elseif sp == "Fox" then
		-- Distinct head, snout, pointy ears, fluffy upright tail
		addPart("Head", Vector3.new(1.5, 1.35, 1.45), CFrame.new(0, 0.55, -1.35), def.BodyColor, mainMat, nil)
		addPart("Snout", Vector3.new(0.7, 0.5, 0.7), CFrame.new(0, 0.28, -2.2), def.AccentColor, accMat, nil)
		addPart("EyeL", Vector3.new(0.24, 0.28, 0.14), CFrame.new(-0.42, 0.68, -2.08), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("EyeR", Vector3.new(0.24, 0.28, 0.14), CFrame.new(0.42, 0.68, -2.08), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("EarL", Vector3.new(0.42, 0.85, 0.38), CFrame.new(-0.5, 1.5, -1.25) * CFrame.Angles(0, 0, math.rad(12)), def.AccentColor, accMat, nil)
		addPart("EarR", Vector3.new(0.42, 0.85, 0.38), CFrame.new(0.5, 1.5, -1.25) * CFrame.Angles(0, 0, math.rad(-12)), def.AccentColor, accMat, nil)
		addPart("Tail", Vector3.new(0.7, 0.75, 1.65), CFrame.new(0, 0.55, 1.75) * CFrame.Angles(math.rad(35), 0, 0), def.AccentColor, accMat, nil)
	elseif sp == "Bird" then
		-- Beak, spread wings, crest & tail feathers
		addPart("Beak", Vector3.new(0.48, 0.42, 0.75), CFrame.new(0, 0.18, -1.15) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(255, 195, 45), Enum.Material.SmoothPlastic, nil)
		addPart("EyeL", Vector3.new(0.26, 0.28, 0.14), CFrame.new(-0.44, 0.45, -0.88), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("EyeR", Vector3.new(0.26, 0.28, 0.14), CFrame.new(0.44, 0.45, -0.88), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("WingL", Vector3.new(1.5, 0.26, 1.25), CFrame.new(-1.45, 0.15, 0.1) * CFrame.Angles(0, 0, math.rad(22)), def.AccentColor, accMat, nil)
		addPart("WingR", Vector3.new(1.5, 0.26, 1.25), CFrame.new(1.45, 0.15, 0.1) * CFrame.Angles(0, 0, math.rad(-22)), def.AccentColor, accMat, nil)
		addPart("Tail", Vector3.new(0.85, 0.22, 1.1), CFrame.new(0, -0.55, 1.25) * CFrame.Angles(math.rad(-20), 0, 0), def.AccentColor, accMat, nil)
	elseif sp == "Dragon" then
		-- Horned head, dramatic spread neon wings, long tail
		addPart("Head", Vector3.new(1.45, 1.25, 1.55), CFrame.new(0, 0.65, -1.55), def.BodyColor, mainMat, nil)
		addPart("HornL", Vector3.new(0.28, 0.95, 0.28), CFrame.new(-0.48, 1.55, -1.3) * CFrame.Angles(math.rad(-25), 0, math.rad(14)), def.AccentColor, Enum.Material.Neon, nil)
		addPart("HornR", Vector3.new(0.28, 0.95, 0.28), CFrame.new(0.48, 1.55, -1.3) * CFrame.Angles(math.rad(-25), 0, math.rad(-14)), def.AccentColor, Enum.Material.Neon, nil)
		addPart("EyeL", Vector3.new(0.26, 0.26, 0.15), CFrame.new(-0.42, 0.72, -2.35), Color3.fromRGB(255, 245, 140), Enum.Material.Neon, nil)
		addPart("EyeR", Vector3.new(0.26, 0.26, 0.15), CFrame.new(0.42, 0.72, -2.35), Color3.fromRGB(255, 245, 140), Enum.Material.Neon, nil)
		addPart("WingL", Vector3.new(2.2, 0.22, 1.65), CFrame.new(-1.85, 0.55, 0.2) * CFrame.Angles(0, 0, math.rad(28)), def.AccentColor, Enum.Material.Neon, nil)
		addPart("WingR", Vector3.new(2.2, 0.22, 1.65), CFrame.new(1.85, 0.55, 0.2) * CFrame.Angles(0, 0, math.rad(-28)), def.AccentColor, Enum.Material.Neon, nil)
		addPart("Tail", Vector3.new(0.55, 0.55, 2.0), CFrame.new(0, -0.1, 2.1) * CFrame.Angles(math.rad(14), 0, 0), def.AccentColor, accMat, nil)
	elseif sp == "Golem" then
		-- Armored crystal shoulders, glowing visor eyes, sturdy arms
		addPart("Head", Vector3.new(1.4, 1.15, 1.3), CFrame.new(0, 1.6, -0.1), def.BodyColor, mainMat, nil)
		addPart("Visor", Vector3.new(1.05, 0.3, 0.18), CFrame.new(0, 1.65, -0.78), def.AccentColor, Enum.Material.Neon, nil)
		addPart("SpikeL", Vector3.new(0.65, 1.35, 0.65), CFrame.new(-1.35, 1.15, 0) * CFrame.Angles(0, 0, math.rad(24)), def.AccentColor, Enum.Material.Neon, nil)
		addPart("SpikeR", Vector3.new(0.65, 1.35, 0.65), CFrame.new(1.35, 1.15, 0) * CFrame.Angles(0, 0, math.rad(-24)), def.AccentColor, Enum.Material.Neon, nil)
		addPart("ArmL", Vector3.new(0.7, 1.6, 0.7), CFrame.new(-1.55, -0.1, -0.2), def.BodyColor, mainMat, nil)
		addPart("ArmR", Vector3.new(0.7, 1.6, 0.7), CFrame.new(1.55, -0.1, -0.2), def.BodyColor, mainMat, nil)
	elseif sp == "Turtle" then
		-- Domed shell, head, 4 flippers
		addPart("Shell", Vector3.new(2.5, 0.95, 2.6), CFrame.new(0, 0.55, 0.1), def.AccentColor, Enum.Material.SmoothPlastic, nil)
		addPart("Head", Vector3.new(1.05, 0.9, 1.05), CFrame.new(0, -0.1, -1.55), def.BodyColor, mainMat, nil)
		addPart("EyeL", Vector3.new(0.22, 0.24, 0.14), CFrame.new(-0.32, 0.05, -2.08), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("EyeR", Vector3.new(0.22, 0.24, 0.14), CFrame.new(0.32, 0.05, -2.08), eyeCol, Enum.Material.SmoothPlastic, nil)
		for _, sx in { -1.3, 1.3 } do
			addPart("FlipF", Vector3.new(0.75, 0.28, 0.65), CFrame.new(sx, -0.55, -0.75), def.BodyColor, mainMat, nil)
			addPart("FlipB", Vector3.new(0.75, 0.28, 0.65), CFrame.new(sx, -0.55, 0.75), def.BodyColor, mainMat, nil)
		end
	else -- Slime
		-- Translucent jelly body + glowing inner core + cute eyes
		addPart("Core", Vector3.new(1.1, 1.0, 1.1), CFrame.new(0, -0.1, 0), def.AccentColor, Enum.Material.Neon, Enum.PartType.Ball)
		addPart("EyeL", Vector3.new(0.32, 0.36, 0.15), CFrame.new(-0.48, 0.25, -1.22), eyeCol, Enum.Material.SmoothPlastic, nil)
		addPart("EyeR", Vector3.new(0.32, 0.36, 0.15), CFrame.new(0.48, 0.25, -1.22), eyeCol, Enum.Material.SmoothPlastic, nil)
	end

	if def.NeonGlow then
		local spEmit = Instance.new("ParticleEmitter")
		spEmit.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		spEmit.Color = ColorSequence.new(def.AccentColor, def.BodyColor)
		spEmit.LightEmission = 0.9
		spEmit.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, def.Tier == 3 and 0.48 or 0.32), NumberSequenceKeypoint.new(1, 0) })
		spEmit.Lifetime = NumberRange.new(0.4, 0.8)
		spEmit.Rate = def.Tier == 3 and 14 or 7
		spEmit.Speed = NumberRange.new(1, 2.8)
		spEmit.SpreadAngle = Vector2.new(180, 180)
		spEmit.Parent = body
	end

	-- Cute glossy white eye shine + rosy cheeks + grounded little feet so pets never look floating/blocky!
	if sp ~= "Golem" and sp ~= "Crab" then
		local fz = if sp == "Fox" then -2.14 elseif sp == "Dragon" then -2.41 elseif sp == "Turtle" then -2.14 elseif sp == "Bird" then -0.94 else -1.24
		local fy = if sp == "Fox" then 0.74 elseif sp == "Dragon" then 0.78 elseif sp == "Turtle" then 0.1 else 0.36
		addPart("PupilL", Vector3.new(0.11, 0.11, 0.1), CFrame.new(-0.42, fy, fz), Color3.new(1, 1, 1), Enum.Material.Neon, Enum.PartType.Ball)
		addPart("PupilR", Vector3.new(0.11, 0.11, 0.1), CFrame.new(0.42, fy, fz), Color3.new(1, 1, 1), Enum.Material.Neon, Enum.PartType.Ball)
		addPart("CheekL", Vector3.new(0.24, 0.14, 0.1), CFrame.new(-0.62, fy - 0.24, fz + 0.08), Color3.fromRGB(255, 130, 165), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		addPart("CheekR", Vector3.new(0.24, 0.14, 0.1), CFrame.new(0.62, fy - 0.24, fz + 0.08), Color3.fromRGB(255, 130, 165), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
	if sp == "Mole" or sp == "Fox" or sp == "Dragon" or sp == "Bird" then
		addPart("FootL", Vector3.new(0.45, 0.35, 0.55), CFrame.new(-0.55, -0.95, -0.2), def.AccentColor, Enum.Material.SmoothPlastic, nil)
		addPart("FootR", Vector3.new(0.45, 0.35, 0.55), CFrame.new(0.55, -0.95, -0.2), def.AccentColor, Enum.Material.SmoothPlastic, nil)
	end

	-- Clear Visual Tier Distinction: Horizontal flat halo ring (Cylinder rotated 90 deg on Z!) + Mythic Crown!
	if def.Tier >= 2 then
		addPart("TierRing", Vector3.new(0.14, 3.0, 3.0), CFrame.new(0, -1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), def.AccentColor, Enum.Material.Neon, Enum.PartType.Cylinder)
	end
	if def.Tier >= 3 then
		addPart("MythicCrown", Vector3.new(1.15, 0.42, 1.15), CFrame.new(0, 1.85, 0), Color3.fromRGB(255, 215, 45), Enum.Material.Neon, nil)
		local pl = Instance.new("PointLight")
		pl.Color = def.AccentColor
		pl.Range = 14
		pl.Brightness = 1.6
		pl.Parent = body
	end

	-- Fixed stud-based BillboardGui so pet labels stay crisp and never overlap
	local rarityColor = Config.RarityColors[def.Rarity] or Color3.new(1, 1, 1)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(5.5, 0, 1.8, 0)
	bb.StudsOffset = Vector3.new(0, 2.7, 0)
	bb.MaxDistance = 65
	bb.LightInfluence = 0
	bb.Parent = body

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = string.format("%s\n+$%d/s", def.Name, def.CashPerSec)
	lbl.TextScaled = true
	lbl.TextColor3 = rarityColor
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.TextStrokeTransparency = 0
	lbl.Parent = bb

	model.PrimaryPart = body
	model.Parent = parent
	return model
end

local function rebuildPlotPets(state: PlayerLandState)
	local plot = state.Plot
	if not plot then
		return
	end
	plot.PetsFolder:ClearAllChildren()
	table.clear(state.SpawnedModels)

	for i, uid in state.PlacedUIDs do
		local entry = findOwnedPet(state, uid)
		local def = entry and Config.GetPet(entry.petId)
		local spot = plot.PetPositions[i]
		if def and spot then
			local m = createMiniPetModel(def, spot, plot.PetsFolder)
			table.insert(state.SpawnedModels, {
				Model = m,
				BasePos = spot,
				Phase = i * 0.9,
			})
		end
	end
end

----------------------------------------------------------------------
-- Plot Assignment, Offline Earnings & Cleanup
----------------------------------------------------------------------
local function claimPlotForPlayer(player: Player): MineManager.LandPlotInfo?
	for _, plot in plots do
		if not plotOwners[plot.Index] then
			plotOwners[plot.Index] = player
			return plot
		end
	end
	return nil
end

local function releasePlot(plot: MineManager.LandPlotInfo)
	plotOwners[plot.Index] = nil
	plot.PetsFolder:ClearAllChildren()
	plot.OwnerLabel.Text = "Unclaimed Land"
	plot.CollectLabel.Text = "COLLECT\n$0"
	plot.UpgradeLabel.Text = "SLOTS: 4/8"
end

local function initPlayer(player: Player)
	local deadline = os.clock() + 5
	while player.Parent and player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
		task.wait(0.05)
	end
	if not player.Parent then
		return
	end

	local ownedPets: { OwnedPet } = {}
	local rawOwned = player:GetAttribute("OwnedPetsJson")
	if typeof(rawOwned) == "string" and #rawOwned > 0 then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(rawOwned)
		end)
		if ok and typeof(decoded) == "table" then
			for _, p in decoded do
				if typeof(p) == "table" and typeof(p.uid) == "string" and typeof(p.petId) == "string" and Config.GetPet(p.petId) then
					table.insert(ownedPets, {
						uid = p.uid,
						petId = p.petId,
						sellLvl = typeof(p.sellLvl) == "number" and math.clamp(math.floor(p.sellLvl), 0, Config.PetUpgrades.MaxLevel) or 0,
						speedLvl = typeof(p.speedLvl) == "number" and math.clamp(math.floor(p.speedLvl), 0, Config.PetUpgrades.MaxLevel) or 0,
						digLvl = typeof(p.digLvl) == "number" and math.clamp(math.floor(p.digLvl), 0, Config.PetUpgrades.MaxLevel) or 0,
					})
				end
			end
		end
	end

	local slotsAttr = player:GetAttribute("LandSlots")
	local landSlots = typeof(slotsAttr) == "number"
		and math.clamp(math.floor(slotsAttr), Config.PetSystem.BaseLandSlots, Config.PetSystem.MaxLandSlots)
		or Config.PetSystem.BaseLandSlots

	local placedUIDs: { string } = {}
	local rawPlaced = player:GetAttribute("PlacedPetsJson")
	if typeof(rawPlaced) == "string" and #rawPlaced > 0 then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(rawPlaced)
		end)
		if ok and typeof(decoded) == "table" then
			for _, uid in decoded do
				if typeof(uid) == "string" and #placedUIDs < landSlots then
					table.insert(placedUIDs, uid)
				end
			end
		end
	end

	local storedAttr = player:GetAttribute("LandStoredCash")
	local storedCash = typeof(storedAttr) == "number" and math.max(0, math.floor(storedAttr)) or 0

	local state: PlayerLandState = {
		Player = player,
		Plot = claimPlotForPlayer(player),
		OwnedPets = ownedPets,
		PlacedUIDs = placedUIDs,
		LandSlots = landSlots,
		StoredCash = storedCash,
		SpawnedModels = {},
	}
	playerStates[player] = state
	player:GetAttributeChangedSignal("Perk_ExtraPetSlots"):Connect(function()
		local st = playerStates[player]
		if st then
			updatePlotSigns(st)
			syncClient(st, nil)
		end
	end)

	-- Calculate Offline Earnings (up to 12 hours at 50% efficiency)
	local lastLogoutAttr = player:GetAttribute("LastLogoutTime")
	local lastLogout = typeof(lastLogoutAttr) == "number" and lastLogoutAttr or 0
	if lastLogout > 0 then
		local incomePerSec = calcTotalIncomePerSec(state)
		if incomePerSec > 0 then
			local elapsed = math.clamp(os.time() - lastLogout, 0, Config.PetSystem.OfflineMaxHours * 3600)
			local offlineCash = math.floor(incomePerSec * elapsed * Config.PetSystem.OfflineEfficiency)
			if offlineCash > 0 then
				state.StoredCash += offlineCash
				task.delay(1.5, function()
					if player.Parent then
						OfflineEarnings:FireClient(player, {
							ElapsedSec = elapsed,
							EarnedCash = offlineCash,
						})
					end
				end)
			end
		end
	end

	savePetAttributes(player, state)
	rebuildPlotPets(state)
	updatePlotSigns(state)
	syncClient(state, nil)
end

Players.PlayerAdded:Connect(function(p)
	task.spawn(initPlayer, p)
end)
for _, p in Players:GetPlayers() do
	task.spawn(initPlayer, p)
end

Players.PlayerRemoving:Connect(function(player)
	local state = playerStates[player]
	if state then
		savePetAttributes(player, state)
		if state.Plot then
			releasePlot(state.Plot)
		end
		playerStates[player] = nil
	end
	lastPadTouch[player] = nil
	lastPetRemote[player] = nil
end)

----------------------------------------------------------------------
-- Internal PetHooks (new hatched pets from PetServer)
----------------------------------------------------------------------
PetHooksEvent.Event:Connect(function(player: Player, action: string, payload: any)
	local state = playerStates[player]
	if not state then
		return
	end
	if action == "AddPet" and typeof(payload) == "table" and typeof(payload.uid) == "string" and typeof(payload.petId) == "string" then
		if #state.OwnedPets >= Config.PetSystem.MaxInventory or findOwnedPet(state, payload.uid) then
			return
		end
		table.insert(state.OwnedPets, {
			uid = payload.uid,
			petId = payload.petId,
			sellLvl = 0,
			speedLvl = 0,
			digLvl = 0,
		})
		savePetAttributes(player, state)
		syncClient(state, nil)
	end
end)

----------------------------------------------------------------------
-- UpgradePet with Diamonds (sellLvl / speedLvl / digLvl up to Lv 10)
----------------------------------------------------------------------
local STAT_KEY_MAP: { [string]: string } = {
	Sell = "sellLvl",
	sellLvl = "sellLvl",
	Speed = "speedLvl",
	speedLvl = "speedLvl",
	Dig = "digLvl",
	digLvl = "digLvl",
}

UpgradePet.OnServerEvent:Connect(function(player: Player, uid: any, statType: any)
	local now = os.clock()
	if now - (lastPetRemote[player] or 0) < 0.18 then
		return
	end
	lastPetRemote[player] = now
	local state = playerStates[player]
	if not state or typeof(uid) ~= "string" or typeof(statType) ~= "string" then
		return
	end
	local field = STAT_KEY_MAP[statType]
	if not field then
		return
	end
	local pet = findOwnedPet(state, uid)
	if not pet then
		return
	end
	local curLvl = (pet :: any)[field] or 0
	if curLvl >= Config.PetUpgrades.MaxLevel then
		syncClient(state, "Stat already at Max Level (10)!")
		return
	end
	local cost = Config.GetPetUpgradeCost(curLvl)
	local diamonds = getDiamonds(player)
	if not diamonds or diamonds.Value < cost then
		local need = cost - (diamonds and diamonds.Value or 0)
		syncClient(state, "Need " .. tostring(need) .. " more Diamonds! Win Races to earn Diamonds.")
		return
	end

	diamonds.Value -= cost
	;(pet :: any)[field] = curLvl + 1
	savePetAttributes(player, state)
	local label = field == "sellLvl" and "Sell Bonus" or (field == "speedLvl" and "Run Speed" or "Dig Speed")
	syncClient(state, string.format("Upgraded %s to Lv %d!", label, curLvl + 1))

	if curLvl + 1 >= Config.PetUpgrades.MaxLevel then
		local announce = remotesFolder:FindFirstChild(Config.Remotes.ServerAnnouncement)
		if announce and announce:IsA("RemoteEvent") then
			local petDef = Config.GetPet(pet.petId)
			announce:FireAllClients(
				"💎 MAX PET UPGRADE!",
				string.format("%s maxed %s's %s to Lv 10!", player.DisplayName, petDef and petDef.Name or "Pet", label),
				Color3.fromRGB(95, 235, 255)
			)
		end
	end
end)

----------------------------------------------------------------------
-- Server-Validated Pet Fusion (3 Duplicates -> Golden / Rainbow)
----------------------------------------------------------------------
FusePets.OnServerEvent:Connect(function(player: Player, targetPetId: any, targetFusionTier: any)
	local now = os.clock()
	if now - (lastPetRemote[player] or 0) < 0.3 then
		return
	end
	lastPetRemote[player] = now

	local state = playerStates[player]
	if not state or typeof(targetPetId) ~= "string" then
		return
	end
	local curTier = typeof(targetFusionTier) == "number" and math.clamp(math.floor(targetFusionTier), 0, 2) or 0
	if curTier >= 2 then
		syncClient(state, "Pet is already Rainbow (Max Fusion Tier)!")
		return
	end
	local def = Config.GetPet(targetPetId)
	if not def then
		return
	end

	-- Find 3 matching duplicates with the same petId & fusionTier
	local matches: { OwnedPet } = {}
	for _, pet in state.OwnedPets do
		local pt = typeof(pet.fusionTier) == "number" and math.floor(pet.fusionTier) or 0
		if pet.petId == targetPetId and pt == curTier then
			table.insert(matches, pet)
			if #matches >= Config.PetFusion.RequiredDuplicates then
				break
			end
		end
	end

	if #matches < Config.PetFusion.RequiredDuplicates then
		syncClient(state, string.format("Need %d identical %s pets to fuse!", Config.PetFusion.RequiredDuplicates, def.Name))
		return
	end

	-- Preserve highest Diamond upgrade levels among the 3 fused pets
	local bestSell, bestSpd, bestDig = 0, 0, 0
	local removeUIDs: { [string]: boolean } = {}
	for _, m in matches do
		removeUIDs[m.uid] = true
		bestSell = math.max(bestSell, m.sellLvl or 0)
		bestSpd = math.max(bestSpd, m.speedLvl or 0)
		bestDig = math.max(bestDig, m.digLvl or 0)
	end

	for i = #state.OwnedPets, 1, -1 do
		if removeUIDs[state.OwnedPets[i].uid] then
			table.remove(state.OwnedPets, i)
		end
	end
	for i = #state.PlacedUIDs, 1, -1 do
		if removeUIDs[state.PlacedUIDs[i]] then
			table.remove(state.PlacedUIDs, i)
		end
	end

	local nextTier = curTier + 1
	local fused: OwnedPet = {
		uid = HttpService:GenerateGUID(false),
		petId = targetPetId,
		sellLvl = bestSell,
		speedLvl = bestSpd,
		digLvl = bestDig,
		fusionTier = nextTier,
	}
	table.insert(state.OwnedPets, fused)
	savePetAttributes(player, state)
	rebuildPlotPets(state)

	local tierLabel = Config.PetFusion.TierLabels[nextTier] or "Fused"
	local saveNow = ServerStorage:FindFirstChild("SavePlayerNow")
	if saveNow and saveNow:IsA("BindableEvent") then
		saveNow:Fire(player)
	end
	syncClient(state, string.format("✨ Fused 3x %s into %s %s!", def.Name, tierLabel, def.Name))
end)

----------------------------------------------------------------------
-- Atomic PetTradeBridge for TradeServer (anti-duping single source of truth)
----------------------------------------------------------------------
local tradeBridge = ServerStorage:FindFirstChild("PetTradeBridge")
if not tradeBridge then
	tradeBridge = Instance.new("BindableFunction")
	tradeBridge.Name = "PetTradeBridge"
	tradeBridge.Parent = ServerStorage
end
(tradeBridge :: BindableFunction).OnInvoke = function(op: string, a: any, b: any, c: any, d: any): any
	if op == "GetPets" then
		local st = playerStates[a :: Player]
		if not st then
			return {}
		end
		local copy = {}
		for _, p in st.OwnedPets do
			table.insert(copy, {
				uid = p.uid,
				petId = p.petId,
				sellLvl = p.sellLvl,
				speedLvl = p.speedLvl,
				digLvl = p.digLvl,
			})
		end
		return copy
	elseif op == "ExecuteSwap" then
		local p1 = a :: Player
		local uids1 = b :: { string }
		local p2 = c :: Player
		local uids2 = d :: { string }
		local st1 = playerStates[p1]
		local st2 = playerStates[p2]
		if not st1 or not st2 then
			return false, "Player data unavailable."
		end

		-- Deduplicate & verify every UID still belongs to its owner
		local set1: { [string]: boolean } = {}
		local pets1: { OwnedPet } = {}
		for _, uid in uids1 do
			if not set1[uid] then
				local found = findOwnedPet(st1, uid)
				if not found then
					return false, p1.Name .. " no longer owns an offered pet."
				end
				set1[uid] = true
				table.insert(pets1, found)
			end
		end

		local set2: { [string]: boolean } = {}
		local pets2: { OwnedPet } = {}
		for _, uid in uids2 do
			if not set2[uid] then
				local found = findOwnedPet(st2, uid)
				if not found then
					return false, p2.Name .. " no longer owns an offered pet."
				end
				set2[uid] = true
				table.insert(pets2, found)
			end
		end

		-- Check max inventory cap for both players after swap
		local newCount1 = #st1.OwnedPets - #pets1 + #pets2
		local newCount2 = #st2.OwnedPets - #pets2 + #pets1
		if newCount1 > Config.PetSystem.MaxInventory then
			return false, p1.Name .. "'s Pet Inventory is full!"
		end
		if newCount2 > Config.PetSystem.MaxInventory then
			return false, p2.Name .. "'s Pet Inventory is full!"
		end

		-- Atomic swap: remove & unplace from original owners, add to recipients
		local function removeSet(st: PlayerLandState, uidSet: { [string]: boolean })
			for i = #st.OwnedPets, 1, -1 do
				if uidSet[st.OwnedPets[i].uid] then
					table.remove(st.OwnedPets, i)
				end
			end
			for i = #st.PlacedUIDs, 1, -1 do
				if uidSet[st.PlacedUIDs[i]] then
					table.remove(st.PlacedUIDs, i)
				end
			end
		end

		removeSet(st1, set1)
		removeSet(st2, set2)
		for _, pet in pets2 do
			table.insert(st1.OwnedPets, pet)
		end
		for _, pet in pets1 do
			table.insert(st2.OwnedPets, pet)
		end

		savePetAttributes(p1, st1)
		savePetAttributes(p2, st2)
		rebuildPlotPets(st1)
		rebuildPlotPets(st2)
		syncClient(st1, "Trade complete!")
		syncClient(st2, "Trade complete!")
		return true, "Trade complete!"
	elseif op == "AddSlot" then
		local p = a :: Player
		local st = playerStates[p]
		if not st then
			return false, "Land data not ready."
		end
		if getEffectiveLandSlots(st) >= Config.PetSystem.MaxLandSlots then
			return false, "Pet equip slots already maxed (" .. tostring(Config.PetSystem.MaxLandSlots) .. "/" .. tostring(Config.PetSystem.MaxLandSlots) .. ")!"
		end
		st.LandSlots = math.min(Config.PetSystem.MaxLandSlots, st.LandSlots + 1)
		savePetAttributes(p, st)
		updatePlotSigns(st)
		syncClient(st, "Unlocked +1 Pet Equip Slot!")
		return true, "Unlocked!"
	end
	return nil
end

----------------------------------------------------------------------
-- Collect & Upgrade Slots Pad Interactions
----------------------------------------------------------------------
local function tryUpgradeSlots(player: Player, state: PlayerLandState)
	local nextSlot = state.LandSlots + 1
	local cost = Config.PetSystem.SlotUpgradeCosts[nextSlot]
	if not cost then
		syncClient(state, "Land Slots already maxed (8/8)!")
		return
	end
	local cash = getCash(player)
	if not cash or cash.Value < cost then
		local need = cost - (cash and cash.Value or 0)
		syncClient(state, "Need " .. formatCash(need) .. " more to unlock Slot " .. tostring(nextSlot) .. "!")
		return
	end
	cash.Value -= cost
	state.LandSlots = nextSlot
	savePetAttributes(player, state)
	updatePlotSigns(state)
	syncClient(state, "Unlocked Land Pet Slot " .. tostring(nextSlot) .. "/8!")
end

for _, plot in plots do
	plot.CollectPad.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player or plotOwners[plot.Index] ~= player then
			return
		end
		local now = os.clock()
		if now - (lastPadTouch[player] or 0) < 0.75 then
			return
		end
		local state = playerStates[player]
		if not state or state.StoredCash < 1 then
			return
		end
		lastPadTouch[player] = now

		local amount = math.floor(state.StoredCash)
		state.StoredCash -= amount
		local cash = getCash(player)
		if cash then
			cash.Value += amount
		end
		savePetAttributes(player, state)
		updatePlotSigns(state)
		LandCollectFX:FireClient(player, amount, plot.CollectPad.Position)
		syncClient(state, nil)
	end)

	plot.UpgradePad.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player or plotOwners[plot.Index] ~= player then
			return
		end
		local now = os.clock()
		if now - (lastPadTouch[player] or 0) < 1.2 then
			return
		end
		lastPadTouch[player] = now
		local state = playerStates[player]
		if state then
			tryUpgradeSlots(player, state)
		end
	end)
end

----------------------------------------------------------------------
-- Client PetAction Remote (Place, Remove, Delete, TeleportLand)
----------------------------------------------------------------------
PetAction.OnServerEvent:Connect(function(player: Player, action: any, uid: any)
	local now = os.clock()
	if now - (lastPetRemote[player] or 0) < 0.18 then
		return
	end
	lastPetRemote[player] = now
	local state = playerStates[player]
	if not state or typeof(action) ~= "string" then
		return
	end

	if action == "Place" and typeof(uid) == "string" then
		if not findOwnedPet(state, uid) then
			return
		end
		if table.find(state.PlacedUIDs, uid) then
			return
		end
		if #state.PlacedUIDs >= getEffectiveLandSlots(state) then
			syncClient(state, "All Land slots full! Upgrade slots on your Land or Rebirth Perks.")
			return
		end
		table.insert(state.PlacedUIDs, uid)
		savePetAttributes(player, state)
		rebuildPlotPets(state)
		syncClient(state, "Pet placed on your Land!")
	elseif action == "Remove" and typeof(uid) == "string" then
		local idx = table.find(state.PlacedUIDs, uid)
		if idx then
			table.remove(state.PlacedUIDs, idx)
			savePetAttributes(player, state)
			rebuildPlotPets(state)
			syncClient(state, "Pet returned to inventory.")
		end
	elseif action == "Delete" and typeof(uid) == "string" then
		local pIdx = table.find(state.PlacedUIDs, uid)
		if pIdx then
			table.remove(state.PlacedUIDs, pIdx)
		end
		for i, pet in state.OwnedPets do
			if pet.uid == uid then
				table.remove(state.OwnedPets, i)
				break
			end
		end
		savePetAttributes(player, state)
		rebuildPlotPets(state)
		syncClient(state, "Pet deleted.")
	elseif action == "TeleportLand" then
		if player:GetAttribute("InRace") == true then
			syncClient(state, "Cannot teleport during a Race!")
			return
		end
		local plot = state.Plot
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not plot or not char or not root or not root:IsA("BasePart") then
			return
		end
		-- Only usable while on the Hub Safe Zone (blocked inside pits or other worlds)
		if root.Position.Y < Config.Mine.SurfaceY - 2 or MineManager.GetNearestWorldId(root.Position) ~= 1 then
			syncClient(state, "Return to the Hub Safe Zone first to teleport!")
			return
		end
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(plot.TeleportCF)
		syncClient(state, "Teleported to your Land!")
	end
end)

----------------------------------------------------------------------
-- 1Hz Online / AFK Earnings Loop + Smooth 3D Pet Bobbing Animation
----------------------------------------------------------------------
task.spawn(function()
	local tickCount = 0
	while true do
		task.wait(1)
		tickCount += 1
		for player, state in playerStates do
			if player.Parent then
				local income = calcTotalIncomePerSec(state)
				if income > 0 then
					state.StoredCash += income
					player:SetAttribute("LandStoredCash", math.floor(state.StoredCash))
					updatePlotSigns(state)
				end
				-- Rebirth Perk: Auto-Collect Land Cash every 5 seconds!
				if tickCount % 5 == 0 and state.StoredCash >= 1 then
					local autoPerk = player:GetAttribute("Perk_AutoCollect")
					if typeof(autoPerk) == "number" and autoPerk >= 1 then
						local amt = math.floor(state.StoredCash)
						state.StoredCash -= amt
						local cash = getCash(player)
						if cash then
							cash.Value += amt
						end
						player:SetAttribute("LandStoredCash", math.floor(state.StoredCash))
						updatePlotSigns(state)
					end
				end
			end
		end
	end
end)

RunService.Heartbeat:Connect(function()
	local t = os.clock()
	for _, state in playerStates do
		for _, bp in state.SpawnedModels do
			if bp.Model.Parent and bp.Model.PrimaryPart then
				-- Cute grounded hop bounce on the grass instead of floating awkwardly in mid-air!
				local hopY = math.abs(math.sin(t * 2.6 + bp.Phase)) * 0.42
				local yaw = math.sin(t * 1.1 + bp.Phase) * 0.35
				bp.Model:PivotTo(CFrame.new(bp.BasePos + Vector3.new(0, hopY, 0)) * CFrame.Angles(0, yaw, 0))
			end
		end
	end
end)

print("[LandServer] Personal Player Lands & AFK/Offline Earnings ready")
