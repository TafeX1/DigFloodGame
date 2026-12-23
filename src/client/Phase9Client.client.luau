-- Phase9Client
-- Lightweight Phase 9 Client UI & VFX:
-- 1) Overcharge Altar Risk-vs-Reward Modal + Active Overcharge Pill
-- 2) Fever Combo Bar (consecutive digs -> 12s Overdrive burst VFX/SFX)
-- 3) Collapsed Mine Shaft feedback popups & SFX (respects SfxMuted & HidePopups)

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

local OverchargePrompt = remotes:WaitForChild(Config.Remotes.OverchargePrompt) :: RemoteEvent
local ActivateOvercharge = remotes:WaitForChild(Config.Remotes.ActivateOvercharge) :: RemoteEvent
local OverchargeFeedback = remotes:WaitForChild(Config.Remotes.OverchargeFeedback) :: RemoteEvent
local FeverState = remotes:WaitForChild(Config.Remotes.FeverState) :: RemoteEvent
local ShaftFeedback = remotes:WaitForChild(Config.Remotes.ShaftFeedback) :: RemoteEvent

local BG_DARK = Color3.fromRGB(16, 20, 30)
local BG_CARD = Color3.fromRGB(26, 32, 46)
local COLOR_PINK = Color3.fromRGB(255, 85, 220)
local COLOR_GOLD = Color3.fromRGB(255, 205, 55)
local COLOR_CYAN = Color3.fromRGB(55, 205, 255)
local COLOR_GREEN = Color3.fromRGB(65, 225, 115)
local COLOR_RED = Color3.fromRGB(245, 70, 80)
local COLOR_TEXT = Color3.fromRGB(245, 248, 255)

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

local function spawnPopup(pos: Vector3, text: string, color: Color3)
	if player:GetAttribute("HidePopups") == true then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Position = pos
	p.Parent = Workspace
	Debris:AddItem(p, 1.4)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 50)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.Parent = p

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextScaled = true
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0
	lbl.Parent = bb

	TweenService:Create(p, TweenInfo.new(1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pos + Vector3.new(0, 5.5, 0),
	}):Play()
end

----------------------------------------------------------------------
-- ScreenGui
----------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "Phase9HUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 11
gui.Parent = playerGui

----------------------------------------------------------------------
-- 1. Overcharge Altar Modal (Risk vs Reward)
----------------------------------------------------------------------
local activeAltarPos: Vector3? = nil

local ocBackdrop = Instance.new("Frame")
ocBackdrop.Size = UDim2.fromScale(1, 1)
ocBackdrop.BackgroundColor3 = Color3.new(0, 0, 0)
ocBackdrop.BackgroundTransparency = 0.45
ocBackdrop.BorderSizePixel = 0
ocBackdrop.Visible = false
ocBackdrop.ZIndex = 20
ocBackdrop.Parent = gui

local ocModal = Instance.new("Frame")
ocModal.AnchorPoint = Vector2.new(0.5, 0.5)
ocModal.Position = UDim2.fromScale(0.5, 0.5)
ocModal.Size = UDim2.fromOffset(420, 310)
ocModal.BackgroundColor3 = BG_DARK
ocModal.BorderSizePixel = 0
ocModal.ZIndex = 21
ocModal.Parent = ocBackdrop
addCorner(ocModal, 18)
addStroke(ocModal, COLOR_PINK, 2.5)

local ocScale = Instance.new("UIScale")
ocScale.Parent = ocModal

local ocTitle = Instance.new("TextLabel")
ocTitle.BackgroundTransparency = 1
ocTitle.Position = UDim2.fromOffset(18, 12)
ocTitle.Size = UDim2.new(1, -64, 0, 32)
ocTitle.Font = Enum.Font.FredokaOne
ocTitle.Text = "⚡ OVERCHARGE ALTAR"
ocTitle.TextSize = 23
ocTitle.TextXAlignment = Enum.TextXAlignment.Left
ocTitle.TextColor3 = COLOR_PINK
ocTitle.ZIndex = 22
ocTitle.Parent = ocModal

