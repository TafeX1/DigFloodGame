-- HUDClient
-- Unified, polished modern HUD (SFX only, no background music):
-- Round Timer & Special Events, Active Buff Pills (2x Cash, 2x Dig, Flood Shield),
-- Cash / Rebirths / Backpack (capacity + value), Pulsing Backpack Full Alert,
-- Jetpack Fuel Bar + Mobile Boost Button, Top-Right GIFTS & QUESTS Modals,
-- Physical 6-Tab Shop Modal (Shovels | Packs | Jetpacks | Upgrades | Skins | Boosts)
-- with Owned Shovel/Backpack Switching + Client/Server Downgrade Guard,
-- Physical Rebirth Modal, and Physical 20-Island Cash-Only World Selector Modal.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)
local BuyItem = remotes:WaitForChild(Config.Remotes.BuyItem) :: RemoteEvent
local EquipTier = remotes:WaitForChild(Config.Remotes.EquipTier) :: RemoteEvent
local BuyBoost = remotes:WaitForChild(Config.Remotes.BuyBoost) :: RemoteEvent
local BuyDiamondItem = remotes:WaitForChild(Config.Remotes.BuyDiamondItem) :: RemoteEvent
local SkinAction = remotes:WaitForChild(Config.Remotes.SkinAction) :: RemoteEvent
local ShopFeedback = remotes:WaitForChild(Config.Remotes.ShopFeedback) :: RemoteEvent
local ShopPrompt = remotes:WaitForChild(Config.Remotes.ShopPrompt) :: RemoteEvent
local RebirthRequest = remotes:WaitForChild(Config.Remotes.RebirthRequest) :: RemoteEvent
local RebirthFeedback = remotes:WaitForChild(Config.Remotes.RebirthFeedback) :: RemoteEvent
local RebirthPrompt = remotes:WaitForChild(Config.Remotes.RebirthPrompt) :: RemoteEvent
local BuyRebirthPerk = remotes:WaitForChild(Config.Remotes.BuyRebirthPerk) :: RemoteEvent
local WorldPrompt = remotes:WaitForChild(Config.Remotes.WorldPrompt) :: RemoteEvent
local WorldTravel = remotes:WaitForChild(Config.Remotes.WorldTravel) :: RemoteEvent
local PortalFeedback = remotes:WaitForChild(Config.Remotes.PortalFeedback) :: RemoteEvent
local FloodState = remotes:WaitForChild(Config.Remotes.FloodState) :: RemoteEvent
local FloodEvent = remotes:WaitForChild(Config.Remotes.FloodEvent) :: RemoteEvent
local SpecialEventBanner = remotes:WaitForChild(Config.Remotes.SpecialEventBanner) :: RemoteEvent
local ClaimGift = remotes:WaitForChild(Config.Remotes.ClaimGift) :: RemoteEvent
local ClaimQuest = remotes:WaitForChild(Config.Remotes.ClaimQuest) :: RemoteEvent
local ProgressionSync = remotes:WaitForChild(Config.Remotes.ProgressionSync) :: RemoteEvent
local RaceState = remotes:WaitForChild(Config.Remotes.RaceState) :: RemoteEvent
local JoinRace = remotes:WaitForChild(Config.Remotes.JoinRace) :: RemoteEvent

----------------------------------------------------------------------
-- Unified Theme Palette & Helpers
----------------------------------------------------------------------
local BG_DARK = Color3.fromRGB(16, 20, 30)
local BG_CARD = Color3.fromRGB(26, 32, 46)
local STROKE_SUBTLE = Color3.fromRGB(65, 80, 110)
local COLOR_GREEN = Color3.fromRGB(65, 225, 115)
local COLOR_TEAL = Color3.fromRGB(55, 220, 145)
local COLOR_GOLD = Color3.fromRGB(255, 205, 55)
local COLOR_CYAN = Color3.fromRGB(55, 185, 255)
local COLOR_ORANGE = Color3.fromRGB(255, 135, 35)
local COLOR_PURPLE = Color3.fromRGB(185, 80, 255)
local COLOR_PINK = Color3.fromRGB(255, 70, 165)
local COLOR_RED = Color3.fromRGB(245, 65, 75)
local COLOR_TEXT = Color3.fromRGB(245, 248, 255)
local COLOR_MUTED = Color3.fromRGB(165, 175, 195)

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
	local absN = math.floor(math.abs(n))
	if absN >= 1000000000 then
		return string.format("$%.2fB", absN / 1000000000)
	elseif absN >= 1000000 then
		return string.format("$%.2fM", absN / 1000000)
	end
	local str = tostring(absN)
	local formatted = str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. formatted
end

local function formatTime(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local mins = math.floor(s / 60)
	local secs = s % 60
	if mins > 0 then
		return string.format("%d:%02d", mins, secs)
	end
	return string.format("%ds", secs)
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

local function popScale(uiScale: UIScale, peak: number)
	uiScale.Scale = peak
	TweenService:Create(uiScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

----------------------------------------------------------------------
-- 1. Full-Screen Warning Vignette
----------------------------------------------------------------------
local vignetteGui = Instance.new("ScreenGui")
vignetteGui.Name = "FloodVignetteGui"
vignetteGui.ResetOnSpawn = false
vignetteGui.IgnoreGuiInset = true
vignetteGui.DisplayOrder = 1
vignetteGui.Parent = playerGui

local vignetteEdges: { Frame } = {}
local function makeVignetteEdge(name: string, size: UDim2, pos: UDim2, rotation: number)
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = COLOR_RED
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Parent = vignetteGui

	local grad = Instance.new("UIGradient")
	grad.Rotation = rotation
	grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	grad.Parent = f
	table.insert(vignetteEdges, f)
end

makeVignetteEdge("Top", UDim2.new(1, 0, 0, 72), UDim2.new(0, 0, 0, 0), 90)
makeVignetteEdge("Bottom", UDim2.new(1, 0, 0, 72), UDim2.new(0, 0, 1, -72), -90)
makeVignetteEdge("Left", UDim2.new(0, 72, 1, 0), UDim2.new(0, 0, 0, 0), 0)
makeVignetteEdge("Right", UDim2.new(0, 72, 1, 0), UDim2.new(1, -72, 0, 0), 180)

----------------------------------------------------------------------
-- 2. Main HUD ScreenGui
----------------------------------------------------------------------
local hudGui = Instance.new("ScreenGui")
hudGui.Name = "DigFloodHUD"
hudGui.ResetOnSpawn = false
hudGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
hudGui.DisplayOrder = 2
hudGui.Parent = playerGui

-- Top-Center Timer Pill
local timerPill = Instance.new("Frame")
timerPill.AnchorPoint = Vector2.new(0.5, 0)
timerPill.Position = UDim2.new(0.5, 0, 0, 10)
timerPill.Size = UDim2.fromOffset(295, 44)
timerPill.BackgroundColor3 = BG_DARK
timerPill.BackgroundTransparency = 0.1
timerPill.BorderSizePixel = 0
timerPill.Parent = hudGui
addCorner(timerPill, 22)
local timerStroke = addStroke(timerPill, STROKE_SUBTLE, 2, 0.2)

local timerScale = Instance.new("UIScale")
timerScale.Parent = timerPill

local timerLabel = Instance.new("TextLabel")
timerLabel.BackgroundTransparency = 1
timerLabel.Size = UDim2.new(1, -24, 1, 0)
timerLabel.Position = UDim2.fromOffset(12, 0)
timerLabel.Font = Enum.Font.FredokaOne
timerLabel.Text = "DIGGING  •  1:00"
timerLabel.TextSize = 20
timerLabel.TextColor3 = COLOR_TEXT
timerLabel.Parent = timerPill

-- Top-Left Active Buffs Stack (2x Cash, 2x Dig, Flood Shield)
local buffStack = Instance.new("Frame")
buffStack.Position = UDim2.new(0, 16, 0, 12)
buffStack.Size = UDim2.fromOffset(180, 118)
buffStack.BackgroundTransparency = 1
buffStack.Parent = hudGui

local buffLayout = Instance.new("UIListLayout")
buffLayout.Padding = UDim.new(0, 6)
buffLayout.Parent = buffStack

local function makeBuffPill(accent: Color3, text: string): (Frame, TextLabel)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, 0, 0, 32)
	f.BackgroundColor3 = BG_DARK
	f.BackgroundTransparency = 0.1
	f.BorderSizePixel = 0
	f.Visible = false
	f.Parent = buffStack
	addCorner(f, 16)
	addStroke(f, accent, 1.8, 0.15)

	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.Text = text
	l.TextSize = 14
	l.TextColor3 = accent
	l.Parent = f
	return f, l
end

local cashBoostPill, cashBoostLbl = makeBuffPill(COLOR_GOLD, "⚡ 2x PAYOUT: 30s")
local digBoostPill, digBoostLbl = makeBuffPill(COLOR_CYAN, "⚡ 2x DIG: 30s")
local luckBoostPill, luckBoostLbl = makeBuffPill(COLOR_GREEN, "🍀 2x LUCK: 30s")
local shieldPill, _ = makeBuffPill(COLOR_PURPLE, "🛡 FLOOD SHIELD")

-- Flood Warning Banner
local alertBanner = Instance.new("Frame")
alertBanner.AnchorPoint = Vector2.new(0.5, 0)
alertBanner.Position = UDim2.new(0.5, 0, 0, 62)
alertBanner.Size = UDim2.new(0.86, 0, 0, 44)
alertBanner.BackgroundColor3 = Color3.fromRGB(185, 25, 35)
alertBanner.BackgroundTransparency = 0.08
alertBanner.BorderSizePixel = 0
alertBanner.Visible = false
alertBanner.Parent = hudGui
addCorner(alertBanner, 14)
addStroke(alertBanner, Color3.fromRGB(255, 165, 165), 2, 0)

local alertMax = Instance.new("UISizeConstraint")
alertMax.MaxSize = Vector2.new(540, 46)
alertMax.Parent = alertBanner

local alertLabel = Instance.new("TextLabel")
alertLabel.BackgroundTransparency = 1
alertLabel.Size = UDim2.new(1, -20, 1, 0)
alertLabel.Position = UDim2.fromOffset(10, 0)
alertLabel.Font = Enum.Font.FredokaOne
alertLabel.Text = "⚠️ FLOOD IN 10s — 2x RISK BONUS IN PIT! ESCAPE NOW!"
alertLabel.TextScaled = true
alertLabel.TextColor3 = Color3.new(1, 1, 1)
alertLabel.TextStrokeColor3 = Color3.fromRGB(70, 0, 0)
alertLabel.TextStrokeTransparency = 0.2
alertLabel.Parent = alertBanner

-- First-Minute Hook: Compact Island Next-Goal Tracker Pill (right below Timer)
local goalPill = Instance.new("Frame")
goalPill.Name = "IslandGoalPill"
goalPill.AnchorPoint = Vector2.new(0.5, 0)
goalPill.Position = UDim2.new(0.5, 0, 0, 58)
goalPill.Size = UDim2.fromOffset(320, 26)
goalPill.BackgroundColor3 = BG_DARK
goalPill.BackgroundTransparency = 0.16
goalPill.BorderSizePixel = 0
goalPill.Parent = hudGui
addCorner(goalPill, 13)
local goalStroke = addStroke(goalPill, COLOR_CYAN, 1.3, 0.35)

local goalLabel = Instance.new("TextLabel")
goalLabel.BackgroundTransparency = 1
goalLabel.Size = UDim2.new(1, -16, 1, 0)
goalLabel.Position = UDim2.fromOffset(8, 0)
goalLabel.Font = Enum.Font.GothamBold
goalLabel.Text = "🎯 Goal: Unlock Mossy Caverns (0 / 4,500 🪙)"
goalLabel.TextSize = 12
goalLabel.TextColor3 = COLOR_TEXT
goalLabel.Parent = goalPill

-- Pulsing Backpack Full Banner
local fullBanner = Instance.new("Frame")
fullBanner.AnchorPoint = Vector2.new(0.5, 0)
fullBanner.Position = UDim2.new(0.5, 0, 0, 114)
fullBanner.Size = UDim2.new(0.82, 0, 0, 38)
fullBanner.BackgroundColor3 = Color3.fromRGB(205, 50, 45)
fullBanner.BackgroundTransparency = 0.08
fullBanner.BorderSizePixel = 0
fullBanner.Visible = false
fullBanner.Parent = hudGui
addCorner(fullBanner, 12)
addStroke(fullBanner, Color3.fromRGB(255, 215, 130), 2, 0)

local fullMax = Instance.new("UISizeConstraint")
fullMax.MaxSize = Vector2.new(450, 40)
fullMax.Parent = fullBanner

local fullScale = Instance.new("UIScale")
fullScale.Parent = fullBanner

local fullLabel = Instance.new("TextLabel")
fullLabel.BackgroundTransparency = 1
fullLabel.Size = UDim2.new(1, -18, 1, 0)
fullLabel.Position = UDim2.fromOffset(9, 0)
fullLabel.Font = Enum.Font.FredokaOne
fullLabel.Text = "BACKPACK FULL! RETURN TO SELL!"
fullLabel.TextScaled = true
fullLabel.TextColor3 = Color3.new(1, 1, 1)
fullLabel.TextStrokeColor3 = Color3.fromRGB(75, 10, 10)
fullLabel.TextStrokeTransparency = 0.2
fullLabel.Parent = fullBanner

-- Top-Right Side Buttons (GIFTS & QUESTS; PETS sits cleanly right underneath from PetHUDClient)
local rightButtons = Instance.new("Frame")
rightButtons.AnchorPoint = Vector2.new(1, 0)
rightButtons.Position = UDim2.new(1, -16, 0, 14)
rightButtons.Size = UDim2.fromOffset(118, 94)
rightButtons.BackgroundTransparency = 1
rightButtons.Parent = hudGui

local rightLayout = Instance.new("UIListLayout")
rightLayout.Padding = UDim.new(0, 8)
rightLayout.Parent = rightButtons

local function makeSideButton(labelText: string, accent: Color3): (TextButton, Frame)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 42)
	btn.BackgroundColor3 = BG_DARK
	btn.BackgroundTransparency = 0.1
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = labelText
	btn.TextSize = 18
	btn.TextColor3 = accent
	btn.Parent = rightButtons
	addCorner(btn, 12)
	addStroke(btn, accent, 2, 0.2)

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, 4, 0, -4)
	dot.Size = UDim2.fromOffset(16, 16)
	dot.BackgroundColor3 = COLOR_RED
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.Parent = btn
	addCorner(dot, 8)
	addStroke(dot, Color3.new(1, 1, 1), 1.5, 0)
	return btn, dot
end

local giftsBtn, giftsDot = makeSideButton("GIFTS", COLOR_GOLD)
local questsBtn, questsDot = makeSideButton("QUESTS", COLOR_CYAN)

-- Global SFX Mute Toggle Pill (Top-Left, crisp SFX only — no background music)
local sfxToggleBtn = Instance.new("TextButton")
sfxToggleBtn.Name = "SfxToggleBtn"
sfxToggleBtn.AnchorPoint = Vector2.new(0, 0)
sfxToggleBtn.Position = UDim2.new(0, 16, 0, 134)
sfxToggleBtn.Size = UDim2.fromOffset(92, 30)
sfxToggleBtn.BackgroundColor3 = BG_DARK
sfxToggleBtn.BackgroundTransparency = 0.12
sfxToggleBtn.BorderSizePixel = 0
sfxToggleBtn.Font = Enum.Font.FredokaOne
sfxToggleBtn.Text = "🔊 SFX ON"
sfxToggleBtn.TextSize = 13
sfxToggleBtn.TextColor3 = COLOR_GREEN
sfxToggleBtn.Parent = hudGui
addCorner(sfxToggleBtn, 10)
local sfxToggleStroke = addStroke(sfxToggleBtn, COLOR_GREEN, 1.4, 0.3)

local function syncSfxBtn()
	local muted = player:GetAttribute("SfxMuted") == true
	if muted then
		sfxToggleBtn.Text = "🔇 MUTED"
		sfxToggleBtn.TextColor3 = COLOR_RED
		sfxToggleStroke.Color = COLOR_RED
	else
		sfxToggleBtn.Text = "🔊 SFX ON"
		sfxToggleBtn.TextColor3 = COLOR_GREEN
		sfxToggleStroke.Color = COLOR_GREEN
	end
end

player:GetAttributeChangedSignal("SfxMuted"):Connect(syncSfxBtn)
syncSfxBtn()

sfxToggleBtn.MouseButton1Click:Connect(function()
	local nextMuted = not (player:GetAttribute("SfxMuted") == true)
	player:SetAttribute("SfxMuted", nextMuted)
	local upd = remotes:FindFirstChild(Config.Remotes.UpdateSetting)
	if upd and upd:IsA("RemoteEvent") then
		upd:FireServer("SfxMuted", nextMuted)
	end
	syncSfxBtn()
	if not nextMuted then
		play2D(Config.Sounds.ShopBuy, 0.5, 1.4)
	end
end)

-- Bottom-Left Stats Panel (Rebirths, Diamonds, Cash, Backpack)
local leftPanel = Instance.new("Frame")
leftPanel.AnchorPoint = Vector2.new(0, 1)
leftPanel.Position = UDim2.new(0, 16, 1, -18)
leftPanel.Size = UDim2.fromOffset(220, 190)
leftPanel.BackgroundTransparency = 1
leftPanel.Parent = hudGui

local leftLayout = Instance.new("UIListLayout")
leftLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
leftLayout.Padding = UDim.new(0, 6)
leftLayout.Parent = leftPanel

local function makeCompactCard(title: string, accent: Color3, initialVal: string): (TextLabel, UIScale)
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 38)
	card.BackgroundColor3 = BG_DARK
	card.BackgroundTransparency = 0.12
	card.BorderSizePixel = 0
	card.Parent = leftPanel
	addCorner(card, 11)
	addStroke(card, accent, 1.6, 0.35)

	local sc = Instance.new("UIScale")
	sc.Parent = card

	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(11, 0)
	t.Size = UDim2.new(0.45, 0, 1, 0)
	t.Font = Enum.Font.GothamBold
	t.Text = title
	t.TextSize = 12
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = COLOR_MUTED
	t.Parent = card

	local v = Instance.new("TextLabel")
	v.BackgroundTransparency = 1
	v.Position = UDim2.new(0.42, 0, 0, 0)
	v.Size = UDim2.new(0.58, -11, 1, 0)
	v.Font = Enum.Font.FredokaOne
	v.Text = initialVal
	v.TextSize = 20
	v.TextXAlignment = Enum.TextXAlignment.Right
	v.TextColor3 = accent
	v.Parent = card

	return v, sc
end

local rebirthsValueLabel, rebirthsScale = makeCompactCard("REBIRTHS", COLOR_PINK, "0")
local diamondsValueLabel, diamondsScale = makeCompactCard("DIAMONDS", COLOR_CYAN, "💎 0")
local cashValueLabel, cashScale = makeCompactCard("CASH", COLOR_GREEN, "$0")

