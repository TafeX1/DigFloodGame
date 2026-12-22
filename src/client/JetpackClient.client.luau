-- JetpackClient
-- Built-in Escape Jetpack with twin-nozzle FX attached directly to the welded 3D JetpackModel,
-- dynamic 8-tier fuel/lift stats, 10 Jetpack Skins, speed trails, and strict Max Altitude Cap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local JETPACK_PHYS = Config.Jetpack

local remotes = ReplicatedStorage:WaitForChild(Config.Remotes.FolderName)
local JetpackFX = remotes:WaitForChild(Config.Remotes.JetpackFX) :: RemoteEvent

local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"

local function getJetpackTier(target: Player): Config.JetpackTier
	local lvl = target:GetAttribute("JetpackLevel")
	if typeof(lvl) ~= "number" then
		return Config.GetJetpack(1)
	end
	return Config.GetJetpack(lvl)
end

local function getJetpackColors(target: Player, tier: Config.JetpackTier): (Color3, Color3)
	local skinId = target:GetAttribute("EquippedJetpackSkin")
	if typeof(skinId) == "string" and skinId ~= "Classic" then
		local skin = Config.GetJetpackSkin(skinId)
		return skin.FlameColor, skin.CoreColor
	end
	return tier.FlameColor, tier.CoreColor
end

----------------------------------------------------------------------
-- Twin-Nozzle Visual FX Rig (Local + Remote players)
----------------------------------------------------------------------
type ThrusterRig = {
	Fires: { ParticleEmitter },
	Smokes: { ParticleEmitter },
	Light: PointLight,
	Trail: Trail,
	Sound: Sound,
}

local function applyRigColors(rig: ThrusterRig?, target: Player, tier: Config.JetpackTier)
	if not rig then
		return
	end
	local flameColor, coreColor = getJetpackColors(target, tier)
	local seq = ColorSequence.new({
		ColorSequenceKeypoint.new(0, coreColor),
		ColorSequenceKeypoint.new(0.45, flameColor),
		ColorSequenceKeypoint.new(1, flameColor:Lerp(Color3.new(0, 0, 0), 0.45)),
	})
	for _, f in rig.Fires do
		f.Color = seq
		f.Rate = 36 + tier.Level * 5
	end
	rig.Trail.Color = ColorSequence.new(coreColor, flameColor)
	rig.Light.Color = flameColor
end

