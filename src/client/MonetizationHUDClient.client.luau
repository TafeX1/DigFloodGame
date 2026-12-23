-- MonetizationHUDClient
-- Clean modern HUD & Modals for Robux Store (Gamepasses + Dev Products),
-- 7-Day Daily Login Streak + Redeem Codes, Persistent Settings Menu,
-- Friend Boost Badge, Server-Wide Hype Banners, and Mobile Responsive Scaling.
-- Strictly NO background music — crisp SFX only respecting SfxMuted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)
local PromptPurchase = remotes:WaitForChild(Config.Remotes.PromptPurchase) :: RemoteEvent
local StoreFeedback = remotes:WaitForChild(Config.Remotes.StoreFeedback) :: RemoteEvent
local ClaimDaily = remotes:WaitForChild(Config.Remotes.ClaimDaily) :: RemoteEvent
local RedeemCode = remotes:WaitForChild(Config.Remotes.RedeemCode) :: RemoteEvent
local RewardsSync = remotes:WaitForChild(Config.Remotes.RewardsSync) :: RemoteEvent
local ServerAnnouncement = remotes:WaitForChild(Config.Remotes.ServerAnnouncement) :: RemoteEvent
local UpdateSetting = remotes:WaitForChild(Config.Remotes.UpdateSetting) :: RemoteEvent

----------------------------------------------------------------------
-- Palette & Helpers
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
	if player:GetAttribute("SfxMuted") == true then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = speed
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

----------------------------------------------------------------------
-- ScreenGui + Mobile Responsive Scaling
----------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "MonetizationAndSocialHUD"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.DisplayOrder = 6
gui.Parent = playerGui

local function applyMobileScale(target: GuiObject)
	if not UserInputService.TouchEnabled then
		return
	end
	local cam = Workspace.CurrentCamera
	if cam and cam.ViewportSize.X < 850 then
		local sc = Instance.new("UIScale")
		sc.Scale = 0.84
		sc.Parent = target
	end
end

----------------------------------------------------------------------
-- Top-Left Compact Utility Stack (STORE, DAILY/CODES, SETTINGS, FRIEND BOOST)
----------------------------------------------------------------------
local leftUtil = Instance.new("Frame")
leftUtil.Position = UDim2.new(0, 16, 0, 172)
leftUtil.Size = UDim2.fromOffset(132, 160)
leftUtil.BackgroundTransparency = 1
leftUtil.Parent = gui
applyMobileScale(leftUtil)

local leftUtilLayout = Instance.new("UIListLayout")
leftUtilLayout.Padding = UDim.new(0, 6)
leftUtilLayout.Parent = leftUtil

local function makeUtilBtn(text: string, accent: Color3, height: number): (TextButton, Frame)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, height)
	b.BackgroundColor3 = BG_DARK
	b.BackgroundTransparency = 0.08
	b.BorderSizePixel = 0
	b.Font = Enum.Font.FredokaOne
	b.Text = text
	b.TextSize = 14
	b.TextColor3 = accent
	b.Parent = leftUtil
	addCorner(b, 10)
	addStroke(b, accent, 1.8, 0.2)

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(1, 0)
	dot.Position = UDim2.new(1, 4, 0, -4)
	dot.Size = UDim2.fromOffset(14, 14)
	dot.BackgroundColor3 = COLOR_RED
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.Parent = b
	addCorner(dot, 7)
	addStroke(dot, Color3.new(1, 1, 1), 1.5, 0)
	return b, dot
end

local storeBtn, _ = makeUtilBtn("★ STORE", COLOR_GOLD, 34)
local dailyBtn, dailyDot = makeUtilBtn("📅 DAILY / CODES", COLOR_CYAN, 34)
local settingsBtn, _ = makeUtilBtn("⚙ SETTINGS", COLOR_MUTED, 30)

local friendPill = Instance.new("Frame")
friendPill.Size = UDim2.new(1, 0, 0, 28)
friendPill.BackgroundColor3 = BG_DARK
friendPill.BackgroundTransparency = 0.1
friendPill.BorderSizePixel = 0
friendPill.Visible = false
friendPill.Parent = leftUtil
addCorner(friendPill, 10)
addStroke(friendPill, COLOR_GREEN, 1.5, 0.25)