local bpCard = Instance.new("Frame")
bpCard.Size = UDim2.new(1, 0, 0, 54)
bpCard.BackgroundColor3 = BG_DARK
bpCard.BackgroundTransparency = 0.12
bpCard.BorderSizePixel = 0
bpCard.Parent = leftPanel
addCorner(bpCard, 12)
local bpStroke = addStroke(bpCard, COLOR_GOLD, 1.8, 0.35)

local backpackScale = Instance.new("UIScale")
backpackScale.Parent = bpCard

local bpTitle = Instance.new("TextLabel")
bpTitle.BackgroundTransparency = 1
bpTitle.Position = UDim2.fromOffset(11, 5)
bpTitle.Size = UDim2.new(0.5, 0, 0, 16)
bpTitle.Font = Enum.Font.GothamBold
bpTitle.Text = "BACKPACK"
bpTitle.TextSize = 11
bpTitle.TextXAlignment = Enum.TextXAlignment.Left
bpTitle.TextColor3 = COLOR_MUTED
bpTitle.Parent = bpCard

local bpCapLabel = Instance.new("TextLabel")
bpCapLabel.BackgroundTransparency = 1
bpCapLabel.Position = UDim2.fromOffset(11, 24)
bpCapLabel.Size = UDim2.new(0.5, 0, 0, 22)
bpCapLabel.Font = Enum.Font.FredokaOne
bpCapLabel.Text = "0 / 15"
bpCapLabel.TextSize = 18
bpCapLabel.TextXAlignment = Enum.TextXAlignment.Left
bpCapLabel.TextColor3 = COLOR_TEXT
bpCapLabel.Parent = bpCard

local backpackValueLabel = Instance.new("TextLabel")
backpackValueLabel.BackgroundTransparency = 1
backpackValueLabel.Position = UDim2.new(0.48, 0, 0, 0)
backpackValueLabel.Size = UDim2.new(0.52, -11, 1, 0)
backpackValueLabel.Font = Enum.Font.FredokaOne
backpackValueLabel.Text = "$0"
backpackValueLabel.TextSize = 20
backpackValueLabel.TextXAlignment = Enum.TextXAlignment.Right
backpackValueLabel.TextColor3 = COLOR_GOLD
backpackValueLabel.Parent = bpCard

-- Bottom-Center Jetpack Fuel Bar + Boost Button
local jetpackRow = Instance.new("Frame")
jetpackRow.AnchorPoint = Vector2.new(0.5, 1)
jetpackRow.Position = UDim2.new(0.5, 0, 1, -18)
jetpackRow.Size = UDim2.fromOffset(330, 48)
jetpackRow.BackgroundTransparency = 1
jetpackRow.Parent = hudGui

local fuelContainer = Instance.new("Frame")
fuelContainer.Position = UDim2.fromOffset(0, 4)
fuelContainer.Size = UDim2.fromOffset(220, 40)
fuelContainer.BackgroundColor3 = BG_DARK
fuelContainer.BackgroundTransparency = 0.12
fuelContainer.BorderSizePixel = 0
fuelContainer.Parent = jetpackRow
addCorner(fuelContainer, 12)
local fuelStroke = addStroke(fuelContainer, STROKE_SUBTLE, 1.8, 0.25)

local fuelTrack = Instance.new("Frame")
fuelTrack.Position = UDim2.fromOffset(8, 22)
fuelTrack.Size = UDim2.new(1, -16, 0, 10)
fuelTrack.BackgroundColor3 = Color3.fromRGB(35, 42, 60)
fuelTrack.BorderSizePixel = 0
fuelTrack.ClipsDescendants = true
fuelTrack.Parent = fuelContainer
addCorner(fuelTrack, 5)

local fuelFill = Instance.new("Frame")
fuelFill.Size = UDim2.fromScale(1, 1)
fuelFill.BackgroundColor3 = COLOR_CYAN
fuelFill.BorderSizePixel = 0
fuelFill.Parent = fuelTrack
addCorner(fuelFill, 5)

local fuelLabel = Instance.new("TextLabel")
fuelLabel.BackgroundTransparency = 1
fuelLabel.Position = UDim2.fromOffset(10, 3)
fuelLabel.Size = UDim2.new(1, -20, 0, 16)
fuelLabel.Font = Enum.Font.GothamBold
fuelLabel.Text = "JETPACK  •  HOLD SPACE"
fuelLabel.TextSize = 11
fuelLabel.TextXAlignment = Enum.TextXAlignment.Left
fuelLabel.TextColor3 = COLOR_TEXT
fuelLabel.Parent = fuelContainer

local boostButton = Instance.new("TextButton")
boostButton.AnchorPoint = Vector2.new(1, 0.5)
boostButton.Position = UDim2.new(1, 0, 0.5, 0)
boostButton.Size = UDim2.fromOffset(98, 44)
boostButton.BackgroundColor3 = COLOR_ORANGE
boostButton.AutoButtonColor = false
boostButton.BorderSizePixel = 0
boostButton.Font = Enum.Font.FredokaOne
boostButton.Text = "BOOST"
boostButton.TextSize = 19
boostButton.TextColor3 = Color3.new(1, 1, 1)
boostButton.Parent = jetpackRow
addCorner(boostButton, 12)
addStroke(boostButton, Color3.fromRGB(255, 220, 140), 2, 0.15)

local function setMobileBoost(held: boolean)
	player:SetAttribute("MobileBoostHeld", held)
	boostButton.BackgroundColor3 = held and Color3.fromRGB(255, 185, 50) or COLOR_ORANGE
end

boostButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		setMobileBoost(true)
	end
end)
boostButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		setMobileBoost(false)
	end
end)
boostButton.MouseLeave:Connect(function()
	if player:GetAttribute("MobileBoostHeld") == true then
		setMobileBoost(false)
	end
end)

-- Center Event Banner
local eventBanner = Instance.new("Frame")
eventBanner.AnchorPoint = Vector2.new(0.5, 0.5)
eventBanner.Position = UDim2.new(0.5, 0, 0.30, 0)
eventBanner.Size = UDim2.fromOffset(420, 94)
eventBanner.BackgroundColor3 = BG_DARK
eventBanner.BackgroundTransparency = 0.06
eventBanner.BorderSizePixel = 0
eventBanner.Visible = false
eventBanner.ZIndex = 20
eventBanner.Parent = hudGui
addCorner(eventBanner, 18)
local eventStroke = addStroke(eventBanner, COLOR_GREEN, 3, 0)

local eventScale = Instance.new("UIScale")
eventScale.Parent = eventBanner

local eventTitle = Instance.new("TextLabel")
eventTitle.BackgroundTransparency = 1
eventTitle.Position = UDim2.fromOffset(16, 10)
eventTitle.Size = UDim2.new(1, -32, 0, 42)
eventTitle.Font = Enum.Font.FredokaOne
eventTitle.Text = "SURVIVED!"
eventTitle.TextScaled = true
eventTitle.TextColor3 = COLOR_GREEN
eventTitle.ZIndex = 21
eventTitle.Parent = eventBanner

local eventSub = Instance.new("TextLabel")
eventSub.BackgroundTransparency = 1
eventSub.Position = UDim2.fromOffset(16, 54)
eventSub.Size = UDim2.new(1, -32, 0, 28)
eventSub.Font = Enum.Font.GothamBold
eventSub.Text = ""
eventSub.TextScaled = true
eventSub.TextColor3 = COLOR_TEXT
eventSub.ZIndex = 21
eventSub.Parent = eventBanner

local eventToken = 0
local function showEventBanner(title: string, subtitle: string, accent: Color3, duration: number)
	eventToken += 1
	local myToken = eventToken
	eventTitle.Text = title
	eventTitle.TextColor3 = accent
	eventSub.Text = subtitle
	eventStroke.Color = accent
	eventBanner.Visible = true
	eventScale.Scale = 0.65
	TweenService:Create(eventScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	task.delay(duration, function()
		if eventToken ~= myToken then
			return
		end
		local out = TweenService:Create(eventScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 })
		out:Play()
		out.Completed:Connect(function()
			if eventToken == myToken then
				eventBanner.Visible = false
			end
		end)
	end)
end

----------------------------------------------------------------------
-- Reusable Modal Shell Builder
----------------------------------------------------------------------
local function makeModalShell(name: string, titleText: string, accent: Color3, maxW: number, maxH: number): (Frame, Frame, UIScale, UIStroke, TextButton)
	local backdrop = Instance.new("Frame")
	backdrop.Name = name .. "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 10
	backdrop.Parent = hudGui

	local modal = Instance.new("Frame")
	modal.Name = name
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.new(0.92, 0, 0.84, 0)
	modal.BackgroundColor3 = BG_DARK
	modal.BackgroundTransparency = 0.04
	modal.BorderSizePixel = 0
	modal.ZIndex = 11
	modal.Parent = backdrop
	addCorner(modal, 18)
	local stroke = addStroke(modal, accent, 2, 0.2)

	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(maxW, maxH)
	c.MinSize = Vector2.new(300, 320)
	c.Parent = modal

	local sc = Instance.new("UIScale")
	sc.Parent = modal

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(20, 10)
	title.Size = UDim2.new(0.65, 0, 0, 36)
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

	return backdrop, modal, sc, stroke, closeBtn
end

local function makeScrollPage(parent: Instance, name: string, topY: number, bottomPad: number): ScrollingFrame
	local sf = Instance.new("ScrollingFrame")
	sf.Name = name
	sf.Position = UDim2.fromOffset(16, topY)
	sf.Size = UDim2.new(1, -32, 1, -(topY + bottomPad))
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 5
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.fromOffset(0, 0)
	sf.ZIndex = 12
	sf.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = sf
	return sf
end

local function makeItemRowFrame(parent: Instance, order: number, badgeText: string, name: string, subtitle: string, swatchColor: Color3, highlight: boolean): (UIStroke, TextButton)
	local row = Instance.new("Frame")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -6, 0, 60)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 13
	row.Parent = parent
	addCorner(row, 12)
	local rowStroke = addStroke(row, STROKE_SUBTLE, 1.5, 0.35)

	local swatch = Instance.new("Frame")
	swatch.AnchorPoint = Vector2.new(0, 0.5)
	swatch.Position = UDim2.new(0, 10, 0.5, 0)
	swatch.Size = UDim2.fromOffset(38, 38)
	swatch.BackgroundColor3 = swatchColor
	swatch.BorderSizePixel = 0
	swatch.ZIndex = 14
	swatch.Parent = row
	addCorner(swatch, 10)
	if highlight then
		addStroke(swatch, Color3.new(1, 1, 1), 2, 0.2)
	end

	local badge = Instance.new("TextLabel")
	badge.BackgroundTransparency = 1
	badge.Size = UDim2.fromScale(1, 1)
	badge.Font = Enum.Font.FredokaOne
	badge.Text = badgeText
	badge.TextSize = 14
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.TextStrokeTransparency = 0.25
	badge.ZIndex = 15
	badge.Parent = swatch

	local nameLbl = Instance.new("TextLabel")
	nameLbl.BackgroundTransparency = 1
	nameLbl.Position = UDim2.fromOffset(58, 8)
	nameLbl.Size = UDim2.new(1, -184, 0, 22)
	nameLbl.Font = Enum.Font.FredokaOne
	nameLbl.Text = name
	nameLbl.TextSize = 17
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextColor3 = COLOR_TEXT
	nameLbl.ZIndex = 14
	nameLbl.Parent = row

	local statsLbl = Instance.new("TextLabel")
	statsLbl.BackgroundTransparency = 1
	statsLbl.Position = UDim2.fromOffset(58, 32)
	statsLbl.Size = UDim2.new(1, -184, 0, 18)
	statsLbl.Font = Enum.Font.GothamBold
	statsLbl.Text = subtitle
	statsLbl.TextSize = 11
	statsLbl.TextTruncate = Enum.TextTruncate.AtEnd
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.TextColor3 = COLOR_MUTED
	statsLbl.ZIndex = 14
	statsLbl.Parent = row

	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -10, 0.5, 0)
	btn.Size = UDim2.fromOffset(112, 36)
	btn.BackgroundColor3 = COLOR_GREEN
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = "BUY"
	btn.TextSize = 14
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.ZIndex = 14
	btn.Parent = row
	addCorner(btn, 10)

	local btnScale = Instance.new("UIScale")
	btnScale.Parent = btn
	btn.MouseEnter:Connect(function()
		TweenService:Create(btnScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.05 }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btnScale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)

	return rowStroke, btn, row
end

local function addSectionHeader(parent: Instance, order: number, text: string, color: Color3)
	local lbl = Instance.new("TextLabel")
	lbl.LayoutOrder = order
	lbl.Size = UDim2.new(1, -4, 0, 22)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = text
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = color
	lbl.ZIndex = 13
	lbl.Parent = parent
end

----------------------------------------------------------------------
-- 3. Full-Screen Animated Shop Showcase Overlay
--    (Shovels | Packs | Jetpacks | Upgrades | Skins | Boosts)
----------------------------------------------------------------------
local shopBackdrop, shopModal, shopModalScale, shopModalStroke, shopCloseBtn =
	makeModalShell("ShopModal", "ISLAND SHOP SHOWCASE  •  BUY THIS ITEM?", COLOR_CYAN, 1600, 920)
shopModal.Size = UDim2.new(0.97, 0, 0.94, 0)

local shopCashLbl = Instance.new("TextLabel")
shopCashLbl.BackgroundTransparency = 1
shopCashLbl.AnchorPoint = Vector2.new(1, 0)
shopCashLbl.Position = UDim2.new(1, -60, 0, 12)
shopCashLbl.Size = UDim2.fromOffset(155, 32)
shopCashLbl.Font = Enum.Font.FredokaOne
shopCashLbl.Text = "$0"
shopCashLbl.TextSize = 21
shopCashLbl.TextXAlignment = Enum.TextXAlignment.Right
shopCashLbl.TextColor3 = COLOR_GREEN
shopCashLbl.ZIndex = 12
shopCashLbl.Parent = shopModal

local tabBar = Instance.new("Frame")
tabBar.Position = UDim2.fromOffset(16, 54)
tabBar.Size = UDim2.new(1, -32, 0, 34)
tabBar.BackgroundTransparency = 1
tabBar.ZIndex = 12
tabBar.Parent = shopModal

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 4)
tabLayout.Parent = tabBar

local TAB_META = {
	{ Key = "Shovels", Label = "Shovels", Accent = COLOR_CYAN },
	{ Key = "Backpacks", Label = "Packs", Accent = COLOR_TEAL },
	{ Key = "Jetpacks", Label = "Jetpacks", Accent = COLOR_ORANGE },
	{ Key = "Upgrades", Label = "Upgrades", Accent = COLOR_PURPLE },
	{ Key = "Skins", Label = "Skins", Accent = COLOR_PINK },
	{ Key = "Boosts", Label = "Boosts", Accent = COLOR_GOLD },
	{ Key = "Diamonds", Label = "💎 Diamonds", Accent = Color3.fromRGB(95, 225, 255) },
}

local ShopState = {
	FilterWorldId = 1,
	ShowAllIslands = false,
	CurrentDiamonds = 0,
	AllDiamondRows = {} :: { any },
	ShovelFilterBtn = nil :: TextButton?,
	BackpackFilterBtn = nil :: TextButton?,
	ActiveTraitHeader = nil :: TextLabel?,
}

local activeTab = "Shovels"
local activeBoothPos: Vector3? = nil
local tabButtons: { [string]: TextButton } = {}
local tabPages: { [string]: ScrollingFrame } = {}
local tabAccents: { [string]: Color3 } = {}

for _, meta in TAB_META do
	tabAccents[meta.Key] = meta.Accent

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1 / #TAB_META, -4, 1, 0)
	btn.BackgroundColor3 = BG_CARD
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = meta.Label
	btn.TextSize = 12
	btn.TextColor3 = COLOR_MUTED
	btn.ZIndex = 13
	btn.Parent = tabBar
	addCorner(btn, 8)
	tabButtons[meta.Key] = btn

	local page = makeScrollPage(shopModal, meta.Key .. "Page", 96, 38)
	page.Visible = false
	tabPages[meta.Key] = page
end

local shopStatusLabel = Instance.new("TextLabel")
shopStatusLabel.AnchorPoint = Vector2.new(0.5, 1)
shopStatusLabel.Position = UDim2.new(0.5, 0, 1, -10)
shopStatusLabel.Size = UDim2.new(1, -32, 0, 22)
shopStatusLabel.BackgroundTransparency = 1
shopStatusLabel.Font = Enum.Font.GothamBold
shopStatusLabel.Text = "Walk away anytime to close. Step off & back on to reopen."
shopStatusLabel.TextSize = 12
shopStatusLabel.TextColor3 = COLOR_MUTED
shopStatusLabel.ZIndex = 12
shopStatusLabel.Parent = shopModal

-- Full-Height Center-Right Live 3D Carousel Showcase Stage (takes 58% width for dramatic full-screen item browsing!)
local previewPanel = Instance.new("Frame")
previewPanel.Name = "Preview3DPanel"
previewPanel.AnchorPoint = Vector2.new(1, 0)
previewPanel.Position = UDim2.new(1, -16, 0, 96)
previewPanel.Size = UDim2.new(0.58, -12, 1, -134)
previewPanel.BackgroundColor3 = BG_CARD
previewPanel.BorderSizePixel = 0
previewPanel.Visible = false
previewPanel.ZIndex = 12
previewPanel.Parent = shopModal
addCorner(previewPanel, 16)
local previewStroke = addStroke(previewPanel, COLOR_CYAN, 2.4, 0.15)

local previewHeader = Instance.new("TextLabel")
previewHeader.BackgroundTransparency = 1
previewHeader.Position = UDim2.fromOffset(12, 8)
previewHeader.Size = UDim2.new(1, -24, 0, 20)
previewHeader.Font = Enum.Font.FredokaOne
previewHeader.Text = "✨ WANT TO BUY THIS ITEM?   (Click ◀ PREV / NEXT ▶ or Arrow Keys)"
previewHeader.TextSize = 13
previewHeader.TextColor3 = COLOR_GOLD
previewHeader.ZIndex = 13
previewHeader.Parent = previewPanel

local viewport = Instance.new("ViewportFrame")
viewport.Position = UDim2.fromOffset(14, 30)
viewport.Size = UDim2.new(1, -28, 1, -198)
viewport.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
viewport.BorderSizePixel = 0
viewport.Ambient = Color3.fromRGB(165, 180, 210)
viewport.LightColor = Color3.fromRGB(255, 250, 240)
viewport.LightDirection = Vector3.new(-1, -1, -1)
viewport.ZIndex = 13
viewport.Parent = previewPanel
addCorner(viewport, 14)
addStroke(viewport, STROKE_SUBTLE, 1.4, 0.35)

