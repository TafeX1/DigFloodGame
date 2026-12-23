-- EventsClient
-- Lightweight Phase 8 Client HUD & VFX:
-- 1) Flood Leviathan Core Boss Health Bar + Hit/Shatter Popups & SFX
-- 2) Fault Lines / Quake subtle camera shake + crack/collapse VFX & SFX
-- 3) Compact Live Server Flood Race Mini-Leaderboard (respects SfxMuted & HidePopups)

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

local BossState = remotes:WaitForChild(Config.Remotes.BossState) :: RemoteEvent
local BossHit = remotes:WaitForChild(Config.Remotes.BossHit) :: RemoteEvent
local FaultLineFX = remotes:WaitForChild(Config.Remotes.FaultLineFX) :: RemoteEvent
local FloodRaceState = remotes:WaitForChild(Config.Remotes.FloodRaceState) :: RemoteEvent

local BG_DARK = Color3.fromRGB(16, 20, 30)
local COLOR_PURPLE = Color3.fromRGB(175, 85, 255)
local COLOR_CYAN = Color3.fromRGB(55, 205, 255)
local COLOR_GOLD = Color3.fromRGB(255, 205, 55)
local COLOR_RED = Color3.fromRGB(255, 75, 85)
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

----------------------------------------------------------------------
-- Subtle Quake / Boss Camera Shake
----------------------------------------------------------------------
local eventShake = 0
local function triggerShake(amount: number)
	if player:GetAttribute("LowVFX") == true then
		return
	end
	eventShake = math.min(0.45, math.max(eventShake, amount))
end

RunService:BindToRenderStep("WorldEventsShake", Enum.RenderPriority.Camera.Value + 2, function(dt: number)
	local cam = Workspace.CurrentCamera
	if cam and eventShake > 0.005 then
		local rx = (math.random() - 0.5) * 2 * eventShake
		local ry = (math.random() - 0.5) * 2 * eventShake
		cam.CFrame = cam.CFrame * CFrame.new(rx, ry, 0)
	end
	if eventShake > 0 then
		eventShake = math.max(0, eventShake - dt * 1.9)
	end
end)

----------------------------------------------------------------------
-- ScreenGui
----------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "WorldEventsHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 8
gui.Parent = playerGui

-- 1) Leviathan Core Boss Bar (Top-Center cleanly below Full-Backpack banner)
local bossBar = Instance.new("Frame")
bossBar.Name = "LeviathanBossBar"
bossBar.AnchorPoint = Vector2.new(0.5, 0)
bossBar.Position = UDim2.new(0.5, 0, 0, 154)
bossBar.Size = UDim2.fromOffset(390, 50)
bossBar.BackgroundColor3 = BG_DARK
bossBar.BackgroundTransparency = 0.08
bossBar.BorderSizePixel = 0
bossBar.Visible = false
bossBar.Parent = gui
addCorner(bossBar, 14)
local bossStroke = addStroke(bossBar, COLOR_PURPLE, 2.2)

local bossTitle = Instance.new("TextLabel")
bossTitle.BackgroundTransparency = 1
bossTitle.Position = UDim2.fromOffset(12, 4)
bossTitle.Size = UDim2.new(1, -24, 0, 22)
bossTitle.Font = Enum.Font.FredokaOne
bossTitle.Text = "🐉 LEVIATHAN CORE SHIELD"
bossTitle.TextSize = 15
bossTitle.TextColor3 = COLOR_TEXT
bossTitle.Parent = bossBar

local bossTrack = Instance.new("Frame")
bossTrack.Position = UDim2.fromOffset(12, 30)
bossTrack.Size = UDim2.new(1, -24, 0, 12)
bossTrack.BackgroundColor3 = Color3.fromRGB(36, 42, 60)
bossTrack.BorderSizePixel = 0
bossTrack.ClipsDescendants = true
bossTrack.Parent = bossBar
addCorner(bossTrack, 6)

local bossFill = Instance.new("Frame")
bossFill.Size = UDim2.fromScale(1, 1)
bossFill.BackgroundColor3 = COLOR_PURPLE
bossFill.BorderSizePixel = 0
bossFill.Parent = bossTrack
addCorner(bossFill, 6)

-- 2) Compact Live Server Flood Race Mini-Leaderboard (Right Side cleanly below Relics button)
local raceCard = Instance.new("Frame")
raceCard.Name = "FloodRaceCard"
raceCard.AnchorPoint = Vector2.new(1, 0)
raceCard.Position = UDim2.new(1, -16, 0, 260)
raceCard.Size = UDim2.fromOffset(224, 122)
raceCard.BackgroundColor3 = BG_DARK
raceCard.BackgroundTransparency = 0.1
raceCard.BorderSizePixel = 0
raceCard.Visible = false
raceCard.Parent = gui
addCorner(raceCard, 12)
addStroke(raceCard, COLOR_CYAN, 1.8)

local raceHeader = Instance.new("TextLabel")
raceHeader.BackgroundTransparency = 1
raceHeader.Position = UDim2.fromOffset(10, 6)
raceHeader.Size = UDim2.new(1, -20, 0, 22)
raceHeader.Font = Enum.Font.FredokaOne
raceHeader.Text = "🏁 FLOOD ORE RACE • 45s"
raceHeader.TextSize = 14
raceHeader.TextXAlignment = Enum.TextXAlignment.Left
raceHeader.TextColor3 = COLOR_CYAN
raceHeader.Parent = raceCard

