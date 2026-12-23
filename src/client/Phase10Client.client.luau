-- Phase10Client
-- 1) Artifact Museum / Collection Book Drawer (shows 8 discoverable relics + live stacked bonuses)
-- 2) Rescue Rope UI (Distress button when trapped in rising flood + Hero Rescue prompt for surface players)
-- 3) Drop Party Celebration FX & Low VFX aura/beam dimming (respects SfxMuted, HidePopups & LowVFX)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)

local ArtifactUnlocked = remotes:WaitForChild(Config.Remotes.ArtifactUnlocked) :: RemoteEvent
local SendDistress = remotes:WaitForChild(Config.Remotes.SendDistress) :: RemoteEvent
local RescuePlayer = remotes:WaitForChild(Config.Remotes.RescuePlayer) :: RemoteEvent
local DistressSync = remotes:WaitForChild(Config.Remotes.DistressSync) :: RemoteEvent
local DropPartyFX = remotes:WaitForChild(Config.Remotes.DropPartyFX) :: RemoteEvent

local BG_DARK = Color3.fromRGB(16, 20, 30)
local BG_CARD = Color3.fromRGB(26, 32, 46)
local STROKE_SUBTLE = Color3.fromRGB(65, 80, 110)
local COLOR_GOLD = Color3.fromRGB(255, 205, 55)
local COLOR_CYAN = Color3.fromRGB(55, 205, 255)
local COLOR_GREEN = Color3.fromRGB(65, 225, 115)
local COLOR_RED = Color3.fromRGB(245, 70, 80)
local COLOR_TEXT = Color3.fromRGB(245, 248, 255)
local COLOR_MUTED = Color3.fromRGB(155, 165, 185)

local function play2D(soundId: string, vol: number, pitch: number)
	if player:GetAttribute("SfxMuted") == true then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = vol
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