local function attachThrusterRig(character: Model, owner: Player): ThrusterRig?
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if not root or not root:IsA("BasePart") then
		return nil
	end

	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or root
	if not torso:IsA("BasePart") then
		torso = root
	end

	-- Attach directly to NozzleL & NozzleR on the welded 3D JetpackModel
	local jpModel = character:FindFirstChild("JetpackModel")
	local nozzleL = jpModel and jpModel:FindFirstChild("NozzleL")
	local nozzleR = jpModel and jpModel:FindFirstChild("NozzleR")
	local hosts: { { Part: BasePart, Offset: Vector3 } } = {}
	if nozzleL and nozzleL:IsA("BasePart") and nozzleR and nozzleR:IsA("BasePart") then
		table.insert(hosts, { Part = nozzleL, Offset = Vector3.new(0, -0.25, 0) })
		table.insert(hosts, { Part = nozzleR, Offset = Vector3.new(0, -0.25, 0) })
	else
		table.insert(hosts, { Part = torso, Offset = Vector3.new(-0.62, -0.88, 0.92) })
		table.insert(hosts, { Part = torso, Offset = Vector3.new(0.62, -0.88, 0.92) })
	end

	local fires: { ParticleEmitter } = {}
	local smokes: { ParticleEmitter } = {}
	local firstAtt: Attachment? = nil

	for i, h in hosts do
		local old = h.Part:FindFirstChild("JetpackThruster_" .. tostring(i))
		if old then
			old:Destroy()
		end
		local att = Instance.new("Attachment")
		att.Name = "JetpackThruster_" .. tostring(i)
		att.Position = h.Offset
		att.Parent = h.Part
		if not firstAtt then
			firstAtt = att
		end

		local fire = Instance.new("ParticleEmitter")
		fire.Name = "Fire"
		fire.Texture = FIRE_TEX
		fire.LightEmission = 0.95
		fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(1, 0.08) })
		fire.Lifetime = NumberRange.new(0.16, 0.32)
		fire.Speed = NumberRange.new(14, 22)
		fire.EmissionDirection = Enum.NormalId.Bottom
		fire.SpreadAngle = Vector2.new(14, 14)
		fire.Rate = 45
		fire.Enabled = false
		fire.Parent = att
		table.insert(fires, fire)

		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "Smoke"
		smoke.Texture = SMOKE_TEX
		smoke.Color = ColorSequence.new(Color3.fromRGB(205, 205, 215))
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1.8) })
		smoke.Lifetime = NumberRange.new(0.35, 0.65)
		smoke.Speed = NumberRange.new(5, 10)
		smoke.EmissionDirection = Enum.NormalId.Bottom
		smoke.SpreadAngle = Vector2.new(24, 24)
		smoke.Rate = 18
		smoke.Enabled = false
		smoke.Parent = att
		table.insert(smokes, smoke)
	end

	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 2.0
	light.Enabled = false
	light.Parent = firstAtt :: Attachment

	local oldTrail = torso:FindFirstChild("JetpackSpeedTrail")
	if oldTrail then
		oldTrail:Destroy()
	end
	local trailA0 = Instance.new("Attachment")
	trailA0.Position = Vector3.new(-0.7, -0.8, 0.92)
	trailA0.Parent = torso
	local trailA1 = Instance.new("Attachment")
	trailA1.Position = Vector3.new(0.7, -0.8, 0.92)
	trailA1.Parent = torso

	local trail = Instance.new("Trail")
	trail.Name = "JetpackSpeedTrail"
	trail.Attachment0 = trailA0
	trail.Attachment1 = trailA1
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	trail.LightEmission = 0.85
	trail.Lifetime = 0.35
	trail.Enabled = false
	trail.Parent = torso

	local oldSound = root:FindFirstChild("JetpackWhoosh")
	if oldSound then
		oldSound:Destroy()
	end
	local sound = Instance.new("Sound")
	sound.Name = "JetpackWhoosh"
	sound.SoundId = Config.Sounds.Jetpack
	sound.Volume = 0
	sound.PlaybackSpeed = 1.35
	sound.Looped = true
	sound.RollOffMaxDistance = 80
	sound.Parent = root

	local rig: ThrusterRig = {
		Fires = fires,
		Smokes = smokes,
		Light = light,
		Trail = trail,
		Sound = sound,
	}
	applyRigColors(rig, owner, getJetpackTier(owner))
	return rig
end

local function setRigActive(rig: ThrusterRig?, active: boolean)
	if not rig then
		return
	end
	for _, f in rig.Fires do
		f.Enabled = active
	end
	for _, s in rig.Smokes do
		s.Enabled = active
	end
	rig.Light.Enabled = active
	rig.Trail.Enabled = active
	if active then
		if not rig.Sound.IsPlaying then
			rig.Sound:Play()
		end
		rig.Sound.Volume = 0.55
	else
		rig.Sound.Volume = 0
		if rig.Sound.IsPlaying then
			rig.Sound:Stop()
		end
	end
end

