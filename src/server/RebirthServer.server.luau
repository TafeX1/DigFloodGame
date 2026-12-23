-- RebirthServer
-- Manages the Rebirth Pedestal (with Step-Off Pad Tracking), Rebirth stat reset + permanent multiplier,
-- Visual Flex Aura + Overhead Rebirth Badge, and the 20-Island Cash-Only World Selector Gates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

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
local BuyRebirthPerk = getRemote(Config.Remotes.BuyRebirthPerk)
local WorldPrompt = getRemote(Config.Remotes.WorldPrompt)
local WorldTravel = getRemote(Config.Remotes.WorldTravel)
local PortalFeedback = getRemote(Config.Remotes.PortalFeedback)
local ServerAnnouncement = getRemote(Config.Remotes.ServerAnnouncement)

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local standingPad: { [Player]: BasePart } = {}
local lastRebirthAction: { [Player]: number } = {}

local function checkCooldown(player: Player, cd: number): boolean
	local now = os.clock()
	if now - (lastRebirthAction[player] or 0) < cd then
		return false
	end
	lastRebirthAction[player] = now
	return true
end

local function getStat(player: Player, name: string): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local stat = ls and ls:FindFirstChild(name)
	if stat and (stat:IsA("NumberValue") or stat:IsA("IntValue")) then
		return stat :: any
	end
	return nil
end

local function getIslandBalance(player: Player, worldId: number): number
	local v = player:GetAttribute(Config.GetCurrencyAttr(worldId))
	if typeof(v) == "number" then
		return math.max(0, math.floor(v))
	end
	if worldId == 1 then
		local c = getStat(player, "Cash")
		return c and math.max(0, math.floor(c.Value)) or 0
	end
	return 0
end

local function spendIslandBalance(player: Player, worldId: number, amount: number): boolean
	local bal = getIslandBalance(player, worldId)
	if bal < amount then
		return false
	end
	local nextVal = math.max(0, math.floor(bal - amount))
	player:SetAttribute(Config.GetCurrencyAttr(worldId), nextVal)
	if worldId == 1 then
		local c = getStat(player, "Cash")
		if c then
			c.Value = nextVal
		end
	end
	return true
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
		local oldCrown = head:FindFirstChild("RebirthCrown")
		if oldCrown then
			oldCrown:Destroy()
		end
		if rebirths > 0 then
			-- Floating Golden/Neon Crown above Head
			local crown = Instance.new("Part")
			crown.Name = "RebirthCrown"
			crown.Size = Vector3.new(1.5, 0.45, 1.5)
			crown.Color = rebirths >= 5 and Color3.fromRGB(255, 75, 225) or Color3.fromRGB(255, 215, 45)
			crown.Material = Enum.Material.Neon
			crown.CanCollide = false
			crown.CanQuery = false
			crown.CanTouch = false
			crown.Massless = true
			crown.CFrame = head.CFrame * CFrame.new(0, 1.15, 0)
			crown.Parent = head
			local cw = Instance.new("WeldConstraint")
			cw.Part0 = head
			cw.Part1 = crown
			cw.Parent = crown

			local bb = Instance.new("BillboardGui")
			bb.Name = "RebirthBadge"
			bb.Size = UDim2.new(7.5, 0, 1.7, 0)
			bb.StudsOffset = Vector3.new(0, 3.1, 0)
			bb.MaxDistance = 85
			bb.LightInfluence = 0
			bb.Parent = head

			local titleTag = if rebirths >= 10
				then "👑 OMEGA LEGEND"
				elseif rebirths >= 5 then "👑 GRAND TYCOON"
				elseif rebirths >= 2 then "★ MASTER DIGGER"
				else "★ REBIRTH"
			local lbl = Instance.new("TextLabel")
			lbl.BackgroundTransparency = 1
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.Font = Enum.Font.FredokaOne
			lbl.Text = string.format("%s %d", titleTag, rebirths)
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
	lastRebirthAction[p] = nil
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

local hookedGates: { [BasePart]: boolean } = {}
local function hookAllWorldGates()
	for _, gate in MineManager.GetWorldGates() do
		if not hookedGates[gate] then
			hookedGates[gate] = true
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
	end