local function addCorner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function addStroke(p: Instance, col: Color3, thick: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end

local gui = Instance.new("ScreenGui")
gui.Name = "Phase10HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 12
gui.Parent = playerGui

----------------------------------------------------------------------
-- 1. Artifact Museum / Collection Book Button & Modal
----------------------------------------------------------------------
local museumBtn = Instance.new("TextButton")
museumBtn.Name = "ArtifactsBtn"
museumBtn.AnchorPoint = Vector2.new(1, 0)
museumBtn.Position = UDim2.new(1, -16, 0, 214)
museumBtn.Size = UDim2.fromOffset(104, 34)
museumBtn.BackgroundColor3 = BG_DARK
museumBtn.BackgroundTransparency = 0.08
museumBtn.BorderSizePixel = 0
museumBtn.Font = Enum.Font.FredokaOne
museumBtn.Text = "🏺 RELICS"
museumBtn.TextSize = 14
museumBtn.TextColor3 = COLOR_GOLD
museumBtn.Parent = gui
addCorner(museumBtn, 10)
addStroke(museumBtn, COLOR_GOLD, 1.8)

local museumBackdrop = Instance.new("Frame")
museumBackdrop.Size = UDim2.fromScale(1, 1)
museumBackdrop.BackgroundColor3 = Color3.new(0, 0, 0)
museumBackdrop.BackgroundTransparency = 0.45
museumBackdrop.BorderSizePixel = 0
museumBackdrop.Visible = false
museumBackdrop.ZIndex = 22
museumBackdrop.Parent = gui

local museumModal = Instance.new("Frame")
museumModal.AnchorPoint = Vector2.new(0.5, 0.5)
museumModal.Position = UDim2.fromScale(0.5, 0.5)
museumModal.Size = UDim2.fromOffset(520, 480)
museumModal.BackgroundColor3 = BG_DARK
museumModal.BorderSizePixel = 0
museumModal.ZIndex = 23
museumModal.Parent = museumBackdrop
addCorner(museumModal, 18)
addStroke(museumModal, COLOR_GOLD, 2.4)

local museumScale = Instance.new("UIScale")
museumScale.Parent = museumModal

local museumTitle = Instance.new("TextLabel")
museumTitle.BackgroundTransparency = 1
museumTitle.Position = UDim2.fromOffset(18, 12)
museumTitle.Size = UDim2.new(1, -64, 0, 32)
museumTitle.Font = Enum.Font.FredokaOne
museumTitle.Text = "🏺 ARTIFACT MUSEUM (0 / 8)"
museumTitle.TextSize = 22
museumTitle.TextXAlignment = Enum.TextXAlignment.Left
museumTitle.TextColor3 = COLOR_GOLD
museumTitle.ZIndex = 24
museumTitle.Parent = museumModal

local museumClose = Instance.new("TextButton")
museumClose.AnchorPoint = Vector2.new(1, 0)
museumClose.Position = UDim2.new(1, -12, 0, 12)
museumClose.Size = UDim2.fromOffset(34, 34)
museumClose.BackgroundColor3 = Color3.fromRGB(60, 35, 45)
museumClose.BorderSizePixel = 0
museumClose.Font = Enum.Font.FredokaOne
museumClose.Text = "X"
museumClose.TextSize = 18
museumClose.TextColor3 = Color3.new(1, 1, 1)
museumClose.ZIndex = 24
museumClose.Parent = museumModal
addCorner(museumClose, 9)

local museumBonusLbl = Instance.new("TextLabel")
museumBonusLbl.BackgroundTransparency = 1
museumBonusLbl.Position = UDim2.fromOffset(18, 46)
museumBonusLbl.Size = UDim2.new(1, -36, 0, 22)
museumBonusLbl.Font = Enum.Font.GothamBold
museumBonusLbl.Text = "Active Permanent Bonuses: +0% Sell • +0% Dig Speed • +0% Luck"
museumBonusLbl.TextSize = 12
museumBonusLbl.TextXAlignment = Enum.TextXAlignment.Left
museumBonusLbl.TextColor3 = COLOR_CYAN
museumBonusLbl.ZIndex = 24
museumBonusLbl.Parent = museumModal

local museumScroll = Instance.new("ScrollingFrame")
museumScroll.Position = UDim2.fromOffset(16, 76)
museumScroll.Size = UDim2.new(1, -32, 1, -92)
museumScroll.BackgroundTransparency = 1
museumScroll.BorderSizePixel = 0
museumScroll.ScrollBarThickness = 6
museumScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
museumScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
museumScroll.ZIndex = 24
museumScroll.Parent = museumModal

local mLayout = Instance.new("UIListLayout")
mLayout.Padding = UDim.new(0, 8)
mLayout.Parent = museumScroll

type RelicCard = {
	Def: Config.ArtifactDef,
	Stroke: UIStroke,
	NameLbl: TextLabel,
	SubLbl: TextLabel,
	StatusLbl: TextLabel,
}
local relicCards: { RelicCard } = {}

for i, a in Config.Artifacts do
	local row = Instance.new("Frame")
	row.LayoutOrder = i
	row.Size = UDim2.new(1, -6, 0, 56)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 24
	row.Parent = museumScroll
	addCorner(row, 11)
	local st = addStroke(row, STROKE_SUBTLE, 1.4)

	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(10, 8)
	icon.Size = UDim2.fromOffset(40, 40)
	icon.Font = Enum.Font.FredokaOne
	icon.Text = a.Icon
	icon.TextSize = 26
	icon.ZIndex = 25
	icon.Parent = row

	local nLbl = Instance.new("TextLabel")
	nLbl.BackgroundTransparency = 1
	nLbl.Position = UDim2.fromOffset(58, 6)
	nLbl.Size = UDim2.new(1, -170, 0, 22)
	nLbl.Font = Enum.Font.FredokaOne
	nLbl.Text = "???"
	nLbl.TextSize = 16
	nLbl.TextXAlignment = Enum.TextXAlignment.Left
	nLbl.TextColor3 = COLOR_MUTED
	nLbl.ZIndex = 25
	nLbl.Parent = row

	local sLbl = Instance.new("TextLabel")
	sLbl.BackgroundTransparency = 1
	sLbl.Position = UDim2.fromOffset(58, 29)
	sLbl.Size = UDim2.new(1, -170, 0, 18)
	sLbl.Font = Enum.Font.GothamBold
	sLbl.Text = "Drops from: " .. a.SourceLabel
	sLbl.TextSize = 11
	sLbl.TextXAlignment = Enum.TextXAlignment.Left
	sLbl.TextColor3 = COLOR_MUTED
	sLbl.ZIndex = 25
	sLbl.Parent = row

	local stLbl = Instance.new("TextLabel")
	stLbl.BackgroundTransparency = 1
	stLbl.AnchorPoint = Vector2.new(1, 0.5)
	stLbl.Position = UDim2.new(1, -12, 0.5, 0)
	stLbl.Size = UDim2.fromOffset(104, 28)
	stLbl.Font = Enum.Font.FredokaOne
	stLbl.Text = "LOCKED"
	stLbl.TextSize = 13
	stLbl.TextXAlignment = Enum.TextXAlignment.Right
	stLbl.TextColor3 = COLOR_MUTED
	stLbl.ZIndex = 25
	stLbl.Parent = row

	table.insert(relicCards, { Def = a, Stroke = st, NameLbl = nLbl, SubLbl = sLbl, StatusLbl = stLbl })
end

local function refreshMuseum()
	local raw = player:GetAttribute("UnlockedArtifacts")
	local csv = typeof(raw) == "string" and raw or ""
	local owned: { [string]: boolean } = {}
	local count = 0
	for tok in string.gmatch(csv, "[^,]+") do
		if not owned[tok] and Config.GetArtifact(tok) then
			owned[tok] = true
			count += 1
		end
	end
	local sellB, digB, luckB = Config.ComputeArtifactBonuses(csv)
	museumTitle.Text = string.format("🏺 ARTIFACT MUSEUM (%d / %d)", count, #Config.Artifacts)
	museumBtn.Text = string.format("🏺 %d/%d", count, #Config.Artifacts)
	museumBonusLbl.Text = string.format(
		"Active Permanent Bonuses: +%d%% Sell  •  +%d%% Dig Speed  •  +%d%% Luck",
		math.round(sellB * 100),
		math.round(digB * 100),
		math.round(luckB * 100)
	)
	for _, c in relicCards do
		if owned[c.Def.Id] then
			c.Stroke.Color = c.Def.Color
			c.NameLbl.Text = c.Def.Name
			c.NameLbl.TextColor3 = c.Def.Color
			c.SubLbl.Text = c.Def.BonusLabel .. "  (" .. c.Def.SourceLabel .. ")"
			c.SubLbl.TextColor3 = COLOR_TEXT
			c.StatusLbl.Text = "UNLOCKED ✓"
			c.StatusLbl.TextColor3 = COLOR_GREEN
		else
			c.Stroke.Color = STROKE_SUBTLE
			c.NameLbl.Text = "??? (" .. c.Def.SourceLabel .. ")"
			c.NameLbl.TextColor3 = COLOR_MUTED
			c.SubLbl.Text = "Bonus: " .. c.Def.BonusLabel
			c.SubLbl.TextColor3 = COLOR_MUTED
			c.StatusLbl.Text = "LOCKED"
			c.StatusLbl.TextColor3 = COLOR_MUTED
		end
	end
end

museumBtn.MouseButton1Click:Connect(function()
	if museumBackdrop.Visible then
		museumBackdrop.Visible = false
	else
		refreshMuseum()
		museumBackdrop.Visible = true
		museumScale.Scale = 0.85
		TweenService:Create(museumScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end)
museumClose.MouseButton1Click:Connect(function()
	museumBackdrop.Visible = false
end)
player:GetAttributeChangedSignal("UnlockedArtifacts"):Connect(refreshMuseum)
refreshMuseum()

-- Relic Discovery Toast Banner (bottom-right corner — never overlaps top banners or modals)
local relicToast = Instance.new("Frame")
relicToast.AnchorPoint = Vector2.new(1, 1)
relicToast.Position = UDim2.new(1, -16, 1, -18)
relicToast.Size = UDim2.fromOffset(330, 52)
relicToast.BackgroundColor3 = BG_DARK
relicToast.BorderSizePixel = 0
relicToast.Visible = false
relicToast.ZIndex = 30
relicToast.Parent = gui
addCorner(relicToast, 14)
local relicToastStroke = addStroke(relicToast, COLOR_GOLD, 2.2)

local relicToastLbl = Instance.new("TextLabel")
relicToastLbl.BackgroundTransparency = 1
relicToastLbl.Size = UDim2.new(1, -20, 1, 0)
relicToastLbl.Position = UDim2.fromOffset(10, 0)
relicToastLbl.Font = Enum.Font.FredokaOne
relicToastLbl.Text = ""
relicToastLbl.TextScaled = true
relicToastLbl.TextColor3 = COLOR_GOLD
relicToastLbl.ZIndex = 31
relicToastLbl.Parent = relicToast

ArtifactUnlocked.OnClientEvent:Connect(function(id: string)
	local def = Config.GetArtifact(id)
	if not def then
		return
	end
	refreshMuseum()
	play2D(Config.Sounds.CrystalChime, 0.75, 1.35)
	task.delay(0.1, function() play2D(Config.Sounds.CrystalChime, 0.8, 1.85) end)
	relicToastStroke.Color = def.Color
	relicToastLbl.TextColor3 = def.Color
	relicToastLbl.Text = string.format("%s RELIC FOUND: %s (%s)!", def.Icon, def.Name, def.BonusLabel)
	relicToast.Visible = true
	task.delay(3.5, function()
		relicToast.Visible = false
	end)
end)

----------------------------------------------------------------------
-- 2. Rescue Rope Social UI (Distress Button + Hero Rescue Prompt)
----------------------------------------------------------------------
local distressBtn = Instance.new("TextButton")
distressBtn.Name = "DistressRopeBtn"
distressBtn.AnchorPoint = Vector2.new(0.5, 1)
distressBtn.Position = UDim2.new(0.5, 0, 1, -152)
distressBtn.Size = UDim2.fromOffset(230, 40)
distressBtn.BackgroundColor3 = COLOR_RED
distressBtn.BorderSizePixel = 0
distressBtn.Font = Enum.Font.FredokaOne
distressBtn.Text = "🆘 SEND RESCUE SIGNAL!"
distressBtn.TextSize = 15
distressBtn.TextColor3 = Color3.new(1, 1, 1)
distressBtn.Visible = false
distressBtn.Parent = gui
addCorner(distressBtn, 12)
addStroke(distressBtn, Color3.fromRGB(255, 180, 180), 2)

local lastClientDistress = 0
distressBtn.MouseButton1Click:Connect(function()
	local now = os.clock()
	if now - lastClientDistress < Config.Rescue.DistressCooldown then
		return
	end
	lastClientDistress = now
	SendDistress:FireServer()
	play2D(Config.Sounds.Alarm, 0.5, 1.6)
end)

local rescuePromptBtn = Instance.new("TextButton")
rescuePromptBtn.Name = "RescueHeroBtn"
rescuePromptBtn.AnchorPoint = Vector2.new(0.5, 1)
rescuePromptBtn.Position = UDim2.new(0.5, 0, 1, -196)
rescuePromptBtn.Size = UDim2.fromOffset(310, 42)
rescuePromptBtn.BackgroundColor3 = COLOR_GREEN
rescuePromptBtn.BorderSizePixel = 0
rescuePromptBtn.Font = Enum.Font.FredokaOne
rescuePromptBtn.Text = "🪢 PULL PLAYER TO SAFETY! (+4 💎)"
rescuePromptBtn.TextSize = 15
rescuePromptBtn.TextColor3 = Color3.new(1, 1, 1)
rescuePromptBtn.Visible = false
rescuePromptBtn.Parent = gui
addCorner(rescuePromptBtn, 12)
addStroke(rescuePromptBtn, Color3.fromRGB(185, 255, 200), 2)

local activeRescueTargetId: number? = nil
DistressSync.OnClientEvent:Connect(function(list: any)
	activeRescueTargetId = nil
	if typeof(list) == "table" then
		for _, entry in list do
			if typeof(entry) == "table" and entry.UserId ~= player.UserId then
				activeRescueTargetId = entry.UserId
				rescuePromptBtn.Text = string.format("🪢 RESCUE %s! (+%d 💎)", tostring(entry.Name), Config.Rescue.RescuerDiamonds)
				break
			end
		end
	end
	rescuePromptBtn.Visible = activeRescueTargetId ~= nil
end)

rescuePromptBtn.MouseButton1Click:Connect(function()
	if activeRescueTargetId then
		RescuePlayer:FireServer(activeRescueTargetId)
		play2D(Config.Sounds.CashSound, 0.7, 1.65)
		rescuePromptBtn.Visible = false
	end
end)

----------------------------------------------------------------------
-- 3. Drop Party FX & Low VFX Mode Application
----------------------------------------------------------------------
DropPartyFX.OnClientEvent:Connect(function(centerPos: any)
	play2D(Config.Sounds.CrystalChime, 0.7, 1.35)
	task.delay(0.1, function() play2D(Config.Sounds.CrystalChime, 0.75, 1.8) end)
	if player:GetAttribute("LowVFX") == true or typeof(centerPos) ~= "Vector3" then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = centerPos
	holder.Parent = Workspace
	Debris:AddItem(holder, 2)

	local em = Instance.new("ParticleEmitter")
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(COLOR_GOLD, COLOR_CYAN)
	em.LightEmission = 1
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	em.Lifetime = NumberRange.new(0.8, 1.4)
	em.Speed = NumberRange.new(18, 36)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Rate = 0
	em.Parent = holder
	em:Emit(60)
end)

local function applyLowVFXState()
	local isLow = player:GetAttribute("LowVFX") == true
	local beacon = Workspace:FindFirstChild("FullBackpackSellBeacon")
	local beam = beacon and beacon:FindFirstChildOfClass("Beam")
	if beam then
		beam.Width0 = isLow and 0.25 or 0.55
		beam.Width1 = isLow and 0.45 or 1.05
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		for _, ch in root:GetChildren() do
			if ch:IsA("ParticleEmitter") then
				ch.Enabled = not isLow
			end
		end
	end
end

player:GetAttributeChangedSignal("LowVFX"):Connect(applyLowVFXState)
player:GetAttributeChangedSignal("DataLoaded"):Connect(applyLowVFXState)
player.CharacterAdded:Connect(function()
	task.wait(0.6)
	applyLowVFXState()
end)
task.defer(applyLowVFXState)

RunService.RenderStepped:Connect(function()
	local phase = ReplicatedStorage:GetAttribute("FloodPhase")
	local inFlood = (phase == "Warning" or phase == "Flood")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local deepInPit = root and root:IsA("BasePart") and root.Position.Y < Config.Mine.SurfaceY - 6
	local offCd = (os.clock() - lastClientDistress) >= Config.Rescue.DistressCooldown
	distressBtn.Visible = inFlood and deepInPit and offCd
end)
