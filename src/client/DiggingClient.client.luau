-- DiggingClient
-- Supports hold-to-dig (mouse & touch), server dig requests, and crisp VFX/SFX:
-- hit sounds (random pitch), block punch tween, shard particles, debris, rare layer bursts,
-- rapid-dig combo popups with rising pitch SFX, camera micro-shake, and backpack full feedback.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)
local DigRequest = remotes:WaitForChild(Config.Remotes.DigRequest) :: RemoteEvent
local DigFeedback = remotes:WaitForChild(Config.Remotes.DigFeedback) :: RemoteEvent
local SellFeedback = remotes:WaitForChild(Config.Remotes.SellFeedback) :: RemoteEvent

local DIG = Config.Digging
local BLOCK_SIZE = Vector3.one * Config.Mine.BlockSize
local SHARD_TEXTURE = "rbxasset://textures/particles/SquareParticle.png"
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local lastSwing = 0
local lastFullPopup = 0
local isHoldingDig = false
local equippedTool: Tool? = nil

-- Combo state
local comboCount = 0
local lastBreakTime = 0
local COMBO_WINDOW = 2.4

-- Camera micro-shake state
local shakeIntensity = 0

local hookedTools: { [Tool]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local blockTweens: { [BasePart]: Tween } = setmetatable({}, { __mode = "k" }) :: any

-- Local-only folder for effect parts
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFX"
fxFolder.Parent = Workspace

task.spawn(function()
	local preload = {}
	for _, id in Config.Sounds do
		local sound = Instance.new("Sound")
		sound.SoundId = id
		table.insert(preload, sound)
	end
	pcall(function()
		ContentProvider:PreloadAsync(preload)
	end)
end)

----------------------------------------------------------------------
-- Camera micro-shake (block breaks + flood warning/rising)
----------------------------------------------------------------------
local function addCameraShake(amount: number)
	if player:GetAttribute("LowVFX") == true then
		return
	end
	shakeIntensity = math.min(0.65, math.max(shakeIntensity, amount))
end

RunService:BindToRenderStep("DigFloodCamShake", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local floodShake = player:GetAttribute("FloodShake")
	local ambient = typeof(floodShake) == "number" and floodShake or 0
	local total = math.max(shakeIntensity, ambient)

	if total > 0.004 then
		local rx = (math.random() - 0.5) * 2 * total
		local ry = (math.random() - 0.5) * 2 * total
		camera.CFrame = camera.CFrame * CFrame.new(rx, ry, 0)
	end

	if shakeIntensity > 0 then
		shakeIntensity = math.max(0, shakeIntensity - dt * 2.6)
	end
end)

----------------------------------------------------------------------
-- FX helpers
----------------------------------------------------------------------
local function makeFxPart(position: Vector3, lifetime: number): Part
	local part = Instance.new("Part")
	part.Name = "FX"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Position = position
	part.Parent = fxFolder
	Debris:AddItem(part, lifetime)
	return part
end

local function facePosition(center: Vector3): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then
		return center
	end
	local offset = camera.CFrame.Position - center
	if offset.Magnitude < 0.01 then
		return center
	end
	return center + offset.Unit * (Config.Mine.BlockSize * 0.55)
end

local function play3D(soundId: string, position: Vector3, volume: number, speed: number)
	if player:GetAttribute("SfxMuted") == true then
		return
	end
	local holder = makeFxPart(position, 3)
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.PlaybackSpeed = speed
	sound.RollOffMaxDistance = 90
	sound.Parent = holder
	sound:Play()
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

-- Anti-clipping Sound Pool + 0.09s Cooldown & Gentle 0.92-1.12 Pitch Variation
local digPool: { Sound } = {}
local digPoolIdx = 1
local lastDigSfxTime = 0
for i = 1, 3 do
	local s = Instance.new("Sound")
	s.Name = "DigPool_" .. tostring(i)
	s.Parent = SoundService
	digPool[i] = s
end

local function playMaterialDigSFX(layerIndex: number, isBreak: boolean, comboBoost: number, isMine: boolean, pos: Vector3)
	if player:GetAttribute("SfxMuted") == true then
		return
	end
	local now = os.clock()
	if isMine and not isBreak and (now - lastDigSfxTime) < 0.09 then
		return
	end
	if isMine then
		lastDigSfxTime = now
	end

	local idx = math.clamp(math.floor(layerIndex), 1, #Config.Layers)
	local profile = Config.MaterialDigSFX[idx] or Config.MaterialDigSFX[1]
	local soundKey = isBreak and profile.BreakSound or profile.HitSound
	local soundId = (Config.Sounds :: any)[soundKey] or Config.Sounds.Hit
	local basePitch = isBreak and profile.BreakPitch or profile.HitPitch
	local baseVol = isBreak and profile.BreakVol or profile.HitVol
	-- Gentle, relaxing 0.92..1.12 random pitch variation + soft combo lift
	local pitch = basePitch * (0.92 + math.random() * 0.20) + comboBoost * 0.5

	if isMine then
		local s = digPool[digPoolIdx]
		digPoolIdx = (digPoolIdx % #digPool) + 1
		s:Stop()
		s.SoundId = soundId
		s.Volume = baseVol
		s.PlaybackSpeed = math.clamp(pitch, 0.60, 1.95)
		s:Play()
	else
		play3D(soundId, pos, baseVol * 0.4, math.clamp(pitch, 0.60, 1.95))
	end
end

local function burst(position: Vector3, color: Color3, count: number, speed: number, texture: string, lightEmission: number?)
	local holder = makeFxPart(position, 1.6)
	local attachment = Instance.new("Attachment")
	attachment.Parent = holder

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = lightEmission or 0.15
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Lifetime = NumberRange.new(0.35, 0.75)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, -45, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-300, 300)
	emitter.Drag = 2
	emitter.Rate = 0
	emitter.Parent = attachment
	local emitCount = player:GetAttribute("LowVFX") == true and math.max(2, math.floor(count * 0.25)) or count
	emitter:Emit(emitCount)
end

local function spawnDebris(position: Vector3, color: Color3, count: number, material: Enum.Material?)
	if player:GetAttribute("LowVFX") == true then
		return
	end
	for _ = 1, count do
		local size = 0.55 + math.random() * 0.75
		local chunk = Instance.new("Part")
		chunk.Name = "Debris"
		chunk.Size = Vector3.new(size, size, size)
		chunk.Color = color
		chunk.Material = material or Enum.Material.SmoothPlastic
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.Massless = true
		chunk.CFrame = CFrame.new(position + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3)
			* CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		chunk.Parent = fxFolder
		chunk.AssemblyLinearVelocity =
			Vector3.new((math.random() - 0.5) * 32, 16 + math.random() * 16, (math.random() - 0.5) * 32)
		chunk.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, math.random() * 10)
		TweenService:Create(chunk, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Size = Vector3.new(0.05, 0.05, 0.05),
		}):Play()
		Debris:AddItem(chunk, 0.75)
	end