local friendLbl = Instance.new("TextLabel")
friendLbl.BackgroundTransparency = 1
friendLbl.Size = UDim2.fromScale(1, 1)
friendLbl.Font = Enum.Font.FredokaOne
friendLbl.Text = "👥 +10% Friends"
friendLbl.TextSize = 12
friendLbl.TextColor3 = COLOR_GREEN
friendLbl.Parent = friendPill

local function refreshFriendPill()
	local fb = player:GetAttribute("FriendBoost")
	local pct = typeof(fb) == "number" and math.floor(fb * 100 + 0.5) or 0
	friendPill.Visible = pct > 0
	if pct > 0 then
		friendLbl.Text = string.format("👥 +%d%% Friend Boost", pct)
	end
end
player:GetAttributeChangedSignal("FriendBoost"):Connect(refreshFriendPill)
refreshFriendPill()

----------------------------------------------------------------------
-- Server-Wide Hype Announcement Banner (Top-Center)
----------------------------------------------------------------------
local announceFrame = Instance.new("Frame")
announceFrame.AnchorPoint = Vector2.new(0.5, 0)
announceFrame.Position = UDim2.new(0.5, 0, 0, 212)
announceFrame.Size = UDim2.fromOffset(460, 56)
announceFrame.BackgroundColor3 = BG_DARK
announceFrame.BackgroundTransparency = 0.04
announceFrame.BorderSizePixel = 0
announceFrame.Visible = false
announceFrame.ZIndex = 45
announceFrame.Parent = gui
addCorner(announceFrame, 14)
local announceStroke = addStroke(announceFrame, COLOR_GOLD, 2.5, 0.05)

local announceScale = Instance.new("UIScale")
announceScale.Parent = announceFrame

local announceTitle = Instance.new("TextLabel")
announceTitle.BackgroundTransparency = 1
announceTitle.Position = UDim2.fromOffset(12, 5)
announceTitle.Size = UDim2.new(1, -24, 0, 22)
announceTitle.Font = Enum.Font.FredokaOne
announceTitle.Text = ""
announceTitle.TextSize = 17
announceTitle.TextColor3 = COLOR_GOLD
announceTitle.ZIndex = 46
announceTitle.Parent = announceFrame

local announceSub = Instance.new("TextLabel")
announceSub.BackgroundTransparency = 1
announceSub.Position = UDim2.fromOffset(12, 27)
announceSub.Size = UDim2.new(1, -24, 0, 22)
announceSub.Font = Enum.Font.GothamBold
announceSub.Text = ""
announceSub.TextSize = 13
announceSub.TextColor3 = COLOR_TEXT
announceSub.ZIndex = 46
announceSub.Parent = announceFrame

local announceToken = 0
ServerAnnouncement.OnClientEvent:Connect(function(title: any, subtitle: any, color: any)
	announceToken += 1
	local tok = announceToken
	local col = typeof(color) == "Color3" and color or COLOR_GOLD
	announceTitle.Text = tostring(title or "SERVER ANNOUNCEMENT")
	announceTitle.TextColor3 = col
	announceSub.Text = tostring(subtitle or "")
	announceStroke.Color = col
	announceFrame.Visible = true
	announceScale.Scale = 0.72
	TweenService:Create(announceScale, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	play2D(Config.Sounds.CrystalChime, 0.55, 1.5)
	task.delay(4.2, function()
		if announceToken == tok then
			announceFrame.Visible = false
		end
	end)
end)

----------------------------------------------------------------------
-- Modal Shell Helper
----------------------------------------------------------------------
local function makeModal(name: string, titleText: string, accent: Color3, maxW: number, maxH: number): (Frame, Frame, UIScale, TextButton)
	local backdrop = Instance.new("Frame")
	backdrop.Name = name .. "Backdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Visible = false
	backdrop.ZIndex = 10
	backdrop.Parent = gui

	local modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.new(0.92, 0, 0.84, 0)
	modal.BackgroundColor3 = BG_DARK
	modal.BackgroundTransparency = 0.04
	modal.BorderSizePixel = 0
	modal.ZIndex = 11
	modal.Parent = backdrop
	addCorner(modal, 18)
	addStroke(modal, accent, 2.2, 0.15)

	local c = Instance.new("UISizeConstraint")
	c.MaxSize = Vector2.new(maxW, maxH)
	c.MinSize = Vector2.new(300, 300)
	c.Parent = modal

	local sc = Instance.new("UIScale")
	sc.Parent = modal

	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(18, 12)
	t.Size = UDim2.new(0.8, 0, 0, 32)
	t.Font = Enum.Font.FredokaOne
	t.Text = titleText
	t.TextSize = 22
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = COLOR_TEXT
	t.ZIndex = 12
	t.Parent = modal

	local x = Instance.new("TextButton")
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -12, 0, 10)
	x.Size = UDim2.fromOffset(36, 36)
	x.BackgroundColor3 = Color3.fromRGB(50, 58, 78)
	x.BorderSizePixel = 0
	x.Font = Enum.Font.FredokaOne
	x.Text = "X"
	x.TextSize = 18
	x.TextColor3 = COLOR_TEXT
	x.ZIndex = 12
	x.Parent = modal
	addCorner(x, 10)

	return backdrop, modal, sc, x
