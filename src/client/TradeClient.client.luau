-- TradeClient
-- Clean modern UI for Secure Pet Trading (SFX only, no music):
-- Top-right TRADE button, Player List Modal with Trade Requests ON/OFF toggle,
-- Incoming Request Toast (ACCEPT/DECLINE), and Two-Sided Trade Modal showing
-- rarity, $/sec, Sell/Speed/Dig Diamond upgrade levels, READY toggle & 3-second countdown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)
local TradeRequest = remotes:WaitForChild(Config.Remotes.TradeRequest) :: RemoteEvent
local TradeAction = remotes:WaitForChild(Config.Remotes.TradeAction) :: RemoteEvent
local TradeSync = remotes:WaitForChild(Config.Remotes.TradeSync) :: RemoteEvent

----------------------------------------------------------------------
-- Unified Palette & Helpers
----------------------------------------------------------------------
local BG_DARK = Color3.fromRGB(16, 20, 30)
local BG_CARD = Color3.fromRGB(26, 32, 46)
local COLOR_GREEN = Color3.fromRGB(65, 225, 115)
local COLOR_GOLD = Color3.fromRGB(255, 205, 55)
local COLOR_CYAN = Color3.fromRGB(55, 185, 255)
local COLOR_TEAL = Color3.fromRGB(55, 220, 165)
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

local function play2D(soundId: string, volume: number, speed: number)
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.PlaybackSpeed = speed
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 3)
end

----------------------------------------------------------------------
-- ScreenGui & Top-Right TRADE Button (aligned under GIFTS, QUESTS, PETS)
----------------------------------------------------------------------
local tradeGui = Instance.new("ScreenGui")
tradeGui.Name = "TradeSystemHUD"
tradeGui.ResetOnSpawn = false
tradeGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
tradeGui.DisplayOrder = 4
tradeGui.Parent = playerGui

local tradeBtn = Instance.new("TextButton")
tradeBtn.Name = "TradeButton"
tradeBtn.AnchorPoint = Vector2.new(1, 0)
tradeBtn.Position = UDim2.new(1, -16, 0, 164)
tradeBtn.Size = UDim2.fromOffset(118, 42)
tradeBtn.BackgroundColor3 = BG_DARK
tradeBtn.BackgroundTransparency = 0.1
tradeBtn.BorderSizePixel = 0
tradeBtn.Font = Enum.Font.FredokaOne
tradeBtn.Text = "TRADE"
tradeBtn.TextSize = 18
tradeBtn.TextColor3 = COLOR_TEAL
tradeBtn.Parent = tradeGui
addCorner(tradeBtn, 12)
addStroke(tradeBtn, COLOR_TEAL, 2, 0.2)

----------------------------------------------------------------------
-- Toast Banner (Notices & Results)
----------------------------------------------------------------------
local toastFrame = Instance.new("Frame")
toastFrame.AnchorPoint = Vector2.new(0.5, 0)
toastFrame.Position = UDim2.new(0.5, 0, 0, 124)
toastFrame.Size = UDim2.fromOffset(360, 42)
toastFrame.BackgroundColor3 = BG_DARK
toastFrame.BackgroundTransparency = 0.06
toastFrame.BorderSizePixel = 0
toastFrame.Visible = false
toastFrame.ZIndex = 40
toastFrame.Parent = tradeGui
addCorner(toastFrame, 12)
local toastStroke = addStroke(toastFrame, COLOR_TEAL, 2, 0.1)

local toastLbl = Instance.new("TextLabel")
toastLbl.BackgroundTransparency = 1
toastLbl.Size = UDim2.new(1, -20, 1, 0)
toastLbl.Position = UDim2.fromOffset(10, 0)
toastLbl.Font = Enum.Font.FredokaOne
toastLbl.Text = ""
toastLbl.TextSize = 16
toastLbl.TextColor3 = COLOR_TEXT
toastLbl.ZIndex = 41
toastLbl.Parent = toastFrame

local toastToken = 0
local function showToast(text: string, color: Color3)
	toastToken += 1
	local tok = toastToken
	toastLbl.Text = text
	toastLbl.TextColor3 = color
	toastStroke.Color = color
	toastFrame.Visible = true
	task.delay(3.0, function()
		if toastToken == tok then
			toastFrame.Visible = false
		end
	end)