end
hookAllWorldGates()
local worldBuiltEv = ServerStorage:FindFirstChild("WorldBuilt")
if worldBuiltEv and worldBuiltEv:IsA("BindableEvent") then
	worldBuiltEv.Event:Connect(hookAllWorldGates)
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
	if not checkCooldown(player, 0.5) then
		return
	end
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
	-- Allow paying Rebirth cost using Coins OR any unlocked island's currency >= cost (prevents soft-locks!)
	local payWorldId: number? = nil
	local bestBal = 0
	for id = #Config.Worlds, 1, -1 do
		if hasWorldUnlocked(player, id) then
			local b = getIslandBalance(player, id)
			if b > bestBal then
				bestBal = b
			end
			if b >= cost then
				payWorldId = id
				break
			end
		end
	end
	if not payWorldId then
		RebirthFeedback:FireClient(player, false, "Need " .. tostring(cost - bestBal) .. " more Currency to Rebirth!")
		return
	end

	spendIslandBalance(player, payWorldId, cost)
	cash.Value = 0
	player:SetAttribute("Currency_W1", 0)
	backpack.Value = 0
	player:SetAttribute("BackpackItems", 0)
	player:SetAttribute("OwnedShovelLevel", 1)
	player:SetAttribute("EquippedShovelLevel", 1)
	player:SetAttribute("ShovelLevel", 1)
	player:SetAttribute("OwnedBackpackLevel", 0)
	player:SetAttribute("EquippedBackpackLevel", 0)
	player:SetAttribute("BackpackLevel", 0)
	player:SetAttribute("OverchargeEnd", 0)
	player:SetAttribute("OverchargeMult", 1)
	player:SetAttribute("FeverOverdriveEnd", 0)
	rebirths.Value += 1
	local curTokens = player:GetAttribute("RebirthTokens")
	local nextTokens = (typeof(curTokens) == "number" and math.floor(curTokens) or 0) + Config.Rebirth.TokensPerRebirth
	player:SetAttribute("RebirthTokens", nextTokens)

	applyRebirthVisuals(player, char)
	local dropPartyEv = ServerStorage:FindFirstChild("DropPartyHook")
	if dropPartyEv and dropPartyEv:IsA("BindableEvent") then
		dropPartyEv:Fire(player.DisplayName .. "'s Rebirth #" .. tostring(rebirths.Value) .. "!")
	end
	local bonusPct = math.floor(rebirths.Value * Config.Rebirth.MultiplierPerRebirth * 100)
	local dmgPct = math.floor(rebirths.Value * Config.Rebirth.DamagePerRebirth * 100)
	local luckPct = math.floor(rebirths.Value * Config.Rebirth.LuckPerRebirth * 100)
	RebirthFeedback:FireClient(
		player,
		true,
		string.format("REBIRTH %d! +%d%% Currency, +%d%% DMG, +%d%% Luck & +1 Token!", rebirths.Value, bonusPct, dmgPct, luckPct)
	)
	ServerAnnouncement:FireAllClients(
		"👑 REBIRTH ACHIEVED!",
		string.format("%s reached Rebirth %d!", player.DisplayName, rebirths.Value),
		Color3.fromRGB(255, 205, 55)
	)
end)

----------------------------------------------------------------------
-- Rebirth Perks Shop (Spend Rebirth Tokens on Permanent Upgrades!)
----------------------------------------------------------------------
BuyRebirthPerk.OnServerEvent:Connect(function(player: Player, perkId: any)
	if not checkCooldown(player, 0.25) then
		return
	end
	if typeof(perkId) ~= "string" then
		return
	end
	local perk = Config.GetRebirthPerk(perkId)
	if not perk then
		return
	end
	local attrName = "Perk_" .. perk.Id
	local curLvlAttr = player:GetAttribute(attrName)
	local curLvl = typeof(curLvlAttr) == "number" and math.floor(curLvlAttr) or 0
	if curLvl >= perk.MaxLevel then
		RebirthFeedback:FireClient(player, false, perk.Name .. " is already maxed!")
		return
	end
	local tokAttr = player:GetAttribute("RebirthTokens")
	local tokens = typeof(tokAttr) == "number" and math.floor(tokAttr) or 0
	if tokens < perk.TokenCost then
		RebirthFeedback:FireClient(player, false, "Need " .. tostring(perk.TokenCost) .. " Rebirth Token(s)!")
		return
	end

	player:SetAttribute("RebirthTokens", tokens - perk.TokenCost)
	player:SetAttribute(attrName, curLvl + 1)
	RebirthFeedback:FireClient(player, true, string.format("Unlocked %s Lv %d!", perk.Name, curLvl + 1))
end)

----------------------------------------------------------------------
-- 40-Island Sequential Cash-Only World Travel (NO Rebirth Required!)
----------------------------------------------------------------------
local function isNearAnyWorldGate(player: Player): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or root.Position.Y < Config.Mine.SurfaceY - 2 then
		return false
	end
	for _, gate in MineManager.GetWorldGates() do
		if (root.Position - gate.Position).Magnitude <= Config.Shop.ServerBuyDistance then
			return true
		end
	end
	return false
end

WorldTravel.OnServerEvent:Connect(function(player: Player, targetWorldId: any)
	if not checkCooldown(player, 0.35) then
		return
	end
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
		-- Strict Sequential Unlocking: Island N requires Island N-1 AND Island (N-1)'s currency!
		if worldId > 1 and not hasWorldUnlocked(player, worldId - 1) then
			local prevDef = Config.GetWorld(worldId - 1)
			PortalFeedback:FireClient(player, false, "Unlock " .. prevDef.Name .. " (Island " .. tostring(worldId - 1) .. ") first!")
			return
		end
		local payWorldId = math.max(1, worldId - 1)
		local payWorldDef = Config.GetWorld(payWorldId)
		local bal = getIslandBalance(player, payWorldId)
		if bal < worldDef.CashCost then
			local need = worldDef.CashCost - bal
			PortalFeedback:FireClient(
				player,
				false,
				string.format("Need %d more %s to unlock %s!", need, payWorldDef.CurrencyName, worldDef.Name)
			)
			return
		end
		spendIslandBalance(player, payWorldId, worldDef.CashCost)
		unlockWorld(player, worldId)
		if Config.MilestoneWorlds[worldId] then
			ServerAnnouncement:FireAllClients(
				"🌍 MILESTONE ISLAND UNLOCKED!",
				string.format("%s unlocked Island %d: %s!", player.DisplayName, worldId, worldDef.Name),
				worldDef.AccentColor
			)
		end
	end

	-- On-demand build & pit spawn for destination island
	MineManager.EnsureWorldBuilt(worldId)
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