end

----------------------------------------------------------------------
-- 1. Robux Store Modal (Gamepasses + Dev Products)
----------------------------------------------------------------------
local storeBackdrop, storeModal, storeScale, storeCloseBtn =
	makeModal("StoreModal", "★ ROBUX STORE", COLOR_GOLD, 620, 520)

local storeScroll = Instance.new("ScrollingFrame")
storeScroll.Position = UDim2.fromOffset(16, 54)
storeScroll.Size = UDim2.new(1, -32, 1, -92)
storeScroll.BackgroundTransparency = 1
storeScroll.BorderSizePixel = 0
storeScroll.ScrollBarThickness = 5
storeScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
storeScroll.CanvasSize = UDim2.fromOffset(0, 0)
storeScroll.ZIndex = 12
storeScroll.Parent = storeModal

local storeLayout = Instance.new("UIListLayout")
storeLayout.Padding = UDim.new(0, 7)
storeLayout.SortOrder = Enum.SortOrder.LayoutOrder
storeLayout.Parent = storeScroll

local storeStatusLbl = Instance.new("TextLabel")
storeStatusLbl.AnchorPoint = Vector2.new(0.5, 1)
storeStatusLbl.Position = UDim2.new(0.5, 0, 1, -10)
storeStatusLbl.Size = UDim2.new(1, -32, 0, 22)
storeStatusLbl.BackgroundTransparency = 1
storeStatusLbl.Font = Enum.Font.GothamBold
storeStatusLbl.Text = "Support the game with Gamepasses & Server Boosts!"
storeStatusLbl.TextSize = 12
storeStatusLbl.TextColor3 = COLOR_MUTED
storeStatusLbl.ZIndex = 12
storeStatusLbl.Parent = storeModal

local function addStoreHeader(order: number, text: string, col: Color3)
	local h = Instance.new("TextLabel")
	h.LayoutOrder = order
	h.Size = UDim2.new(1, -6, 0, 22)
	h.BackgroundTransparency = 1
	h.Font = Enum.Font.GothamBold
	h.Text = text
	h.TextSize = 12
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.TextColor3 = col
	h.ZIndex = 13
	h.Parent = storeScroll
end

local gpButtons: { { Attr: string, Btn: TextButton, Label: string } } = {}

addStoreHeader(1, "PERMANENT GAMEPASSES", COLOR_GOLD)
for i, gp in Config.Monetization.Gamepasses do
	local row = Instance.new("Frame")
	row.LayoutOrder = 10 + i
	row.Size = UDim2.new(1, -6, 0, 56)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 13
	row.Parent = storeScroll
	addCorner(row, 11)
	addStroke(row, gp.Color, 1.5, 0.3)

	local nLbl = Instance.new("TextLabel")
	nLbl.BackgroundTransparency = 1
	nLbl.Position = UDim2.fromOffset(12, 7)
	nLbl.Size = UDim2.new(1, -135, 0, 22)
	nLbl.Font = Enum.Font.FredokaOne
	nLbl.Text = gp.Name
	nLbl.TextSize = 16
	nLbl.TextXAlignment = Enum.TextXAlignment.Left
	nLbl.TextColor3 = COLOR_TEXT
	nLbl.ZIndex = 14
	nLbl.Parent = row

	local dLbl = Instance.new("TextLabel")
	dLbl.BackgroundTransparency = 1
	dLbl.Position = UDim2.fromOffset(12, 30)
	dLbl.Size = UDim2.new(1, -135, 0, 18)
	dLbl.Font = Enum.Font.GothamBold
	dLbl.Text = gp.Description
	dLbl.TextSize = 11
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextColor3 = COLOR_MUTED
	dLbl.ZIndex = 14
	dLbl.Parent = row

	local buyBtn = Instance.new("TextButton")
	buyBtn.AnchorPoint = Vector2.new(1, 0.5)
	buyBtn.Position = UDim2.new(1, -10, 0.5, 0)
	buyBtn.Size = UDim2.fromOffset(108, 34)
	buyBtn.BackgroundColor3 = COLOR_GREEN
	buyBtn.BorderSizePixel = 0
	buyBtn.Font = Enum.Font.FredokaOne
	buyBtn.Text = gp.RobuxLabel
	buyBtn.TextSize = 14
	buyBtn.TextColor3 = Color3.new(1, 1, 1)
	buyBtn.ZIndex = 14
	buyBtn.Parent = row
	addCorner(buyBtn, 8)

	local key = gp.Key
	buyBtn.MouseButton1Click:Connect(function()
		PromptPurchase:FireServer("Gamepass", key)
	end)
	table.insert(gpButtons, { Attr = gp.Attr, Btn = buyBtn, Label = gp.RobuxLabel })
