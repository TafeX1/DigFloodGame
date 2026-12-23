-- PetHUDClient
-- Clean modular UI & VFX for Pets, Physical Egg Hatching, Pet Inventory,
-- Land Collect FX, and "WELCOME BACK!" Offline Earnings popup. (SFX only, no music.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)
local EggPrompt = remotes:WaitForChild(Config.Remotes.EggPrompt) :: RemoteEvent
local HatchEgg = remotes:WaitForChild(Config.Remotes.HatchEgg) :: RemoteEvent
local HatchResult = remotes:WaitForChild(Config.Remotes.HatchResult) :: RemoteEvent
local PetAction = remotes:WaitForChild(Config.Remotes.PetAction) :: RemoteEvent
local PetSync = remotes:WaitForChild(Config.Remotes.PetSync) :: RemoteEvent
local OfflineEarnings = remotes:WaitForChild(Config.Remotes.OfflineEarnings) :: RemoteEvent
local LandCollectFX = remotes:WaitForChild(Config.Remotes.LandCollectFX) :: RemoteEvent
local UpgradePet = remotes:WaitForChild(Config.Remotes.UpgradePet) :: RemoteEvent
local FusePets = remotes:WaitForChild(Config.Remotes.FusePets) :: RemoteEvent

----------------------------------------------------------------------
-- Palette & UI helpers
----------------------------------------------------------------------
local BG_DARK = Color3.fromRGB(16, 20, 30)
local BG_CARD = Color3.fromRGB(26, 32, 46)
local STROKE_SUBTLE = Color3.fromRGB(65, 80, 110)
local COLOR_GREEN = Color3.fromRGB(65, 225, 115)
local COLOR_GOLD = Color3.fromRGB(255, 205, 55)
local COLOR_CYAN = Color3.fromRGB(55, 185, 255)
local COLOR_PURPLE = Color3.fromRGB(185, 80, 255)
local COLOR_RED = Color3.fromRGB(245, 65, 75)
local COLOR_TEXT = Color3.fromRGB(245, 248, 255)
local COLOR_MUTED = Color3.fromRGB(165, 175, 195)
local SPARKLE_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function formatCash(n: number): string
	local str = tostring(math.floor(n))
	local formatted = str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. formatted
end

local function formatDuration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local rem = s % 60
	if h > 0 then
		return string.format("%dh %dm", h, m)
	elseif m > 0 then
		return string.format("%dm %ds", m, rem)
	end
	return string.format("%ds", rem)
end

local function play2D(soundId: string, volume: number, speed: number)
	if player:GetAttribute("SfxMuted") == true then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.PlaybackSpeed = speed
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 3)
end

local function sparkleBurst(position: Vector3, color: Color3, count: number)
	local part = Instance.new("Part")
	part.Name = "PetFX"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Position = position
	part.Parent = Workspace
	Debris:AddItem(part, 1.8)

	local att = Instance.new("Attachment")
	att.Parent = part

	local em = Instance.new("ParticleEmitter")
	em.Texture = SPARKLE_TEX
	em.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	em.LightEmission = 1
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.65), NumberSequenceKeypoint.new(1, 0) })
	em.Lifetime = NumberRange.new(0.45, 0.9)
	em.Speed = NumberRange.new(12, 24)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Rate = 0
	em.Parent = att
	em:Emit(count)
end

local function worldPopup(position: Vector3, text: string, color: Color3)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Position = position
	holder.Parent = Workspace
	Debris:AddItem(holder, 1.4)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 62)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = holder
	bb.Parent = holder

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

	TweenService:Create(holder, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = position + Vector3.new(0, 5.5, 0),
	}):Play()
	TweenService:Create(lbl, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.75), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
end

----------------------------------------------------------------------
-- ScreenGui & Top-Right PETS Button (aligned below GIFTS & QUESTS)
----------------------------------------------------------------------
local petGui = Instance.new("ScreenGui")
petGui.Name = "PetSystemHUD"
petGui.ResetOnSpawn = false
petGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
petGui.DisplayOrder = 3
petGui.Parent = playerGui

local petsBtn = Instance.new("TextButton")
petsBtn.Name = "PetsButton"
petsBtn.AnchorPoint = Vector2.new(1, 0)
petsBtn.Position = UDim2.new(1, -16, 0, 114)
petsBtn.Size = UDim2.fromOffset(118, 42)
petsBtn.BackgroundColor3 = BG_DARK
petsBtn.BackgroundTransparency = 0.1
petsBtn.BorderSizePixel = 0
petsBtn.Font = Enum.Font.FredokaOne
petsBtn.Text = "PETS"
petsBtn.TextSize = 18
petsBtn.TextColor3 = COLOR_PURPLE
petsBtn.Parent = petGui
addCorner(petsBtn, 12)
addStroke(petsBtn, COLOR_PURPLE, 2, 0.2)

local petsFullDot = Instance.new("Frame")
petsFullDot.AnchorPoint = Vector2.new(1, 0)
petsFullDot.Position = UDim2.new(1, 4, 0, -4)
petsFullDot.Size = UDim2.fromOffset(16, 16)
petsFullDot.BackgroundColor3 = COLOR_RED
petsFullDot.BorderSizePixel = 0
petsFullDot.Visible = false
petsFullDot.Parent = petsBtn
addCorner(petsFullDot, 8)
addStroke(petsFullDot, Color3.new(1, 1, 1), 1.5, 0)