local ocClose = Instance.new("TextButton")
ocClose.AnchorPoint = Vector2.new(1, 0)
ocClose.Position = UDim2.new(1, -12, 0, 12)
ocClose.Size = UDim2.fromOffset(34, 34)
ocClose.BackgroundColor3 = Color3.fromRGB(60, 35, 45)
ocClose.BorderSizePixel = 0
ocClose.Font = Enum.Font.FredokaOne
ocClose.Text = "X"
ocClose.TextSize = 18
ocClose.TextColor3 = Color3.new(1, 1, 1)
ocClose.ZIndex = 22
ocClose.Parent = ocModal
addCorner(ocClose, 9)

local ocDesc = Instance.new("TextLabel")
ocDesc.BackgroundTransparency = 1
ocDesc.Position = UDim2.fromOffset(18, 48)
ocDesc.Size = UDim2.new(1, -36, 0, 48)
ocDesc.Font = Enum.Font.GothamBold
ocDesc.Text = "Supercharge your mined ore value by 2x or 3x for 90 seconds!\n⚠️ RISK: Sell BEFORE Flood Surge peaks or lose 75% unbanked ore (Diamond Flood Shield blocks penalty!)."
ocDesc.TextWrapped = true
ocDesc.TextSize = 12
ocDesc.TextXAlignment = Enum.TextXAlignment.Left
ocDesc.TextColor3 = Color3.fromRGB(255, 215, 165)
ocDesc.ZIndex = 22
ocDesc.Parent = ocModal

local btn2x = Instance.new("TextButton")
btn2x.Position = UDim2.fromOffset(18, 108)
btn2x.Size = UDim2.new(1, -36, 0, 60)
btn2x.BackgroundColor3 = BG_CARD
btn2x.BorderSizePixel = 0
btn2x.Font = Enum.Font.FredokaOne
btn2x.Text = "⚡ 2x ORE OVERCHARGE (90s)  •  350 Coins"
btn2x.TextSize = 16
btn2x.TextColor3 = COLOR_GOLD
btn2x.ZIndex = 22
btn2x.Parent = ocModal
addCorner(btn2x, 12)
addStroke(btn2x, COLOR_GOLD, 1.8)

local btn3x = Instance.new("TextButton")
btn3x.Position = UDim2.fromOffset(18, 180)
btn3x.Size = UDim2.new(1, -36, 0, 60)
btn3x.BackgroundColor3 = BG_CARD
btn3x.BorderSizePixel = 0
btn3x.Font = Enum.Font.FredokaOne
btn3x.Text = string.format("🔥 3x ORE OVERCHARGE (90s)  •  %d 💎", Config.Overcharge.Diamond3xCost)
btn3x.TextSize = 16
btn3x.TextColor3 = COLOR_CYAN
btn3x.ZIndex = 22
btn3x.Parent = ocModal
addCorner(btn3x, 12)
addStroke(btn3x, COLOR_CYAN, 1.8)

local ocStatus = Instance.new("TextLabel")
ocStatus.BackgroundTransparency = 1
ocStatus.AnchorPoint = Vector2.new(0.5, 1)
ocStatus.Position = UDim2.new(0.5, 0, 1, -14)
ocStatus.Size = UDim2.new(1, -32, 0, 26)
ocStatus.Font = Enum.Font.GothamBold
ocStatus.Text = "Walk away anytime to close."
ocStatus.TextSize = 12
ocStatus.TextColor3 = COLOR_TEXT
ocStatus.ZIndex = 22
ocStatus.Parent = ocModal

ocClose.MouseButton1Click:Connect(function()
	ocBackdrop.Visible = false
	activeAltarPos = nil
end)
btn2x.MouseButton1Click:Connect(function()
	ActivateOvercharge:FireServer("Cash2x")
end)
btn3x.MouseButton1Click:Connect(function()
	ActivateOvercharge:FireServer("Diamond3x")
end)

-- Active Overcharge Status Pill (bottom-left cleanly above Cash/Backpack panel — never crowds top banners!)
local ocPill = Instance.new("Frame")
ocPill.AnchorPoint = Vector2.new(0, 1)
ocPill.Position = UDim2.new(0, 16, 1, -148)
ocPill.Size = UDim2.fromOffset(240, 28)
ocPill.BackgroundColor3 = Color3.fromRGB(48, 18, 52)
ocPill.BorderSizePixel = 0
ocPill.Visible = false
ocPill.Parent = gui
addCorner(ocPill, 10)
addStroke(ocPill, COLOR_PINK, 1.6)