local raceRows: { TextLabel } = {}
for i = 1, 3 do
	local row = Instance.new("TextLabel")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(10, 28 + (i - 1) * 28)
	row.Size = UDim2.new(1, -20, 0, 24)
	row.Font = Enum.Font.GothamBold
	row.Text = string.format("#%d  ---", i)
	row.TextSize = 12
	row.TextTruncate = Enum.TextTruncate.AtEnd
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextColor3 = i == 1 and COLOR_GOLD or COLOR_TEXT
	row.Parent = raceCard
	table.insert(raceRows, row)
end

----------------------------------------------------------------------
-- World VFX Helpers
----------------------------------------------------------------------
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
	Debris:AddItem(p, 1.2)

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(180, 46)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 160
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

	TweenService:Create(p, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = pos + Vector3.new(0, 5.5, 0),
	}):Play()
end

local function spawnBurst(pos: Vector3, color: Color3, count: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.5, 0.5, 0.5)
	p.Position = pos
	p.Parent = Workspace
	Debris:AddItem(p, 1.2)

	local em = Instance.new("ParticleEmitter")
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	em.LightEmission = 0.9
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	em.Lifetime = NumberRange.new(0.35, 0.75)
	em.Speed = NumberRange.new(10, 24)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Rate = 0
	em.Parent = p
	em:Emit(player:GetAttribute("LowVFX") == true and math.max(3, math.floor(count * 0.25)) or count)
end

----------------------------------------------------------------------
-- Remote Listeners
----------------------------------------------------------------------
BossState.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if not payload.Active then
		bossBar.Visible = false
		return
	end
	bossBar.Visible = true
	local phase = payload.Phase
	local sec = payload.TimeLeft or 0
	if phase == "Shield" then
		bossTitle.Text = string.format("🐉 LEVIATHAN CORE SHIELD  •  %d Nodes  •  %ds", payload.NodesLeft or 0, sec)
		bossStroke.Color = COLOR_PURPLE
		bossFill.BackgroundColor3 = COLOR_PURPLE
		TweenService:Create(bossFill, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(math.clamp(payload.HPFraction or 0, 0, 1), 1),
		}):Play()
	elseif phase == "Escape" then
		bossTitle.Text = string.format("🌊 LEVIATHAN SURGE — REACH SAFETY! (%ds)", sec)
		bossStroke.Color = COLOR_RED
		bossFill.BackgroundColor3 = COLOR_RED
		bossFill.Size = UDim2.fromScale(math.clamp(sec / math.max(1, Config.WorldEvents.BossEscapeDuration), 0, 1), 1)
	end
end)

BossHit.OnClientEvent:Connect(function(data: any)
	if typeof(data) ~= "table" or typeof(data.Position) ~= "Vector3" then
		return
	end
	local isMine = data.DiggerId == player.UserId
	if data.Shattered then
		spawnBurst(data.Position, COLOR_CYAN, 36)
		if isMine then
			triggerShake(0.32)
			play2D(Config.Sounds.CrystalChime, 0.65, 1.55)
			spawnPopup(data.Position + Vector3.new(0, 2, 0), "💥 SHIELD SHATTERED!", COLOR_CYAN)
		end
	elseif isMine then
		spawnBurst(data.Position, COLOR_PURPLE, 12)
		play2D(Config.Sounds.CrystalChime, 0.32, 1.15 + math.random() * 0.2)
		local msg = string.format("+%d %s%s", data.Cash or 0, tostring(data.CurrencyIcon or ""), data.GotDiamond and "  +1 💎!" or "")
		spawnPopup(data.Position + Vector3.new(0, 1.5, 0), msg, data.GotDiamond and COLOR_GOLD or COLOR_CYAN)
	end
end)

FaultLineFX.OnClientEvent:Connect(function(stage: string, positions: any)
	if stage == "Warning" then
		triggerShake(0.14)
		play2D(Config.Sounds.DeepCrack, 0.35, 0.72)
		if typeof(positions) == "table" and typeof(positions[1]) == "Vector3" then
			spawnPopup(positions[1] + Vector3.new(0, 4, 0), "⚠️ FAULT LINE QUAKE!", Color3.fromRGB(255, 135, 45))
		end
	elseif stage == "Collapse" then
		triggerShake(0.34)
		play2D(Config.Sounds.Break, 0.45, 0.78)
		if typeof(positions) == "table" then
			for _, pos in positions do
				if typeof(pos) == "Vector3" then
					spawnBurst(pos, Color3.fromRGB(255, 200, 55), 16)
				end
			end
			if typeof(positions[1]) == "Vector3" then
				spawnPopup(positions[1] + Vector3.new(0, 3.5, 0), "✨ RARE VEIN EXPOSED!", COLOR_GOLD)
			end
		end
	end
end)

FloodRaceState.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	if not payload.Active then
		raceCard.Visible = false
		return
	end
	raceCard.Visible = true
	raceHeader.Text = string.format("🏁 FLOOD ORE RACE • %ds", payload.TimeLeft or 0)
	local board = payload.Board
	for i = 1, 3 do
		local entry = typeof(board) == "table" and board[i] or nil
		if entry then
			raceRows[i].Text = string.format("#%d  %s — %d", i, tostring(entry.Name), math.floor(entry.Score or 0))
		else
			raceRows[i].Text = string.format("#%d  ---", i)
		end
	end
end)
