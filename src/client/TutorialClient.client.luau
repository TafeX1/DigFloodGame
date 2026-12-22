-- TutorialClient
-- Interactive First-Time Player Tutorial with glowing 3D directional Beam,
-- sleek instruction card, always-visible SKIP TUTORIAL button, and completion reward (+$150 & +5 💎).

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

-- Wait for DataManager to finish loading saved TutorialCompleted flag
task.spawn(function()
	local deadline = os.clock() + 8
	while player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
		task.wait(0.1)
	end
	if player:GetAttribute("TutorialCompleted") == true then
		return
	end

	----------------------------------------------------------------------
	-- Tutorial UI Banner (Top-Center below Timer, with always-visible SKIP)
	----------------------------------------------------------------------
	local tutGui = Instance.new("ScreenGui")
	tutGui.Name = "TutorialHUD"
	tutGui.ResetOnSpawn = false
	tutGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	tutGui.DisplayOrder = 5
	tutGui.Parent = playerGui

	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 62)
	card.Size = UDim2.fromOffset(470, 64)
	card.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.Parent = tutGui
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 14)
	cc.Parent = card
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(55, 205, 255)
	st.Thickness = 2
	st.Parent = card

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
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0, 9)
	sc.Parent = skipBtn

	----------------------------------------------------------------------
	-- Glowing 3D Directional Beam Guide
	----------------------------------------------------------------------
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

	local function playChime(pitch: number)
		local s = Instance.new("Sound")
		s.SoundId = Config.Sounds.CashSound
		s.Volume = 0.75
		s.PlaybackSpeed = pitch
		s.Parent = SoundService
		s:Play()
		Debris:AddItem(s, 2.5)
	end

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

	----------------------------------------------------------------------
	-- 5 Guided Steps on Hub Island 1
	----------------------------------------------------------------------
	local hubOrigin = Config.Worlds[1].Origin
	local STEPS = {
		{ Text = "Hold Left-Click in the pit to dig 5 blocks!", Target = hubOrigin + Vector3.new(0, 3, 0) },
		{ Text = "Walk onto the glowing green SELL ZONE to cash in!", Target = hubOrigin + Vector3.new(-38, 3, -76) },
		{ Text = "Visit the SHOVELS booth to preview or buy an upgrade!", Target = hubOrigin + Vector3.new(-90, 3, -114) },
		{ Text = "Hold SPACE in mid-air (or tap BOOST) to try your Jetpack!", Target = hubOrigin + Vector3.new(0, 14, -76) },
		{ Text = "Walk to the Egg Pedestal to hatch a Pet & place it on your Land!", Target = hubOrigin + Vector3.new(98, 3, 24) },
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
		playChime(1.4 + step * 0.12)
		step += 1
		if step > #STEPS then
			CompleteTutorial:FireServer(false)
			stepLbl.Text = "TUTORIAL COMPLETE!"
			msgLbl.Text = "Reward: +$150 Cash & +5 Diamonds!"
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
		TweenService:Create(card, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(482, 68),
		}):Play()
		task.delay(0.18, function()
			if not finished then
				TweenService:Create(card, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Size = UDim2.fromOffset(470, 64),
				}):Play()
			end
		end)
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
			local ownedShovel = player:GetAttribute("OwnedShovelLevel")
			if (typeof(ownedShovel) == "number" and ownedShovel >= 2)
				or (root and root:IsA("BasePart") and (root.Position - STEPS[3].Target).Magnitude < 16) then
				advanceStep()
			end
		elseif step == 4 then
			if player:GetAttribute("JetpackActive") == true then
				advanceStep()
			end
		elseif step == 5 then
			local petsJson = player:GetAttribute("OwnedPetsJson")
			if (typeof(petsJson) == "string" and #petsJson > 5)
				or (root and root:IsA("BasePart") and (root.Position - STEPS[5].Target).Magnitude < 14) then
				advanceStep()
			end
		end
	end)
end)