local function makeModalShell(name: string, titleText: string, accent: Color3, maxW: number, maxH: number): (Frame, Frame, UIScale, UIStroke, TextButton, TextLabel)
	local backdrop = Instance.new("Frame")
	backdrop.Name = name .. "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 10
	backdrop.Parent = petGui

	local modal = Instance.new("Frame")
	modal.Name = name
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.new(0.92, 0, 0.82, 0)
	modal.BackgroundColor3 = BG_DARK
	modal.BackgroundTransparency = 0.04
	modal.BorderSizePixel = 0
	modal.ZIndex = 11
	modal.Parent = backdrop
	addCorner(modal, 18)
	local stroke = addStroke(modal, accent, 2, 0.2)

	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(maxW, maxH)
	c.MinSize = Vector2.new(300, 300)
	c.Parent = modal

	local sc = Instance.new("UIScale")
	sc.Parent = modal

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(20, 10)
	title.Size = UDim2.new(0.75, 0, 0, 36)
	title.Font = Enum.Font.FredokaOne
	title.Text = titleText
	title.TextSize = 24
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR_TEXT
	title.ZIndex = 12
	title.Parent = modal

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0)
	closeBtn.Position = UDim2.new(1, -14, 0, 10)
	closeBtn.Size = UDim2.fromOffset(36, 36)
	closeBtn.BackgroundColor3 = Color3.fromRGB(50, 58, 78)
	closeBtn.BorderSizePixel = 0
	closeBtn.Font = Enum.Font.FredokaOne
	closeBtn.Text = "X"
	closeBtn.TextSize = 18
	closeBtn.TextColor3 = COLOR_TEXT
	closeBtn.ZIndex = 12
	closeBtn.Parent = modal
	addCorner(closeBtn, 10)

	return backdrop, modal, sc, stroke, closeBtn, title
end

----------------------------------------------------------------------
-- 1. Physical Egg Hatch Prompt Modal
----------------------------------------------------------------------
local eggBackdrop, eggModal, eggScale, eggStroke, eggCloseBtn, eggTitleLbl =
	makeModalShell("EggHatchModal", "BASIC EGG", COLOR_GOLD, 430, 390)

local eggOddsList = Instance.new("Frame")
eggOddsList.Position = UDim2.fromOffset(18, 56)
eggOddsList.Size = UDim2.new(1, -36, 1, -156)
eggOddsList.BackgroundTransparency = 1
eggOddsList.ZIndex = 12
eggOddsList.Parent = eggModal

local eggOddsLayout = Instance.new("UIListLayout")
eggOddsLayout.Padding = UDim.new(0, 8)
eggOddsLayout.Parent = eggOddsList

local hatchBtn = Instance.new("TextButton")
hatchBtn.AnchorPoint = Vector2.new(0.5, 1)
hatchBtn.Position = UDim2.new(0.5, 0, 1, -44)
hatchBtn.Size = UDim2.new(1, -36, 0, 48)
hatchBtn.BackgroundColor3 = COLOR_GREEN
hatchBtn.BorderSizePixel = 0
hatchBtn.Font = Enum.Font.FredokaOne
hatchBtn.Text = "HATCH ($150)"
hatchBtn.TextSize = 21
hatchBtn.TextColor3 = Color3.new(1, 1, 1)
hatchBtn.ZIndex = 12
hatchBtn.Parent = eggModal
addCorner(hatchBtn, 12)

local eggStatusLbl = Instance.new("TextLabel")
eggStatusLbl.AnchorPoint = Vector2.new(0.5, 1)
eggStatusLbl.Position = UDim2.new(0.5, 0, 1, -12)
eggStatusLbl.Size = UDim2.new(1, -32, 0, 22)
eggStatusLbl.BackgroundTransparency = 1
eggStatusLbl.Font = Enum.Font.GothamBold
eggStatusLbl.Text = "Walk away anytime to close."
eggStatusLbl.TextSize = 12
eggStatusLbl.TextColor3 = COLOR_MUTED
eggStatusLbl.ZIndex = 12
eggStatusLbl.Parent = eggModal

local activeEggId: string? = nil
local activeEggPadPos: Vector3? = nil

hatchBtn.MouseButton1Click:Connect(function()
	if activeEggId then
		HatchEgg:FireServer(activeEggId)
	end
end)

----------------------------------------------------------------------
-- 2. Hatch Celebration Popup Card
----------------------------------------------------------------------
local hatchCard = Instance.new("Frame")
hatchCard.Name = "HatchCelebrationCard"
hatchCard.AnchorPoint = Vector2.new(0.5, 0.5)
hatchCard.Position = UDim2.new(0.5, 0, 0.34, 0)
hatchCard.Size = UDim2.fromOffset(360, 122)
hatchCard.BackgroundColor3 = BG_DARK
hatchCard.BackgroundTransparency = 0.05
hatchCard.BorderSizePixel = 0
hatchCard.Visible = false
hatchCard.ZIndex = 30
hatchCard.Parent = petGui
addCorner(hatchCard, 18)
local hatchCardStroke = addStroke(hatchCard, COLOR_GOLD, 3, 0)

local hatchCardScale = Instance.new("UIScale")
hatchCardScale.Parent = hatchCard

local hatchHeaderLbl = Instance.new("TextLabel")
hatchHeaderLbl.BackgroundTransparency = 1
hatchHeaderLbl.Position = UDim2.fromOffset(14, 8)
hatchHeaderLbl.Size = UDim2.new(1, -28, 0, 24)
hatchHeaderLbl.Font = Enum.Font.GothamBold
hatchHeaderLbl.Text = "EGG HATCHED!"
hatchHeaderLbl.TextSize = 14
hatchHeaderLbl.TextColor3 = COLOR_GOLD
hatchHeaderLbl.ZIndex = 31
hatchHeaderLbl.Parent = hatchCard

local hatchPetNameLbl = Instance.new("TextLabel")
hatchPetNameLbl.BackgroundTransparency = 1
hatchPetNameLbl.Position = UDim2.fromOffset(14, 34)
hatchPetNameLbl.Size = UDim2.new(1, -28, 0, 42)
hatchPetNameLbl.Font = Enum.Font.FredokaOne
hatchPetNameLbl.Text = "Prism Dragon"
hatchPetNameLbl.TextScaled = true
hatchPetNameLbl.TextColor3 = COLOR_TEXT
hatchPetNameLbl.ZIndex = 31
hatchPetNameLbl.Parent = hatchCard