local ocPillLbl = Instance.new("TextLabel")
ocPillLbl.BackgroundTransparency = 1
ocPillLbl.Size = UDim2.fromScale(1, 1)
ocPillLbl.Font = Enum.Font.FredokaOne
ocPillLbl.Text = "⚡ 2x OVERCHARGE • 90s"
ocPillLbl.TextSize = 13
ocPillLbl.TextColor3 = COLOR_PINK
ocPillLbl.Parent = ocPill

----------------------------------------------------------------------
-- 2. Fever Combo Bar (Bottom-Center above Dig Combo & Jetpack)
----------------------------------------------------------------------
local feverFrame = Instance.new("Frame")
feverFrame.Name = "FeverComboBar"
feverFrame.AnchorPoint = Vector2.new(0.5, 1)
feverFrame.Position = UDim2.new(0.5, 0, 1, -108)
feverFrame.Size = UDim2.fromOffset(260, 32)
feverFrame.BackgroundColor3 = BG_DARK
feverFrame.BackgroundTransparency = 0.08
feverFrame.BorderSizePixel = 0
feverFrame.Visible = false
feverFrame.Parent = gui
addCorner(feverFrame, 12)
local feverStroke = addStroke(feverFrame, COLOR_GOLD, 1.8)

local feverLbl = Instance.new("TextLabel")
feverLbl.BackgroundTransparency = 1
feverLbl.Position = UDim2.fromOffset(8, 2)
feverLbl.Size = UDim2.new(1, -16, 0, 16)
feverLbl.Font = Enum.Font.FredokaOne
feverLbl.Text = "🔥 FEVER COMBO 0 / 25"
feverLbl.TextSize = 13
feverLbl.TextColor3 = COLOR_GOLD
feverLbl.Parent = feverFrame

local feverTrack = Instance.new("Frame")
feverTrack.Position = UDim2.fromOffset(8, 21)
feverTrack.Size = UDim2.new(1, -16, 0, 6)
feverTrack.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
feverTrack.BorderSizePixel = 0
feverTrack.ClipsDescendants = true
feverTrack.Parent = feverFrame
addCorner(feverTrack, 3)

local feverFill = Instance.new("Frame")
feverFill.Size = UDim2.fromScale(0, 1)
feverFill.BackgroundColor3 = COLOR_GOLD
feverFill.BorderSizePixel = 0
feverFill.Parent = feverTrack
addCorner(feverFill, 3)

local curFeverCharge = 0
local curFeverMax = Config.Fever.MaxCharge
local curOverdriveEnd = 0