end

----------------------------------------------------------------------
-- Incoming Trade Request Popup
----------------------------------------------------------------------
local incomingCard = Instance.new("Frame")
incomingCard.AnchorPoint = Vector2.new(1, 1)
incomingCard.Position = UDim2.new(1, -16, 1, -18)
incomingCard.Size = UDim2.fromOffset(300, 102)
incomingCard.BackgroundColor3 = BG_DARK
incomingCard.BackgroundTransparency = 0.04
incomingCard.BorderSizePixel = 0
incomingCard.Visible = false
incomingCard.ZIndex = 35
incomingCard.Parent = tradeGui
addCorner(incomingCard, 14)
addStroke(incomingCard, COLOR_TEAL, 2, 0.1)

local incomingLbl = Instance.new("TextLabel")
incomingLbl.BackgroundTransparency = 1
incomingLbl.Position = UDim2.fromOffset(14, 10)
incomingLbl.Size = UDim2.new(1, -28, 0, 36)
incomingLbl.Font = Enum.Font.FredokaOne
incomingLbl.Text = "Player wants to trade!"
incomingLbl.TextWrapped = true
incomingLbl.TextSize = 16
incomingLbl.TextColor3 = COLOR_TEXT
incomingLbl.ZIndex = 36
incomingLbl.Parent = incomingCard

local acceptBtn = Instance.new("TextButton")
acceptBtn.Position = UDim2.fromOffset(14, 54)
acceptBtn.Size = UDim2.new(0.5, -18, 0, 36)
acceptBtn.BackgroundColor3 = COLOR_GREEN
acceptBtn.BorderSizePixel = 0
acceptBtn.Font = Enum.Font.FredokaOne
acceptBtn.Text = "ACCEPT"
acceptBtn.TextSize = 15
acceptBtn.TextColor3 = Color3.new(1, 1, 1)
acceptBtn.ZIndex = 36
acceptBtn.Parent = incomingCard
addCorner(acceptBtn, 9)

local declineBtn = Instance.new("TextButton")
declineBtn.AnchorPoint = Vector2.new(1, 0)
declineBtn.Position = UDim2.new(1, -14, 0, 54)
declineBtn.Size = UDim2.new(0.5, -18, 0, 36)
declineBtn.BackgroundColor3 = COLOR_RED
declineBtn.BorderSizePixel = 0
declineBtn.Font = Enum.Font.FredokaOne
declineBtn.Text = "DECLINE"
declineBtn.TextSize = 15
declineBtn.TextColor3 = Color3.new(1, 1, 1)
declineBtn.ZIndex = 36
declineBtn.Parent = incomingCard
addCorner(declineBtn, 9)

local pendingFromUserId: number? = nil

acceptBtn.MouseButton1Click:Connect(function()
	if pendingFromUserId then
		TradeRequest:FireServer("Accept", pendingFromUserId)
		pendingFromUserId = nil
		incomingCard.Visible = false
	end
end)

declineBtn.MouseButton1Click:Connect(function()
	if pendingFromUserId then
		TradeRequest:FireServer("Decline", pendingFromUserId)
		pendingFromUserId = nil
		incomingCard.Visible = false
	end
end)

----------------------------------------------------------------------
-- 1. Player List Modal (Send Trade Requests & Toggle ON/OFF)
----------------------------------------------------------------------
local listBackdrop = Instance.new("Frame")
listBackdrop.Size = UDim2.fromScale(1, 1)
listBackdrop.BackgroundColor3 = Color3.new(0, 0, 0)
listBackdrop.BackgroundTransparency = 0.45
listBackdrop.BorderSizePixel = 0
listBackdrop.Visible = false
listBackdrop.ZIndex = 10
listBackdrop.Parent = tradeGui

local listModal = Instance.new("Frame")
listModal.AnchorPoint = Vector2.new(0.5, 0.5)
listModal.Position = UDim2.fromScale(0.5, 0.5)
listModal.Size = UDim2.fromOffset(420, 440)
listModal.BackgroundColor3 = BG_DARK
listModal.BackgroundTransparency = 0.04
listModal.BorderSizePixel = 0
listModal.ZIndex = 11
listModal.Parent = listBackdrop
addCorner(listModal, 18)
addStroke(listModal, COLOR_TEAL, 2, 0.2)