local hatchPetStatsLbl = Instance.new("TextLabel")
hatchPetStatsLbl.BackgroundTransparency = 1
hatchPetStatsLbl.Position = UDim2.fromOffset(14, 80)
hatchPetStatsLbl.Size = UDim2.new(1, -28, 0, 28)
hatchPetStatsLbl.Font = Enum.Font.FredokaOne
hatchPetStatsLbl.Text = "LEGENDARY  •  +$130/sec"
hatchPetStatsLbl.TextSize = 18
hatchPetStatsLbl.TextColor3 = COLOR_GREEN
hatchPetStatsLbl.ZIndex = 31
hatchPetStatsLbl.Parent = hatchCard

-- Full-screen flash overlay for Mythic/Legendary Hatch celebrations
local flashOverlay = Instance.new("Frame")
flashOverlay.Name = "HatchFlashOverlay"
flashOverlay.Size = UDim2.fromScale(1, 1)
flashOverlay.BackgroundColor3 = Color3.fromRGB(255, 75, 195)
flashOverlay.BackgroundTransparency = 1
flashOverlay.BorderSizePixel = 0
flashOverlay.ZIndex = 28
flashOverlay.Parent = petGui

local hatchToken = 0
local function showHatchCelebration(pet: Config.PetDef)
	hatchToken += 1
	local myToken = hatchToken
	local rCol = Config.RarityColors[pet.Rarity] or COLOR_TEXT
	local isMythic = pet.Rarity == "Mythic"
	local isLegendary = pet.Rarity == "Legendary"

	hatchCardStroke.Color = rCol
	hatchHeaderLbl.TextColor3 = rCol
	hatchHeaderLbl.Text = if isMythic then "✨🔥 MYTHIC HATCH!! 🔥✨" elseif isLegendary then "★ LEGENDARY HATCH! ★" else "EGG HATCHED!"
	hatchPetNameLbl.Text = pet.Name
	hatchPetStatsLbl.Text = string.format("%s  •  +$%d/sec", pet.Rarity:upper(), pet.CashPerSec)
	hatchCard.Visible = true
	hatchCardScale.Scale = isMythic and 0.35 or 0.55
	TweenService:Create(hatchCardScale, TweenInfo.new(isMythic and 0.38 or 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = isMythic and 1.12 or 1 }):Play()

	if isMythic then
		-- Dramatic deep bass impact + shimmering 4-note celestial fanfare + screen flash!
		flashOverlay.BackgroundColor3 = Color3.fromRGB(255, 75, 195)
		flashOverlay.BackgroundTransparency = 0.42
		TweenService:Create(flashOverlay, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()

		play2D(Config.Sounds.MythicImpact, 0.75, 0.72)
		play2D(Config.Sounds.CrystalChime, 0.65, 1.0)
		task.delay(0.09, function() play2D(Config.Sounds.CrystalChime, 0.65, 1.25) end)
		task.delay(0.18, function() play2D(Config.Sounds.CrystalChime, 0.70, 1.5) end)
		task.delay(0.28, function() play2D(Config.Sounds.CrystalChime, 0.75, 2.0) end)
	elseif isLegendary then
		-- Bright shimmering golden chime arpeggio + subtle gold glow flash!
		flashOverlay.BackgroundColor3 = COLOR_GOLD
		flashOverlay.BackgroundTransparency = 0.68
		TweenService:Create(flashOverlay, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()

		play2D(Config.Sounds.CrystalChime, 0.62, 1.2)
		task.delay(0.08, function() play2D(Config.Sounds.CrystalChime, 0.65, 1.5) end)
		task.delay(0.16, function() play2D(Config.Sounds.CrystalChime, 0.70, 1.85) end)
	else
		play2D(Config.Sounds.CashSound, 0.75, 1.35)
		task.delay(0.08, function()
			play2D(Config.Sounds.CashSound, 0.75, 1.8)
		end)
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		sparkleBurst(root.Position + Vector3.new(0, 2, 0), rCol, isMythic and 85 or (isLegendary and 58 or 32))
		if isMythic then
			task.delay(0.18, function()
				if root.Parent then
					sparkleBurst(root.Position + Vector3.new(0, 3.2, 0), COLOR_GOLD, 55)
				end
			end)
		end
	end

	task.delay(isMythic and 4.2 or 3.0, function()
		if hatchToken ~= myToken then
			return
		end
		local out = TweenService:Create(hatchCardScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.65 })
		out:Play()
		out.Completed:Connect(function()
			if hatchToken == myToken then
				hatchCard.Visible = false
			end
		end)
	end)
end

----------------------------------------------------------------------
-- 3. Pet Inventory Modal
----------------------------------------------------------------------
local invBackdrop, invModal, invScale, _, invCloseBtn =
	makeModalShell("PetInvModal", "MY PETS", COLOR_PURPLE, 580, 580)

local invStatsBar = Instance.new("Frame")
invStatsBar.Position = UDim2.fromOffset(16, 54)
invStatsBar.Size = UDim2.new(1, -32, 0, 42)
invStatsBar.BackgroundColor3 = BG_CARD
invStatsBar.BorderSizePixel = 0
invStatsBar.ZIndex = 12
invStatsBar.Parent = invModal
addCorner(invStatsBar, 10)

local invIncomeLbl = Instance.new("TextLabel")
invIncomeLbl.BackgroundTransparency = 1
invIncomeLbl.Position = UDim2.fromOffset(12, 0)
invIncomeLbl.Size = UDim2.new(0.42, 0, 1, 0)
invIncomeLbl.Font = Enum.Font.FredokaOne
invIncomeLbl.Text = "Land: +$0/s"
invIncomeLbl.TextSize = 17
invIncomeLbl.TextXAlignment = Enum.TextXAlignment.Left
invIncomeLbl.TextColor3 = COLOR_GREEN
invIncomeLbl.ZIndex = 13
invIncomeLbl.Parent = invStatsBar

local invSlotsLbl = Instance.new("TextLabel")
invSlotsLbl.BackgroundTransparency = 1
invSlotsLbl.Position = UDim2.new(0.42, 0, 0, 0)
invSlotsLbl.Size = UDim2.new(0.28, 0, 1, 0)
invSlotsLbl.Font = Enum.Font.GothamBold
invSlotsLbl.Text = "0 / 4 Placed"
invSlotsLbl.TextSize = 13
invSlotsLbl.TextColor3 = COLOR_CYAN
invSlotsLbl.ZIndex = 13
invSlotsLbl.Parent = invStatsBar

local teleportBtn = Instance.new("TextButton")
teleportBtn.AnchorPoint = Vector2.new(1, 0.5)
teleportBtn.Position = UDim2.new(1, -8, 0.5, 0)
teleportBtn.Size = UDim2.fromOffset(130, 30)
teleportBtn.BackgroundColor3 = COLOR_CYAN
teleportBtn.BorderSizePixel = 0
teleportBtn.Font = Enum.Font.FredokaOne
teleportBtn.Text = "GO TO LAND"
teleportBtn.TextSize = 14
teleportBtn.TextColor3 = Color3.new(1, 1, 1)
teleportBtn.ZIndex = 13
teleportBtn.Parent = invStatsBar
addCorner(teleportBtn, 8)

teleportBtn.MouseButton1Click:Connect(function()
	if player:GetAttribute("InRace") == true then
		invToastLbl.Text = "Cannot teleport during a Race!"
		invToastLbl.TextColor3 = COLOR_RED
		play2D(Config.Sounds.Hit, 0.5, 0.6)
		return
	end
	PetAction:FireServer("TeleportLand")
end)

local invBuffsBar = Instance.new("Frame")
invBuffsBar.Position = UDim2.fromOffset(16, 102)
invBuffsBar.Size = UDim2.new(1, -32, 0, 28)
invBuffsBar.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
invBuffsBar.BorderSizePixel = 0
invBuffsBar.ZIndex = 12
invBuffsBar.Parent = invModal
addCorner(invBuffsBar, 8)
addStroke(invBuffsBar, COLOR_CYAN, 1.2, 0.45)

local invBuffsLbl = Instance.new("TextLabel")
invBuffsLbl.BackgroundTransparency = 1
invBuffsLbl.Size = UDim2.new(1, -16, 1, 0)
invBuffsLbl.Position = UDim2.fromOffset(8, 0)
invBuffsLbl.Font = Enum.Font.GothamBold
invBuffsLbl.Text = "Active Land Buffs:  Sell +0%  •  Speed +0%  •  Dig +0%"
invBuffsLbl.TextSize = 12
invBuffsLbl.TextColor3 = COLOR_CYAN
invBuffsLbl.ZIndex = 13
invBuffsLbl.Parent = invBuffsBar

local sortBar = Instance.new("Frame")
sortBar.Position = UDim2.fromOffset(16, 136)
sortBar.Size = UDim2.new(1, -32, 0, 28)
sortBar.BackgroundTransparency = 1
sortBar.ZIndex = 12
sortBar.Parent = invModal

local sortLayout = Instance.new("UIListLayout")
sortLayout.FillDirection = Enum.FillDirection.Horizontal
sortLayout.Padding = UDim.new(0, 6)
sortLayout.VerticalAlignment = Enum.VerticalAlignment.Center
sortLayout.Parent = sortBar

local sortLabel = Instance.new("TextLabel")
sortLabel.Size = UDim2.fromOffset(48, 26)
sortLabel.BackgroundTransparency = 1
sortLabel.Font = Enum.Font.GothamBold
sortLabel.Text = "SORT:"
sortLabel.TextSize = 12
sortLabel.TextXAlignment = Enum.TextXAlignment.Left
sortLabel.TextColor3 = COLOR_MUTED
sortLabel.ZIndex = 13
sortLabel.Parent = sortBar

local currentSortMode = "Income"
local sortButtons: { [string]: TextButton } = {}
local renderInventory: () -> ()

for _, sDef in {
	{ Mode = "Income", Text = "Income ($/s)" },
	{ Mode = "Rarity", Text = "Rarity" },
	{ Mode = "Upgrades", Text = "Upgrade Lvl" },
} do
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(104, 26)
	b.BackgroundColor3 = BG_CARD
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.Text = sDef.Text
	b.TextSize = 12
	b.TextColor3 = COLOR_MUTED
	b.ZIndex = 13
	b.Parent = sortBar
	addCorner(b, 8)
	addStroke(b, COLOR_PURPLE, 1.1, 0.45)
	sortButtons[sDef.Mode] = b
	local modeKey = sDef.Mode
	b.MouseButton1Click:Connect(function()
		currentSortMode = modeKey
		if renderInventory then
			renderInventory()
		end
	end)
end

local invScroll = Instance.new("ScrollingFrame")
invScroll.Position = UDim2.fromOffset(16, 170)
invScroll.Size = UDim2.new(1, -32, 1, -208)
invScroll.BackgroundTransparency = 1
invScroll.BorderSizePixel = 0
invScroll.ScrollBarThickness = 5
invScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
invScroll.CanvasSize = UDim2.fromOffset(0, 0)
invScroll.ZIndex = 12
invScroll.Parent = invModal

local invListLayout = Instance.new("UIListLayout")
invListLayout.Padding = UDim.new(0, 7)
invListLayout.SortOrder = Enum.SortOrder.LayoutOrder
invListLayout.Parent = invScroll

local invToastLbl = Instance.new("TextLabel")
invToastLbl.AnchorPoint = Vector2.new(0.5, 1)
invToastLbl.Position = UDim2.new(0.5, 0, 1, -10)
invToastLbl.Size = UDim2.new(1, -32, 0, 22)
invToastLbl.BackgroundTransparency = 1
invToastLbl.Font = Enum.Font.GothamBold
invToastLbl.Text = "Hatch eggs at the Pet Hatchery & place pets on your Land!"
invToastLbl.TextSize = 12
invToastLbl.TextColor3 = COLOR_MUTED
invToastLbl.ZIndex = 12
invToastLbl.Parent = invModal

----------------------------------------------------------------------
-- 4. "WELCOME BACK!" Offline Earnings Modal
----------------------------------------------------------------------
local offBackdrop, offModal, offScale, _, offCloseBtn =
	makeModalShell("OfflineModal", "WELCOME BACK!", COLOR_GOLD, 410, 260)

local offBodyLbl = Instance.new("TextLabel")
offBodyLbl.BackgroundTransparency = 1
offBodyLbl.Position = UDim2.fromOffset(20, 62)
offBodyLbl.Size = UDim2.new(1, -40, 0, 110)
offBodyLbl.Font = Enum.Font.GothamBold
offBodyLbl.TextWrapped = true
offBodyLbl.TextSize = 16
offBodyLbl.TextColor3 = COLOR_TEXT
offBodyLbl.ZIndex = 12
offBodyLbl.Parent = offModal

local offClaimBtn = Instance.new("TextButton")
offClaimBtn.AnchorPoint = Vector2.new(0.5, 1)
offClaimBtn.Position = UDim2.new(0.5, 0, 1, -18)
offClaimBtn.Size = UDim2.new(1, -40, 0, 46)
offClaimBtn.BackgroundColor3 = COLOR_GREEN
offClaimBtn.BorderSizePixel = 0
offClaimBtn.Font = Enum.Font.FredokaOne
offClaimBtn.Text = "AWESOME!"
offClaimBtn.TextSize = 20
offClaimBtn.TextColor3 = Color3.new(1, 1, 1)
offClaimBtn.ZIndex = 12
offClaimBtn.Parent = offModal
addCorner(offClaimBtn, 12)

----------------------------------------------------------------------
-- State & UI Renderers
----------------------------------------------------------------------
local cachedOwned: { { uid: string, petId: string, sellLvl: number?, speedLvl: number?, digLvl: number? } } = {}
local cachedPlaced: { [string]: boolean } = {}
local cachedPlacedCount = 0
local cachedSlots = Config.PetSystem.BaseLandSlots
local cachedIncome = 0
local pendingDeleteUID: string? = nil

local function closeAll()
	eggBackdrop.Visible = false
	invBackdrop.Visible = false
	offBackdrop.Visible = false
	activeEggId = nil
	activeEggPadPos = nil
	pendingDeleteUID = nil
end

local function openModal(backdrop: Frame, scaleObj: UIScale)
	closeAll()
	backdrop.Visible = true
	scaleObj.Scale = 0.85
	TweenService:Create(scaleObj, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

eggCloseBtn.MouseButton1Click:Connect(closeAll)
invCloseBtn.MouseButton1Click:Connect(closeAll)
offCloseBtn.MouseButton1Click:Connect(closeAll)
offClaimBtn.MouseButton1Click:Connect(closeAll)

local function refreshBuffsHeader()
	local sellB = player:GetAttribute("PetSellBonus")
	local speedB = player:GetAttribute("PetSpeedBonus")
	local digB = player:GetAttribute("PetDigBonus")
	local sellPct = math.floor((if typeof(sellB) == "number" then sellB else 0) * 100 + 0.5)
	local speedPct = math.floor((if typeof(speedB) == "number" then speedB else 0) * 100 + 0.5)
	local digPct = math.floor((if typeof(digB) == "number" then digB else 0) * 100 + 0.5)
	invBuffsLbl.Text = string.format(
		"Active Land Buffs:  Sell +%d%%  •  Speed +%d%%  •  Dig +%d%%",
		sellPct,
		speedPct,
		digPct
	)
end

for _, attr in { "PetSellBonus", "PetSpeedBonus", "PetDigBonus" } do
	player:GetAttributeChangedSignal(attr):Connect(refreshBuffsHeader)
end

local RARITY_RANK: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
}

local function updateSortButtons()
	for mode, btn in sortButtons do
		local active = (mode == currentSortMode)
		btn.BackgroundColor3 = active and COLOR_PURPLE or BG_CARD
		btn.TextColor3 = active and Color3.new(1, 1, 1) or COLOR_MUTED
	end
end

renderInventory = function()
	invIncomeLbl.Text = string.format("Land: +%s/s", formatCash(cachedIncome))
	invSlotsLbl.Text = string.format("%d/%d Placed  (%d/%d)", cachedPlacedCount, cachedSlots, #cachedOwned, Config.PetSystem.MaxInventory)
	refreshBuffsHeader()
	updateSortButtons()

	for _, child in invScroll:GetChildren() do
		if child:IsA("Frame") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	if #cachedOwned == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 70)
		empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.GothamBold
		empty.Text = "No pets yet! Walk to the Pet Hatchery on the Hub Plaza to hatch eggs."
		empty.TextWrapped = true
		empty.TextSize = 14
		empty.TextColor3 = COLOR_MUTED
		empty.ZIndex = 13
		empty.Parent = invScroll
		return
	end

	-- Sort by selected mode (Income / Rarity / Upgrades)
	local sorted = table.clone(cachedOwned)
	table.sort(sorted, function(a, b)
		local da = Config.GetPet(a.petId)
		local db = Config.GetPet(b.petId)
		local va = da and da.CashPerSec or 0
		local vb = db and db.CashPerSec or 0
		if currentSortMode == "Rarity" then
			local ra = da and (RARITY_RANK[da.Rarity] or 0) or 0
			local rb = db and (RARITY_RANK[db.Rarity] or 0) or 0
			if ra ~= rb then
				return ra > rb
			end
			if va ~= vb then
				return va > vb
			end
		elseif currentSortMode == "Upgrades" then
			local ua = (a.sellLvl or 0) + (a.speedLvl or 0) + (a.digLvl or 0)
			local ub = (b.sellLvl or 0) + (b.speedLvl or 0) + (b.digLvl or 0)
			if ua ~= ub then
				return ua > ub
			end
			if va ~= vb then
				return va > vb
			end
		else
			if va ~= vb then
				return va > vb
			end
		end
		return (cachedPlaced[a.uid] == true) and not (cachedPlaced[b.uid] == true)
	end)

	for idx, entry in sorted do
		local def = Config.GetPet(entry.petId)
		if def then
			local isPlaced = cachedPlaced[entry.uid] == true
			local rCol = Config.RarityColors[def.Rarity] or COLOR_TEXT

			local row = Instance.new("Frame")
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -6, 0, 94)
			row.BackgroundColor3 = BG_CARD
			row.BorderSizePixel = 0
			row.ZIndex = 13
			row.Parent = invScroll
			addCorner(row, 11)
			addStroke(row, isPlaced and COLOR_GREEN or rCol, 1.5, isPlaced and 0.1 or 0.45)

			local swatch = Instance.new("Frame")
			swatch.Position = UDim2.fromOffset(10, 10)
			swatch.Size = UDim2.fromOffset(36, 36)
			swatch.BackgroundColor3 = def.BodyColor
			swatch.BorderSizePixel = 0
			swatch.ZIndex = 14
			swatch.Parent = row
			addCorner(swatch, 9)
			addStroke(swatch, rCol, 2, 0.15)

			local fTier = typeof(entry.fusionTier) == "number" and math.clamp(math.floor(entry.fusionTier), 0, 2) or 0
			local fMult = Config.PetFusion.TierMultipliers[fTier] or 1.0
			local fPrefix = fTier > 0 and ((Config.PetFusion.TierLabels[fTier] or "") .. " ") or ""
			local effectiveCps = math.max(1, math.round(def.CashPerSec * fMult))

			-- Count matching duplicates for Golden/Rainbow Fusion eligibility
			local dupCount = 0
			if fTier < 2 then
				for _, other in currentPets do
					local ot = typeof(other.fusionTier) == "number" and math.floor(other.fusionTier) or 0
					if other.petId == entry.petId and ot == fTier then
						dupCount += 1
					end
				end
			end

			local nameLbl = Instance.new("TextLabel")
			nameLbl.BackgroundTransparency = 1
			nameLbl.Position = UDim2.fromOffset(56, 7)
			nameLbl.Size = UDim2.new(1, -225, 0, 22)
			nameLbl.Font = Enum.Font.FredokaOne
			nameLbl.Text = fPrefix .. def.Name
			nameLbl.TextSize = 16
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextColor3 = fTier == 2 and Color3.fromRGB(255, 130, 245) or (fTier == 1 and COLOR_GOLD or COLOR_TEXT)
			nameLbl.ZIndex = 14
			nameLbl.Parent = row

			local subLbl = Instance.new("TextLabel")
			subLbl.BackgroundTransparency = 1
			subLbl.Position = UDim2.fromOffset(56, 30)
			subLbl.Size = UDim2.new(1, -225, 0, 18)
			subLbl.Font = Enum.Font.GothamBold
			subLbl.Text = string.format("%s  •  +$%d/s%s", def.Rarity, effectiveCps, fTier > 0 and string.format(" (%.2gx)", fMult) or "")
			subLbl.TextSize = 12
			subLbl.TextXAlignment = Enum.TextXAlignment.Left
			subLbl.TextColor3 = rCol
			subLbl.ZIndex = 14
			subLbl.Parent = row

			if dupCount >= Config.PetFusion.RequiredDuplicates and fTier < 2 then
				local fuseBtn = Instance.new("TextButton")
				fuseBtn.AnchorPoint = Vector2.new(1, 0)
				fuseBtn.Position = UDim2.new(1, -164, 0, 10)
				fuseBtn.Size = UDim2.fromOffset(78, 34)
				fuseBtn.BackgroundColor3 = fTier == 1 and Color3.fromRGB(215, 70, 235) or Color3.fromRGB(230, 175, 35)
				fuseBtn.BorderSizePixel = 0
				fuseBtn.Font = Enum.Font.FredokaOne
				fuseBtn.Text = fTier == 1 and "🌈 FUSE" or "🌟 FUSE"
				fuseBtn.TextSize = 13
				fuseBtn.TextColor3 = Color3.new(1, 1, 1)
				fuseBtn.ZIndex = 15
				fuseBtn.Parent = row
				addCorner(fuseBtn, 8)
				local pid = entry.petId
				local ft = fTier
				fuseBtn.MouseButton1Click:Connect(function()
					FusePets:FireServer(pid, ft)
				end)
			end

			local placeBtn = Instance.new("TextButton")
			placeBtn.AnchorPoint = Vector2.new(1, 0)
			placeBtn.Position = UDim2.new(1, -76, 0, 10)
			placeBtn.Size = UDim2.fromOffset(82, 34)
			placeBtn.BackgroundColor3 = isPlaced and Color3.fromRGB(205, 120, 40) or COLOR_GREEN
			placeBtn.BorderSizePixel = 0
			placeBtn.Font = Enum.Font.FredokaOne
			placeBtn.Text = isPlaced and "REMOVE" or "PLACE"
			placeBtn.TextSize = 14
			placeBtn.TextColor3 = Color3.new(1, 1, 1)
			placeBtn.ZIndex = 14
			placeBtn.Parent = row
			addCorner(placeBtn, 8)

			local uid = entry.uid
			placeBtn.MouseButton1Click:Connect(function()
				pendingDeleteUID = nil
				PetAction:FireServer(isPlaced and "Remove" or "Place", uid)
			end)

			local delBtn = Instance.new("TextButton")
			delBtn.AnchorPoint = Vector2.new(1, 0)
			delBtn.Position = UDim2.new(1, -10, 0, 10)
			delBtn.Size = UDim2.fromOffset(58, 34)
			delBtn.BackgroundColor3 = pendingDeleteUID == uid and COLOR_RED or Color3.fromRGB(65, 38, 44)
			delBtn.BorderSizePixel = 0
			delBtn.Font = Enum.Font.FredokaOne
			delBtn.Text = pendingDeleteUID == uid and "SURE?" or "DEL"
			delBtn.TextSize = 13
			delBtn.TextColor3 = Color3.new(1, 1, 1)
			delBtn.ZIndex = 14
			delBtn.Parent = row
			addCorner(delBtn, 8)

			delBtn.MouseButton1Click:Connect(function()
				if pendingDeleteUID == uid then
					pendingDeleteUID = nil
					PetAction:FireServer("Delete", uid)
				else
					pendingDeleteUID = uid
					renderInventory()
				end
			end)

			-- Diamond Upgrade Buttons Row (Sell / Speed / Dig)
			local upgRow = Instance.new("Frame")
			upgRow.Position = UDim2.fromOffset(10, 56)
			upgRow.Size = UDim2.new(1, -20, 0, 28)
			upgRow.BackgroundTransparency = 1
			upgRow.ZIndex = 14
			upgRow.Parent = row

			local upgLayout = Instance.new("UIListLayout")
			upgLayout.FillDirection = Enum.FillDirection.Horizontal
			upgLayout.Padding = UDim.new(0, 6)
			upgLayout.Parent = upgRow

			local upgDefs = {
				{ Stat = "sellLvl", Label = "Sell", Lvl = entry.sellLvl or 0, Color = COLOR_GOLD },
				{ Stat = "speedLvl", Label = "Spd", Lvl = entry.speedLvl or 0, Color = COLOR_CYAN },
				{ Stat = "digLvl", Label = "Dig", Lvl = entry.digLvl or 0, Color = COLOR_PURPLE },
			}
			for _, u in upgDefs do
				local isMax = u.Lvl >= Config.PetUpgrades.MaxLevel
				local cost = Config.GetPetUpgradeCost(u.Lvl)
				local uBtn = Instance.new("TextButton")
				uBtn.Size = UDim2.new(1 / 3, -4, 1, 0)
				uBtn.BackgroundColor3 = isMax and Color3.fromRGB(48, 54, 72) or Color3.fromRGB(34, 44, 66)
				uBtn.BorderSizePixel = 0
				uBtn.Font = Enum.Font.GothamBold
				uBtn.Text = if isMax
					then string.format("%s MAX", u.Label)
					else string.format("%s Lv%d  (%d💎)", u.Label, u.Lvl, cost)
				uBtn.TextSize = 11
				uBtn.TextColor3 = isMax and COLOR_GOLD or u.Color
				uBtn.ZIndex = 15
				uBtn.Parent = upgRow
				addCorner(uBtn, 7)
				addStroke(uBtn, u.Color, 1.1, isMax and 0.6 or 0.35)

				if not isMax then
					local statKey = u.Stat
					uBtn.MouseButton1Click:Connect(function()
						UpgradePet:FireServer(uid, statKey)
					end)
				end
			end
		end
	end
end

petsBtn.MouseButton1Click:Connect(function()
	if invBackdrop.Visible then
		closeAll()
	else
		renderInventory()
		openModal(invBackdrop, invScale)
	end
end)

----------------------------------------------------------------------
-- Remote Listeners
----------------------------------------------------------------------
EggPrompt.OnClientEvent:Connect(function(open: boolean, eggId: any, padPos: any)
	if not open or typeof(eggId) ~= "string" then
		return
	end
	local egg = Config.GetEgg(eggId)
	if not egg then
		return
	end

	activeEggId = eggId
	activeEggPadPos = typeof(padPos) == "Vector3" and padPos or nil
	local wDef = Config.GetWorld(egg.WorldId or 1)
	local tierTag = egg.TierLabel and ("[" .. egg.TierLabel:upper() .. "] ") or ""
	eggTitleLbl.Text = tierTag .. egg.Name:upper()
	eggStroke.Color = egg.AccentColor
	local priceStr = formatCash(egg.Price):gsub("^%$", "")
	hatchBtn.Text = string.format("HATCH  (%s %s %s)", wDef.CurrencyIcon, priceStr, wDef.CurrencyName)
	eggStatusLbl.Text = string.format("Island %d Hatchery • Walk away anytime to close.", wDef.Id)
	eggStatusLbl.TextColor3 = COLOR_MUTED

	for _, c in eggOddsList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end

	for _, entry in egg.Pool do
		local pet = Config.GetPet(entry.PetId)
		if pet then
			local rCol = Config.RarityColors[pet.Rarity] or COLOR_TEXT
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 44)
			row.BackgroundColor3 = BG_CARD
			row.BorderSizePixel = 0
			row.ZIndex = 13
			row.Parent = eggOddsList
			addCorner(row, 10)
			addStroke(row, rCol, 1.5, 0.35)

			local nLbl = Instance.new("TextLabel")
			nLbl.BackgroundTransparency = 1
			nLbl.Position = UDim2.fromOffset(12, 0)
			nLbl.Size = UDim2.new(0.62, 0, 1, 0)
			nLbl.Font = Enum.Font.FredokaOne
			local sellPct = math.floor((pet.BaseSellBonus or 0) * 100 + 0.5)
			local digPct = math.floor((pet.BaseDigBonus or 0) * 100 + 0.5)
			nLbl.Text = string.format("%s (+%d/s • +%d%% Sell • +%d%% Dig)", pet.Name, pet.CashPerSec, sellPct, digPct)
			nLbl.TextSize = 13
			nLbl.TextXAlignment = Enum.TextXAlignment.Left
			nLbl.TextColor3 = COLOR_TEXT
			nLbl.ZIndex = 14
			nLbl.Parent = row

			local rLbl = Instance.new("TextLabel")
			rLbl.BackgroundTransparency = 1
			rLbl.Position = UDim2.new(0.55, 0, 0, 0)
			rLbl.Size = UDim2.new(0.45, -12, 1, 0)
			rLbl.Font = Enum.Font.GothamBold
			rLbl.Text = string.format("%s  •  %d%%", pet.Rarity, entry.Weight)
			rLbl.TextSize = 13
			rLbl.TextXAlignment = Enum.TextXAlignment.Right
			rLbl.TextColor3 = rCol
			rLbl.ZIndex = 14
			rLbl.Parent = row
		end
	end

	openModal(eggBackdrop, eggScale)
	activeEggId = eggId
	activeEggPadPos = typeof(padPos) == "Vector3" and padPos or nil
end)