end

local function popup(position: Vector3, text: string, color: Color3, scale: number)
	if player:GetAttribute("HidePopups") == true then
		return
	end
	local holder = makeFxPart(position, 1.3)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(0, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 200
	gui.Adornee = holder
	gui.Parent = holder

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0
	label.Parent = gui

	local fullSize = UDim2.fromOffset(math.floor(165 * scale), math.floor(52 * scale))
	TweenService:Create(gui, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = fullSize }):Play()
	TweenService:Create(holder, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = position + Vector3.new(0, 6.2, 0),
	}):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.75),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
end

local function punchBlock(block: BasePart, isCrit: boolean)
	if not block.Parent then
		return
	end
	local existing = blockTweens[block]
	if existing then
		existing:Cancel()
	end
	-- Crisp squash-and-stretch recoil
	block.Size = Vector3.new(BLOCK_SIZE.X * 1.09, BLOCK_SIZE.Y * 0.78, BLOCK_SIZE.Z * 1.09)
	local tween = TweenService:Create(block, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = BLOCK_SIZE,
	})
	blockTweens[block] = tween
	tween.Completed:Connect(function()
		if blockTweens[block] == tween then
			blockTweens[block] = nil
		end
	end)
	tween:Play()

	-- Brief glowing damage flash
	local oldHighlight = block:FindFirstChild("HitFlash")
	if oldHighlight then
		oldHighlight:Destroy()
	end
	local hl = Instance.new("Highlight")
	hl.Name = "HitFlash"
	hl.FillColor = isCrit and Color3.fromRGB(255, 215, 45) or Color3.new(1, 1, 1)
	hl.FillTransparency = isCrit and 0.25 or 0.55
	hl.OutlineColor = isCrit and Color3.fromRGB(255, 240, 120) or Color3.new(1, 1, 1)
	hl.OutlineTransparency = 0.2
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Parent = block
	TweenService:Create(hl, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	Debris:AddItem(hl, 0.16)
end

local function randomPitch(): number
	return 0.9 + math.random() * 0.2
end

----------------------------------------------------------------------
-- Input / Hold-to-Dig
----------------------------------------------------------------------
local function playSwingAnimation(tool: Tool)
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	Debris:AddItem(anim, 0.5)
end

local function getSwingCooldown(): number
	local evtKey = ReplicatedStorage:GetAttribute("ActiveEvent")
	local evt = Config.GetSpecialEvent(typeof(evtKey) == "string" and evtKey or "Normal")
	local gloveLvl = player:GetAttribute("DigGlovesLevel")
	local gloveMult = Config.GetDigGloves(typeof(gloveLvl) == "number" and gloveLvl or 1).SpeedMult
	local digEnd = player:GetAttribute("TempDigBoostEnd")
	local tempDigMult = (typeof(digEnd) == "number" and digEnd > os.time()) and 2.0 or 1.0
	local feverEnd = player:GetAttribute("FeverOverdriveEnd")
	local feverMult = (typeof(feverEnd) == "number" and feverEnd > os.time()) and Config.Fever.OverdriveSpeedMult or 1.0
	local petDigAttr = player:GetAttribute("PetDigBonus")
	local petDigMult = 1 + (typeof(petDigAttr) == "number" and math.clamp(petDigAttr, 0, Config.PetUpgrades.MaxTotalDigBonus) or 0)
	return math.max(0.06, DIG.SwingCooldown / (evt.DigSpeedMult * gloveMult * tempDigMult * feverMult * petDigMult))
end

local function tryDig(tool: Tool)
	local now = os.clock()
	if now - lastSwing < getSwingCooldown() then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, fxFolder }

	local ray = mouse.UnitRay
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	lastSwing = now
	playSwingAnimation(tool)

	if not result then
		return
	end
	local part = result.Instance
	local isBossNode = part:GetAttribute("BossNode") == true
	local isShaftTarget = part:GetAttribute("ShaftRock") == true or part:GetAttribute("ShaftCrystal") == true
	if not part:GetAttribute("MineBlock") and not isBossNode and not isShaftTarget then
		return
	end
	local maxReach = (isBossNode or isShaftTarget) and (DIG.ClientReach + 12) or DIG.ClientReach
	if (root.Position - part.Position).Magnitude > maxReach then
		popup(result.Position, "Too far!", Color3.fromRGB(255, 220, 120), 0.7)
		return
	end

	DigRequest:FireServer(part)
