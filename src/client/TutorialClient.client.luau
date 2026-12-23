-- TutorialClient
-- Cinematic Intro Animation on join + Clean "Want to play the Tutorial? (YES / NO)" popup,
-- followed by 5-step Guided Tutorial with glowing 3D directional Beam & completion reward (+150 Coins & +5 💎).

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
local CompleteTutorial = remotes:WaitForChild(Config.Remotes.CompleteTutorial) :: RemoteEvent

local function playChime(pitch: number, vol: number?)
	if player:GetAttribute("SfxMuted") == true then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = Config.Sounds.CrystalChime
	s.Volume = vol or 0.55
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 2.5)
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
-- 1. Cinematic Intro Animation (runs smoothly on join)
----------------------------------------------------------------------
local function playIntroAnimation()
	local introGui = Instance.new("ScreenGui")
	introGui.Name = "IntroCinematicHUD"
	introGui.ResetOnSpawn = false
	introGui.IgnoreGuiInset = true
	introGui.DisplayOrder = 40
	introGui.Parent = playerGui

	local overlay = Instance.new("Frame")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(10, 14, 24)
	overlay.BackgroundTransparency = 0.25
	overlay.BorderSizePixel = 0
	overlay.Parent = introGui

	local titleLbl = Instance.new("TextLabel")
	titleLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	titleLbl.Position = UDim2.fromScale(0.5, 0.44)
	titleLbl.Size = UDim2.new(0.85, 0, 0, 74)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Text = "⛏ DIG & FLOOD SIMULATOR"
	titleLbl.TextScaled = true
	titleLbl.TextColor3 = Color3.fromRGB(255, 215, 65)
	titleLbl.TextStrokeColor3 = Color3.fromRGB(10, 14, 24)
	titleLbl.TextStrokeTransparency = 0
	titleLbl.TextTransparency = 1
	titleLbl.Parent = overlay

	local subLbl = Instance.new("TextLabel")
	subLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	subLbl.Position = UDim2.fromScale(0.5, 0.54)
	subLbl.Size = UDim2.new(0.75, 0, 0, 32)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.GothamBold
	subLbl.Text = "DIG DEEP  •  ESCAPE THE RISING FLOOD  •  UNLOCK 10 ISLANDS"
	subLbl.TextScaled = true
	subLbl.TextColor3 = Color3.fromRGB(130, 230, 255)
	subLbl.TextTransparency = 1
	subLbl.Parent = overlay

	local titleScale = Instance.new("UIScale")
	titleScale.Scale = 0.65
	titleScale.Parent = titleLbl

	local skipIntroBtn = Instance.new("TextButton")
	skipIntroBtn.AnchorPoint = Vector2.new(1, 1)
	skipIntroBtn.Position = UDim2.new(1, -24, 1, -24)
	skipIntroBtn.Size = UDim2.fromOffset(120, 36)
	skipIntroBtn.BackgroundColor3 = Color3.fromRGB(28, 36, 54)
	skipIntroBtn.BackgroundTransparency = 0.2
	skipIntroBtn.BorderSizePixel = 0
	skipIntroBtn.Font = Enum.Font.FredokaOne
	skipIntroBtn.Text = "SKIP INTRO ⏭"
	skipIntroBtn.TextSize = 14
	skipIntroBtn.TextColor3 = Color3.fromRGB(220, 230, 245)
	skipIntroBtn.Parent = overlay
	addCorner(skipIntroBtn, 10)

	local skipped = false
	skipIntroBtn.MouseButton1Click:Connect(function()
		skipped = true
	end)

	-- Smooth camera sweep over Hub Island 1
	local cam = Workspace.CurrentCamera
	local hubOrigin = Config.Worlds[1].Origin
	local prevCamType = cam and cam.CameraType or Enum.CameraType.Custom
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
	end

	playChime(1.15, 0.5)
	TweenService:Create(titleLbl, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 0 }):Play()
	TweenService:Create(titleScale, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.0 }):Play()
	TweenService:Create(subLbl, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.2), { TextTransparency = 0 }):Play()

	local duration = 3.0
	local startT = os.clock()
	while not skipped do
		local t = math.clamp((os.clock() - startT) / duration, 0, 1)
		if cam then
			local angle = math.rad(-50 + t * 80)
			local radius = 115 - t * 22
			local height = 52 - t * 14
			local camPos = hubOrigin + Vector3.new(math.sin(angle) * radius, height, -24 - math.cos(angle) * radius)
			cam.CFrame = CFrame.lookAt(camPos, hubOrigin + Vector3.new(0, 2, -20))
		end
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end

	-- Fade out intro smoothly & return camera to player
	if cam then
		cam.CameraType = prevCamType
	end
	TweenService:Create(overlay, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(titleLbl, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	TweenService:Create(subLbl, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 1 }):Play()
	skipIntroBtn.Visible = false
	task.wait(0.45)
	introGui:Destroy()
end

----------------------------------------------------------------------
-- 2. Tutorial Yes / No Confirmation Popup
----------------------------------------------------------------------
local function askTutorialYesNo(): boolean
	local promptGui = Instance.new("ScreenGui")
	promptGui.Name = "TutorialPromptHUD"
	promptGui.ResetOnSpawn = false
	promptGui.IgnoreGuiInset = true
	promptGui.DisplayOrder = 35
	promptGui.Parent = playerGui

	local backdrop = Instance.new("Frame")
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
	backdrop.BackgroundTransparency = 0.45
	backdrop.BorderSizePixel = 0
	backdrop.Parent = promptGui

	local modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromOffset(440, 240)
	modal.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	modal.BorderSizePixel = 0
	modal.Parent = backdrop
	addCorner(modal, 20)
	addStroke(modal, Color3.fromRGB(55, 205, 255), 2.6)

	local sc = Instance.new("UIScale")
	sc.Scale = 0.78
	sc.Parent = modal
	TweenService:Create(sc, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(20, 18)
	title.Size = UDim2.new(1, -40, 0, 38)
	title.Font = Enum.Font.FredokaOne
	title.Text = "⛏ START GUIDED TUTORIAL?"
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 215, 65)
	title.Parent = modal

	local desc = Instance.new("TextLabel")
	desc.BackgroundTransparency = 1
	desc.Position = UDim2.fromOffset(24, 66)
	desc.Size = UDim2.new(1, -48, 0, 74)
	desc.Font = Enum.Font.GothamBold
	desc.Text = "Want a quick 5-step guide with a glowing path showing how to Dig, Sell, Upgrade Gear, Fly your Jetpack & Hatch Pets?\n🎁 Completion Bonus: +150 Coins & +5 💎 Diamonds!"
	desc.TextWrapped = true
	desc.TextSize = 14
	desc.TextColor3 = Color3.fromRGB(225, 235, 250)
	desc.Parent = modal

	local yesBtn = Instance.new("TextButton")
	yesBtn.AnchorPoint = Vector2.new(0, 1)
	yesBtn.Position = UDim2.new(0, 22, 1, -20)
	yesBtn.Size = UDim2.new(0.47, -14, 0, 48)
	yesBtn.BackgroundColor3 = Color3.fromRGB(55, 215, 110)
	yesBtn.BorderSizePixel = 0
	yesBtn.Font = Enum.Font.FredokaOne
	yesBtn.Text = "✅ YES — GUIDE ME!"
	yesBtn.TextSize = 17
	yesBtn.TextColor3 = Color3.new(1, 1, 1)
	yesBtn.Parent = modal
	addCorner(yesBtn, 12)

	local noBtn = Instance.new("TextButton")
	noBtn.AnchorPoint = Vector2.new(1, 1)
	noBtn.Position = UDim2.new(1, -22, 1, -20)
	noBtn.Size = UDim2.new(0.47, -14, 0, 48)
	noBtn.BackgroundColor3 = Color3.fromRGB(68, 46, 58)
	noBtn.BorderSizePixel = 0
	noBtn.Font = Enum.Font.FredokaOne
	noBtn.Text = "✖ NO — SKIP"
	noBtn.TextSize = 17
	noBtn.TextColor3 = Color3.fromRGB(255, 210, 215)
	noBtn.Parent = modal
	addCorner(noBtn, 12)

	local choice: boolean? = nil
	yesBtn.MouseButton1Click:Connect(function()
		playChime(1.45, 0.6)
		choice = true
	end)
	noBtn.MouseButton1Click:Connect(function()
		playChime(0.85, 0.4)
		choice = false
	end)

	while choice == nil do
		task.wait(0.05)
	end
	promptGui:Destroy()
	return choice == true
end

----------------------------------------------------------------------
-- 3. Main Flow: Intro -> Yes/No Prompt -> 5-Step Guided Tutorial
----------------------------------------------------------------------
task.spawn(function()
	local deadline = os.clock() + 8
	while player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
		task.wait(0.1)
	end

	-- Always play the sleek cinematic intro on join
	playIntroAnimation()

	if player:GetAttribute("TutorialCompleted") == true then
		return
	end

	local wantsTutorial = askTutorialYesNo()
	if not wantsTutorial then
		CompleteTutorial:FireServer(true)
		return
	end

	local tutGui = Instance.new("ScreenGui")
	tutGui.Name = "TutorialHUD"
	tutGui.ResetOnSpawn = false
	tutGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	tutGui.DisplayOrder = 14
	tutGui.Parent = playerGui

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 62)
	card.Size = UDim2.fromOffset(470, 64)
	card.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.Parent = tutGui
	addCorner(card, 14)
	local st = addStroke(card, Color3.fromRGB(55, 205, 255), 2)

	local stepLbl = Instance.new("TextLabel")
	stepLbl.BackgroundTransparency = 1
	stepLbl.Position = UDim2.fromOffset(14, 6)
	stepLbl.Size = UDim2.new(1, -138, 0, 18)
	stepLbl.Font = Enum.Font.GothamBold
	stepLbl.Text = "TUTORIAL  (1 / 5)"
	stepLbl.TextSize = 11
	stepLbl.TextXAlignment = Enum.TextXAlignment.Left
	stepLbl.TextColor3 = Color3.fromRGB(255, 210, 55)
	stepLbl.Parent = card

	local msgLbl = Instance.new("TextLabel")
	msgLbl.BackgroundTransparency = 1
	msgLbl.Position = UDim2.fromOffset(14, 24)
	msgLbl.Size = UDim2.new(1, -138, 0, 34)
	msgLbl.Font = Enum.Font.FredokaOne
	msgLbl.Text = "Hold Left-Click in the pit to dig 5 blocks!"
	msgLbl.TextWrapped = true
	msgLbl.TextSize = 15
	msgLbl.TextXAlignment = Enum.TextXAlignment.Left
	msgLbl.TextColor3 = Color3.fromRGB(245, 248, 255)
	msgLbl.Parent = card

	local skipBtn = Instance.new("TextButton")
	skipBtn.AnchorPoint = Vector2.new(1, 0.5)
	skipBtn.Position = UDim2.new(1, -10, 0.5, 0)
	skipBtn.Size = UDim2.fromOffset(112, 36)
	skipBtn.BackgroundColor3 = Color3.fromRGB(70, 44, 54)
	skipBtn.BorderSizePixel = 0
	skipBtn.Font = Enum.Font.FredokaOne
	skipBtn.Text = "SKIP TUTORIAL"
	skipBtn.TextSize = 12
	skipBtn.TextColor3 = Color3.fromRGB(255, 210, 215)
	skipBtn.Parent = card
	addCorner(skipBtn, 9)

	-- Glowing 3D Directional Beam Guide
	local targetPart = Instance.new("Part")
	targetPart.Name = "TutorialBeacon"
	targetPart.Anchored = true
	targetPart.CanCollide = false
	targetPart.CanQuery = false
	targetPart.CanTouch = false
	targetPart.Transparency = 1
	targetPart.Size = Vector3.new(1, 1, 1)
	targetPart.Parent = Workspace

	local attTarget = Instance.new("Attachment")
	attTarget.Parent = targetPart

	local beam = Instance.new("Beam")
	beam.Color = ColorSequence.new(Color3.fromRGB(55, 225, 255), Color3.fromRGB(255, 215, 55))
	beam.Width0 = 0.65
	beam.Width1 = 1.15
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.TextureSpeed = 2.5
	beam.Attachment1 = attTarget
	beam.Parent = targetPart

	local attPlayer: Attachment? = nil
	local function attachToChar(char: Model)
		local root = char:WaitForChild("HumanoidRootPart", 5)
		if root and root:IsA("BasePart") then
			if attPlayer then
				attPlayer:Destroy()
			end
			local a = Instance.new("Attachment")
			a.Parent = root
			attPlayer = a
			beam.Attachment0 = a
		end
	end
	if player.Character then
		task.spawn(attachToChar, player.Character)
	end
	local charConn = player.CharacterAdded:Connect(attachToChar)

	local finished = false
	local hbConn: RBXScriptConnection? = nil

	local function cleanup()
		finished = true
		if hbConn then
			hbConn:Disconnect()
			hbConn = nil
		end
		charConn:Disconnect()
		if attPlayer then
			attPlayer:Destroy()
		end
		targetPart:Destroy()
		tutGui:Destroy()
	end

	skipBtn.MouseButton1Click:Connect(function()
		if finished then
			return
		end
		CompleteTutorial:FireServer(true)
		cleanup()
	end)

	-- 5 Guided Steps synced to the Phase 7+ Branching Hub coordinates
	local hubOrigin = Config.Worlds[1].Origin
	local STEPS = {
		{ Text = "Hold Left-Click in the pit to dig 5 blocks!", Target = hubOrigin + Vector3.new(0, 3, 0) },
		{ Text = "Walk onto the glowing green SELL ZONE to cash in!", Target = hubOrigin + Vector3.new(-32, 3, -74) },
		{ Text = "Visit the SHOVELS booth on the Left Branch to upgrade!", Target = hubOrigin + Vector3.new(-42, 3, -108) },
		{ Text = "Hold SPACE in mid-air (or tap BOOST) to try your Jetpack!", Target = hubOrigin + Vector3.new(0, 14, -84) },
		{ Text = "Head Right to the Egg Pedestal to hatch a Pet!", Target = hubOrigin + Vector3.new(102, 3, 16) },
	}

	local step = 1
	local startCash = 0
	local ls = player:WaitForChild("leaderstats", 8)
	local cashVal = ls and ls:FindFirstChild("Cash")
	if cashVal and (cashVal:IsA("NumberValue") or cashVal:IsA("IntValue")) then
		startCash = (cashVal :: any).Value
	end

	local function updateStepUI()
		local def = STEPS[step]
		if not def then
			return
		end
		stepLbl.Text = string.format("TUTORIAL  (%d / %d)", step, #STEPS)
		msgLbl.Text = def.Text
		targetPart.Position = def.Target
	end
	updateStepUI()

	local function advanceStep()
		playChime(1.4 + step * 0.12, 0.6)
		step += 1
		if step > #STEPS then
			CompleteTutorial:FireServer(false)
			stepLbl.Text = "TUTORIAL COMPLETE!"
			msgLbl.Text = "Reward: +150 Coins & +5 Diamonds!"
			st.Color = Color3.fromRGB(65, 225, 115)
			beam.Enabled = false
			skipBtn.Visible = false
			task.delay(3.0, cleanup)
			return
		end
		if step == 2 and cashVal and (cashVal:IsA("NumberValue") or cashVal:IsA("IntValue")) then
			startCash = (cashVal :: any).Value
		end
		updateStepUI()
	end

	hbConn = RunService.Heartbeat:Connect(function()
		if finished or step > #STEPS then
			return
		end
		if player:GetAttribute("TutorialCompleted") == true then
			cleanup()
			return
		end

		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")

		if step == 1 then
			local items = player:GetAttribute("BackpackItems")
			if typeof(items) == "number" and items >= 5 then
				advanceStep()
			end
		elseif step == 2 then
			if cashVal and (cashVal:IsA("NumberValue") or cashVal:IsA("IntValue")) and (cashVal :: any).Value > startCash then
				advanceStep()
			end
		elseif step == 3 then
			local sh = player:GetAttribute("OwnedShovelLevel")
			local nearShop = root and root:IsA("BasePart") and (root.Position - STEPS[3].Target).Magnitude < 16
			if (typeof(sh) == "number" and sh >= 2) or nearShop then
				advanceStep()
			end
		elseif step == 4 then
			if player:GetAttribute("JetpackActive") == true then
				advanceStep()
			end
		elseif step == 5 then
			local pets = player:GetAttribute("OwnedPetsJson")
			local nearEgg = root and root:IsA("BasePart") and (root.Position - STEPS[5].Target).Magnitude < 16
			if (typeof(pets) == "string" and #pets > 4) or nearEgg then
				advanceStep()
			end
		end
	end)
end)
