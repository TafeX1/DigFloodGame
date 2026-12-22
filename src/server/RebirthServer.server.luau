-- RebirthServer
-- Manages the Rebirth Pedestal (with Step-Off Pad Tracking), Rebirth stat reset + permanent multiplier,
-- Visual Flex Aura + Overhead Rebirth Badge, and the 20-Island Cash-Only World Selector Gates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

----------------------------------------------------------------------
-- Remotes
----------------------------------------------------------------------
local remotesFolder = ReplicatedStorage:FindFirstChild(Config.Remotes.FolderName)
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = Config.Remotes.FolderName
	remotesFolder.Parent = ReplicatedStorage
end

local function getRemote(name: string): RemoteEvent
	local remote = remotesFolder:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotesFolder
	end
	return remote :: RemoteEvent
end

local RebirthRequest = getRemote(Config.Remotes.RebirthRequest)
local RebirthFeedback = getRemote(Config.Remotes.RebirthFeedback)
local RebirthPrompt = getRemote(Config.Remotes.RebirthPrompt)
local WorldPrompt = getRemote(Config.Remotes.WorldPrompt)
local WorldTravel = getRemote(Config.Remotes.WorldTravel)
local PortalFeedback = getRemote(Config.Remotes.PortalFeedback)

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local standingPad: { [Player]: BasePart } = {}

local function getStat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	local stat = ls and ls:FindFirstChild(name)
	if stat and stat:IsA("IntValue") then
		return stat
	end
	return nil
end

local function hasWorldUnlocked(player: Player, worldId: number): boolean
	if worldId == 1 then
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

local function unlockWorld(player: Player, worldId: number)
	if hasWorldUnlocked(player, worldId) then
		return
	end
	local raw = player:GetAttribute("UnlockedWorlds")
	local base = typeof(raw) == "string" and #raw > 0 and raw or "1"
	player:SetAttribute("UnlockedWorlds", base .. "," .. tostring(worldId))
end

----------------------------------------------------------------------
-- Visual Flex Aura + Overhead Rebirth Badge (stud-based BillboardGui)
----------------------------------------------------------------------
local function applyRebirthVisuals(player: Player, character: Model?)
	local char = character or player.Character
	if not char then
		return
	end

	local rebirthStat = getStat(player, "Rebirths")
	local rebirths = rebirthStat and rebirthStat.Value or 0

	local head = char:FindFirstChild("Head")
	local root = char:FindFirstChild("HumanoidRootPart")

	if head and head:IsA("BasePart") then
		local oldBadge = head:FindFirstChild("RebirthBadge")
		if oldBadge then
			oldBadge:Destroy()
		end
		if rebirths > 0 then
			local bb = Instance.new("BillboardGui")
			bb.Name = "RebirthBadge"
			bb.Size = UDim2.new(6.5, 0, 1.5, 0)
			bb.StudsOffset = Vector3.new(0, 2.8, 0)
			bb.MaxDistance = 85
			bb.LightInfluence = 0
			bb.Parent = head

			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.Font = Enum.Font.FredokaOne
			lbl.Text = "★ REBIRTH " .. tostring(rebirths)
			lbl.TextScaled = true
			lbl.TextColor3 = rebirths >= 3 and Color3.fromRGB(255, 95, 225) or Color3.fromRGB(255, 220, 65)
			lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
			lbl.TextStrokeTransparency = 0
			lbl.Parent = bb
		end
	end

	if root and root:IsA("BasePart") then
		local oldAura = root:FindFirstChild("RebirthAura")
		if oldAura then
			oldAura:Destroy()
		end
		if rebirths > 0 then
			local aura = Instance.new("ParticleEmitter")
			aura.Name = "RebirthAura"
			aura.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			aura.LightEmission = 0.9
			aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
			aura.Lifetime = NumberRange.new(0.6, 1.1)
			aura.Speed = NumberRange.new(2, 5)
			aura.SpreadAngle = Vector2.new(180, 180)
			aura.Rate = math.min(28, 8 + rebirths * 4)
			aura.Color = rebirths >= 3
				and ColorSequence.new(Color3.fromRGB(255, 85, 220), Color3.fromRGB(70, 225, 255))
				or ColorSequence.new(Color3.fromRGB(255, 235, 110), Color3.fromRGB(255, 170, 35))
			aura.Parent = root
		end
	end
end

local function hookPlayer(player: Player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart", 5)
		task.wait(0.2)
		applyRebirthVisuals(player, char)
	end)
	task.spawn(function()
		local ls = player:WaitForChild("leaderstats", 15)
		local reb = ls and ls:WaitForChild("Rebirths", 10)
		if reb and reb:IsA("IntValue") then
			reb.Changed:Connect(function()
				applyRebirthVisuals(player, nil)
			end)
			if player.Character then
				applyRebirthVisuals(player, player.Character)
			end
		end
	end)
end

Players.PlayerAdded:Connect(hookPlayer)
for _, p in Players:GetPlayers() do
	hookPlayer(p)
end
Players.PlayerRemoving:Connect(function(p)
	standingPad[p] = nil
end)