HatchResult.OnClientEvent:Connect(function(success: boolean, payload: any)
	if success and typeof(payload) == "table" and typeof(payload.petId) == "string" then
		local pet = Config.GetPet(payload.petId)
		if pet then
			eggStatusLbl.Text = "Hatched " .. pet.Name .. "!"
			eggStatusLbl.TextColor3 = COLOR_GREEN
			showHatchCelebration(pet)
		end
	elseif typeof(payload) == "string" then
		eggStatusLbl.Text = payload
		eggStatusLbl.TextColor3 = COLOR_RED
		play2D(Config.Sounds.Hit, 0.45, 0.6)
	end
end)

PetSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.OwnedPets) == "table" then
		cachedOwned = payload.OwnedPets
		petsFullDot.Visible = #cachedOwned >= Config.PetSystem.MaxInventory
	end
	if typeof(payload.PlacedUIDs) == "table" then
		table.clear(cachedPlaced)
		cachedPlacedCount = 0
		for _, uid in payload.PlacedUIDs do
			if typeof(uid) == "string" then
				cachedPlaced[uid] = true
				cachedPlacedCount += 1
			end
		end
	end
	if typeof(payload.LandSlots) == "number" then
		cachedSlots = payload.LandSlots
	end
	if typeof(payload.IncomePerSec) == "number" then
		cachedIncome = payload.IncomePerSec
	end
	if typeof(payload.Toast) == "string" and #payload.Toast > 0 then
		invToastLbl.Text = payload.Toast
		invToastLbl.TextColor3 = COLOR_GOLD
		play2D(Config.Sounds.ShopBuy, 0.65, 1.5)
	end
	if invBackdrop.Visible then
		renderInventory()
	end