-- Watch remote players
local function watchRemotePlayer(otherPlayer: Player)
	if otherPlayer == player then
		return
	end

	local remoteRig: ThrusterRig? = nil
	local function syncRemoteColors()
		applyRigColors(remoteRig, otherPlayer, getJetpackTier(otherPlayer))
	end
	otherPlayer:GetAttributeChangedSignal("JetpackLevel"):Connect(syncRemoteColors)
	otherPlayer:GetAttributeChangedSignal("EquippedJetpackSkin"):Connect(syncRemoteColors)

	local function hookRemoteChar(character: Model)
		local rig = attachThrusterRig(character, otherPlayer)
		remoteRig = rig
		local function sync()
			setRigActive(remoteRig, character:GetAttribute("JetpackBoosting") == true)
		end
		character:GetAttributeChangedSignal("JetpackBoosting"):Connect(sync)
		character.ChildAdded:Connect(function(child)
			if child.Name == "JetpackModel" then
				task.wait(0.05)
				remoteRig = attachThrusterRig(character, otherPlayer)
				sync()
			end
		end)
		sync()
	end

	otherPlayer.CharacterAdded:Connect(hookRemoteChar)
	if otherPlayer.Character then
		task.spawn(hookRemoteChar, otherPlayer.Character)
	end
end

Players.PlayerAdded:Connect(watchRemotePlayer)
for _, other in Players:GetPlayers() do
	watchRemotePlayer(other)
end

----------------------------------------------------------------------
-- Local player jetpack controller
----------------------------------------------------------------------
local currentTier = getJetpackTier(player)
local fuel = currentTier.MaxFuel
local spaceHeld = false
local pressedSpaceInAir = false
local airborneTime = 0
local lastBoosting = false

local currentCharacter: Model? = nil
local currentHumanoid: Humanoid? = nil
local currentRoot: BasePart? = nil
local currentLinearVel: LinearVelocity? = nil
local currentRig: ThrusterRig? = nil

player:SetAttribute("JetpackFuel", 1)
player:SetAttribute("JetpackActive", false)

local function syncLocalTier(refill: boolean)
	currentTier = getJetpackTier(player)
	if refill then
		fuel = currentTier.MaxFuel
	else
		fuel = math.min(fuel, currentTier.MaxFuel)
	end
	if currentLinearVel then
		currentLinearVel.LineVelocity = currentTier.UpwardSpeed
	end
	applyRigColors(currentRig, player, currentTier)
end

player:GetAttributeChangedSignal("JetpackLevel"):Connect(function()
	syncLocalTier(true)
end)
player:GetAttributeChangedSignal("EquippedJetpackSkin"):Connect(function()
	syncLocalTier(false)
end)

local function setupLocalCharacter(character: Model)
	currentCharacter = character
	currentTier = getJetpackTier(player)
	fuel = currentTier.MaxFuel
	airborneTime = 0
	pressedSpaceInAir = false
	lastBoosting = false
	player:SetAttribute("JetpackFuel", 1)
	player:SetAttribute("JetpackActive", false)

	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	if currentCharacter ~= character then
		return
	end

	currentHumanoid = humanoid
	currentRoot = root
	currentRig = attachThrusterRig(character, player)

	character.ChildAdded:Connect(function(child)
		if child.Name == "JetpackModel" and currentCharacter == character then
			task.wait(0.05)
			currentRig = attachThrusterRig(character, player)
		end
	end)

	local attachment = Instance.new("Attachment")
	attachment.Name = "JetpackLiftAttachment"
	attachment.Parent = root

	local lv = Instance.new("LinearVelocity")
	lv.Name = "JetpackLift"
	lv.Attachment0 = attachment
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	lv.LineDirection = Vector3.new(0, 1, 0)
	lv.LineVelocity = currentTier.UpwardSpeed
	lv.MaxForce = JETPACK_PHYS.MaxForce
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.Enabled = false
	lv.Parent = root
	currentLinearVel = lv

	humanoid.Died:Connect(function()
		if currentLinearVel == lv then
			lv.Enabled = false
		end
		setRigActive(currentRig, false)
		if lastBoosting then
			lastBoosting = false
			player:SetAttribute("JetpackActive", false)
			JetpackFX:FireServer(false)
		end
	end)
end