local previewWorld = Instance.new("WorldModel")
previewWorld.Parent = viewport

local previewCam = Instance.new("Camera")
previewCam.FieldOfView = 40
previewCam.CFrame = CFrame.lookAt(Vector3.new(0, 1.4, 7.2), Vector3.new(0, 0, 0))
previewCam.Parent = viewport
viewport.CurrentCamera = previewCam

local previewNameLbl = Instance.new("TextLabel")
previewNameLbl.BackgroundTransparency = 1
previewNameLbl.AnchorPoint = Vector2.new(0, 1)
previewNameLbl.Position = UDim2.new(0, 14, 1, -124)
previewNameLbl.Size = UDim2.new(1, -28, 0, 30)
previewNameLbl.Font = Enum.Font.FredokaOne
previewNameLbl.Text = "Wood Shovel"
previewNameLbl.TextScaled = true
previewNameLbl.TextColor3 = COLOR_TEXT
previewNameLbl.ZIndex = 13
previewNameLbl.Parent = previewPanel

local previewStatsLbl = Instance.new("TextLabel")
previewStatsLbl.BackgroundTransparency = 1
previewStatsLbl.AnchorPoint = Vector2.new(0, 1)
previewStatsLbl.Position = UDim2.new(0, 14, 1, -80)
previewStatsLbl.Size = UDim2.new(1, -28, 0, 42)
previewStatsLbl.Font = Enum.Font.GothamBold
previewStatsLbl.Text = "DMG: 1 • Unlocks: Soil"
previewStatsLbl.TextWrapped = true
previewStatsLbl.TextSize = 13
previewStatsLbl.TextColor3 = COLOR_CYAN
previewStatsLbl.ZIndex = 13
previewStatsLbl.Parent = previewPanel

local previewActionBtn = Instance.new("TextButton")
previewActionBtn.AnchorPoint = Vector2.new(0.5, 1)
previewActionBtn.Position = UDim2.new(0.5, 0, 1, -46)
previewActionBtn.Size = UDim2.new(1, -28, 0, 38)
previewActionBtn.BackgroundColor3 = COLOR_GREEN
previewActionBtn.BorderSizePixel = 0
previewActionBtn.Font = Enum.Font.FredokaOne
previewActionBtn.Text = "EQUIPPED"
previewActionBtn.TextSize = 17
previewActionBtn.TextColor3 = Color3.new(1, 1, 1)
previewActionBtn.ZIndex = 14
previewActionBtn.Parent = previewPanel
addCorner(previewActionBtn, 10)

local previewNavRow = Instance.new("Frame")
previewNavRow.AnchorPoint = Vector2.new(0.5, 1)
previewNavRow.Position = UDim2.new(0.5, 0, 1, -10)
previewNavRow.Size = UDim2.new(1, -28, 0, 30)
previewNavRow.BackgroundTransparency = 1
previewNavRow.ZIndex = 13
previewNavRow.Parent = previewPanel

local prevItemBtn = Instance.new("TextButton")
prevItemBtn.Size = UDim2.new(0.48, 0, 1, 0)
prevItemBtn.BackgroundColor3 = Color3.fromRGB(40, 48, 68)
prevItemBtn.BorderSizePixel = 0
prevItemBtn.Font = Enum.Font.FredokaOne
prevItemBtn.Text = "◀  PREV"
prevItemBtn.TextSize = 14
prevItemBtn.TextColor3 = COLOR_TEXT
prevItemBtn.ZIndex = 14
prevItemBtn.Parent = previewNavRow
addCorner(prevItemBtn, 8)

local nextItemBtn = Instance.new("TextButton")
nextItemBtn.AnchorPoint = Vector2.new(1, 0)
nextItemBtn.Position = UDim2.fromScale(1, 0)
nextItemBtn.Size = UDim2.new(0.48, 0, 1, 0)
nextItemBtn.BackgroundColor3 = Color3.fromRGB(40, 48, 68)
nextItemBtn.BorderSizePixel = 0
nextItemBtn.Font = Enum.Font.FredokaOne
nextItemBtn.Text = "NEXT  ▶"
nextItemBtn.TextSize = 14
nextItemBtn.TextColor3 = COLOR_TEXT
nextItemBtn.ZIndex = 14
nextItemBtn.Parent = previewNavRow
addCorner(nextItemBtn, 8)

-- Purchase Celebration Overlay ("★ UNLOCKED! ★")
local unlockPopup = Instance.new("Frame")
unlockPopup.AnchorPoint = Vector2.new(0.5, 0.5)
unlockPopup.Position = UDim2.fromScale(0.5, 0.32)
unlockPopup.Size = UDim2.fromOffset(340, 84)
unlockPopup.BackgroundColor3 = BG_DARK
unlockPopup.BackgroundTransparency = 0.04
unlockPopup.BorderSizePixel = 0
unlockPopup.Visible = false
unlockPopup.ZIndex = 50
unlockPopup.Parent = hudGui
addCorner(unlockPopup, 16)
addStroke(unlockPopup, COLOR_GOLD, 3, 0)

local unlockScale = Instance.new("UIScale")
unlockScale.Parent = unlockPopup

local unlockTitleLbl = Instance.new("TextLabel")
unlockTitleLbl.BackgroundTransparency = 1
unlockTitleLbl.Position = UDim2.fromOffset(12, 8)
unlockTitleLbl.Size = UDim2.new(1, -24, 0, 30)
unlockTitleLbl.Font = Enum.Font.FredokaOne
unlockTitleLbl.Text = "★ UNLOCKED! ★"
unlockTitleLbl.TextSize = 24
unlockTitleLbl.TextColor3 = COLOR_GOLD
unlockTitleLbl.ZIndex = 51
unlockTitleLbl.Parent = unlockPopup

local unlockSubLbl = Instance.new("TextLabel")
unlockSubLbl.BackgroundTransparency = 1
unlockSubLbl.Position = UDim2.fromOffset(12, 42)
unlockSubLbl.Size = UDim2.new(1, -24, 0, 30)
unlockSubLbl.Font = Enum.Font.GothamBold
unlockSubLbl.Text = ""
unlockSubLbl.TextSize = 15
unlockSubLbl.TextColor3 = COLOR_TEXT
unlockSubLbl.ZIndex = 51
unlockSubLbl.Parent = unlockPopup

local unlockToken = 0
local function showUnlockCelebration(msg: string)
	unlockToken += 1
	local tok = unlockToken
	unlockSubLbl.Text = msg
	unlockPopup.Visible = true
	unlockScale.Scale = 0.55
	TweenService:Create(unlockScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(2.2, function()
		if unlockToken == tok then
			local out = TweenService:Create(unlockScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 })
			out:Play()
			out.Completed:Connect(function()
				if unlockToken == tok then
					unlockPopup.Visible = false
				end
			end)
		end
	end)
end

-- Live 3D Model Builder for ViewportFrame
local previewModel: Model? = nil
local previewAngle = 0
local previewBrowseIndex = 1

local function clearPreviewModel()
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end
end

local function makePrevPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildShovelPreview(level: number, bladeColor: Color3, accentColor: Color3, mat: Enum.Material, neon: boolean)
	clearPreviewModel()
	local m = Instance.new("Model")
	local center = makePrevPart(m, Vector3.new(0.28, 3.6, 0.28), CFrame.new(0, 0, 0), Color3.fromRGB(95, 68, 44), Enum.Material.Wood, nil)
	makePrevPart(m, Vector3.new(0.36, 1.1, 0.36), CFrame.new(0, -1.0, 0), Color3.fromRGB(36, 40, 52), Enum.Material.Fabric, nil)
	-- D-Handle Grip at bottom
	makePrevPart(m, Vector3.new(0.16, 0.55, 0.16), CFrame.new(-0.28, -1.95, 0) * CFrame.Angles(0, 0, math.rad(-18)), Color3.fromRGB(95, 68, 44), Enum.Material.Wood, nil)
	makePrevPart(m, Vector3.new(0.16, 0.55, 0.16), CFrame.new(0.28, -1.95, 0) * CFrame.Angles(0, 0, math.rad(18)), Color3.fromRGB(95, 68, 44), Enum.Material.Wood, nil)
	makePrevPart(m, Vector3.new(0.78, 0.2, 0.2), CFrame.new(0, -2.2, 0), accentColor, neon and Enum.Material.Neon or Enum.Material.Metal, nil)
	-- Ferrule & Shoulder Guard
	makePrevPart(m, Vector3.new(1.25, 0.32, 0.38), CFrame.new(0, 1.15, 0), accentColor, neon and Enum.Material.Neon or Enum.Material.Metal, nil)
	if level >= 5 then
		-- Turbo Plasma / Laser Drill head
		makePrevPart(m, Vector3.new(1.15, 1.25, 1.15), CFrame.new(0, 1.75, 0), Color3.fromRGB(26, 30, 44), Enum.Material.Metal, nil)
		makePrevPart(m, Vector3.new(1.32, 0.28, 1.32), CFrame.new(0, 2.32, 0) * CFrame.Angles(0, math.rad(45), 0), bladeColor, Enum.Material.Neon, nil)
		makePrevPart(m, Vector3.new(0.92, 0.28, 0.92), CFrame.new(0, 2.68, 0), accentColor, Enum.Material.Neon, nil)
		makePrevPart(m, Vector3.new(0.42, 0.9, 0.42), CFrame.new(0, 3.18, 0), accentColor, Enum.Material.Neon, nil)
	else
		-- Sculpted multi-part shovel blade with angled flanges & spine
		makePrevPart(m, Vector3.new(1.55, 1.65, 0.22), CFrame.new(0, 2.05, 0), bladeColor, mat, nil)
		makePrevPart(m, Vector3.new(0.26, 1.4, 0.28), CFrame.new(-0.78, 1.98, 0.06) * CFrame.Angles(0, math.rad(16), 0), bladeColor:Lerp(Color3.new(0, 0, 0), 0.12), mat, nil)
		makePrevPart(m, Vector3.new(0.26, 1.4, 0.28), CFrame.new(0.78, 1.98, 0.06) * CFrame.Angles(0, math.rad(-16), 0), bladeColor:Lerp(Color3.new(0, 0, 0), 0.12), mat, nil)
		makePrevPart(m, Vector3.new(0.32, 1.35, 0.32), CFrame.new(0, 1.92, -0.05), accentColor, neon and Enum.Material.Neon or Enum.Material.Metal, nil)
		makePrevPart(m, Vector3.new(1.08, 0.58, 0.2), CFrame.new(0, 3.02, 0), accentColor, neon and Enum.Material.Neon or mat, nil)
	end
	m.PrimaryPart = center
	m.Parent = previewWorld
	previewModel = m
	previewCam.CFrame = CFrame.lookAt(Vector3.new(0, 0.9, 8.2), Vector3.new(0, 0.5, 0))
end

local function buildJetpackPreview(frameColor: Color3, flameColor: Color3, coreColor: Color3)
	clearPreviewModel()
	local m = Instance.new("Model")
	local frame = makePrevPart(m, Vector3.new(1.8, 1.9, 0.65), CFrame.new(0, 0.2, 0), frameColor, Enum.Material.Metal, nil)
	makePrevPart(m, Vector3.new(0.75, 2.3, 0.75), CFrame.new(-0.82, 0.25, 0), frameColor:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Metal, Enum.PartType.Cylinder)
	makePrevPart(m, Vector3.new(0.75, 2.3, 0.75), CFrame.new(0.82, 0.25, 0), frameColor:Lerp(Color3.new(1, 1, 1), 0.15), Enum.Material.Metal, Enum.PartType.Cylinder)
	makePrevPart(m, Vector3.new(0.32, 1.2, 0.78), CFrame.new(0, 0.35, 0), flameColor, Enum.Material.Neon, nil)
	makePrevPart(m, Vector3.new(0.55, 0.9, 0.55), CFrame.new(-0.82, -1.15, 0), flameColor, Enum.Material.Neon, nil)
	makePrevPart(m, Vector3.new(0.55, 0.9, 0.55), CFrame.new(0.82, -1.15, 0), flameColor, Enum.Material.Neon, nil)
	makePrevPart(m, Vector3.new(0.3, 0.55, 0.3), CFrame.new(-0.82, -1.55, 0), coreColor, Enum.Material.Neon, nil)
	makePrevPart(m, Vector3.new(0.3, 0.55, 0.3), CFrame.new(0.82, -1.55, 0), coreColor, Enum.Material.Neon, nil)
	m.PrimaryPart = frame
	m.Parent = previewWorld
	previewModel = m
	previewCam.CFrame = CFrame.lookAt(Vector3.new(0, 0.3, 6.2), Vector3.new(0, 0, 0))
end

local function buildBackpackPreview(packColor: Color3, level: number)
	clearPreviewModel()
	local m = Instance.new("Model")
	local body = makePrevPart(m, Vector3.new(2.2, 2.5, 1.3), CFrame.new(0, 0, 0), packColor, level >= 5 and Enum.Material.Neon or Enum.Material.SmoothPlastic, nil)
	makePrevPart(m, Vector3.new(2.35, 0.55, 1.45), CFrame.new(0, 1.05, 0), packColor:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Metal, nil)
	makePrevPart(m, Vector3.new(1.5, 1.1, 0.35), CFrame.new(0, -0.35, 0.72), Color3.fromRGB(36, 42, 58), Enum.Material.Metal, nil)
	makePrevPart(m, Vector3.new(0.45, 0.45, 0.42), CFrame.new(0, 0.25, 0.75), Color3.fromRGB(255, 220, 65), Enum.Material.Neon, nil)
	m.PrimaryPart = body
	m.Parent = previewWorld
	previewModel = m
	previewCam.CFrame = CFrame.lookAt(Vector3.new(0, 0.3, 6.2), Vector3.new(0, 0, 0))
end

local previewActionCallback: (() -> ())? = nil
previewActionBtn.MouseButton1Click:Connect(function()
	if previewActionCallback then
		previewActionCallback()
	end
end)

local currentCash = 0

local function getAttrLevel(attr: string, maxVal: number, minVal: number?): number
	local lo = minVal or 1
	local lvl = player:GetAttribute(attr)
	if typeof(lvl) ~= "number" then
		return lo
	end
	return math.clamp(math.floor(lvl), lo, maxVal)
end

local function hasWorldUnlockedClient(worldId: number): boolean
	if worldId <= 1 then
		return true
	end
	local raw = player:GetAttribute("UnlockedWorlds")
	if typeof(raw) ~= "string" then
		return false
	end
	for token in string.gmatch(raw, "[^,]+") do
		if tonumber(token) == worldId then
			return true
		end
	end
	return false
end

local function getClientIslandBal(worldId: number): number
	local attr = Config.GetCurrencyAttr(worldId)
	local v = player:GetAttribute(attr)
	if typeof(v) == "number" then
		return math.max(0, math.floor(v))
	end
	return worldId == 1 and currentCash or 0
end

local function getClientDiscountedPrice(basePrice: number): number
	if basePrice <= 0 then
		return 0
	end
	local dAttr = player:GetAttribute("Perk_UpgradeDiscount")
	local dLvl = typeof(dAttr) == "number" and math.clamp(math.floor(dAttr), 0, 5) or 0
	return math.max(1, math.round(basePrice * (1 - dLvl * 0.08)))
end