end

addStoreHeader(30, "SERVER BOOSTS & DIAMOND PACKS", COLOR_CYAN)
for i, prod in Config.Monetization.DevProducts do
	local row = Instance.new("Frame")
	row.LayoutOrder = 40 + i
	row.Size = UDim2.new(1, -6, 0, 56)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 13
	row.Parent = storeScroll
	addCorner(row, 11)
	addStroke(row, prod.Color, 1.5, 0.3)

	local nLbl = Instance.new("TextLabel")
	nLbl.BackgroundTransparency = 1
	nLbl.Position = UDim2.fromOffset(12, 7)
	nLbl.Size = UDim2.new(1, -135, 0, 22)
	nLbl.Font = Enum.Font.FredokaOne
	nLbl.Text = prod.Name
	nLbl.TextSize = 16
	nLbl.TextXAlignment = Enum.TextXAlignment.Left
	nLbl.TextColor3 = COLOR_TEXT
	nLbl.ZIndex = 14
	nLbl.Parent = row

	local dLbl = Instance.new("TextLabel")
	dLbl.BackgroundTransparency = 1
	dLbl.Position = UDim2.fromOffset(12, 30)
	dLbl.Size = UDim2.new(1, -135, 0, 18)
	dLbl.Font = Enum.Font.GothamBold
	dLbl.Text = prod.Description
	dLbl.TextSize = 11
	dLbl.TextXAlignment = Enum.TextXAlignment.Left
	dLbl.TextColor3 = COLOR_MUTED
	dLbl.ZIndex = 14
	dLbl.Parent = row

	local buyBtn = Instance.new("TextButton")
	buyBtn.AnchorPoint = Vector2.new(1, 0.5)
	buyBtn.Position = UDim2.new(1, -10, 0.5, 0)
	buyBtn.Size = UDim2.fromOffset(108, 34)
	buyBtn.BackgroundColor3 = COLOR_GOLD
	buyBtn.BorderSizePixel = 0
	buyBtn.Font = Enum.Font.FredokaOne
	buyBtn.Text = prod.RobuxLabel
	buyBtn.TextSize = 14
	buyBtn.TextColor3 = Color3.fromRGB(25, 18, 5)
	buyBtn.ZIndex = 14
	buyBtn.Parent = row
	addCorner(buyBtn, 8)

	local key = prod.Key
	buyBtn.MouseButton1Click:Connect(function()
		PromptPurchase:FireServer("Product", key)
	end)
end

local function refreshStoreOwned()
	for _, item in gpButtons do
		local owned = player:GetAttribute(item.Attr) == true
		item.Btn.Text = owned and "OWNED ✓" or item.Label
		item.Btn.BackgroundColor3 = owned and Color3.fromRGB(48, 125, 80) or COLOR_GREEN
	end
end

StoreFeedback.OnClientEvent:Connect(function(ok: boolean, msg: string)
	storeStatusLbl.Text = tostring(msg or "")
	storeStatusLbl.TextColor3 = ok and COLOR_GREEN or COLOR_RED
	refreshStoreOwned()
	play2D(ok and Config.Sounds.CashSound or Config.Sounds.Hit, 0.65, ok and 1.5 or 0.65)
end)

----------------------------------------------------------------------
-- 2. 7-Day Daily Login Streak + Redeem Codes Modal
----------------------------------------------------------------------
local dailyBackdrop, dailyModal, dailyScale, dailyCloseBtn =
	makeModal("DailyCodesModal", "📅 DAILY STREAK & CODES", COLOR_CYAN, 620, 480)