----------------------------------------------------------------------
-- Step-Off Pad Tracking for Rebirth Pedestal & All 20 World Gates
----------------------------------------------------------------------
local rebirthPad = MineManager.GetRebirthZone()
rebirthPad.Touched:Connect(function(hit: BasePart)
	local char = hit:FindFirstAncestorOfClass("Model")
	local player = char and Players:GetPlayerFromCharacter(char)
	if not player or standingPad[player] == rebirthPad then
		return
	end
	standingPad[player] = rebirthPad
	RebirthPrompt:FireClient(player, true, rebirthPad.Position)
end)

local worldGates = MineManager.GetWorldGates()
for _, gate in worldGates do
	gate.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player or standingPad[player] == gate then
			return
		end
		standingPad[player] = gate
		WorldPrompt:FireClient(player, true, gate.Position)
	end)
end

task.spawn(function()
	while true do
		task.wait(0.25)
		for player, pad in standingPad do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				standingPad[player] = nil
			else
				local dist = (Vector3.new(root.Position.X, pad.Position.Y, root.Position.Z) - pad.Position).Magnitude
				if dist > 10.5 or root.Position.Y < Config.Mine.SurfaceY - 2 then
					standingPad[player] = nil
				end
			end
		end
	end
end)

----------------------------------------------------------------------
-- RebirthRequest
----------------------------------------------------------------------
RebirthRequest.OnServerEvent:Connect(function(player: Player)
	if player:GetAttribute("InRace") == true then
		RebirthFeedback:FireClient(player, false, "Cannot teleport or rebirth during a Race!")
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or (root.Position - rebirthPad.Position).Magnitude > Config.Shop.ServerBuyDistance then
		RebirthFeedback:FireClient(player, false, "Stand on the Rebirth Pedestal!")
		return
	end

	local cash = getStat(player, "Cash")
	local backpack = getStat(player, "Backpack")
	local rebirths = getStat(player, "Rebirths")
	if not cash or not backpack or not rebirths then
		return
	end

	local cost = Config.GetRebirthCost(rebirths.Value)
	if cash.Value < cost then
		RebirthFeedback:FireClient(player, false, "Need $" .. tostring(cost - cash.Value) .. " more to Rebirth!")
		return
	end

	cash.Value = 0
	backpack.Value = 0
	player:SetAttribute("BackpackItems", 0)
	player:SetAttribute("OwnedShovelLevel", 1)
	player:SetAttribute("EquippedShovelLevel", 1)
	player:SetAttribute("ShovelLevel", 1)
	player:SetAttribute("OwnedBackpackLevel", 1)
	player:SetAttribute("EquippedBackpackLevel", 1)
	player:SetAttribute("BackpackLevel", 1)
	rebirths.Value += 1

	applyRebirthVisuals(player, char)
	local bonusPct = math.floor(rebirths.Value * Config.Rebirth.MultiplierPerRebirth * 100)
	RebirthFeedback:FireClient(player, true, string.format("REBIRTH %d! Permanent +%d%% Cash!", rebirths.Value, bonusPct))
end)

----------------------------------------------------------------------
-- 20-Island Cash-Only World Travel (NO Rebirth Required!)
----------------------------------------------------------------------
local function isNearAnyWorldGate(player: Player): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or root.Position.Y < Config.Mine.SurfaceY - 2 then
		return false
	end
	for _, gate in worldGates do
		if (root.Position - gate.Position).Magnitude <= Config.Shop.ServerBuyDistance then
			return true
		end
	end
	return false
end

WorldTravel.OnServerEvent:Connect(function(player: Player, targetWorldId: any)
	if player:GetAttribute("InRace") == true then
		PortalFeedback:FireClient(player, false, "Cannot teleport during a Race!")
		return
	end
	if typeof(targetWorldId) ~= "number" then
		return
	end
	local worldId = math.floor(targetWorldId)
	if worldId < 1 or worldId > #Config.Worlds then
		return
	end
	if not isNearAnyWorldGate(player) then
		PortalFeedback:FireClient(player, false, "Walk up to a WORLDS portal gate first!")
		return
	end

	local worldDef = Config.GetWorld(worldId)
	if not hasWorldUnlocked(player, worldId) then
		local cash = getStat(player, "Cash")
		if not cash or cash.Value < worldDef.CashCost then
			local need = worldDef.CashCost - (cash and cash.Value or 0)
			PortalFeedback:FireClient(player, false, "Need $" .. tostring(need) .. " more to unlock " .. worldDef.Name .. "!")
			return
		end
		cash.Value -= worldDef.CashCost
		unlockWorld(player, worldId)
	end

	-- Ensure destination island's pit is spawned on demand
	MineManager.EnsureWorldPitSpawned(worldId)

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if char and root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		char:PivotTo(MineManager.GetWorldSpawnCFrame(worldId))
	end
	PortalFeedback:FireClient(player, true, string.format("Arrived at %s (%gx Value)!", worldDef.Name, worldDef.ValueMult))
end)

print("[RebirthServer] Rebirth & 20-Island Cash-Only World Selector ready")