local listScale = Instance.new("UIScale")
listScale.Parent = listModal

local listTitle = Instance.new("TextLabel")
listTitle.BackgroundTransparency = 1
listTitle.Position = UDim2.fromOffset(18, 12)
listTitle.Size = UDim2.new(0.7, 0, 0, 34)
listTitle.Font = Enum.Font.FredokaOne
listTitle.Text = "PET TRADING"
listTitle.TextSize = 23
listTitle.TextXAlignment = Enum.TextXAlignment.Left
listTitle.TextColor3 = COLOR_TEXT
listTitle.ZIndex = 12
listTitle.Parent = listModal

local listCloseBtn = Instance.new("TextButton")
listCloseBtn.AnchorPoint = Vector2.new(1, 0)
listCloseBtn.Position = UDim2.new(1, -12, 0, 10)
listCloseBtn.Size = UDim2.fromOffset(36, 36)
listCloseBtn.BackgroundColor3 = Color3.fromRGB(50, 58, 78)
listCloseBtn.BorderSizePixel = 0
listCloseBtn.Font = Enum.Font.FredokaOne
listCloseBtn.Text = "X"
listCloseBtn.TextSize = 18
listCloseBtn.TextColor3 = COLOR_TEXT
listCloseBtn.ZIndex = 12
listCloseBtn.Parent = listModal
addCorner(listCloseBtn, 10)

local toggleTradesBtn = Instance.new("TextButton")
toggleTradesBtn.Position = UDim2.fromOffset(18, 54)
toggleTradesBtn.Size = UDim2.new(1, -36, 0, 36)
toggleTradesBtn.BackgroundColor3 = Color3.fromRGB(34, 65, 52)
toggleTradesBtn.BorderSizePixel = 0
toggleTradesBtn.Font = Enum.Font.FredokaOne
toggleTradesBtn.Text = "Trade Requests: ON"
toggleTradesBtn.TextSize = 15
toggleTradesBtn.TextColor3 = COLOR_GREEN
toggleTradesBtn.ZIndex = 12
toggleTradesBtn.Parent = listModal
addCorner(toggleTradesBtn, 10)

local isTradeEnabled = true
toggleTradesBtn.MouseButton1Click:Connect(function()
	TradeRequest:FireServer("ToggleEnabled")
end)

local playerScroll = Instance.new("ScrollingFrame")
playerScroll.Position = UDim2.fromOffset(18, 100)
playerScroll.Size = UDim2.new(1, -36, 1, -116)
playerScroll.BackgroundTransparency = 1
playerScroll.BorderSizePixel = 0
playerScroll.ScrollBarThickness = 5
playerScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
playerScroll.CanvasSize = UDim2.fromOffset(0, 0)
playerScroll.ZIndex = 12
playerScroll.Parent = listModal

local playerListLayout = Instance.new("UIListLayout")
playerListLayout.Padding = UDim.new(0, 7)
playerListLayout.Parent = playerScroll

local function renderPlayerList()
	for _, c in playerScroll:GetChildren() do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end

	local others = {}
	for _, p in Players:GetPlayers() do
		if p ~= player then
			table.insert(others, p)
		end
	end

	if #others == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 60)
		empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.GothamBold
		empty.Text = "No other players in this server right now."
		empty.TextSize = 14
		empty.TextColor3 = COLOR_MUTED
		empty.ZIndex = 13
		empty.Parent = playerScroll
		return
	end

	for _, other in others do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -4, 0, 48)
		row.BackgroundColor3 = BG_CARD
		row.BorderSizePixel = 0
		row.ZIndex = 13
		row.Parent = playerScroll
		addCorner(row, 10)
		addStroke(row, Color3.fromRGB(65, 80, 110), 1.2, 0.35)

		local nLbl = Instance.new("TextLabel")
		nLbl.BackgroundTransparency = 1
		nLbl.Position = UDim2.fromOffset(12, 0)
		nLbl.Size = UDim2.new(1, -120, 1, 0)
		nLbl.Font = Enum.Font.FredokaOne
		nLbl.Text = other.DisplayName
		nLbl.TextSize = 16
		nLbl.TextXAlignment = Enum.TextXAlignment.Left
		nLbl.TextColor3 = COLOR_TEXT
		nLbl.ZIndex = 14
		nLbl.Parent = row

		local reqBtn = Instance.new("TextButton")
		reqBtn.AnchorPoint = Vector2.new(1, 0.5)
		reqBtn.Position = UDim2.new(1, -8, 0.5, 0)
		reqBtn.Size = UDim2.fromOffset(96, 32)
		reqBtn.BackgroundColor3 = COLOR_TEAL
		reqBtn.BorderSizePixel = 0
		reqBtn.Font = Enum.Font.FredokaOne
		reqBtn.Text = "TRADE"
		reqBtn.TextSize = 14
		reqBtn.TextColor3 = Color3.new(1, 1, 1)
		reqBtn.ZIndex = 14
		reqBtn.Parent = row
		addCorner(reqBtn, 8)

		local targetId = other.UserId
		reqBtn.MouseButton1Click:Connect(function()
			TradeRequest:FireServer("Send", targetId)
		end)
	end