end)

OfflineEarnings.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local elapsed = typeof(payload.ElapsedSec) == "number" and payload.ElapsedSec or 0
	local earned = typeof(payload.EarnedCash) == "number" and payload.EarnedCash or 0
	if earned <= 0 then
		return
	end
	offBodyLbl.Text = string.format(
		"You were away for %s!\n\nYour Land Pets earned\n%s\n\nStep on your Land's COLLECT pad to claim it!",
		formatDuration(elapsed),
		formatCash(earned)
	)
	play2D(Config.Sounds.CashSound, 0.9, 1.5)
	task.delay(0.1, function()
		play2D(Config.Sounds.CashSound, 0.9, 2.0)
	end)
	openModal(offBackdrop, offScale)
end)

LandCollectFX.OnClientEvent:Connect(function(amount: number, pos: Vector3)
	if typeof(amount) ~= "number" or typeof(pos) ~= "Vector3" then
		return
	end
	play2D(Config.Sounds.CashSound, 0.9, 1.5)
	task.delay(0.09, function()
		play2D(Config.Sounds.CashSound, 0.9, 2.1)
	end)
	sparkleBurst(pos + Vector3.new(0, 2, 0), COLOR_GREEN, 32)
	worldPopup(pos + Vector3.new(0, 4, 0), "+" .. formatCash(amount) .. " COLLECTED!", COLOR_GREEN)
end)