local dailyGrid = Instance.new("Frame")
dailyGrid.Position = UDim2.fromOffset(16, 54)
dailyGrid.Size = UDim2.new(1, -32, 0, 210)
dailyGrid.BackgroundTransparency = 1
dailyGrid.ZIndex = 12
dailyGrid.Parent = dailyModal

local dailyGridLayout = Instance.new("UIGridLayout")
dailyGridLayout.CellSize = UDim2.new(0.25, -8, 0.5, -6)
dailyGridLayout.CellPadding = UDim2.fromOffset(8, 8)
dailyGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
dailyGridLayout.Parent = dailyGrid

local dailyCards: { { Day: number, Stroke: UIStroke, StatusLbl: TextLabel } } = {}
for _, d in Config.DailyRewards do
	local card = Instance.new("Frame")
	card.LayoutOrder = d.Day
	card.BackgroundColor3 = BG_CARD
	card.BorderSizePixel = 0
	card.ZIndex = 13
	card.Parent = dailyGrid
	addCorner(card, 11)
	local st = addStroke(card, d.Day == 7 and COLOR_GOLD or STROKE_SUBTLE, 1.6, 0.3)

	local t1 = Instance.new("TextLabel")
	t1.BackgroundTransparency = 1
	t1.Position = UDim2.fromOffset(4, 6)
	t1.Size = UDim2.new(1, -8, 0, 18)
	t1.Font = Enum.Font.FredokaOne
	t1.Text = d.Label
	t1.TextSize = 14
	t1.TextColor3 = d.Day == 7 and COLOR_GOLD or COLOR_CYAN
	t1.ZIndex = 14
	t1.Parent = card

	local t2 = Instance.new("TextLabel")
	t2.BackgroundTransparency = 1
	t2.Position = UDim2.fromOffset(4, 28)
	t2.Size = UDim2.new(1, -8, 0, 34)
	t2.Font = Enum.Font.GothamBold
	t2.Text = d.Desc
	t2.TextWrapped = true
	t2.TextSize = 11
	t2.TextColor3 = COLOR_TEXT
	t2.ZIndex = 14
	t2.Parent = card

	local sLbl = Instance.new("TextLabel")
	sLbl.BackgroundTransparency = 1
	sLbl.AnchorPoint = Vector2.new(0.5, 1)
	sLbl.Position = UDim2.new(0.5, 0, 1, -6)
	sLbl.Size = UDim2.new(1, -8, 0, 18)
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = "LOCKED"
	sLbl.TextSize = 11
	sLbl.TextColor3 = COLOR_MUTED
	sLbl.ZIndex = 14
	sLbl.Parent = card

	table.insert(dailyCards, { Day = d.Day, Stroke = st, StatusLbl = sLbl })
end

local claimDailyBtn = Instance.new("TextButton")
claimDailyBtn.Position = UDim2.fromOffset(16, 274)
claimDailyBtn.Size = UDim2.new(1, -32, 0, 42)
claimDailyBtn.BackgroundColor3 = COLOR_GREEN
claimDailyBtn.BorderSizePixel = 0
claimDailyBtn.Font = Enum.Font.FredokaOne
claimDailyBtn.Text = "CLAIM DAILY REWARD!"
claimDailyBtn.TextSize = 18
claimDailyBtn.TextColor3 = Color3.new(1, 1, 1)
claimDailyBtn.ZIndex = 13
claimDailyBtn.Parent = dailyModal
addCorner(claimDailyBtn, 11)

claimDailyBtn.MouseButton1Click:Connect(function()
	ClaimDaily:FireServer()
end)

-- Redeem Codes Section
local codeHeader = Instance.new("TextLabel")
codeHeader.BackgroundTransparency = 1
codeHeader.Position = UDim2.fromOffset(16, 330)
codeHeader.Size = UDim2.new(1, -32, 0, 20)
codeHeader.Font = Enum.Font.FredokaOne
codeHeader.Text = "REDEEM CODES  (Try: RELEASE, DIGFLOOD, TAFEX, SPEED)"
codeHeader.TextSize = 13
codeHeader.TextXAlignment = Enum.TextXAlignment.Left
codeHeader.TextColor3 = COLOR_GOLD
codeHeader.ZIndex = 13
codeHeader.Parent = dailyModal