end

listCloseBtn.MouseButton1Click:Connect(function()
	listBackdrop.Visible = false
end)

tradeBtn.MouseButton1Click:Connect(function()
	if listBackdrop.Visible then
		listBackdrop.Visible = false
	else
		renderPlayerList()
		listBackdrop.Visible = true
		listScale.Scale = 0.85
		TweenService:Create(listScale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end)

----------------------------------------------------------------------
-- 2. Active Two-Sided Trade Modal
----------------------------------------------------------------------
local tradeBackdrop = Instance.new("Frame")
tradeBackdrop.Size = UDim2.fromScale(1, 1)
tradeBackdrop.BackgroundColor3 = Color3.new(0, 0, 0)
tradeBackdrop.BackgroundTransparency = 0.45
tradeBackdrop.BorderSizePixel = 0
tradeBackdrop.Visible = false
tradeBackdrop.ZIndex = 20
tradeBackdrop.Parent = tradeGui

local tradeModal = Instance.new("Frame")
tradeModal.AnchorPoint = Vector2.new(0.5, 0.5)
tradeModal.Position = UDim2.fromScale(0.5, 0.5)
tradeModal.Size = UDim2.new(0.94, 0, 0.86, 0)
tradeModal.BackgroundColor3 = BG_DARK
tradeModal.BackgroundTransparency = 0.04
tradeModal.BorderSizePixel = 0
tradeModal.ZIndex = 21
tradeModal.Parent = tradeBackdrop
addCorner(tradeModal, 18)
addStroke(tradeModal, COLOR_TEAL, 2.2, 0.15)

local tradeMax = Instance.new("UISizeConstraint")
tradeMax.MaxSize = Vector2.new(700, 540)
tradeMax.MinSize = Vector2.new(360, 380)
tradeMax.Parent = tradeModal

local tradeTitle = Instance.new("TextLabel")
tradeTitle.BackgroundTransparency = 1
tradeTitle.Position = UDim2.fromOffset(18, 10)
tradeTitle.Size = UDim2.new(1, -36, 0, 32)
tradeTitle.Font = Enum.Font.FredokaOne
tradeTitle.Text = "TRADING WITH PLAYER"
tradeTitle.TextSize = 22
tradeTitle.TextXAlignment = Enum.TextXAlignment.Left
tradeTitle.TextColor3 = COLOR_TEXT
tradeTitle.ZIndex = 22
tradeTitle.Parent = tradeModal

local countdownBanner = Instance.new("TextLabel")
countdownBanner.AnchorPoint = Vector2.new(0.5, 0)
countdownBanner.Position = UDim2.new(0.5, 0, 0, 44)
countdownBanner.Size = UDim2.new(1, -36, 0, 24)
countdownBanner.BackgroundTransparency = 1
countdownBanner.Font = Enum.Font.FredokaOne
countdownBanner.Text = "Select up to 6 pets to offer. Any change resets READY."
countdownBanner.TextSize = 14
countdownBanner.TextColor3 = COLOR_MUTED
countdownBanner.ZIndex = 22
countdownBanner.Parent = tradeModal

-- Left side: Your Offer + Your Inventory Picker
local myOfferHeader = Instance.new("TextLabel")
myOfferHeader.BackgroundTransparency = 1
myOfferHeader.Position = UDim2.fromOffset(16, 72)
myOfferHeader.Size = UDim2.new(0.48, -12, 0, 22)
myOfferHeader.Font = Enum.Font.FredokaOne
myOfferHeader.Text = "YOUR OFFER (0/6)"
myOfferHeader.TextSize = 15
myOfferHeader.TextXAlignment = Enum.TextXAlignment.Left
myOfferHeader.TextColor3 = COLOR_GREEN
myOfferHeader.ZIndex = 22
myOfferHeader.Parent = tradeModal

local myOfferScroll = Instance.new("ScrollingFrame")
myOfferScroll.Position = UDim2.fromOffset(16, 96)
myOfferScroll.Size = UDim2.new(0.48, -12, 0.34, 0)
myOfferScroll.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
myOfferScroll.BorderSizePixel = 0
myOfferScroll.ScrollBarThickness = 4
myOfferScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
myOfferScroll.CanvasSize = UDim2.fromOffset(0, 0)
myOfferScroll.ZIndex = 22
myOfferScroll.Parent = tradeModal
addCorner(myOfferScroll, 10)
local myOfferLayout = Instance.new("UIListLayout")
myOfferLayout.Padding = UDim.new(0, 4)
myOfferLayout.Parent = myOfferScroll

local myInvHeader = Instance.new("TextLabel")
myInvHeader.BackgroundTransparency = 1
myInvHeader.Position = UDim2.new(0, 16, 0.34, 104)
myInvHeader.Size = UDim2.new(0.48, -12, 0, 20)
myInvHeader.Font = Enum.Font.GothamBold
myInvHeader.Text = "YOUR PETS (Click to Add)"
myInvHeader.TextSize = 12
myInvHeader.TextXAlignment = Enum.TextXAlignment.Left
myInvHeader.TextColor3 = COLOR_MUTED
myInvHeader.ZIndex = 22
myInvHeader.Parent = tradeModal

local myInvScroll = Instance.new("ScrollingFrame")
myInvScroll.Position = UDim2.new(0, 16, 0.34, 126)
myInvScroll.Size = UDim2.new(0.48, -12, 0.66, -196)
myInvScroll.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
myInvScroll.BorderSizePixel = 0
myInvScroll.ScrollBarThickness = 4
myInvScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
myInvScroll.CanvasSize = UDim2.fromOffset(0, 0)
myInvScroll.ZIndex = 22
myInvScroll.Parent = tradeModal
addCorner(myInvScroll, 10)
local myInvLayout = Instance.new("UIListLayout")
myInvLayout.Padding = UDim.new(0, 4)
myInvLayout.Parent = myInvScroll

-- Right side: Partner's Offer
local theirOfferHeader = Instance.new("TextLabel")
theirOfferHeader.BackgroundTransparency = 1
theirOfferHeader.Position = UDim2.new(0.52, 0, 0, 72)
theirOfferHeader.Size = UDim2.new(0.48, -16, 0, 22)
theirOfferHeader.Font = Enum.Font.FredokaOne
theirOfferHeader.Text = "THEIR OFFER (0/6)"
theirOfferHeader.TextSize = 15
theirOfferHeader.TextXAlignment = Enum.TextXAlignment.Left
theirOfferHeader.TextColor3 = COLOR_CYAN
theirOfferHeader.ZIndex = 22
theirOfferHeader.Parent = tradeModal

local theirOfferScroll = Instance.new("ScrollingFrame")
theirOfferScroll.Position = UDim2.new(0.52, 0, 0, 96)
theirOfferScroll.Size = UDim2.new(0.48, -16, 1, -166)
theirOfferScroll.BackgroundColor3 = Color3.fromRGB(20, 26, 38)
theirOfferScroll.BorderSizePixel = 0
theirOfferScroll.ScrollBarThickness = 4
theirOfferScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
theirOfferScroll.CanvasSize = UDim2.fromOffset(0, 0)
theirOfferScroll.ZIndex = 22
theirOfferScroll.Parent = tradeModal
addCorner(theirOfferScroll, 10)
local theirOfferLayout = Instance.new("UIListLayout")
theirOfferLayout.Padding = UDim.new(0, 5)
theirOfferLayout.Parent = theirOfferScroll

-- Bottom Action Buttons (READY / CANCEL)
local readyBtn = Instance.new("TextButton")
readyBtn.AnchorPoint = Vector2.new(0, 1)
readyBtn.Position = UDim2.new(0, 16, 1, -14)
readyBtn.Size = UDim2.new(0.5, -22, 0, 44)
readyBtn.BackgroundColor3 = COLOR_GREEN
readyBtn.BorderSizePixel = 0
readyBtn.Font = Enum.Font.FredokaOne
readyBtn.Text = "READY"
readyBtn.TextSize = 18
readyBtn.TextColor3 = Color3.new(1, 1, 1)
readyBtn.ZIndex = 23
readyBtn.Parent = tradeModal
addCorner(readyBtn, 11)

local cancelTradeBtn = Instance.new("TextButton")
cancelTradeBtn.AnchorPoint = Vector2.new(1, 1)
cancelTradeBtn.Position = UDim2.new(1, -16, 1, -14)
cancelTradeBtn.Size = UDim2.new(0.5, -22, 0, 44)
cancelTradeBtn.BackgroundColor3 = COLOR_RED
cancelTradeBtn.BorderSizePixel = 0
cancelTradeBtn.Font = Enum.Font.FredokaOne
cancelTradeBtn.Text = "CANCEL TRADE"
cancelTradeBtn.TextSize = 18
cancelTradeBtn.TextColor3 = Color3.new(1, 1, 1)
cancelTradeBtn.ZIndex = 23
cancelTradeBtn.Parent = tradeModal
addCorner(cancelTradeBtn, 11)

readyBtn.MouseButton1Click:Connect(function()
	TradeAction:FireServer("Ready")
end)

cancelTradeBtn.MouseButton1Click:Connect(function()
	TradeAction:FireServer("Cancel")
end)

local function makePetTradeRow(parent: Instance, pet: any, actionText: string?, onClick: (() -> ())?)
	local def = Config.GetPet(pet.petId)
	if not def then
		return
	end
	local rCol = Config.RarityColors[def.Rarity] or COLOR_TEXT

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -8, 0, 42)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 23
	row.Parent = parent
	addCorner(row, 8)
	addStroke(row, rCol, 1.2, 0.3)

	local topLbl = Instance.new("TextLabel")
	topLbl.BackgroundTransparency = 1
	topLbl.Position = UDim2.fromOffset(8, 3)
	topLbl.Size = UDim2.new(1, actionText and -64 or -16, 0, 18)
	topLbl.Font = Enum.Font.FredokaOne
	topLbl.Text = string.format("%s  (+$%d/s)", def.Name, def.CashPerSec)
	topLbl.TextSize = 13
	topLbl.TextXAlignment = Enum.TextXAlignment.Left
	topLbl.TextColor3 = COLOR_TEXT
	topLbl.ZIndex = 24
	topLbl.Parent = row

	local botLbl = Instance.new("TextLabel")
	botLbl.BackgroundTransparency = 1
	botLbl.Position = UDim2.fromOffset(8, 21)
	botLbl.Size = UDim2.new(1, actionText and -64 or -16, 0, 16)
	botLbl.Font = Enum.Font.GothamBold
	botLbl.Text = string.format(
		"%s • S%d Sp%d D%d",
		def.Rarity,
		pet.sellLvl or 0,
		pet.speedLvl or 0,
		pet.digLvl or 0
	)
	botLbl.TextSize = 11
	botLbl.TextXAlignment = Enum.TextXAlignment.Left
	botLbl.TextColor3 = rCol
	botLbl.ZIndex = 24
	botLbl.Parent = row

	if actionText and onClick then
		local btn = Instance.new("TextButton")
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -6, 0.5, 0)
		btn.Size = UDim2.fromOffset(52, 28)
		btn.BackgroundColor3 = actionText == "ADD" and COLOR_GREEN or COLOR_RED
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.FredokaOne
		btn.Text = actionText
		btn.TextSize = 12
		btn.TextColor3 = Color3.new(1, 1, 1)
		btn.ZIndex = 24
		btn.Parent = row
		addCorner(btn, 7)
		btn.MouseButton1Click:Connect(onClick)
	end