-- Hide Other Players' Land Pets locally when Settings.HideOtherPets == true
local function applyHideOtherPets()
	local hide = player:GetAttribute("HideOtherPets") == true
	local mine = Workspace:FindFirstChild("Mine")
	local hub = mine and mine:FindFirstChild("World_1_Classic Mine")
	local zone = hub and hub:FindFirstChild("SafeZone")
	local lands = zone and zone:FindFirstChild("PlayerLands")
	if not lands then
		return
	end
	local mySign = player.DisplayName .. "'s Land"
	for _, plotFolder in lands:GetChildren() do
		if plotFolder:IsA("Folder") then
			local petsFolder = plotFolder:FindFirstChild("PlacedPets")
			local signPart = plotFolder:FindFirstChild("OwnerSign")
			local ownerLbl = signPart and signPart:FindFirstChildWhichIsA("TextLabel", true)
			local isMine = ownerLbl and ownerLbl.Text == mySign
			if petsFolder and not isMine then
				for _, desc in petsFolder:GetDescendants() do
					if desc:IsA("BasePart") then
						desc.LocalTransparencyModifier = hide and 1 or 0
					elseif desc:IsA("BillboardGui") then
						desc.Enabled = not hide
					end
				end
			end
		end
	end
end

player:GetAttributeChangedSignal("HideOtherPets"):Connect(applyHideOtherPets)
task.spawn(function()
	while true do
		task.wait(3)
		if player:GetAttribute("HideOtherPets") == true then
			applyHideOtherPets()
		end
	end
end)

-- Auto-close Egg Hatch Modal when walking away from the pedestal
RunService.RenderStepped:Connect(function()
	if eggBackdrop.Visible then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or root.Position.Y < Config.Mine.SurfaceY - 2 then
			closeAll()
		elseif activeEggPadPos and (root.Position - activeEggPadPos).Magnitude > Config.Shop.MaxOpenDistance then
			closeAll()
		end
	end
end)