local codeBox = Instance.new("TextBox")
codeBox.Position = UDim2.fromOffset(16, 356)
codeBox.Size = UDim2.new(1, -152, 0, 40)
codeBox.BackgroundColor3 = BG_CARD
codeBox.BorderSizePixel = 0
codeBox.Font = Enum.Font.FredokaOne
codeBox.PlaceholderText = "Enter code here..."
codeBox.Text = ""
codeBox.TextSize = 16
codeBox.TextColor3 = COLOR_TEXT
codeBox.ClearTextOnFocus = false
codeBox.ZIndex = 13
codeBox.Parent = dailyModal
addCorner(codeBox, 10)
addStroke(codeBox, STROKE_SUBTLE, 1.4, 0.25)

local redeemBtn = Instance.new("TextButton")
redeemBtn.AnchorPoint = Vector2.new(1, 0)
redeemBtn.Position = UDim2.new(1, -16, 0, 356)
redeemBtn.Size = UDim2.fromOffset(112, 40)
redeemBtn.BackgroundColor3 = COLOR_PURPLE
redeemBtn.BorderSizePixel = 0
redeemBtn.Font = Enum.Font.FredokaOne
redeemBtn.Text = "REDEEM"
redeemBtn.TextSize = 16
redeemBtn.TextColor3 = Color3.new(1, 1, 1)
redeemBtn.ZIndex = 13
redeemBtn.Parent = dailyModal
addCorner(redeemBtn, 10)

local dailyStatusLbl = Instance.new("TextLabel")
dailyStatusLbl.AnchorPoint = Vector2.new(0.5, 1)
dailyStatusLbl.Position = UDim2.new(0.5, 0, 1, -12)
dailyStatusLbl.Size = UDim2.new(1, -32, 0, 22)
dailyStatusLbl.BackgroundTransparency = 1
dailyStatusLbl.Font = Enum.Font.GothamBold
dailyStatusLbl.Text = ""
dailyStatusLbl.TextSize = 13
dailyStatusLbl.TextColor3 = COLOR_MUTED
dailyStatusLbl.ZIndex = 13
dailyStatusLbl.Parent = dailyModal

redeemBtn.MouseButton1Click:Connect(function()
	if #codeBox.Text > 0 then
		RedeemCode:FireServer(codeBox.Text)
		codeBox.Text = ""
	end
end)

RewardsSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if payload.Type == "Daily" then
		local streak = payload.Streak or 0
		local canClaim = payload.CanClaim == true
		dailyDot.Visible = canClaim
		claimDailyBtn.Text = canClaim and string.format("CLAIM DAY %d REWARD!", (streak % 7) + 1) or "COME BACK TOMORROW!"
		claimDailyBtn.BackgroundColor3 = canClaim and COLOR_GREEN or Color3.fromRGB(52, 58, 76)

		for _, c in dailyCards do
			if c.Day <= streak then
				c.StatusLbl.Text = "CLAIMED ✓"
				c.StatusLbl.TextColor3 = COLOR_GREEN
				c.Stroke.Color = COLOR_GREEN
			elseif canClaim and c.Day == (streak % 7) + 1 then
				c.StatusLbl.Text = "READY!"
				c.StatusLbl.TextColor3 = COLOR_GOLD
				c.Stroke.Color = COLOR_GOLD
			else
				c.StatusLbl.Text = "DAY " .. tostring(c.Day)
				c.StatusLbl.TextColor3 = COLOR_MUTED
				c.Stroke.Color = STROKE_SUBTLE
			end
		end
	end
	if typeof(payload.Toast) == "string" and #payload.Toast > 0 then
		local ok = payload.Success == true
		dailyStatusLbl.Text = payload.Toast
		dailyStatusLbl.TextColor3 = ok and COLOR_GREEN or COLOR_RED
		play2D(ok and Config.Sounds.CashSound or Config.Sounds.Hit, 0.65, ok and 1.55 or 0.65)
	end
end)

----------------------------------------------------------------------
-- 3. Persistent Settings Modal
----------------------------------------------------------------------
local settingsBackdrop, settingsModal, settingsScale, settingsCloseBtn =
	makeModal("SettingsModal", "⚙ SETTINGS", COLOR_CYAN, 440, 390)