local function showPreviewForTab(tabName: string, index: number)
	if tabName == "Shovels" and typeof(Config.Shovels) == "table" and #Config.Shovels > 0 then
		local idx = math.clamp(index, 1, #Config.Shovels)
		previewBrowseIndex = idx
		local s = Config.Shovels[idx]
		local eq = getAttrLevel("EquippedShovelLevel", #Config.Shovels, 1)
		local eqShovel = Config.GetShovel(eq)
		local dmgDelta = s.Damage - eqShovel.Damage
		local deltaTag = if dmgDelta > 0 then string.format(" (+%d ▲)", dmgDelta) elseif dmgDelta < 0 then string.format(" (%d ▼)", dmgDelta) else ""
		local curSpd = eqShovel.SpeedMult or 1.0
		local nextSpd = s.SpeedMult or 1.0
		local layer = Config.Layers[s.UnlocksLayer]
		local unlocks = s.UnlocksLayer >= #Config.Layers and "All 10 Layers" or (layer and layer.Name or "All")
		local wDef = Config.GetWorld(s.WorldId)
		local finalPrice = getClientDiscountedPrice(s.Price)
		local priceStr = s.Price == 0 and "FREE" or (formatCash(finalPrice):gsub("^%$", "") .. " " .. wDef.CurrencyIcon)
		previewNameLbl.Text = string.format("[W%d T%d] %s", s.WorldId, s.SubTier, s.Name)
		previewStatsLbl.Text = string.format(
			"DMG: %d → %d%s  •  Speed: %.2fx → %.2fx\nUnlocks: %s  •  Cost: %s",
			eqShovel.Damage,
			s.Damage,
			deltaTag,
			curSpd,
			nextSpd,
			unlocks,
			priceStr
		)
		previewStroke.Color = s.Color
		buildShovelPreview(s.SubTier, s.Color, s.Color:Lerp(Color3.new(1, 1, 1), 0.35), s.SubTier >= 4 and Enum.Material.Neon or Enum.Material.Metal, s.SubTier >= 4)

		local owned = getAttrLevel("OwnedShovelLevel", #Config.Shovels, 1)
		local canBuyNext = (idx == owned + 1) or (s.SubTier == 1 and idx > owned and hasWorldUnlockedClient(s.WorldId))
		if idx == eq then
			previewActionBtn.Text = "EQUIPPED"
			previewActionBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
		elseif idx <= owned then
			previewActionBtn.Text = "EQUIP"
			previewActionBtn.BackgroundColor3 = COLOR_CYAN
		elseif canBuyNext then
			local canAfford = hasWorldUnlockedClient(s.WorldId) and getClientIslandBal(s.WorldId) >= finalPrice
			previewActionBtn.Text = "BUY NEXT • " .. priceStr
			previewActionBtn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
		else
			previewActionBtn.Text = hasWorldUnlockedClient(s.WorldId) and "LOCKED (Buy Prev)" or ("UNLOCK W" .. tostring(s.WorldId))
			previewActionBtn.BackgroundColor3 = Color3.fromRGB(65, 70, 85)
		end
		previewActionCallback = function()
			if idx <= getAttrLevel("OwnedShovelLevel", #Config.Shovels, 1) then
				EquipTier:FireServer("Shovel", idx)
			else
				BuyItem:FireServer("Shovel", idx)
			end
		end
	elseif tabName == "Backpacks" and typeof(Config.Backpacks) == "table" and #Config.Backpacks > 0 then
		local idx = math.clamp(index, 1, #Config.Backpacks)
		previewBrowseIndex = idx
		local bp = Config.Backpacks[idx]
		local eq = getAttrLevel("EquippedBackpackLevel", #Config.Backpacks, 0)
		local eqPack = Config.GetBackpack(eq)
		local capDelta = bp.Capacity - eqPack.Capacity
		local capTag = if capDelta > 0 then string.format(" (+%d ▲)", capDelta) elseif capDelta < 0 then string.format(" (%d ▼)", capDelta) else ""
		local wDef = Config.GetWorld(bp.WorldId)
		local finalPrice = getClientDiscountedPrice(bp.Price)
		local priceStr = formatCash(finalPrice):gsub("^%$", "") .. " " .. wDef.CurrencyIcon
		previewNameLbl.Text = string.format("[W%d T%d] %s", bp.WorldId, bp.SubTier, bp.Name)
		previewStatsLbl.Text = string.format("Capacity: %d → %d%s\nCost: %s (%s)", eqPack.Capacity, bp.Capacity, capTag, priceStr, wDef.CurrencyName)
		previewStroke.Color = bp.Color
		buildBackpackPreview(bp.Color, bp.Level)

		local owned = getAttrLevel("OwnedBackpackLevel", #Config.Backpacks, 0)
		local canBuyNext = (idx == owned + 1) or (bp.SubTier == 1 and idx > owned and hasWorldUnlockedClient(bp.WorldId))
		if idx == eq then
			previewActionBtn.Text = "EQUIPPED"
			previewActionBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
		elseif idx <= owned then
			previewActionBtn.Text = "EQUIP"
			previewActionBtn.BackgroundColor3 = COLOR_CYAN
		elseif canBuyNext then
			local canAfford = hasWorldUnlockedClient(bp.WorldId) and getClientIslandBal(bp.WorldId) >= finalPrice
			previewActionBtn.Text = "BUY NEXT • " .. priceStr
			previewActionBtn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
		else
			previewActionBtn.Text = hasWorldUnlockedClient(bp.WorldId) and "LOCKED (Buy Prev)" or ("UNLOCK W" .. tostring(bp.WorldId))
			previewActionBtn.BackgroundColor3 = Color3.fromRGB(65, 70, 85)
		end
		previewActionCallback = function()
			if idx <= getAttrLevel("OwnedBackpackLevel", #Config.Backpacks, 0) then
				EquipTier:FireServer("Backpack", idx)
			else
				BuyItem:FireServer("Backpack", idx)
			end
		end
	elseif tabName == "Jetpacks" and typeof(Config.Jetpacks) == "table" and #Config.Jetpacks > 0 then
		local idx = math.clamp(index, 1, #Config.Jetpacks)
		previewBrowseIndex = idx
		local jp = Config.Jetpacks[idx]
		local owned = getAttrLevel("JetpackLevel", #Config.Jetpacks)
		local curJP = Config.GetJetpack(owned)
		local fuelDelta = math.round((jp.MaxFuel - curJP.MaxFuel) * 10) / 10
		local fuelTag = if fuelDelta > 0 then string.format(" (+%.1fs ▲)", fuelDelta) else ""
		previewNameLbl.Text = jp.Name
		previewStatsLbl.Text = string.format("%s%s\nPrice: %s", jp.Description, fuelTag, jp.Price == 0 and "FREE" or formatCash(jp.Price))
		previewStroke.Color = jp.FlameColor
		buildJetpackPreview(jp.FrameColor, jp.FlameColor, jp.CoreColor)
		if idx <= owned then
			previewActionBtn.Text = idx == owned and "EQUIPPED" or "OWNED"
			previewActionBtn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
		elseif idx == owned + 1 then
			previewActionBtn.Text = "BUY " .. formatCash(jp.Price)
			previewActionBtn.BackgroundColor3 = currentCash >= jp.Price and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
		else
			previewActionBtn.Text = "LOCKED (Buy Prev)"
			previewActionBtn.BackgroundColor3 = Color3.fromRGB(65, 70, 85)
		end
		previewActionCallback = function()
			BuyItem:FireServer("Jetpack", idx)
		end
	elseif tabName == "Skins" then
		local total = #Config.ShovelSkins + #Config.JetpackSkins
		local idx = math.clamp(index, 1, total)
		previewBrowseIndex = idx
		if idx <= #Config.ShovelSkins then
			local sk = Config.ShovelSkins[idx]
			previewNameLbl.Text = sk.Name .. " (Shovel)"
			previewStatsLbl.Text = sk.Price == 0 and "Default Shovel Skin" or ("Cost: " .. formatCash(sk.Price))
			previewStroke.Color = sk.PrimaryColor
			buildShovelPreview(5, sk.PrimaryColor, sk.AccentColor, sk.Material, sk.NeonAccent)
			previewActionBtn.Text = "BUY / EQUIP SKIN"
			previewActionBtn.BackgroundColor3 = COLOR_PINK
			previewActionCallback = function()
				SkinAction:FireServer("ShovelSkin", sk.Id)
			end
		else
			local sk = Config.JetpackSkins[idx - #Config.ShovelSkins]
			previewNameLbl.Text = sk.Name .. " (Jetpack)"
			previewStatsLbl.Text = sk.Price == 0 and "Default Jetpack Flames" or ("Cost: " .. formatCash(sk.Price))
			previewStroke.Color = sk.FlameColor
			buildJetpackPreview(Color3.fromRGB(45, 52, 72), sk.FlameColor, sk.CoreColor)
			previewActionBtn.Text = "BUY / EQUIP SKIN"
			previewActionBtn.BackgroundColor3 = COLOR_ORANGE
			previewActionCallback = function()
				SkinAction:FireServer("JetpackSkin", sk.Id)
			end
		end
	end
end

local function stepPreview(delta: number)
	local maxN = if activeTab == "Shovels"
		then #Config.Shovels
		elseif activeTab == "Backpacks" then #Config.Backpacks
		elseif activeTab == "Jetpacks" then #Config.Jetpacks
		elseif activeTab == "Skins" then (#Config.ShovelSkins + #Config.JetpackSkins)
		else 1
	local nextIdx = previewBrowseIndex + delta
	if nextIdx < 1 then
		nextIdx = maxN
	elseif nextIdx > maxN then
		nextIdx = 1
	end
	showPreviewForTab(activeTab, nextIdx)
	-- Smooth carousel pop animation when stepping Next/Prev!
	local sc = viewport:FindFirstChildOfClass("UIScale")
	if not sc then
		sc = Instance.new("UIScale")
		sc.Parent = viewport
	end
	if sc then
		sc.Scale = 0.86
		TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	end
	play2D(Config.Sounds.ShopBuy, 0.35, delta > 0 and 1.35 or 1.05)
end

prevItemBtn.MouseButton1Click:Connect(function()
	stepPreview(-1)
end)

nextItemBtn.MouseButton1Click:Connect(function()
	stepPreview(1)
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or not shopBackdrop.Visible or not previewPanel.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.Left then
		stepPreview(-1)
	elseif input.KeyCode == Enum.KeyCode.Right then
		stepPreview(1)
	end
end)

-- Sleek Dig Combo Meter Bar (bottom-center, right above Jetpack Fuel)
local comboMeterFrame = Instance.new("Frame")
comboMeterFrame.Name = "DigComboMeter"
comboMeterFrame.AnchorPoint = Vector2.new(0.5, 1)
comboMeterFrame.Position = UDim2.new(0.5, 0, 1, -72)
comboMeterFrame.Size = UDim2.fromOffset(240, 30)
comboMeterFrame.BackgroundColor3 = BG_DARK
comboMeterFrame.BackgroundTransparency = 0.08
comboMeterFrame.BorderSizePixel = 0
comboMeterFrame.Visible = false
comboMeterFrame.Parent = hudGui
addCorner(comboMeterFrame, 12)
local comboMeterStroke = addStroke(comboMeterFrame, COLOR_CYAN, 1.8, 0.1)

local comboFillTrack = Instance.new("Frame")
comboFillTrack.Position = UDim2.fromOffset(8, 20)
comboFillTrack.Size = UDim2.new(1, -16, 0, 5)
comboFillTrack.BackgroundColor3 = Color3.fromRGB(35, 42, 60)
comboFillTrack.BorderSizePixel = 0
comboFillTrack.Parent = comboMeterFrame
addCorner(comboFillTrack, 3)

local comboFillBar = Instance.new("Frame")
comboFillBar.Size = UDim2.fromScale(1, 1)
comboFillBar.BackgroundColor3 = COLOR_CYAN
comboFillBar.BorderSizePixel = 0
comboFillBar.Parent = comboFillTrack
addCorner(comboFillBar, 3)

local comboMeterLbl = Instance.new("TextLabel")
comboMeterLbl.BackgroundTransparency = 1
comboMeterLbl.Position = UDim2.fromOffset(8, 2)
comboMeterLbl.Size = UDim2.new(1, -16, 0, 16)
comboMeterLbl.Font = Enum.Font.FredokaOne
comboMeterLbl.Text = "🔥 x2 DIG COMBO!"
comboMeterLbl.TextSize = 13
comboMeterLbl.TextColor3 = COLOR_CYAN
comboMeterLbl.Parent = comboMeterFrame

type ShopRowUI = {
	Category: string,
	OwnedAttr: string,
	EquipAttr: string?,
	Switchable: boolean,
	Level: number,
	WorldId: number?,
	SubTier: number?,
	MinVal: number?,
	Price: number,
	MaxLevel: number,
	Capacity: number?,
	RowFrame: Frame,
	Stroke: UIStroke,
	Button: TextButton,
}

type DiamondRowUI = {
	Def: Config.DiamondItemDef,
	Stroke: UIStroke,
	Button: TextButton,
}

type SkinRowUI = {
	Kind: string,
	OwnedAttr: string,
	EquippedAttr: string,
	SkinId: string,
	Price: number,
	RebirthReq: number,
	Stroke: UIStroke,
	Button: TextButton,
}

type BoostRowUI = {
	Def: Config.BoostItemDef,
	Stroke: UIStroke,
	Button: TextButton,
}

local allShopRows: { ShopRowUI } = {}
local allSkinRows: { SkinRowUI } = {}
local allBoostRows: { BoostRowUI } = {}

local function addTierRow(
	parent: Instance,
	order: number,
	category: string,
	ownedAttr: string,
	equipAttr: string?,
	switchable: boolean,
	level: number,
	maxLevel: number,
	name: string,
	subtitle: string,
	price: number,
	color: Color3,
	highlight: boolean,
	capacity: number?,
	worldId: number?,
	subTier: number?,
	minVal: number?
)
	local badgeTxt = subTier and ("T" .. tostring(subTier)) or ("T" .. tostring(level))
	local stroke, btn, rowFrame = makeItemRowFrame(parent, order, badgeTxt, name, subtitle, color, highlight)
	btn.MouseEnter:Connect(function()
		if category == "Shovel" then
			showPreviewForTab("Shovels", level)
		elseif category == "Backpack" then
			showPreviewForTab("Backpacks", level)
		elseif category == "Jetpack" then
			showPreviewForTab("Jetpacks", level)
		end
	end)
	btn.MouseButton1Click:Connect(function()
		local owned = getAttrLevel(ownedAttr, maxLevel, minVal)
		if switchable and level <= owned then
			-- Client-side Backpack Downgrade Guard
			if category == "Backpack" and capacity then
				local heldAttr = player:GetAttribute("BackpackItems")
				local held = typeof(heldAttr) == "number" and math.floor(heldAttr) or 0
				if held > capacity then
					shopStatusLabel.Text = "Sell or empty your backpack first!"
					shopStatusLabel.TextColor3 = COLOR_RED
					play2D(Config.Sounds.Hit, 0.45, 0.6)
					return
				end
			end
			EquipTier:FireServer(category, level)
		else
			BuyItem:FireServer(category, level)
		end
	end)
	table.insert(allShopRows, {
		Category = category,
		OwnedAttr = ownedAttr,
		EquipAttr = equipAttr,
		Switchable = switchable,
		Level = level,
		WorldId = worldId,
		SubTier = subTier,
		MinVal = minVal,
		Price = price,
		MaxLevel = maxLevel,
		Capacity = capacity,
		RowFrame = rowFrame,
		Stroke = stroke,
		Button = btn,
	})
end

-- Island Filter Toggle Banners at top of Shovels & Backpacks pages
do
	local function makeIslandFilterBar(parent: Instance): TextButton
		local bar = Instance.new("TextButton")
		bar.LayoutOrder = -10
		bar.Size = UDim2.new(1, -4, 0, 28)
		bar.BackgroundColor3 = Color3.fromRGB(32, 42, 62)
		bar.BorderSizePixel = 0
		bar.Font = Enum.Font.FredokaOne
		bar.Text = "Showing Island 1 Gear  •  Click to Show All Unlocked"
		bar.TextSize = 13
		bar.TextColor3 = COLOR_CYAN
		bar.ZIndex = 13
		bar.Parent = parent
		addCorner(bar, 8)
		addStroke(bar, COLOR_CYAN, 1.2, 0.4)
		return bar
	end
	ShopState.ShovelFilterBtn = makeIslandFilterBar(tabPages.Shovels)
	ShopState.BackpackFilterBtn = makeIslandFilterBar(tabPages.Backpacks)
end

-- Populate 50 Shovels (5 per Island x 10 Islands, Switchable)
for _, s in Config.Shovels do
	local layer = Config.Layers[s.UnlocksLayer]
	local unlocks = s.UnlocksLayer >= #Config.Layers and "All 10 Layers" or (layer and layer.Name or "All")
	addTierRow(
		tabPages.Shovels,
		s.Level,
		"Shovel",
		"OwnedShovelLevel",
		"EquippedShovelLevel",
		true,
		s.Level,
		#Config.Shovels,
		string.format("[W%d] %s", s.WorldId, s.Name),
		string.format("DMG: %d  •  Speed: %.2fx  •  Unlocks: %s", s.Damage, s.SpeedMult or 1.0, unlocks),
		s.Price,
		s.Color,
		s.SubTier >= 4,
		nil,
		s.WorldId,
		s.SubTier,
		1
	)
end

-- Populate 30 Backpacks (3 per Island x 10 Islands, Switchable with Downgrade Guard; Starter = 100 Cap)
for _, bp in Config.Backpacks do
	local prevCap = if bp.Level == 1 then Config.StarterBackpack.Capacity else Config.Backpacks[bp.Level - 1].Capacity
	addTierRow(
		tabPages.Backpacks,
		bp.Level,
		"Backpack",
		"OwnedBackpackLevel",
		"EquippedBackpackLevel",
		true,
		bp.Level,
		#Config.Backpacks,
		string.format("[W%d] %s", bp.WorldId, bp.Name),
		string.format("Capacity: %d → %d Space (+%d)", prevCap, bp.Capacity, bp.Capacity - prevCap),
		bp.Price,
		bp.Color,
		bp.SubTier >= 3,
		bp.Capacity,
		bp.WorldId,
		bp.SubTier,
		0
	)
end

-- Populate 8 Jetpacks
for _, jp in Config.Jetpacks do
	addTierRow(tabPages.Jetpacks, jp.Level, "Jetpack", "JetpackLevel", nil, false, jp.Level, #Config.Jetpacks, jp.Name, jp.Description, jp.Price, jp.FlameColor, jp.Level >= 4, nil)
end

-- Populate Upgrades (Cash Mult x10, Speed Boots x8, Dig Gloves x8, Lucky Luck x6)
addSectionHeader(tabPages.Upgrades, 1, "CASH MULTIPLIER (APPLIED ON SELL)", COLOR_GOLD)
for _, m in Config.Multipliers do
	addTierRow(tabPages.Upgrades, 10 + m.Level, "Multiplier", "MultiplierLevel", nil, false, m.Level, #Config.Multipliers, m.Name, string.format("Sell Value: %.2gx", m.Multiplier), m.Price, m.Color, m.Level >= 5, nil)
end
addSectionHeader(tabPages.Upgrades, 30, "SPEED BOOTS (MOVEMENT SPEED)", COLOR_CYAN)
for _, b in Config.SpeedBoots do
	addTierRow(tabPages.Upgrades, 40 + b.Level, "Speed", "SpeedLevel", nil, false, b.Level, #Config.SpeedBoots, b.Name, string.format("WalkSpeed: %d", b.WalkSpeed), b.Price, b.Color, b.Level >= 4, nil)
end
addSectionHeader(tabPages.Upgrades, 60, "DIG SPEED GLOVES (FASTER SWING)", COLOR_ORANGE)
for _, g in Config.DigGloves do
	addTierRow(tabPages.Upgrades, 70 + g.Level, "DigGloves", "DigGlovesLevel", nil, false, g.Level, #Config.DigGloves, g.Name, string.format("Dig Speed: %.2gx", g.SpeedMult), g.Price, g.Color, g.Level >= 4, nil)
end
addSectionHeader(tabPages.Upgrades, 90, "LUCKY BLOCK LUCK (BIGGER REWARDS)", COLOR_GREEN)
for _, lk in Config.LuckyUpgrades do
	addTierRow(tabPages.Upgrades, 100 + lk.Level, "Lucky", "LuckyLevel", nil, false, lk.Level, #Config.LuckyUpgrades, lk.Name, string.format("Lucky Bonus: %.2gx", lk.BonusMult), lk.Price, lk.Color, lk.Level >= 3, nil)
end

-- Populate 10 Shovel Skins + 10 Jetpack Skins
addSectionHeader(tabPages.Skins, 1, "SHOVEL SKINS (10 COSMETIC SKINS)", COLOR_CYAN)
for i, skin in Config.ShovelSkins do
	local reqStr = skin.RebirthReq > 0 and string.format("%s or %d Rebirth(s)", formatCash(skin.Price), skin.RebirthReq)
		or (skin.Price == 0 and "Default Skin" or formatCash(skin.Price))
	local stroke, btn = makeItemRowFrame(tabPages.Skins, 10 + i, "S" .. tostring(i), skin.Name, reqStr, skin.PrimaryColor, skin.NeonAccent)
	local previewIdx = i
	btn.MouseEnter:Connect(function()
		showPreviewForTab("Skins", previewIdx)
	end)
	btn.MouseButton1Click:Connect(function()
		SkinAction:FireServer("ShovelSkin", skin.Id)
	end)
	table.insert(allSkinRows, { Kind = "ShovelSkin", OwnedAttr = "OwnedShovelSkins", EquippedAttr = "EquippedShovelSkin", SkinId = skin.Id, Price = skin.Price, RebirthReq = skin.RebirthReq, Stroke = stroke, Button = btn })
end

addSectionHeader(tabPages.Skins, 30, "JETPACK SKINS (10 COSMETIC FLAMES)", COLOR_ORANGE)
for i, skin in Config.JetpackSkins do
	local reqStr = skin.RebirthReq > 0 and string.format("%s or %d Rebirth(s)", formatCash(skin.Price), skin.RebirthReq)
		or (skin.Price == 0 and "Default Flames" or formatCash(skin.Price))
	local stroke, btn = makeItemRowFrame(tabPages.Skins, 40 + i, "J" .. tostring(i), skin.Name, reqStr, skin.FlameColor, i >= 3)
	local previewIdx = #Config.ShovelSkins + i
	btn.MouseEnter:Connect(function()
		showPreviewForTab("Skins", previewIdx)
	end)
	btn.MouseButton1Click:Connect(function()
		SkinAction:FireServer("JetpackSkin", skin.Id)
	end)
	table.insert(allSkinRows, { Kind = "JetpackSkin", OwnedAttr = "OwnedJetpackSkins", EquippedAttr = "EquippedJetpackSkin", SkinId = skin.Id, Price = skin.Price, RebirthReq = skin.RebirthReq, Stroke = stroke, Button = btn })
end

-- Populate Boosts Tab
addSectionHeader(tabPages.Boosts, 1, "TEMPORARY BUFFS & FLOOD PROTECTION", COLOR_GOLD)
for i, b in Config.BoostItems do
	local stroke, btn = makeItemRowFrame(tabPages.Boosts, 10 + i, "⚡", b.Name, b.Description, b.Color, true)
	btn.MouseButton1Click:Connect(function()
		BuyBoost:FireServer(b.Id)
	end)
	table.insert(allBoostRows, { Def = b, Stroke = stroke, Button = btn })
end

-- Populate Dedicated Diamonds Utility Shop Tab
do
	local diamondInfoCard = Instance.new("Frame")
	diamondInfoCard.LayoutOrder = 1
	diamondInfoCard.Size = UDim2.new(1, -4, 0, 62)
	diamondInfoCard.BackgroundColor3 = Color3.fromRGB(22, 34, 54)
	diamondInfoCard.BorderSizePixel = 0
	diamondInfoCard.ZIndex = 13
	diamondInfoCard.Parent = tabPages.Diamonds
	addCorner(diamondInfoCard, 12)
	addStroke(diamondInfoCard, Color3.fromRGB(95, 225, 255), 1.6, 0.25)

	local diamondInfoLbl = Instance.new("TextLabel")
	diamondInfoLbl.BackgroundTransparency = 1
	diamondInfoLbl.Position = UDim2.fromOffset(14, 6)
	diamondInfoLbl.Size = UDim2.new(1, -28, 1, -12)
	diamondInfoLbl.Font = Enum.Font.GothamBold
	diamondInfoLbl.Text = "💎 DIAMONDS SHOP  —  Earn Diamonds from Speed Races, Buried Treasure Chests, Quests & Daily Gifts!\nSpend Diamonds on 2x Boosts, 100% Flood Shields, +1 Pet Slots & Pet Trait Rerolls."
	diamondInfoLbl.TextWrapped = true
	diamondInfoLbl.TextSize = 12
	diamondInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
	diamondInfoLbl.TextColor3 = Color3.fromRGB(200, 240, 255)
	diamondInfoLbl.ZIndex = 14
	diamondInfoLbl.Parent = diamondInfoCard

	local activeTraitHeader = Instance.new("TextLabel")
	activeTraitHeader.LayoutOrder = 2
	activeTraitHeader.Size = UDim2.new(1, -4, 0, 22)
	activeTraitHeader.BackgroundTransparency = 1
	activeTraitHeader.Font = Enum.Font.GothamBold
	activeTraitHeader.Text = "Active Pet Trait: None (Roll one below!)"
	activeTraitHeader.TextSize = 12
	activeTraitHeader.TextXAlignment = Enum.TextXAlignment.Left
	activeTraitHeader.TextColor3 = COLOR_GOLD
	activeTraitHeader.ZIndex = 13
	activeTraitHeader.Parent = tabPages.Diamonds
	ShopState.ActiveTraitHeader = activeTraitHeader

	for i, dItem in Config.DiamondShop do
		local stroke, btn = makeItemRowFrame(tabPages.Diamonds, 10 + i, dItem.Icon, dItem.Name, dItem.Description, dItem.Color, true)
		local itemId = dItem.Id
		btn.MouseButton1Click:Connect(function()
			BuyDiamondItem:FireServer(itemId)
		end)
		table.insert(ShopState.AllDiamondRows, { Def = dItem, Stroke = stroke, Button = btn })
	end
end

----------------------------------------------------------------------
-- 4. 20-Island Cash-Only World Selector Modal
----------------------------------------------------------------------
local worldBackdrop, worldModal, worldModalScale, _, worldCloseBtn =
	makeModalShell("WorldsModal", "10 ISLANDS  (SEQUENTIAL UNLOCKS)", COLOR_CYAN, 580, 540)

local worldScroll = makeScrollPage(worldModal, "WorldList", 56, 36)
local worldStatusLbl = Instance.new("TextLabel")
worldStatusLbl.AnchorPoint = Vector2.new(0.5, 1)
worldStatusLbl.Position = UDim2.new(0.5, 0, 1, -10)
worldStatusLbl.Size = UDim2.new(1, -32, 0, 22)
worldStatusLbl.BackgroundTransparency = 1
worldStatusLbl.Font = Enum.Font.GothamBold
worldStatusLbl.Text = "Unlock any island with Cash — NO Rebirth required!"
worldStatusLbl.TextSize = 12
worldStatusLbl.TextColor3 = COLOR_MUTED
worldStatusLbl.ZIndex = 12
worldStatusLbl.Parent = worldModal

type WorldRowUI = { Def: Config.WorldDef, Stroke: UIStroke, Button: TextButton }
local worldRows: { WorldRowUI } = {}
local activeWorldGatePos: Vector3? = nil

for _, w in Config.Worlds do
	local sub = string.format("%s %s  •  %gx Value  •  Island Shops", w.CurrencyIcon, w.CurrencyName, w.ValueMult)
	local stroke, btn = makeItemRowFrame(worldScroll, w.Id, "W" .. tostring(w.Id), w.Name, sub, w.AccentColor, w.Id >= 5)
	local wid = w.Id
	btn.MouseButton1Click:Connect(function()
		WorldTravel:FireServer(wid)
	end)
	table.insert(worldRows, { Def = w, Stroke = stroke, Button = btn })
end

----------------------------------------------------------------------
-- 5. Rebirth, Gifts & Quests Modals
----------------------------------------------------------------------
local rebirthBackdrop, rebirthModal, rebirthModalScale, _, rebirthCloseBtn =
	makeModalShell("RebirthModal", "👑 REBIRTH & PERKS SHOP", COLOR_GOLD, 560, 540)
local activeRebirthPos: Vector3? = nil

local rebInfoLbl = Instance.new("TextLabel")
rebInfoLbl.BackgroundTransparency = 1
rebInfoLbl.Position = UDim2.fromOffset(20, 54)
rebInfoLbl.Size = UDim2.new(1, -40, 0, 108)
rebInfoLbl.Font = Enum.Font.GothamBold
rebInfoLbl.TextWrapped = true
rebInfoLbl.TextSize = 14
rebInfoLbl.TextYAlignment = Enum.TextYAlignment.Top
rebInfoLbl.TextColor3 = COLOR_TEXT
rebInfoLbl.ZIndex = 12
rebInfoLbl.Parent = rebirthModal

local rebActionBtn = Instance.new("TextButton")
rebActionBtn.AnchorPoint = Vector2.new(0.5, 0)
rebActionBtn.Position = UDim2.new(0.5, 0, 0, 166)
rebActionBtn.Size = UDim2.new(1, -40, 0, 42)
rebActionBtn.BackgroundColor3 = COLOR_GOLD
rebActionBtn.BorderSizePixel = 0
rebActionBtn.Font = Enum.Font.FredokaOne
rebActionBtn.Text = "REBIRTH NOW"
rebActionBtn.TextSize = 19
rebActionBtn.TextColor3 = Color3.fromRGB(25, 18, 5)
rebActionBtn.ZIndex = 12
rebActionBtn.Parent = rebirthModal
addCorner(rebActionBtn, 12)

local perksHeaderLbl = Instance.new("TextLabel")
perksHeaderLbl.BackgroundTransparency = 1
perksHeaderLbl.Position = UDim2.fromOffset(20, 218)
perksHeaderLbl.Size = UDim2.new(1, -40, 0, 22)
perksHeaderLbl.Font = Enum.Font.FredokaOne
perksHeaderLbl.Text = "REBIRTH PERKS SHOP  •  Tokens: 0"
perksHeaderLbl.TextSize = 16
perksHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
perksHeaderLbl.TextColor3 = COLOR_PURPLE
perksHeaderLbl.ZIndex = 12
perksHeaderLbl.Parent = rebirthModal

local perksScroll = makeScrollPage(rebirthModal, "RebirthPerksList", 244, 38)

type PerkRowUI = { Def: Config.RebirthPerkDef, Button: TextButton, Stroke: UIStroke }
local perkRows: { PerkRowUI } = {}
for i, perk in Config.RebirthPerks do
	local stroke, btn = makeItemRowFrame(perksScroll, i, "★", perk.Name, perk.Description, perk.Color, true)
	local pid = perk.Id
	btn.MouseButton1Click:Connect(function()
		BuyRebirthPerk:FireServer(pid)
	end)
	table.insert(perkRows, { Def = perk, Button = btn, Stroke = stroke })
end

local rebStatusLbl = Instance.new("TextLabel")
rebStatusLbl.AnchorPoint = Vector2.new(0.5, 1)
rebStatusLbl.Position = UDim2.new(0.5, 0, 1, -12)
rebStatusLbl.Size = UDim2.new(1, -32, 0, 22)
rebStatusLbl.BackgroundTransparency = 1
rebStatusLbl.Font = Enum.Font.GothamBold
rebStatusLbl.Text = ""
rebStatusLbl.TextSize = 13
rebStatusLbl.TextColor3 = COLOR_MUTED
rebStatusLbl.ZIndex = 12
rebStatusLbl.Parent = rebirthModal

rebActionBtn.MouseButton1Click:Connect(function()
	RebirthRequest:FireServer()
end)

local giftsBackdrop, giftsModal, giftsScale, _, giftsCloseBtn =
	makeModalShell("GiftsModal", "🎁 PLAYTIME REWARDS (8 MILESTONES)", COLOR_GOLD, 660, 460)

local giftsGridFrame = Instance.new("Frame")
giftsGridFrame.Position = UDim2.fromOffset(16, 56)
giftsGridFrame.Size = UDim2.new(1, -32, 1, -118)
giftsGridFrame.BackgroundTransparency = 1
giftsGridFrame.ZIndex = 12
giftsGridFrame.Parent = giftsModal

local giftsGridLayout = Instance.new("UIGridLayout")
giftsGridLayout.CellSize = UDim2.new(0.25, -8, 0.5, -8)
giftsGridLayout.CellPadding = UDim2.fromOffset(10, 10)
giftsGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
giftsGridLayout.Parent = giftsGridFrame

local claimAllGiftsBtn = Instance.new("TextButton")
claimAllGiftsBtn.AnchorPoint = Vector2.new(0.5, 1)
claimAllGiftsBtn.Position = UDim2.new(0.5, 0, 1, -14)
claimAllGiftsBtn.Size = UDim2.new(1, -32, 0, 40)
claimAllGiftsBtn.BackgroundColor3 = COLOR_GREEN
claimAllGiftsBtn.BorderSizePixel = 0
claimAllGiftsBtn.Font = Enum.Font.FredokaOne
claimAllGiftsBtn.Text = "CLAIM ALL READY REWARDS"
claimAllGiftsBtn.TextSize = 17
claimAllGiftsBtn.TextColor3 = Color3.new(1, 1, 1)
claimAllGiftsBtn.ZIndex = 13
claimAllGiftsBtn.Parent = giftsModal
addCorner(claimAllGiftsBtn, 11)

claimAllGiftsBtn.MouseButton1Click:Connect(function()
	ClaimGift:FireServer("All")
end)

type GiftRowUI = { Def: Config.PlaytimeRewardDef, RewardLbl: TextLabel, Button: TextButton, Stroke: UIStroke }
local giftRows: { GiftRowUI } = {}
for _, def in Config.PlaytimeRewards do
	local card = Instance.new("Frame")
	card.LayoutOrder = def.Index
	card.BackgroundColor3 = BG_CARD
	card.BorderSizePixel = 0
	card.ZIndex = 13
	card.Parent = giftsGridFrame
	addCorner(card, 12)
	local stroke = addStroke(card, def.FreeEggTier == 3 and COLOR_PINK or STROKE_SUBTLE, 1.8, 0.25)

	local timeTag = Instance.new("TextLabel")
	timeTag.BackgroundTransparency = 1
	timeTag.Position = UDim2.fromOffset(6, 6)
	timeTag.Size = UDim2.new(1, -12, 0, 20)
	timeTag.Font = Enum.Font.FredokaOne
	timeTag.Text = "⏱ " .. def.Label
	timeTag.TextSize = 15
	timeTag.TextColor3 = COLOR_GOLD
	timeTag.ZIndex = 14
	timeTag.Parent = card

	local rewardLbl = Instance.new("TextLabel")
	rewardLbl.BackgroundTransparency = 1
	rewardLbl.Position = UDim2.fromOffset(6, 28)
	rewardLbl.Size = UDim2.new(1, -12, 1, -72)
	rewardLbl.Font = Enum.Font.GothamBold
	rewardLbl.TextWrapped = true
	rewardLbl.TextSize = 11
	rewardLbl.TextColor3 = COLOR_TEXT
	rewardLbl.ZIndex = 14
	rewardLbl.Parent = card

	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.new(0.5, 0, 1, -8)
	btn.Size = UDim2.new(1, -14, 0, 30)
	btn.BackgroundColor3 = Color3.fromRGB(45, 52, 70)
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = def.Label
	btn.TextSize = 13
	btn.TextColor3 = COLOR_MUTED
	btn.ZIndex = 14
	btn.Parent = card
	addCorner(btn, 8)

	local idx = def.Index
	btn.MouseButton1Click:Connect(function()
		ClaimGift:FireServer(idx)
	end)
	table.insert(giftRows, { Def = def, RewardLbl = rewardLbl, Button = btn, Stroke = stroke })
end

local questsBackdrop, questsModal, questsScale, _, questsCloseBtn =
	makeModalShell("QuestsModal", "ACTIVE CHALLENGES", COLOR_CYAN, 480, 360)
local questsList = makeScrollPage(questsModal, "QuestsList", 58, 16)

type QuestRowUI = { TitleLbl: TextLabel, ProgressLbl: TextLabel, BarFill: Frame, Button: TextButton, Stroke: UIStroke }
local questRows: { QuestRowUI } = {}
for i = 1, 3 do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -6, 0, 78)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 13
	row.Parent = questsList
	addCorner(row, 12)
	local stroke = addStroke(row, STROKE_SUBTLE, 1.5, 0.3)

	local tLbl = Instance.new("TextLabel")
	tLbl.BackgroundTransparency = 1
	tLbl.Position = UDim2.fromOffset(14, 10)
	tLbl.Size = UDim2.new(1, -135, 0, 22)
	tLbl.Font = Enum.Font.FredokaOne
	tLbl.Text = "Loading quest..."
	tLbl.TextSize = 18
	tLbl.TextXAlignment = Enum.TextXAlignment.Left
	tLbl.TextColor3 = COLOR_TEXT
	tLbl.ZIndex = 14
	tLbl.Parent = row

	local pLbl = Instance.new("TextLabel")
	pLbl.BackgroundTransparency = 1
	pLbl.Position = UDim2.fromOffset(14, 34)
	pLbl.Size = UDim2.new(1, -135, 0, 16)
	pLbl.Font = Enum.Font.GothamBold
	pLbl.Text = "0 / 40"
	pLbl.TextSize = 12
	pLbl.TextXAlignment = Enum.TextXAlignment.Left
	pLbl.TextColor3 = COLOR_MUTED
	pLbl.ZIndex = 14
	pLbl.Parent = row

	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(14, 56)
	track.Size = UDim2.new(1, -142, 0, 10)
	track.BackgroundColor3 = Color3.fromRGB(38, 46, 65)
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.ZIndex = 14
	track.Parent = row
	addCorner(track, 5)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = COLOR_CYAN
	fill.BorderSizePixel = 0
	fill.ZIndex = 15
	fill.Parent = track
	addCorner(fill, 5)

	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -12, 0.5, 0)
	btn.Size = UDim2.fromOffset(105, 42)
	btn.BackgroundColor3 = Color3.fromRGB(45, 52, 70)
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.FredokaOne
	btn.Text = "ACTIVE"
	btn.TextSize = 15
	btn.TextColor3 = COLOR_MUTED
	btn.ZIndex = 14
	btn.Parent = row
	addCorner(btn, 10)

	local slot = i
	btn.MouseButton1Click:Connect(function()
		ClaimQuest:FireServer(slot)
	end)

	table.insert(questRows, { TitleLbl = tLbl, ProgressLbl = pLbl, BarFill = fill, Button = btn, Stroke = stroke })
end

----------------------------------------------------------------------
-- State Syncing
----------------------------------------------------------------------
local currentBackpack = 0
local currentRebirths = 0
local isBackpackFull = false

local sessionStartClock = os.clock()
local serverElapsedOffset = 0
local claimedGiftsMap: { [number]: boolean } = {}
local currentQuests: { any } = {}

local function ownsSkinClient(attr: string, skinId: string): boolean
	if skinId == "Classic" then
		return true
	end
	local raw = player:GetAttribute(attr)
	if typeof(raw) ~= "string" then
		return false
	end
	for token in string.gmatch(raw, "[^,]+") do
		if token == skinId then
			return true
		end
	end
	return false
end

-- Duplicate helpers removed (defined above showPreviewForTab to save local registers)

local function formatSpace(n: number): string
	local v = math.max(0, math.floor(n))
	if v >= 1000000 then
		return string.format("%.1fM", v / 1000000)
	elseif v >= 10000 then
		return string.format("%.1fK", v / 1000)
	end
	local str = tostring(v)
	return str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function refreshBackpackDisplay(shouldPop: boolean)
	local bpLevel = getAttrLevel("EquippedBackpackLevel", #Config.Backpacks, 0)
	local bpTier = Config.GetBackpack(bpLevel)
	local itemsAttr = player:GetAttribute("BackpackItems")
	local items = typeof(itemsAttr) == "number" and math.max(0, math.floor(itemsAttr)) or 0
	local cap = bpTier.Capacity

	bpCapLabel.Text = string.format("%s / %s", formatSpace(items), formatSpace(cap))
	backpackValueLabel.Text = formatCash(currentBackpack)

	isBackpackFull = items >= cap
	fullBanner.Visible = isBackpackFull

	if isBackpackFull then
		bpCapLabel.TextColor3 = COLOR_RED
		bpStroke.Color = COLOR_RED
	elseif items >= cap * 0.8 then
		bpCapLabel.TextColor3 = COLOR_ORANGE
		bpStroke.Color = COLOR_ORANGE
	else
		bpCapLabel.TextColor3 = COLOR_TEXT
		bpStroke.Color = COLOR_GOLD
	end

	if shouldPop then
		popScale(backpackScale, 1.14)
	end
end

local function refreshRebirthUI()
	local cost = Config.GetRebirthCost(currentRebirths)
	local curCashPct = math.floor(currentRebirths * Config.Rebirth.MultiplierPerRebirth * 100)
	local curDmgPct = math.floor(currentRebirths * Config.Rebirth.DamagePerRebirth * 100)
	local curLuckPct = math.floor(currentRebirths * Config.Rebirth.LuckPerRebirth * 100)
	local tokAttr = player:GetAttribute("RebirthTokens")
	local tokens = typeof(tokAttr) == "number" and math.max(0, math.floor(tokAttr)) or 0

	rebInfoLbl.Text = string.format(
		"Rebirths: %d  (+%d%% Currency • +%d%% DMG • +%d%% Luck • +%d Race 💎)\nEach Rebirth: +100%% Currency, +35%% DMG, +15%% Luck, +3 Race 💎 & +1 Token!\nKeeps: Jetpacks, Upgrades, 10 Islands, Skins, Pets & Perks",
		currentRebirths,
		curCashPct,
		curDmgPct,
		curLuckPct,
		currentRebirths * Config.Rebirth.RaceDiamondsPerRebirth
	)
	local canAfford = currentCash >= cost
	rebActionBtn.Text = "REBIRTH NOW  (" .. formatCash(cost) .. ")"
	rebActionBtn.BackgroundColor3 = canAfford and COLOR_GOLD or Color3.fromRGB(95, 50, 55)
	rebActionBtn.TextColor3 = canAfford and Color3.fromRGB(25, 18, 5) or Color3.fromRGB(220, 200, 200)

	perksHeaderLbl.Text = "REBIRTH PERKS SHOP  •  Tokens: " .. tostring(tokens)
	for _, pRow in perkRows do
		local def = pRow.Def
		local lvlAttr = player:GetAttribute("Perk_" .. def.Id)
		local lvl = typeof(lvlAttr) == "number" and math.floor(lvlAttr) or 0
		if lvl >= def.MaxLevel then
			pRow.Button.Text = string.format("MAX (%d/%d)", lvl, def.MaxLevel)
			pRow.Button.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
			pRow.Stroke.Color = COLOR_GREEN
		else
			local ok = tokens >= def.TokenCost
			pRow.Button.Text = string.format("Lv %d/%d (%d★)", lvl, def.MaxLevel, def.TokenCost)
			pRow.Button.BackgroundColor3 = ok and def.Color or Color3.fromRGB(85, 50, 60)
			pRow.Stroke.Color = ok and def.Color or STROKE_SUBTLE
		end
	end
end

-- Discount & IslandBal helpers defined above showPreviewForTab

local function refreshWorldsUI()
	for _, wRow in worldRows do
		local wid = wRow.Def.Id
		local unlocked = hasWorldUnlockedClient(wid)
		local prevUnlocked = (wid == 1) or hasWorldUnlockedClient(wid - 1)
		local btn = wRow.Button
		if unlocked then
			btn.Text = "TELEPORT"
			btn.BackgroundColor3 = COLOR_CYAN
			btn.TextColor3 = Color3.new(1, 1, 1)
			wRow.Stroke.Color = COLOR_CYAN
		elseif not prevUnlocked then
			btn.Text = "LOCKED (W" .. tostring(wid - 1) .. ")"
			btn.BackgroundColor3 = Color3.fromRGB(58, 62, 76)
			btn.TextColor3 = COLOR_MUTED
			wRow.Stroke.Color = STROKE_SUBTLE
		else
			local payW = math.max(1, wid - 1)
			local payDef = Config.GetWorld(payW)
			local bal = getClientIslandBal(payW)
			local canAfford = bal >= wRow.Def.CashCost
			btn.Text = formatCash(wRow.Def.CashCost):gsub("^%$", "") .. " " .. payDef.CurrencyIcon
			btn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
			btn.TextColor3 = Color3.new(1, 1, 1)
			wRow.Stroke.Color = canAfford and COLOR_GREEN or STROKE_SUBTLE
		end
	end
end

local function selectTab(tabName: string, focusWorldId: number?)
	if not tabPages[tabName] then
		tabName = "Shovels"
	end
	activeTab = tabName
	if typeof(focusWorldId) == "number" then
		ShopState.FilterWorldId = math.clamp(math.floor(focusWorldId), 1, #Config.Worlds)
		ShopState.ShowAllIslands = false
	end
	shopModalStroke.Color = tabAccents[tabName] or COLOR_CYAN

	local has3D = (tabName == "Shovels" or tabName == "Backpacks" or tabName == "Jetpacks" or tabName == "Skins")
	previewPanel.Visible = has3D

	for key, page in tabPages do
		page.Visible = (key == tabName)
		if key == "Shovels" or key == "Backpacks" or key == "Jetpacks" or key == "Skins" then
			page.Size = UDim2.new(0.42, -28, 1, -134)
		else
			page.Size = UDim2.new(1, -32, 1, -134)
		end
	end
	for key, btn in tabButtons do
		local selected = (key == tabName)
		btn.BackgroundColor3 = selected and (tabAccents[key] or COLOR_CYAN) or BG_CARD
		btn.TextColor3 = selected and Color3.new(1, 1, 1) or COLOR_MUTED
	end
	if has3D then
		local initIdx = 1
		local fw = ShopState.FilterWorldId
		if tabName == "Shovels" then
			local owned = getAttrLevel("OwnedShovelLevel", #Config.Shovels, 1)
			local firstInW = (fw - 1) * 5 + 1
			local lastInW = fw * 5
			if owned < firstInW then
				initIdx = firstInW
			elseif owned < lastInW then
				initIdx = owned + 1
			else
				initIdx = math.clamp(getAttrLevel("EquippedShovelLevel", #Config.Shovels, 1), firstInW, lastInW)
			end
		elseif tabName == "Backpacks" and typeof(Config.Backpacks) == "table" and #Config.Backpacks > 0 then
			local owned = getAttrLevel("OwnedBackpackLevel", #Config.Backpacks, 0)
			local firstInW = (fw - 1) * 3 + 1
			local lastInW = fw * 3
			if owned < firstInW then
				initIdx = firstInW
			elseif owned < lastInW then
				initIdx = owned + 1
			else
				initIdx = math.clamp(getAttrLevel("EquippedBackpackLevel", #Config.Backpacks, 0), firstInW, lastInW)
			end
		elseif tabName == "Jetpacks" and typeof(Config.Jetpacks) == "table" and #Config.Jetpacks > 0 then
			initIdx = getAttrLevel("JetpackLevel", #Config.Jetpacks, 1)
		end
		showPreviewForTab(tabName, initIdx)
	end
end

for key, btn in tabButtons do
	btn.MouseButton1Click:Connect(function()
		selectTab(key)
	end)
end

local function refreshShopUI()
	local filterWDef = Config.GetWorld(ShopState.FilterWorldId)
	local filterText = if ShopState.ShowAllIslands
		then string.format("Showing ALL Unlocked Islands  •  Click to Filter Island %d (%s)", ShopState.FilterWorldId, filterWDef.Name)
		else string.format("Showing Island %d (%s) Gear  •  Click to Show All Unlocked", ShopState.FilterWorldId, filterWDef.Name)
	if ShopState.ShovelFilterBtn then
		ShopState.ShovelFilterBtn.Text = filterText
	end
	if ShopState.BackpackFilterBtn then
		ShopState.BackpackFilterBtn.Text = filterText
	end

	for _, rowUI in allShopRows do
		local minLv = rowUI.MinVal or 1
		local ownedLevel = getAttrLevel(rowUI.OwnedAttr, rowUI.MaxLevel, minLv)
		local equippedLevel = rowUI.EquipAttr and getAttrLevel(rowUI.EquipAttr, rowUI.MaxLevel, minLv) or ownedLevel
		local btn = rowUI.Button

		if (rowUI.Category == "Shovel" or rowUI.Category == "Backpack") and rowUI.WorldId then
			if ShopState.ShowAllIslands then
				rowUI.RowFrame.Visible = hasWorldUnlockedClient(rowUI.WorldId) or (rowUI.WorldId == ShopState.FilterWorldId)
			else
				rowUI.RowFrame.Visible = (rowUI.WorldId == ShopState.FilterWorldId)
			end
		end

		local isFirstOfUnlocked = (rowUI.Category == "Shovel" or rowUI.Category == "Backpack")
			and rowUI.SubTier == 1
			and rowUI.WorldId ~= nil
			and hasWorldUnlockedClient(rowUI.WorldId)
			and rowUI.Level > ownedLevel

		if rowUI.Level == equippedLevel then
			btn.Text = "EQUIPPED"
			btn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
			btn.TextColor3 = Color3.fromRGB(220, 255, 230)
			rowUI.Stroke.Color = COLOR_GREEN
		elseif rowUI.Level <= ownedLevel then
			if rowUI.Switchable then
				btn.Text = "EQUIP"
				btn.BackgroundColor3 = COLOR_CYAN
				btn.TextColor3 = Color3.new(1, 1, 1)
				rowUI.Stroke.Color = COLOR_CYAN
			else
				btn.Text = "OWNED"
				btn.BackgroundColor3 = Color3.fromRGB(48, 55, 72)
				btn.TextColor3 = COLOR_MUTED
				rowUI.Stroke.Color = STROKE_SUBTLE
			end
		elseif rowUI.Level == ownedLevel + 1 or isFirstOfUnlocked then
			local finalPrice = getClientDiscountedPrice(rowUI.Price)
			local payW = rowUI.WorldId or 1
			local payDef = Config.GetWorld(payW)
			local unlockedW = hasWorldUnlockedClient(payW)
			local canAfford = unlockedW and getClientIslandBal(payW) >= finalPrice
			btn.Text = formatCash(finalPrice):gsub("^%$", "") .. " " .. payDef.CurrencyIcon
			btn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
			btn.TextColor3 = Color3.new(1, 1, 1)
			rowUI.Stroke.Color = canAfford and COLOR_GREEN or COLOR_GOLD
		else
			btn.Text = "LOCKED"
			btn.BackgroundColor3 = Color3.fromRGB(38, 43, 56)
			btn.TextColor3 = Color3.fromRGB(115, 125, 145)
			rowUI.Stroke.Color = STROKE_SUBTLE
		end
	end

	for _, sRow in allSkinRows do
		local owned = ownsSkinClient(sRow.OwnedAttr, sRow.SkinId)
		local equipped = player:GetAttribute(sRow.EquippedAttr) == sRow.SkinId
		local btn = sRow.Button
		if equipped then
			btn.Text = "EQUIPPED"
			btn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
			btn.TextColor3 = Color3.fromRGB(220, 255, 230)
			sRow.Stroke.Color = COLOR_GREEN
		elseif owned then
			btn.Text = "EQUIP"
			btn.BackgroundColor3 = COLOR_CYAN
			btn.TextColor3 = Color3.new(1, 1, 1)
			sRow.Stroke.Color = COLOR_CYAN
		elseif sRow.RebirthReq > 0 and currentRebirths >= sRow.RebirthReq then
			btn.Text = "UNLOCK FREE"
			btn.BackgroundColor3 = COLOR_GOLD
			btn.TextColor3 = Color3.fromRGB(20, 15, 5)
			sRow.Stroke.Color = COLOR_GOLD
		else
			local canAfford = currentCash >= sRow.Price
			btn.Text = "BUY " .. formatCash(sRow.Price)
			btn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
			btn.TextColor3 = Color3.new(1, 1, 1)
			sRow.Stroke.Color = canAfford and COLOR_GREEN or STROKE_SUBTLE
		end
	end

	for _, bRow in allBoostRows do
		local isShieldOwned = bRow.Def.Id == "FloodShield" and player:GetAttribute("HasFloodShield") == true
		local btn = bRow.Button
		if isShieldOwned then
			btn.Text = "ACTIVE"
			btn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
			btn.TextColor3 = Color3.fromRGB(220, 255, 230)
			bRow.Stroke.Color = COLOR_GREEN
		else
			local canAfford = currentCash >= bRow.Def.Price
			btn.Text = "BUY " .. formatCash(bRow.Def.Price)
			btn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
			btn.TextColor3 = Color3.new(1, 1, 1)
			bRow.Stroke.Color = canAfford and bRow.Def.Color or STROKE_SUBTLE
		end
	end

	-- Refresh Diamond Utility Shop Tab
	local traitAttr = player:GetAttribute("PetTraitName")
	if ShopState.ActiveTraitHeader then
		ShopState.ActiveTraitHeader.Text = "Active Pet Trait: " .. (typeof(traitAttr) == "string" and #traitAttr > 0 and traitAttr or "None (Roll one below!)")
	end
	local landSlotsAttr = player:GetAttribute("LandSlots")
	local perkSlotsAttr = player:GetAttribute("Perk_ExtraPetSlots")
	local curSlots = math.min(
		Config.PetSystem.MaxLandSlots,
		(typeof(landSlotsAttr) == "number" and math.floor(landSlotsAttr) or Config.PetSystem.BaseLandSlots)
			+ (typeof(perkSlotsAttr) == "number" and math.floor(perkSlotsAttr) or 0)
	)
	for _, dRow in ShopState.AllDiamondRows do
		local def = dRow.Def
		local btn = dRow.Button
		if def.Id == "DiamondFloodShield" and player:GetAttribute("DiamondFloodShield") == true then
			btn.Text = "ACTIVE"
			btn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
			btn.TextColor3 = Color3.fromRGB(220, 255, 230)
			dRow.Stroke.Color = COLOR_GREEN
		elseif def.Id == "DiamondPetSlot" and curSlots >= Config.PetSystem.MaxLandSlots then
			btn.Text = "MAX (8/8)"
			btn.BackgroundColor3 = Color3.fromRGB(45, 130, 80)
			btn.TextColor3 = Color3.fromRGB(220, 255, 230)
			dRow.Stroke.Color = COLOR_GREEN
		else
			local canAfford = ShopState.CurrentDiamonds >= def.DiamondCost
			btn.Text = tostring(def.DiamondCost) .. " 💎"
			btn.BackgroundColor3 = canAfford and COLOR_GREEN or Color3.fromRGB(130, 50, 58)
			btn.TextColor3 = Color3.new(1, 1, 1)
			dRow.Stroke.Color = canAfford and def.Color or STROKE_SUBTLE
		end
	end
end

if ShopState.ShovelFilterBtn then
	ShopState.ShovelFilterBtn.MouseButton1Click:Connect(function()
		ShopState.ShowAllIslands = not ShopState.ShowAllIslands
		refreshShopUI()
	end)
end

if ShopState.BackpackFilterBtn then
	ShopState.BackpackFilterBtn.MouseButton1Click:Connect(function()
		ShopState.ShowAllIslands = not ShopState.ShowAllIslands
		refreshShopUI()
	end)
end

local function refreshQuestsUI()
	local anyClaimable = false
	for i = 1, 3 do
		local q = currentQuests[i]
		local row = questRows[i]
		if q and row then
			row.TitleLbl.Text = q.Label
			local rewardStr = typeof(q.RewardText) == "string" and q.RewardText or ("+" .. tostring(q.RewardDiamonds or 8) .. " 💎")
			row.ProgressLbl.Text = string.format("%d / %d  •  Reward: %s", q.Progress, q.Target, rewardStr)
			local pct = math.clamp(q.Progress / math.max(1, q.Target), 0, 1)
			row.BarFill.Size = UDim2.fromScale(pct, 1)
			if q.Progress >= q.Target then
				anyClaimable = true
				row.Button.Text = "CLAIM!"
				row.Button.BackgroundColor3 = COLOR_GREEN
				row.Button.TextColor3 = Color3.new(1, 1, 1)
				row.Stroke.Color = COLOR_GREEN
			else
				row.Button.Text = string.format("%d%%", math.floor(pct * 100))
				row.Button.BackgroundColor3 = Color3.fromRGB(45, 52, 70)
				row.Button.TextColor3 = COLOR_MUTED
				row.Stroke.Color = STROKE_SUBTLE
			end
		end
	end
	questsDot.Visible = anyClaimable
end

local function getHighestUnlockedWorldClient(): number
	local raw = player:GetAttribute("UnlockedWorlds")
	local highest = 1
	if typeof(raw) == "string" then
		for token in string.gmatch(raw, "[^,]+") do
			local n = tonumber(token)
			if n and n > highest then
				highest = math.floor(n)
			end
		end
	end
	return math.clamp(highest, 1, #Config.Worlds)
end

local function refreshGiftsUI()
	local elapsed = serverElapsedOffset + (os.clock() - sessionStartClock)
	local readyCount = 0

	for _, gRow in giftRows do
		local def = gRow.Def
		gRow.RewardLbl.Text = def.Summary

		local claimed = claimedGiftsMap[def.Index] == true
		if claimed then
			gRow.Button.Text = "CLAIMED ✓"
			gRow.Button.BackgroundColor3 = Color3.fromRGB(48, 55, 72)
			gRow.Button.TextColor3 = COLOR_MUTED
			gRow.Stroke.Color = STROKE_SUBTLE
		elseif elapsed >= def.Seconds then
			readyCount += 1
			gRow.Button.Text = "CLAIM!"
			gRow.Button.BackgroundColor3 = COLOR_GREEN
			gRow.Button.TextColor3 = Color3.new(1, 1, 1)
			gRow.Stroke.Color = COLOR_GREEN
		else
			gRow.Button.Text = formatTime(math.ceil(def.Seconds - elapsed))
			gRow.Button.BackgroundColor3 = Color3.fromRGB(45, 52, 70)
			gRow.Button.TextColor3 = COLOR_MUTED
			gRow.Stroke.Color = def.FreeEggTier == 3 and COLOR_PINK or STROKE_SUBTLE
		end
	end

	giftsDot.Visible = readyCount > 0
	claimAllGiftsBtn.Text = readyCount > 0
		and string.format("CLAIM ALL READY (%d)", readyCount)
		or "PLAY MORE TO UNLOCK GIFTS"
	claimAllGiftsBtn.BackgroundColor3 = readyCount > 0 and COLOR_GREEN or Color3.fromRGB(52, 58, 76)
end

local function closeAllModals()
	shopBackdrop.Visible = false
	worldBackdrop.Visible = false
	rebirthBackdrop.Visible = false
	giftsBackdrop.Visible = false
	questsBackdrop.Visible = false
	activeBoothPos = nil
	activeRebirthPos = nil
	activeWorldGatePos = nil
end

local function openModal(backdrop: Frame, scaleObj: UIScale)
	closeAllModals()
	backdrop.Visible = true
	scaleObj.Scale = 0.85
	TweenService:Create(scaleObj, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

selectTab("Shovels")

shopCloseBtn.MouseButton1Click:Connect(closeAllModals)
worldCloseBtn.MouseButton1Click:Connect(closeAllModals)
rebirthCloseBtn.MouseButton1Click:Connect(closeAllModals)
giftsCloseBtn.MouseButton1Click:Connect(closeAllModals)
questsCloseBtn.MouseButton1Click:Connect(closeAllModals)

giftsBtn.MouseButton1Click:Connect(function()
	if giftsBackdrop.Visible then
		closeAllModals()
	else
		refreshGiftsUI()
		openModal(giftsBackdrop, giftsScale)
	end
end)

questsBtn.MouseButton1Click:Connect(function()
	if questsBackdrop.Visible then
		closeAllModals()
	else
		refreshQuestsUI()
		openModal(questsBackdrop, questsScale)
	end
end)

ShopPrompt.OnClientEvent:Connect(function(open: boolean, tabName: any, padPos: any, worldId: any)
	if open then
		selectTab(typeof(tabName) == "string" and tabName or activeTab, typeof(worldId) == "number" and worldId or nil)
		refreshShopUI()
		openModal(shopBackdrop, shopModalScale)
		activeBoothPos = typeof(padPos) == "Vector3" and padPos or nil
	end
end)

WorldPrompt.OnClientEvent:Connect(function(open: boolean, padPos: any)
	if open then
		refreshWorldsUI()
		openModal(worldBackdrop, worldModalScale)
		activeWorldGatePos = typeof(padPos) == "Vector3" and padPos or nil
	end
end)

RebirthPrompt.OnClientEvent:Connect(function(open: boolean, padPos: any)
	if open then
		refreshRebirthUI()
		openModal(rebirthBackdrop, rebirthModalScale)
		activeRebirthPos = typeof(padPos) == "Vector3" and padPos or nil
	end
end)

ShopFeedback.OnClientEvent:Connect(function(success: boolean, message: string)
	if typeof(message) == "string" then
		shopStatusLabel.Text = message
		shopStatusLabel.TextColor3 = success and COLOR_GREEN or COLOR_RED
	end
	if success then
		play2D(Config.Sounds.ShopBuy, 0.85, 1.4)
		task.delay(0.08, function()
			play2D(Config.Sounds.ShopBuy, 0.85, 1.95)
		end)
		if typeof(message) == "string" and (string.find(message, "Unlocked") or string.find(message, "Bought") or string.find(message, "Equipped") or string.find(message, "Upgraded")) then
			showUnlockCelebration(message)
		end
	else
		play2D(Config.Sounds.Hit, 0.4, 0.65)
	end
	refreshShopUI()
	refreshBackpackDisplay(false)
end)

RebirthFeedback.OnClientEvent:Connect(function(success: boolean, message: string)
	if typeof(message) == "string" then
		rebStatusLbl.Text = message
		rebStatusLbl.TextColor3 = success and COLOR_GOLD or COLOR_RED
	end
	if success then
		play2D(Config.Sounds.CashSound, 0.95, 1.25)
		task.delay(0.1, function()
			play2D(Config.Sounds.CashSound, 0.95, 1.7)
		end)
		task.delay(0.2, function()
			play2D(Config.Sounds.CashSound, 1.0, 2.2)
		end)
		closeAllModals()
		showEventBanner("★ REBIRTH COMPLETE! ★", message, COLOR_GOLD, 3.6)
	else
		play2D(Config.Sounds.Hit, 0.45, 0.6)
	end
	refreshRebirthUI()
end)

PortalFeedback.OnClientEvent:Connect(function(success: boolean, message: string)
	if typeof(message) == "string" then
		if success then
			closeAllModals()
			play2D(Config.Sounds.CashSound, 0.8, 1.6)
			showEventBanner("ISLAND WARP", message, COLOR_CYAN, 2.8)
		else
			worldStatusLbl.Text = message
			worldStatusLbl.TextColor3 = COLOR_RED
			play2D(Config.Sounds.Hit, 0.5, 0.6)
		end
	end
	refreshWorldsUI()
end)

SpecialEventBanner.OnClientEvent:Connect(function(_key: string, title: string, subtitle: string)
	play2D(Config.Sounds.CashSound, 0.9, 1.3)
	task.delay(0.12, function()
		play2D(Config.Sounds.CashSound, 0.9, 1.9)
	end)
	showEventBanner(title, subtitle, COLOR_GOLD, 4.2)
end)

ProgressionSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if typeof(payload.Elapsed) == "number" then
		serverElapsedOffset = payload.Elapsed
		sessionStartClock = os.clock()
	end
	if typeof(payload.ClaimedGifts) == "table" then
		table.clear(claimedGiftsMap)
		for _, idx in payload.ClaimedGifts do
			if typeof(idx) == "number" then
				claimedGiftsMap[idx] = true
			end
		end
	end
	if typeof(payload.Quests) == "table" then
		currentQuests = payload.Quests
	end
	if typeof(payload.Toast) == "string" and #payload.Toast > 0 then
		play2D(Config.Sounds.CashSound, 0.9, 1.65)
		showEventBanner("REWARD CLAIMED!", payload.Toast, COLOR_GREEN, 2.6)
	end
	refreshGiftsUI()
	refreshQuestsUI()
end)

for _, attr in {
	"OwnedShovelLevel",
	"EquippedShovelLevel",
	"OwnedBackpackLevel",
	"EquippedBackpackLevel",
	"JetpackLevel",
	"MultiplierLevel",
	"SpeedLevel",
	"DigGlovesLevel",
	"LuckyLevel",
	"HasFloodShield",
	"DiamondFloodShield",
	"PetTraitName",
	"LandSlots",
	"UnlockedWorlds",
	"OwnedShovelSkins",
	"EquippedShovelSkin",
	"OwnedJetpackSkins",
	"EquippedJetpackSkin",
	"RebirthTokens",
	"Perk_ExtraPetSlots",
	"Perk_AutoCollect",
	"Perk_CritChance",
	"Perk_JetpackRecharge",
	"Perk_UpgradeDiscount",
} do
	player:GetAttributeChangedSignal(attr):Connect(function()
		refreshShopUI()
		refreshWorldsUI()
		refreshRebirthUI()
		if previewPanel.Visible then
			showPreviewForTab(activeTab, previewBrowseIndex)
		end
		if attr == "EquippedBackpackLevel" or attr == "OwnedBackpackLevel" then
			refreshBackpackDisplay(true)
		end
	end)
end

player:GetAttributeChangedSignal("BackpackItems"):Connect(function()
	refreshBackpackDisplay(true)
end)

player:GetAttributeChangedSignal("BackpackFullPing"):Connect(function()
	refreshBackpackDisplay(true)
	popScale(fullScale, 1.12)
end)

task.spawn(function()
	local leaderstats = player:WaitForChild("leaderstats", 15)
	if not leaderstats then
		return
	end

	local cash = leaderstats:WaitForChild("Cash", 10)
	local diamonds = leaderstats:WaitForChild("Diamonds", 10)
	local backpack = leaderstats:WaitForChild("Backpack", 10)
	local rebirths = leaderstats:WaitForChild("Rebirths", 10)

	if diamonds and (diamonds:IsA("NumberValue") or diamonds:IsA("IntValue")) then
		ShopState.CurrentDiamonds = math.max(0, math.floor((diamonds :: any).Value))
		diamondsValueLabel.Text = "💎 " .. tostring(ShopState.CurrentDiamonds)
		diamonds.Changed:Connect(function(val)
			ShopState.CurrentDiamonds = math.max(0, math.floor(val))
			diamondsValueLabel.Text = "💎 " .. tostring(ShopState.CurrentDiamonds)
			popScale(diamondsScale, 1.18)
			refreshShopUI()
		end)
	end

	local function getCurrentWorldIdClient(): number
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return 1
		end
		local bestId = 1
		local bestD = math.huge
		for _, w in Config.Worlds do
			local d = (root.Position - w.Origin).Magnitude
			if d < bestD then
				bestD = d
				bestId = w.Id
			end
		end
		return bestId
	end

	local function updateActiveCurrencyDisplay(shouldPop: boolean)
		local wid = getCurrentWorldIdClient()
		local wDef = Config.GetWorld(wid)
		local balAttr = player:GetAttribute(Config.GetCurrencyAttr(wid))
		local bal = typeof(balAttr) == "number" and math.max(0, math.floor(balAttr)) or (wid == 1 and currentCash or 0)
		cashValueLabel.Text = wDef.CurrencyIcon .. " " .. formatCash(bal):gsub("^%$", "")
		shopCashLbl.Text = wDef.CurrencyIcon .. " " .. formatCash(bal):gsub("^%$", "") .. " " .. wDef.CurrencyName
		-- Update Island Next-Goal Tracker Pill
		local nextW = Config.Worlds[wid + 1]
		if nextW and not hasWorldUnlockedClient(nextW.Id) then
			goalLabel.Text = string.format(
				"🎯 Goal: Unlock %s (%s / %s %s)",
				nextW.Name,
				formatCash(bal):gsub("^%$", ""),
				formatCash(nextW.CashCost):gsub("^%$", ""),
				wDef.CurrencyIcon
			)
		elseif wid < #Config.Worlds then
			goalLabel.Text = string.format("✨ %s Unlocked! Head to WORLDS Gate →", Config.Worlds[wid + 1].Name)
		else
			goalLabel.Text = "👑 Omega Dimension Master — Rebirth & Max Your 8-Pet Squad!"
		end
		if shouldPop then
			popScale(cashScale, 1.15)
		end
	end

	for _, w in Config.Worlds do
		player:GetAttributeChangedSignal(Config.GetCurrencyAttr(w.Id)):Connect(function()
			updateActiveCurrencyDisplay(true)
			refreshShopUI()
			refreshWorldsUI()
			refreshRebirthUI()
		end)
	end

	-- Per-Island Cohesive Lighting & Atmosphere Feel (10 Distinct Island Moods)
	local ISLAND_LIGHTING = {
		[1] = { Clock = 14.0, Ambient = Color3.fromRGB(135, 145, 155), Outdoor = Color3.fromRGB(155, 165, 175), Fog = Color3.fromRGB(190, 215, 235) },
		[2] = { Clock = 15.5, Ambient = Color3.fromRGB(105, 138, 110), Outdoor = Color3.fromRGB(120, 155, 125), Fog = Color3.fromRGB(145, 185, 150) },
		[3] = { Clock = 16.2, Ambient = Color3.fromRGB(175, 145, 105), Outdoor = Color3.fromRGB(205, 170, 120), Fog = Color3.fromRGB(235, 200, 145) },
		[4] = { Clock = 20.5, Ambient = Color3.fromRGB(85, 80, 145), Outdoor = Color3.fromRGB(100, 115, 185), Fog = Color3.fromRGB(95, 115, 195) },
		[5] = { Clock = 11.5, Ambient = Color3.fromRGB(155, 185, 215), Outdoor = Color3.fromRGB(175, 210, 240), Fog = Color3.fromRGB(205, 230, 250) },
		[6] = { Clock = 19.0, Ambient = Color3.fromRGB(145, 72, 55), Outdoor = Color3.fromRGB(175, 85, 55), Fog = Color3.fromRGB(165, 65, 42) },
		[7] = { Clock = 13.0, Ambient = Color3.fromRGB(95, 155, 115), Outdoor = Color3.fromRGB(110, 175, 130), Fog = Color3.fromRGB(135, 205, 155) },
		[8] = { Clock = 0.5, Ambient = Color3.fromRGB(65, 95, 145), Outdoor = Color3.fromRGB(75, 125, 185), Fog = Color3.fromRGB(45, 85, 145) },
		[9] = { Clock = 23.0, Ambient = Color3.fromRGB(92, 65, 145), Outdoor = Color3.fromRGB(115, 75, 175), Fog = Color3.fromRGB(75, 45, 135) },
		[10] = { Clock = 22.0, Ambient = Color3.fromRGB(125, 55, 135), Outdoor = Color3.fromRGB(155, 65, 165), Fog = Color3.fromRGB(115, 40, 125) },
	}
	local function applyIslandAtmosphere(wid: number)
		local preset = ISLAND_LIGHTING[wid] or ISLAND_LIGHTING[1]
		TweenService:Create(Lighting, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			ClockTime = preset.Clock,
			Ambient = preset.Ambient,
			OutdoorAmbient = preset.Outdoor,
			FogColor = preset.Fog,
		}):Play()
		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmo then
			TweenService:Create(atmo, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Color = preset.Fog,
				Decay = preset.Ambient,
			}):Play()
		end
	end
	applyIslandAtmosphere(1)

	task.spawn(function()
		local lastWid = 1
		while true do
			task.wait(0.6)
			local wid = getCurrentWorldIdClient()
			if wid ~= lastWid then
				lastWid = wid
				updateActiveCurrencyDisplay(false)
				applyIslandAtmosphere(wid)
			end
		end
	end)

	if cash and (cash:IsA("NumberValue") or cash:IsA("IntValue")) then
		currentCash = (cash :: any).Value
		updateActiveCurrencyDisplay(false)
		cash.Changed:Connect(function(val)
			currentCash = val
			updateActiveCurrencyDisplay(true)
			refreshShopUI()
			refreshWorldsUI()
			refreshRebirthUI()
		end)
	end

	if backpack and (backpack:IsA("NumberValue") or backpack:IsA("IntValue")) then
		currentBackpack = (backpack :: any).Value
		refreshBackpackDisplay(false)
		backpack.Changed:Connect(function(val)
			currentBackpack = val
			refreshBackpackDisplay(true)
		end)
	end

	if rebirths and (rebirths:IsA("NumberValue") or rebirths:IsA("IntValue")) then
		currentRebirths = (rebirths :: any).Value
		rebirthsValueLabel.Text = tostring(math.floor(currentRebirths))
		rebirths.Changed:Connect(function(val)
			currentRebirths = val
			rebirthsValueLabel.Text = tostring(math.floor(val))
			popScale(rebirthsScale, 1.18)
			refreshShopUI()
			refreshRebirthUI()
		end)
	end

	refreshShopUI()
	refreshWorldsUI()
	refreshRebirthUI()
	refreshBackpackDisplay(false)
end)

----------------------------------------------------------------------
-- Flood Status & Warning Visuals
----------------------------------------------------------------------
local currentPhase = "Digging"
local lastWarningSec = -1

local function applyFloodState(phase: string, timeLeft: number)
	currentPhase = phase
	local sec = math.max(0, math.floor(timeLeft))
	local evtKey = ReplicatedStorage:GetAttribute("ActiveEvent")
	local evtTag = (typeof(evtKey) == "string" and evtKey ~= "Normal") and (evtKey:upper() .. " • ") or ""

	if phase == "Digging" then
		timerLabel.Text = evtTag .. "DIGGING  •  " .. formatTime(sec)
		timerPill.BackgroundColor3 = BG_DARK
		timerStroke.Color = evtTag ~= "" and COLOR_GOLD or STROKE_SUBTLE
		alertBanner.Visible = false
		lastWarningSec = -1
		player:SetAttribute("FloodShake", 0)
	elseif phase == "Warning" then
		timerLabel.Text = "⚠️ FLOOD IN " .. tostring(sec) .. "s"
		timerPill.BackgroundColor3 = Color3.fromRGB(145, 22, 30)
		timerStroke.Color = Color3.fromRGB(255, 130, 130)
		alertLabel.Text = string.format("⚠️ FLOOD IN %ds — ESCAPE TO THE SURFACE!", sec)
		alertBanner.Visible = true
		popScale(timerScale, 1.1)
		player:SetAttribute("FloodShake", sec <= 3 and 0.14 or 0.06)

		if sec ~= lastWarningSec and sec > 0 then
			lastWarningSec = sec
			play2D(Config.Sounds.Alarm, 0.55, sec <= 3 and 1.85 or 1.45)
		end
	elseif phase == "Flood" then
		timerLabel.Text = "🌊 FLOOD RISING  •  " .. tostring(sec) .. "s"
		timerPill.BackgroundColor3 = Color3.fromRGB(165, 25, 35)
		timerStroke.Color = Color3.fromRGB(255, 100, 100)
		alertLabel.Text = "🌊 FLOOD RISING — GET TO THE SAFE ZONE!"
		alertBanner.Visible = true
		player:SetAttribute("FloodShake", 0.1)
	elseif phase == "Resetting" then
		timerLabel.Text = "RESETTING MINE  •  " .. tostring(sec) .. "s"
		timerPill.BackgroundColor3 = Color3.fromRGB(22, 48, 82)
		timerStroke.Color = COLOR_CYAN
		alertBanner.Visible = false
		lastWarningSec = -1
		player:SetAttribute("FloodShake", 0)
	end
end

FloodState.OnClientEvent:Connect(function(phase: string, timeLeft: number)
	if typeof(phase) == "string" and typeof(timeLeft) == "number" then
		applyFloodState(phase, timeLeft)
	end
end)

do
	local initPhase = ReplicatedStorage:GetAttribute("FloodPhase")
	local initTime = ReplicatedStorage:GetAttribute("FloodTimeLeft")
	if typeof(initPhase) == "string" and typeof(initTime) == "number" then
		applyFloodState(initPhase, initTime)
	end
end

FloodEvent.OnClientEvent:Connect(function(kind: string, amount: number?)
	if kind == "AirPocketSafe" then
		play2D(Config.Sounds.CrystalChime, 0.55, 1.4)
		showEventBanner("🫧 AIR POCKET SAFE!", "Brief breathing time inside the pit — grab the bonus veins & escape!", COLOR_CYAN, 2.8)
	elseif kind == "OverchargePenalty" then
		play2D(Config.Sounds.FloodSplash, 0.9, 0.85)
		local lost = typeof(amount) == "number" and amount or 0
		showEventBanner("⚡ OVERCHARGE BACKFIRE!", "Failed to sell before Flood peaked — lost " .. formatCash(lost) .. " unbanked ore!", COLOR_RED, 3.6)
	elseif kind == "DiamondShieldSaved" then
		play2D(Config.Sounds.CashSound, 0.9, 1.45)
		showEventBanner("💎 DIAMOND SHIELD SAVED 100%!", "Your Diamond Shield protected ALL your carried ore!", COLOR_CYAN, 3.4)
	elseif kind == "ShieldSaved" then
		play2D(Config.Sounds.FloodSplash, 0.85, 1.15)
		showEventBanner("🛡 FLOOD SHIELD SAVED 50%!", "Your shield protected half your Backpack!", COLOR_CYAN, 3.2)
	elseif kind == "WashedAway" then
		play2D(Config.Sounds.FloodSplash, 0.9, 1.0)
		local lost = typeof(amount) == "number" and amount or 0
		local sub = lost > 0 and ("Lost " .. formatCash(lost) .. " unbanked loot (Cash is safe!)")
			or "Swept back to the Safe Zone!"
		showEventBanner("WASHED AWAY!", sub, COLOR_RED, 3.2)
	elseif kind == "Survived" then
		play2D(Config.Sounds.CashSound, 0.85, 1.55)
		task.delay(0.1, function()
			play2D(Config.Sounds.CashSound, 0.85, 2.0)
		end)
		local clutch = typeof(amount) == "number" and amount or 0
		local sub = clutch > 0
			and string.format("Clutch Escape with Loot! (+1 Escape & +%d 💎)", clutch)
			or "You made it to the Safe Zone! (+1 Escape)"
		showEventBanner("SURVIVED!", sub, COLOR_GREEN, 2.8)
	end
end)

----------------------------------------------------------------------
-- Speed Race Event Banner, Join Button & Podium Results Popup
----------------------------------------------------------------------
local raceJoinBanner = Instance.new("Frame")
raceJoinBanner.Name = "RaceJoinBanner"
raceJoinBanner.AnchorPoint = Vector2.new(0.5, 0)
raceJoinBanner.Position = UDim2.new(0.5, 0, 0, 62)
raceJoinBanner.Size = UDim2.fromOffset(420, 56)
raceJoinBanner.BackgroundColor3 = BG_DARK
raceJoinBanner.BackgroundTransparency = 0.06
raceJoinBanner.BorderSizePixel = 0
raceJoinBanner.Visible = false
raceJoinBanner.ZIndex = 9
raceJoinBanner.Parent = hudGui
addCorner(raceJoinBanner, 14)
addStroke(raceJoinBanner, COLOR_CYAN, 2.2, 0.1)

local raceJoinLbl = Instance.new("TextLabel")
raceJoinLbl.BackgroundTransparency = 1
raceJoinLbl.Position = UDim2.fromOffset(14, 0)
raceJoinLbl.Size = UDim2.new(1, -142, 1, 0)
raceJoinLbl.Font = Enum.Font.FredokaOne
raceJoinLbl.Text = "🏁 SPEED RACE IN 15s!  (Win 💎)"
raceJoinLbl.TextSize = 17
raceJoinLbl.TextXAlignment = Enum.TextXAlignment.Left
raceJoinLbl.TextColor3 = COLOR_TEXT
raceJoinLbl.ZIndex = 10
raceJoinLbl.Parent = raceJoinBanner

local joinRaceBtn = Instance.new("TextButton")
joinRaceBtn.AnchorPoint = Vector2.new(1, 0.5)
joinRaceBtn.Position = UDim2.new(1, -10, 0.5, 0)
joinRaceBtn.Size = UDim2.fromOffset(118, 38)
joinRaceBtn.BackgroundColor3 = COLOR_GREEN
joinRaceBtn.BorderSizePixel = 0
joinRaceBtn.Font = Enum.Font.FredokaOne
joinRaceBtn.Text = "JOIN RACE"
joinRaceBtn.TextSize = 16
joinRaceBtn.TextColor3 = Color3.new(1, 1, 1)
joinRaceBtn.ZIndex = 10
joinRaceBtn.Parent = raceJoinBanner
addCorner(joinRaceBtn, 10)

local hasJoinedRace = false
joinRaceBtn.MouseButton1Click:Connect(function()
	if not hasJoinedRace then
		JoinRace:FireServer()
	end
end)

-- Race Results Podium Popup
local podiumBackdrop = Instance.new("Frame")
podiumBackdrop.Name = "RacePodiumBackdrop"
podiumBackdrop.Size = UDim2.fromScale(1, 1)
podiumBackdrop.BackgroundColor3 = Color3.new(0, 0, 0)
podiumBackdrop.BackgroundTransparency = 0.45
podiumBackdrop.BorderSizePixel = 0
podiumBackdrop.Visible = false
podiumBackdrop.ZIndex = 24
podiumBackdrop.Parent = hudGui

local podiumCard = Instance.new("Frame")
podiumCard.AnchorPoint = Vector2.new(0.5, 0.5)
podiumCard.Position = UDim2.fromScale(0.5, 0.48)
podiumCard.Size = UDim2.fromOffset(390, 290)
podiumCard.BackgroundColor3 = BG_DARK
podiumCard.BackgroundTransparency = 0.04
podiumCard.BorderSizePixel = 0
podiumCard.ZIndex = 25
podiumCard.Parent = podiumBackdrop
addCorner(podiumCard, 18)
addStroke(podiumCard, COLOR_GOLD, 2.5, 0.1)

local podiumScale = Instance.new("UIScale")
podiumScale.Parent = podiumCard

local podiumTitle = Instance.new("TextLabel")
podiumTitle.BackgroundTransparency = 1
podiumTitle.Position = UDim2.fromOffset(16, 12)
podiumTitle.Size = UDim2.new(1, -32, 0, 34)
podiumTitle.Font = Enum.Font.FredokaOne
podiumTitle.Text = "🏆 RACE RESULTS"
podiumTitle.TextSize = 24
podiumTitle.TextColor3 = COLOR_GOLD
podiumTitle.ZIndex = 26
podiumTitle.Parent = podiumCard

local podiumList = Instance.new("Frame")
podiumList.Position = UDim2.fromOffset(18, 54)
podiumList.Size = UDim2.new(1, -36, 1, -112)
podiumList.BackgroundTransparency = 1
podiumList.ZIndex = 26
podiumList.Parent = podiumCard

local podiumLayout = Instance.new("UIListLayout")
podiumLayout.Padding = UDim.new(0, 6)
podiumLayout.Parent = podiumList

local podiumCloseBtn = Instance.new("TextButton")
podiumCloseBtn.AnchorPoint = Vector2.new(0.5, 1)
podiumCloseBtn.Position = UDim2.new(0.5, 0, 1, -14)
podiumCloseBtn.Size = UDim2.new(1, -36, 0, 40)
podiumCloseBtn.BackgroundColor3 = COLOR_CYAN
podiumCloseBtn.BorderSizePixel = 0
podiumCloseBtn.Font = Enum.Font.FredokaOne
podiumCloseBtn.Text = "AWESOME!"
podiumCloseBtn.TextSize = 18
podiumCloseBtn.TextColor3 = Color3.new(1, 1, 1)
podiumCloseBtn.ZIndex = 26
podiumCloseBtn.Parent = podiumCard
addCorner(podiumCloseBtn, 10)

podiumCloseBtn.MouseButton1Click:Connect(function()
	podiumBackdrop.Visible = false
end)

RaceState.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local phase = payload.Phase
	if phase == "Idle" then
		hasJoinedRace = false
		raceJoinBanner.Visible = false
	elseif phase == "Joining" then
		raceJoinBanner.Visible = true
		local t = payload.TimeLeft or 0
		raceJoinLbl.Text = string.format("🏁 SPEED RACE IN %ds!  (Win 💎)", math.ceil(t))
		if hasJoinedRace then
			joinRaceBtn.Text = "JOINED!"
			joinRaceBtn.BackgroundColor3 = Color3.fromRGB(55, 110, 75)
		else
			joinRaceBtn.Text = "JOIN RACE"
			joinRaceBtn.BackgroundColor3 = COLOR_GREEN
		end
	elseif phase == "JoinedAck" then
		hasJoinedRace = true
		joinRaceBtn.Text = "JOINED!"
		joinRaceBtn.BackgroundColor3 = Color3.fromRGB(55, 110, 75)
		play2D(Config.Sounds.ShopBuy, 0.7, 1.45)
	elseif phase == "Countdown" then
		raceJoinBanner.Visible = true
		joinRaceBtn.Visible = false
		raceJoinLbl.Size = UDim2.new(1, -28, 1, 0)
		raceJoinLbl.TextXAlignment = Enum.TextXAlignment.Center
		raceJoinLbl.Text = string.format("🏁 RACE STARTING IN %d...", payload.TimeLeft or 1)
		play2D(Config.Sounds.Alarm, 0.5, 1.2)
	elseif phase == "Racing" then
		raceJoinBanner.Visible = true
		joinRaceBtn.Visible = false
		raceJoinLbl.Size = UDim2.new(1, -28, 1, 0)
		raceJoinLbl.TextXAlignment = Enum.TextXAlignment.Center
		raceJoinLbl.Text = string.format("🏃 RACE LIVE!  %ds LEFT  (%d/%d Finished)", math.ceil(payload.TimeLeft or 0), payload.FinishedCount or 0, payload.RacerCount or 0)
	elseif phase == "Results" then
		raceJoinBanner.Visible = false
		joinRaceBtn.Visible = true
		raceJoinLbl.Size = UDim2.new(1, -142, 1, 0)
		raceJoinLbl.TextXAlignment = Enum.TextXAlignment.Left
		hasJoinedRace = false

		for _, c in podiumList:GetChildren() do
			if c:IsA("Frame") then
				c:Destroy()
			end
		end
		local results = payload.Results
		if typeof(results) == "table" and #results > 0 then
			for i = 1, math.min(5, #results) do
				local r = results[i]
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, 0, 0, 32)
				row.BackgroundColor3 = BG_CARD
				row.BorderSizePixel = 0
				row.ZIndex = 27
				row.Parent = podiumList
				addCorner(row, 8)
				local col = if r.Place == 1 then COLOR_GOLD elseif r.Place == 2 then Color3.fromRGB(210, 220, 235) elseif r.Place == 3 then COLOR_ORANGE else COLOR_MUTED
				addStroke(row, col, 1.2, 0.35)

				local leftLbl = Instance.new("TextLabel")
				leftLbl.BackgroundTransparency = 1
				leftLbl.Position = UDim2.fromOffset(10, 0)
				leftLbl.Size = UDim2.new(0.65, 0, 1, 0)
				leftLbl.Font = Enum.Font.FredokaOne
				leftLbl.Text = string.format("#%d  %s", r.Place, tostring(r.Name))
				leftLbl.TextSize = 15
				leftLbl.TextXAlignment = Enum.TextXAlignment.Left
				leftLbl.TextColor3 = col
				leftLbl.ZIndex = 28
				leftLbl.Parent = row

				local rightLbl = Instance.new("TextLabel")
				rightLbl.BackgroundTransparency = 1
				rightLbl.Position = UDim2.new(0.65, 0, 0, 0)
				rightLbl.Size = UDim2.new(0.35, -10, 1, 0)
				rightLbl.Font = Enum.Font.FredokaOne
				rightLbl.Text = "+" .. tostring(r.Diamonds) .. " 💎"
				rightLbl.TextSize = 15
				rightLbl.TextXAlignment = Enum.TextXAlignment.Right
				rightLbl.TextColor3 = COLOR_CYAN
				rightLbl.ZIndex = 28
				rightLbl.Parent = row
			end

			podiumBackdrop.Visible = true
			podiumScale.Scale = 0.82
			TweenService:Create(podiumScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			play2D(Config.Sounds.CashSound, 0.9, 1.55)
			task.delay(0.1, function()
				play2D(Config.Sounds.CashSound, 0.9, 2.0)
			end)
		end
	end
end)

----------------------------------------------------------------------
-- Mobile Responsive Scaling for small touch screens so nothing overlaps
if UserInputService.TouchEnabled then
	local cam = workspace.CurrentCamera
	if cam and cam.ViewportSize.X < 850 then
		for _, panel in { timerPill, rightButtons, leftPanel, jetpackRow } do
			local sc = Instance.new("UIScale")
			sc.Scale = 0.84
			sc.Parent = panel
		end
	end
end

-- Per-frame updates: Jetpack, Proximity Auto-Close, Buff Pills, Pulses
----------------------------------------------------------------------
local lastSecondTick = 0

-- Full-Backpack In-World SellZone Waypoint Beam (guides player straight to current island's SellZone!)
local sellBeaconPart = Instance.new("Part")
sellBeaconPart.Name = "FullBackpackSellBeacon"
sellBeaconPart.Anchored = true
sellBeaconPart.CanCollide = false
sellBeaconPart.CanQuery = false
sellBeaconPart.CanTouch = false
sellBeaconPart.Transparency = 1
sellBeaconPart.Size = Vector3.new(1, 1, 1)
sellBeaconPart.Parent = workspace

local sellBeaconAtt = Instance.new("Attachment")
sellBeaconAtt.Parent = sellBeaconPart

local sellBeam = Instance.new("Beam")
sellBeam.Color = ColorSequence.new(Color3.fromRGB(65, 235, 125), Color3.fromRGB(255, 220, 65))
sellBeam.Width0 = 0.55
sellBeam.Width1 = 1.05
sellBeam.FaceCamera = true
sellBeam.LightEmission = 1
sellBeam.TextureSpeed = 2.5
sellBeam.Enabled = false
sellBeam.Attachment1 = sellBeaconAtt
sellBeam.Parent = sellBeaconPart

local sellPlayerAtt: Attachment? = nil
local function attachSellBeamToChar(char: Model)
	local r = char:WaitForChild("HumanoidRootPart", 5)
	if r and r:IsA("BasePart") then
		if sellPlayerAtt then
			sellPlayerAtt:Destroy()
		end
		local a = Instance.new("Attachment")
		a.Parent = r
		sellPlayerAtt = a
		sellBeam.Attachment0 = a
	end
end
if player.Character then
	task.spawn(attachSellBeamToChar, player.Character)
end
player.CharacterAdded:Connect(attachSellBeamToChar)

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()

	-- Toggle Full-Backpack SellZone Waypoint Beam cleanly
	if isBackpackFull then
		local ch = player.Character
		local rt = ch and ch:FindFirstChild("HumanoidRootPart")
		if rt and rt:IsA("BasePart") then
			local bestOrigin = Config.Worlds[1].Origin
			local bestD = math.huge
			for _, w in Config.Worlds do
				local d = (rt.Position - w.Origin).Magnitude
				if d < bestD then
					bestD = d
					bestOrigin = w.Origin
				end
			end
			sellBeaconPart.Position = bestOrigin + Vector3.new(-32, Config.Mine.SurfaceY + 3.5, -74)
			sellBeam.Enabled = true
		else
			sellBeam.Enabled = false
		end
	elseif sellBeam.Enabled then
		sellBeam.Enabled = false
	end

	-- Smoothly rotate Live 3D Shop Preview model
	if shopBackdrop.Visible and previewPanel.Visible and previewModel and previewModel.PrimaryPart then
		previewAngle += dt * 1.4
		previewModel:PivotTo(CFrame.Angles(0, previewAngle, 0))
	end

	-- Update Dig Combo Meter bar
	local digComboAttr = player:GetAttribute("DigCombo")
	local digCombo = typeof(digComboAttr) == "number" and math.floor(digComboAttr) or 0
	local digTimeAttr = player:GetAttribute("DigComboTime")
	local digTime = typeof(digTimeAttr) == "number" and digTimeAttr or 0
	if digCombo >= 2 then
		local frac = math.clamp(1 - (now - digTime) / 2.4, 0, 1)
		comboMeterFrame.Visible = frac > 0
		comboFillBar.Size = UDim2.fromScale(frac, 1)
		local col = if digCombo >= 8 then COLOR_PINK elseif digCombo >= 4 then COLOR_GOLD else COLOR_CYAN
		comboMeterStroke.Color = col
		comboFillBar.BackgroundColor3 = col
		comboMeterLbl.TextColor3 = col
		comboMeterLbl.Text = string.format("🔥 x%d DIG COMBO!", digCombo)
	else
		comboMeterFrame.Visible = false
	end

	-- Jetpack fuel bar
	local fuel = player:GetAttribute("JetpackFuel")
	local ratio = typeof(fuel) == "number" and math.clamp(fuel, 0, 1) or 1
	local active = player:GetAttribute("JetpackActive") == true

	fuelFill.Size = UDim2.fromScale(ratio, 1)
	if ratio > 0.5 then
		fuelFill.BackgroundColor3 = COLOR_CYAN
	elseif ratio > 0.2 then
		fuelFill.BackgroundColor3 = COLOR_GOLD
	else
		fuelFill.BackgroundColor3 = COLOR_RED
	end

	fuelLabel.Text = active and "JETPACK  •  BOOSTING!" or "JETPACK  •  HOLD SPACE"
	fuelStroke.Color = active and Color3.fromRGB(255, 175, 65) or STROKE_SUBTLE

	-- Auto-close physical modals when walking away (> 18 studs) or dropping into pit
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local function checkAutoClose(pos: Vector3?)
		if not root or not root:IsA("BasePart") or root.Position.Y < Config.Mine.SurfaceY - 2 then
			closeAllModals()
		elseif pos and (root.Position - pos).Magnitude > Config.Shop.MaxOpenDistance then
			closeAllModals()
		end
	end
	if shopBackdrop.Visible then
		checkAutoClose(activeBoothPos)
	elseif rebirthBackdrop.Visible then
		checkAutoClose(activeRebirthPos)
	elseif worldBackdrop.Visible then
		checkAutoClose(activeWorldGatePos)
	end

	-- 1Hz updates: Buff Pills & Playtime Gifts
	if now - lastSecondTick >= 1 then
		lastSecondTick = now
		refreshGiftsUI()

		local boostEnd = player:GetAttribute("TempBoostEnd")
		local cashLeft = typeof(boostEnd) == "number" and (boostEnd - os.time()) or 0
		cashBoostPill.Visible = cashLeft > 0
		if cashLeft > 0 then
			cashBoostLbl.Text = "⚡ 2x CASH: " .. formatTime(cashLeft)
		end

		local digEnd = player:GetAttribute("TempDigBoostEnd")
		local digLeft = typeof(digEnd) == "number" and (digEnd - os.time()) or 0
		digBoostPill.Visible = digLeft > 0
		if digLeft > 0 then
			digBoostLbl.Text = "⚡ 2x DIG: " .. formatTime(digLeft)
		end

		local luckEnd = player:GetAttribute("TempLuckBoostEnd")
		local luckLeft = typeof(luckEnd) == "number" and (luckEnd - os.time()) or 0
		luckBoostPill.Visible = luckLeft > 0
		if luckLeft > 0 then
			luckBoostLbl.Text = "🍀 2x LUCK: " .. formatTime(luckLeft)
		end

		shieldPill.Visible = (player:GetAttribute("HasFloodShield") == true) or (player:GetAttribute("DiamondFloodShield") == true)
	end

	if isBackpackFull and fullBanner.Visible then
		fullScale.Scale = 1 + 0.04 * math.sin(now * 7)
	end
	goalPill.Visible = (not alertBanner.Visible) and (not raceJoinBanner.Visible)

	if currentPhase == "Warning" or currentPhase == "Flood" then
		local speed = currentPhase == "Flood" and 8 or 5
		local pulse = 0.5 + 0.5 * math.sin(now * speed)
		local transparency = 0.42 + (1 - pulse) * 0.45
		for _, edge in vignetteEdges do
			edge.BackgroundTransparency = transparency
		end
	else
		for _, edge in vignetteEdges do
			if edge.BackgroundTransparency < 1 then
				edge.BackgroundTransparency = 1
			end
		end
	end
end)