player.CharacterAdded:Connect(setupLocalCharacter)
if player.Character then
	task.spawn(setupLocalCharacter, player.Character)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Space then
		spaceHeld = true
		if currentHumanoid and currentHumanoid.FloorMaterial == Enum.Material.Air then
			pressedSpaceInAir = true
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Space then
		spaceHeld = false
		pressedSpaceInAir = false
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local humanoid = currentHumanoid
	local root = currentRoot
	local lv = currentLinearVel
	if not humanoid or not root or not lv or humanoid.Health <= 0 or not root.Parent then
		return
	end

	local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
	if grounded then
		airborneTime = 0
		pressedSpaceInAir = false
	else
		airborneTime += dt
	end

	local mobileBoost = player:GetAttribute("MobileBoostHeld") == true
	local wantsSpaceBoost = spaceHeld and (pressedSpaceInAir or airborneTime >= JETPACK_PHYS.SpaceGraceTime)
	local wantsBoost = mobileBoost or wantsSpaceBoost
	local isBoosting = wantsBoost and fuel > 0.02

	if isBoosting then
		fuel = math.max(0, fuel - dt)
		if fuel <= 0.001 then
			isBoosting = false
		end
	elseif grounded and fuel < currentTier.MaxFuel then
		local onSafeZone = root.Position.Y >= Config.Mine.SurfaceY - 2
		local baseRate = onSafeZone and currentTier.SafeZoneRechargeRate or currentTier.GroundRechargeRate
		local perkLvl = player:GetAttribute("Perk_JetpackRecharge")
		local perkMult = 1 + (typeof(perkLvl) == "number" and math.max(0, math.floor(perkLvl)) or 0) * 0.25
		fuel = math.min(currentTier.MaxFuel, fuel + baseRate * perkMult * dt)
	end

	-- Bounded Island Flight Limits:
	-- 1. Height cap (78 studs) lets players peek over the 56-stud solid rim toward the next island.
	-- 2. Horizontal radius clamp keeps flight strictly inside the current island (cannot bypass island locks).
	local maxY = Config.Mine.SurfaceY + JETPACK_PHYS.MaxAltitude
	local targetLift = currentTier.UpwardSpeed
	if isBoosting then
		local distToCap = maxY - root.Position.Y
		if distToCap <= 0 then
			targetLift = 0
			if root.AssemblyLinearVelocity.Y > 0 then
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z)
			end
		elseif distToCap < 6 then
			targetLift = currentTier.UpwardSpeed * (distToCap / 6)
		end
	end

	if not grounded and player:GetAttribute("InRace") ~= true then
		local bestW = Config.Worlds[1]
		local bestDist = math.huge
		for _, w in Config.Worlds do
			local d = (root.Position - w.Origin).Magnitude
			if d < bestDist then
				bestDist = d
				bestW = w
			end
		end
		local maxHalf = (bestW.SafeZoneSize * 0.5) - 2
		local dx = root.Position.X - bestW.Origin.X
		local dz = root.Position.Z - bestW.Origin.Z
		if math.abs(dx) > maxHalf or math.abs(dz) > maxHalf then
			local cx = bestW.Origin.X + math.clamp(dx, -maxHalf, maxHalf)
			local cz = bestW.Origin.Z + math.clamp(dz, -maxHalf, maxHalf)
			root.CFrame = CFrame.new(cx, root.Position.Y, cz) * root.CFrame.Rotation
			root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		end
	end

	lv.LineVelocity = targetLift
	lv.Enabled = isBoosting
	setRigActive(currentRig, isBoosting)

	local fuelRatio = math.clamp(fuel / currentTier.MaxFuel, 0, 1)
	if math.abs((player:GetAttribute("JetpackFuel") :: number? or 0) - fuelRatio) > 0.002 then
		player:SetAttribute("JetpackFuel", fuelRatio)
	end

	if isBoosting ~= lastBoosting then
		lastBoosting = isBoosting
		player:SetAttribute("JetpackActive", isBoosting)
		JetpackFX:FireServer(isBoosting)
	end
end)