----------------------------------------------------------------------
-- Remote Listeners
----------------------------------------------------------------------
OverchargePrompt.OnClientEvent:Connect(function(open: boolean, padPos: any, worldId: any)
	if not open then
		return
	end
	local wid = typeof(worldId) == "number" and worldId or 1
	local wDef = Config.GetWorld(wid)
	local cashCost = math.max(Config.Overcharge.Cash2xBaseCost, math.round(Config.Overcharge.Cash2xBaseCost * wDef.ValueMult))
	btn2x.Text = string.format("⚡ 2x ORE OVERCHARGE (90s)  •  %d %s", cashCost, wDef.CurrencyIcon)
	ocStatus.Text = "Choose your Overcharge tier — sell before Flood peaks!"
	ocStatus.TextColor3 = COLOR_TEXT
	activeAltarPos = typeof(padPos) == "Vector3" and padPos or nil
	ocBackdrop.Visible = true
	ocScale.Scale = 0.85
	TweenService:Create(ocScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end)

OverchargeFeedback.OnClientEvent:Connect(function(ok: boolean, msg: string)
	ocStatus.Text = msg
	ocStatus.TextColor3 = ok and COLOR_GREEN or COLOR_RED
	play2D(ok and Config.Sounds.CrystalChime or Config.Sounds.Hit, ok and 0.65 or 0.4, ok and 1.65 or 0.6)
	if ok then
		task.delay(0.8, function()
			ocBackdrop.Visible = false
			activeAltarPos = nil
		end)
	end
end)

FeverState.OnClientEvent:Connect(function(charge: number, maxCharge: number, overdriveEnd: number, triggered: boolean)
	curFeverCharge = charge
	curFeverMax = math.max(1, maxCharge)
	curOverdriveEnd = overdriveEnd
	if triggered then
		play2D(Config.Sounds.CrystalChime, 0.7, 1.5)
		task.delay(0.08, function() play2D(Config.Sounds.CrystalChime, 0.75, 1.95) end)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			spawnPopup(root.Position + Vector3.new(0, 4.5, 0), "⚡ FEVER OVERDRIVE! 1.45x SPEED!", COLOR_PINK)
		end
	end
end)

ShaftFeedback.OnClientEvent:Connect(function(kind: string, pos: any, msg: string)
	local p = typeof(pos) == "Vector3" and pos or Vector3.zero
	if kind == "CrystalClaimed" then
		play2D(Config.Sounds.CrystalChime, 0.7, 1.4)
		task.delay(0.09, function() play2D(Config.Sounds.CrystalChime, 0.75, 1.9) end)
		spawnPopup(p + Vector3.new(0, 3, 0), msg, COLOR_CYAN)
	elseif kind == "ShaftOpened" then
		play2D(Config.Sounds.Break, 0.65, 0.85)
		spawnPopup(p + Vector3.new(0, 3, 0), msg, COLOR_GOLD)
	elseif kind == "Cooldown" then
		play2D(Config.Sounds.Hit, 0.35, 0.65)
		spawnPopup(p + Vector3.new(0, 2.5, 0), msg, COLOR_RED)
	else
		play2D(Config.Sounds.StoneTap, 0.3, 0.95 + math.random() * 0.15)
		spawnPopup(p + Vector3.new(0, 2, 0), msg, COLOR_TEXT)
	end
end)

----------------------------------------------------------------------
-- Per-Frame Updates: Altar Auto-Close, Overcharge Pill & Fever Bar
----------------------------------------------------------------------
RunService.RenderStepped:Connect(function()
	local nowT = os.time()

	if ocBackdrop.Visible and activeAltarPos then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or (root.Position - activeAltarPos).Magnitude > Config.Shop.MaxOpenDistance then
			ocBackdrop.Visible = false
			activeAltarPos = nil
		end
	end

	local ocEnd = player:GetAttribute("OverchargeEnd")
	local ocMult = player:GetAttribute("OverchargeMult")
	local ocLeft = typeof(ocEnd) == "number" and (ocEnd - nowT) or 0
	if ocLeft > 0 then
		ocPill.Visible = true
		ocPillLbl.Text = string.format("⚡ %gx OVERCHARGE  •  %ds  (SELL SAFE!)", typeof(ocMult) == "number" and ocMult or 2, ocLeft)
	else
		ocPill.Visible = false
	end

	local odLeft = curOverdriveEnd - nowT
	if odLeft > 0 then
		feverFrame.Visible = true
		feverStroke.Color = COLOR_PINK
		feverFill.BackgroundColor3 = COLOR_PINK
		feverLbl.TextColor3 = COLOR_PINK
		feverLbl.Text = string.format("⚡ FEVER OVERDRIVE! 1.45x SPEED (%ds)", odLeft)
		feverFill.Size = UDim2.fromScale(math.clamp(odLeft / Config.Fever.OverdriveDuration, 0, 1), 1)
	elseif curFeverCharge > 0 then
		feverFrame.Visible = true
		feverStroke.Color = COLOR_GOLD
		feverFill.BackgroundColor3 = COLOR_GOLD
		feverLbl.TextColor3 = COLOR_GOLD
		feverLbl.Text = string.format("🔥 FEVER COMBO  %d / %d", curFeverCharge, curFeverMax)
		feverFill.Size = UDim2.fromScale(math.clamp(curFeverCharge / curFeverMax, 0, 1), 1)
	else
		feverFrame.Visible = false
	end
end)