local settingsList = Instance.new("Frame")
settingsList.Position = UDim2.fromOffset(18, 58)
settingsList.Size = UDim2.new(1, -36, 1, -76)
settingsList.BackgroundTransparency = 1
settingsList.ZIndex = 12
settingsList.Parent = settingsModal

local settingsLayout = Instance.new("UIListLayout")
settingsLayout.Padding = UDim.new(0, 8)
settingsLayout.Parent = settingsList

local SETTING_ROWS = {
	{ Key = "SfxMuted", Label = "Mute All SFX" },
	{ Key = "HideOtherPets", Label = "Hide Other Players' Pets" },
	{ Key = "HidePopups", Label = "Hide Floating Cash/Damage Popups" },
	{ Key = "LowVFX", Label = "Low VFX Mode (Performance)" },
	{ Key = "TradeEnabled", Label = "Allow Trade Requests" },
	{ Key = "AutoSellEnabled", Label = "Auto-Sell When Full (Gamepass)" },
}

local settingBtns: { [string]: TextButton } = {}
local function refreshSettingsUI()
	for _, s in SETTING_ROWS do
		local b = settingBtns[s.Key]
		if b then
			local val = if s.Key == "TradeEnabled" then (player:GetAttribute(s.Key) ~= false) else (player:GetAttribute(s.Key) == true)
			b.Text = val and "ON" or "OFF"
			b.BackgroundColor3 = val and COLOR_GREEN or Color3.fromRGB(72, 42, 48)
		end
	end
end

for _, s in SETTING_ROWS do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 50)
	row.BackgroundColor3 = BG_CARD
	row.BorderSizePixel = 0
	row.ZIndex = 13
	row.Parent = settingsList
	addCorner(row, 11)
	addStroke(row, STROKE_SUBTLE, 1.2, 0.35)

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromOffset(14, 0)
	lbl.Size = UDim2.new(1, -104, 1, 0)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = s.Label
	lbl.TextSize = 15
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = COLOR_TEXT
	lbl.ZIndex = 14
	lbl.Parent = row

	local toggle = Instance.new("TextButton")
	toggle.AnchorPoint = Vector2.new(1, 0.5)
	toggle.Position = UDim2.new(1, -10, 0.5, 0)
	toggle.Size = UDim2.fromOffset(76, 32)
	toggle.BackgroundColor3 = Color3.fromRGB(72, 42, 48)
	toggle.BorderSizePixel = 0
	toggle.Font = Enum.Font.FredokaOne
	toggle.Text = "OFF"
	toggle.TextSize = 14
	toggle.TextColor3 = Color3.new(1, 1, 1)
	toggle.ZIndex = 14
	toggle.Parent = row
	addCorner(toggle, 8)
	settingBtns[s.Key] = toggle

	local key = s.Key
	toggle.MouseButton1Click:Connect(function()
		local cur = if key == "TradeEnabled" then (player:GetAttribute(key) ~= false) else (player:GetAttribute(key) == true)
		local nextVal = not cur
		player:SetAttribute(key, nextVal)
		UpdateSetting:FireServer(key, nextVal)
		refreshSettingsUI()
		play2D(Config.Sounds.ShopBuy, 0.5, 1.4)
	end)
	player:GetAttributeChangedSignal(key):Connect(refreshSettingsUI)
end

----------------------------------------------------------------------
-- Modal Open / Close Wiring
----------------------------------------------------------------------
local function closeAll()
	storeBackdrop.Visible = false
	dailyBackdrop.Visible = false
	settingsBackdrop.Visible = false
end

local function openOne(backdrop: Frame, sc: UIScale)
	closeAll()
	backdrop.Visible = true
	sc.Scale = 0.86
	TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

storeCloseBtn.MouseButton1Click:Connect(closeAll)
dailyCloseBtn.MouseButton1Click:Connect(closeAll)
settingsCloseBtn.MouseButton1Click:Connect(closeAll)

storeBtn.MouseButton1Click:Connect(function()
	if storeBackdrop.Visible then
		closeAll()
	else
		refreshStoreOwned()
		openOne(storeBackdrop, storeScale)
	end
end)

dailyBtn.MouseButton1Click:Connect(function()
	if dailyBackdrop.Visible then
		closeAll()
	else
		openOne(dailyBackdrop, dailyScale)
	end
end)

settingsBtn.MouseButton1Click:Connect(function()
	if settingsBackdrop.Visible then
		closeAll()
	else
		refreshSettingsUI()
		openOne(settingsBackdrop, settingsScale)
	end
end)