end

local function clearRows(scroll: ScrollingFrame)
	for _, c in scroll:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
end

----------------------------------------------------------------------
-- TradeSync Listener
----------------------------------------------------------------------
TradeSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local t = payload.Type

	if t == "Settings" then
		isTradeEnabled = payload.TradeEnabled == true
		toggleTradesBtn.Text = isTradeEnabled and "Trade Requests: ON" or "Trade Requests: OFF"
		toggleTradesBtn.TextColor3 = isTradeEnabled and COLOR_GREEN or COLOR_RED
		toggleTradesBtn.BackgroundColor3 = isTradeEnabled and Color3.fromRGB(34, 65, 52) or Color3.fromRGB(68, 34, 40)
	elseif t == "Notice" then
		showToast(tostring(payload.Text or ""), COLOR_GOLD)
	elseif t == "Incoming" then
		pendingFromUserId = payload.FromUserId
		incomingLbl.Text = tostring(payload.FromName or "Someone") .. " wants to trade pets!"
		incomingCard.Visible = true
		play2D(Config.Sounds.ShopBuy, 0.7, 1.4)
	elseif t == "Update" then
		listBackdrop.Visible = false
		incomingCard.Visible = false
		tradeBackdrop.Visible = true

		local myOffer = payload.MyOffer or {}
		local theirOffer = payload.TheirOffer or {}
		local myPets = payload.MyPets or {}
		local myReady = payload.MyReady == true
		local theirReady = payload.TheirReady == true
		local cd = payload.Countdown or 0

		tradeTitle.Text = "TRADING WITH " .. tostring(payload.PartnerName or "PLAYER"):upper()
		myOfferHeader.Text = string.format("YOUR OFFER (%d/%d)%s", #myOffer, Config.Trade.MaxOfferPets, myReady and "  ✓ READY" or "")
		theirOfferHeader.Text = string.format("THEIR OFFER (%d/%d)%s", #theirOffer, Config.Trade.MaxOfferPets, theirReady and "  ✓ READY" or "")

		if cd > 0 then
			countdownBanner.Text = string.format("⏳ CONFIRMING TRADE IN %d... (Click CANCEL to abort)", cd)
			countdownBanner.TextColor3 = COLOR_GOLD
			play2D(Config.Sounds.Alarm, 0.45, 1.3)
		elseif myReady and not theirReady then
			countdownBanner.Text = "Waiting for partner to click READY..."
			countdownBanner.TextColor3 = COLOR_CYAN
		elseif not myReady and theirReady then
			countdownBanner.Text = "Partner is READY! Click READY to confirm."
			countdownBanner.TextColor3 = COLOR_GREEN
		else
			countdownBanner.Text = "Select up to 6 pets to offer. Any change resets READY."
			countdownBanner.TextColor3 = COLOR_MUTED
		end

		readyBtn.Text = myReady and "UNREADY" or "READY"
		readyBtn.BackgroundColor3 = myReady and Color3.fromRGB(205, 130, 35) or COLOR_GREEN

		clearRows(myOfferScroll)
		clearRows(myInvScroll)
		clearRows(theirOfferScroll)

		local offeredSet: { [string]: boolean } = {}
		for _, pet in myOffer do
			offeredSet[pet.uid] = true
			local uid = pet.uid
			makePetTradeRow(myOfferScroll, pet, "REM", function()
				TradeAction:FireServer("RemovePet", uid)
			end)
		end

		for _, pet in myPets do
			if not offeredSet[pet.uid] then
				local uid = pet.uid
				makePetTradeRow(myInvScroll, pet, "ADD", function()
					TradeAction:FireServer("AddPet", uid)
				end)
			end
		end

		for _, pet in theirOffer do
			makePetTradeRow(theirOfferScroll, pet, nil, nil)
		end
	elseif t == "Closed" then
		tradeBackdrop.Visible = false
		local ok = payload.Success == true
		showToast(tostring(payload.Message or "Trade ended."), ok and COLOR_GREEN or COLOR_RED)
		if ok then
			play2D(Config.Sounds.CashSound, 0.9, 1.5)
		else
			play2D(Config.Sounds.Hit, 0.5, 0.7)
		end
	end
end)