end

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= DIG.ToolName or hookedTools[tool] then
		return
	end
	hookedTools[tool] = true
	if tool.Parent == player.Character then
		equippedTool = tool
	end
	tool.Equipped:Connect(function()
		equippedTool = tool
	end)
	tool.Unequipped:Connect(function()
		if equippedTool == tool then
			equippedTool = nil
		end
		isHoldingDig = false
	end)
	tool.Activated:Connect(function()
		tryDig(tool)
	end)
end

local function onCharacterAdded(character: Model)
	equippedTool = nil
	isHoldingDig = false
	character.ChildAdded:Connect(hookTool)
	for _, child in character:GetChildren() do
		hookTool(child)
	end
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isHoldingDig = true
		if equippedTool then
			tryDig(equippedTool)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		isHoldingDig = false
	end
end)

-- Continuous digging while holding mouse button or touch + Combo Meter decay
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if comboCount > 0 and now - lastBreakTime > COMBO_WINDOW then
		comboCount = 0
		player:SetAttribute("DigCombo", 0)
	end
	if isHoldingDig and equippedTool and equippedTool.Parent == player.Character then
		if now - lastSwing >= getSwingCooldown() then
			tryDig(equippedTool)
		end
	end
end)

----------------------------------------------------------------------
-- Server feedback
----------------------------------------------------------------------
DigFeedback.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	if typeof(data) ~= "table" or typeof(data.Position) ~= "Vector3" then
		return
	end
	local isMine = data.DiggerId == player.UserId
	local color: Color3 = typeof(data.Color) == "Color3" and data.Color or Color3.new(1, 1, 1)
	local fxPos = facePosition(data.Position)

	if kind == "Hit" then
		local isCrit = data.IsCrit == true
		local block = data.Block
		local hitLayer = (typeof(block) == "Instance" and block:IsA("BasePart") and typeof(block:GetAttribute("Layer")) == "number")
			and (block:GetAttribute("Layer") :: number)
			or 1
		playMaterialDigSFX(hitLayer, false, isCrit and 0.18 or 0, isMine, fxPos)
		if isCrit and isMine then
			play2D(Config.Sounds.CrystalChime, 0.38, 1.75)
			burst(fxPos, Color3.fromRGB(255, 215, 45), 14, 18, SPARKLE_TEXTURE, 1.0)
			popup(fxPos + Vector3.new(0, 1.6, 0), "CRIT! 2x", Color3.fromRGB(255, 220, 55), 1.1)
			addCameraShake(0.16)
		else
			burst(fxPos, color, 8, 14, SHARD_TEXTURE, 0.1)
		end
		if typeof(block) == "Instance" and block:IsA("BasePart") then
			punchBlock(block, isCrit)
		end
	elseif kind == "Break" then
		local layerIndex = typeof(data.LayerIndex) == "number" and data.LayerIndex or 1
		local isRare = layerIndex >= 4 or data.IsVein == true
		local isCrit = data.IsCrit == true
		local isVein = data.IsVein == true
		local layerDef = Config.Layers[math.clamp(math.floor(layerIndex), 1, #Config.Layers)]
		local debrisMat = isVein and Enum.Material.Neon or (layerDef and layerDef.Material or Enum.Material.SmoothPlastic)

		if isMine then
			local now = os.clock()
			if now - lastBreakTime <= COMBO_WINDOW then
				comboCount += 1
			else
				comboCount = 1
			end
			lastBreakTime = now
			player:SetAttribute("DigCombo", comboCount)
			player:SetAttribute("DigComboTime", now)

			-- Smooth ear-friendly material break SFX with gentle escalating combo pitch
			local comboLift = math.min(comboCount, 12) * 0.032
			playMaterialDigSFX(layerIndex, true, comboLift, true, fxPos)
			addCameraShake(isVein and 0.36 or (isCrit and 0.34 or (isRare and 0.28 or 0.13)))

			if isCrit or isRare or isVein then
				task.delay(0.04, function()
					play2D(Config.Sounds.CrystalChime, 0.42, isVein and 2.05 or (isCrit and 1.95 or (layerIndex >= 5 and 1.85 or 1.6)))
				end)
			end
		else
			playMaterialDigSFX(layerIndex, true, 0, false, fxPos)
		end

		burst(data.Position, color, isRare and 36 or 22, isRare and 30 or 24, SHARD_TEXTURE, isRare and 0.6 or 0.15)
		if isCrit or isRare or isVein then
			burst(data.Position, (isCrit or isVein) and Color3.fromRGB(255, 220, 55) or Color3.new(1, 1, 1):Lerp(color, 0.45), 32, 28, SPARKLE_TEXTURE, 1.0)
		end
		spawnDebris(data.Position, color, isRare and 9 or 6, debrisMat)

		if isMine and typeof(data.Value) == "number" then
			local w = typeof(data.Weight) == "number" and math.floor(data.Weight) or 1
			local weightTag = w > 1 and (" (" .. tostring(w) .. " sp)") or ""
			local veinTag = isVein and " ✨3x VEIN!" or ""
			local feverTag = data.IsFloodFever == true and " ⚡2x RISK!" or ""
			local valText = (isCrit and ("CRIT! +" .. tostring(data.Value)) or ("+" .. tostring(data.Value))) .. weightTag .. veinTag .. feverTag
			popup(
				fxPos + Vector3.new(0, 1.5, 0),
				valText,
				(isCrit or isRare or isVein or data.IsFloodFever == true) and Color3.fromRGB(255, 220, 65) or Color3.fromRGB(90, 255, 120),
				(isVein or isCrit or data.IsFloodFever == true) and 1.48 or (isRare and 1.28 or 1.0)
			)
			if comboCount >= 2 then
				popup(
					fxPos + Vector3.new(0, 3.6, 0),
					"x" .. tostring(comboCount) .. " COMBO!",
					comboCount >= 5 and Color3.fromRGB(255, 95, 165) or Color3.fromRGB(70, 215, 255),
					math.min(1.35, 0.85 + comboCount * 0.05)
				)
			end
		end
	elseif kind == "ChestBreak" then
		local gold = Color3.fromRGB(255, 215, 55)
		burst(data.Position, gold, 48, 34, SPARKLE_TEXTURE, 1.0)
		spawnDebris(data.Position, Color3.fromRGB(165, 98, 42), 8, Enum.Material.WoodPlanks)
		if isMine then
			addCameraShake(0.42)
			play2D(Config.Sounds.CrystalChime, 0.6, 1.35)
			task.delay(0.08, function() play2D(Config.Sounds.CrystalChime, 0.65, 1.75) end)
			task.delay(0.16, function() play2D(Config.Sounds.CrystalChime, 0.7, 2.1) end)
			local rewardText = typeof(data.RewardText) == "string" and data.RewardText or "TREASURE!"
			popup(fxPos + Vector3.new(0, 2.2, 0), "🧰 TREASURE CHEST!\n" .. rewardText, gold, 1.58)
		else
			play3D(Config.Sounds.CrystalChime, fxPos, 0.4, 1.65)
		end
	elseif kind == "LuckyBreak" then
		local gold = Color3.fromRGB(255, 215, 45)
		burst(data.Position, gold, 45, 34, SPARKLE_TEXTURE, 1.0)
		burst(data.Position, Color3.new(1, 1, 1), 30, 28, SHARD_TEXTURE, 0.9)
		spawnDebris(data.Position, gold, 10)
		if isMine then
			addCameraShake(0.4)
			play2D(Config.Sounds.CashSound, 0.9, 1.35)
			task.delay(0.08, function()
				play2D(Config.Sounds.CashSound, 0.9, 1.75)
			end)
			task.delay(0.16, function()
				play2D(Config.Sounds.CashSound, 0.95, 2.2)
			end)
			local rewardText = typeof(data.RewardText) == "string" and data.RewardText or "LUCKY!"
			popup(fxPos + Vector3.new(0, 2.2, 0), "LUCKY BLOCK!\n" .. rewardText, gold, 1.55)
		else
			play3D(Config.Sounds.CashSound, fxPos, 0.5, 1.7)
		end
	elseif kind == "Locked" then
		local needed = typeof(data.Needed) == "string" and data.Needed or "a better shovel"
		play3D(Config.Sounds.Hit, fxPos, 0.35, 0.6)
		popup(fxPos + Vector3.new(0, 1.5, 0), "Need " .. needed .. "!", Color3.fromRGB(255, 80, 80), 1.2)
	elseif kind == "BackpackFull" then
		local now = os.clock()
		if now - lastFullPopup >= 0.6 then
			lastFullPopup = now
			play2D(Config.Sounds.Hit, 0.65, 0.55)
			local w = typeof(data.Weight) == "number" and math.floor(data.Weight) or 1
			local msg = w > 1 and ("BACKPACK FULL! (Needs " .. tostring(w) .. " sp)") or "BACKPACK FULL!"
			popup(fxPos + Vector3.new(0, 1.8, 0), msg, Color3.fromRGB(255, 85, 85), 1.25)
			player:SetAttribute("BackpackFullPing", now)
		end
	end
end)

SellFeedback.OnClientEvent:Connect(function(amount: number, _newCash: number, worldId: any)
	if typeof(amount) ~= "number" then
		return
	end
	local wDef = Config.GetWorld(typeof(worldId) == "number" and worldId or 1)

	play2D(Config.Sounds.CashSound, 0.75, 1.45)
	task.delay(0.09, function()
		play2D(Config.Sounds.CashSound, 0.75, 1.95)
	end)

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		burst(root.Position, Color3.fromRGB(255, 220, 70), 34, 20, SPARKLE_TEXTURE, 0.9)
		popup(root.Position + Vector3.new(0, 4, 0), string.format("+%d %s!", math.floor(amount), wDef.CurrencyName), Color3.fromRGB(90, 255, 120), 1.55)
	end
end)
