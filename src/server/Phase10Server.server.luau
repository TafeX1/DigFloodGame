-- Phase10Server
-- 1) Artifact Museum / Collection Book (drops from Rare Veins, Chests, Leviathan Boss -> permanent stackable bonuses)
-- 2) Rescue Rope (Social Flood Save with cooldowns & anti-pair-abuse guards)
-- 3) Server Drop Party (celebratory Hub bonus pickups on Rebirth milestones & Server Luck/Gold Rush activations)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

local SURFACE = Config.Mine.SurfaceY

----------------------------------------------------------------------
-- Remotes & Bindables
----------------------------------------------------------------------
local remotesFolder = ReplicatedStorage:FindFirstChild(Config.Remotes.FolderName)
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = Config.Remotes.FolderName
	remotesFolder.Parent = ReplicatedStorage
end

local function getRemote(name: string): RemoteEvent
	local r = remotesFolder:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotesFolder
	end
	return r :: RemoteEvent
end

local ArtifactUnlocked = getRemote(Config.Remotes.ArtifactUnlocked)
local SendDistress = getRemote(Config.Remotes.SendDistress)
local RescuePlayer = getRemote(Config.Remotes.RescuePlayer)
local DistressSync = getRemote(Config.Remotes.DistressSync)
local DropPartyFX = getRemote(Config.Remotes.DropPartyFX)
local ServerAnnouncement = getRemote(Config.Remotes.ServerAnnouncement)

local function getBindable(name: string): BindableEvent
	local b = ServerStorage:FindFirstChild(name)
	if not b then
		b = Instance.new("BindableEvent")
		b.Name = name
		b.Parent = ServerStorage
	end
	return b :: BindableEvent
end

local ArtifactDropHook = getBindable("ArtifactDropHook")
local DropPartyHook = getBindable("DropPartyHook")

local function getStat(player: Player, name: string): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local st = ls and ls:FindFirstChild(name)
	if st and (st:IsA("NumberValue") or st:IsA("IntValue")) then
		return st :: any
	end
	return nil
end

local function addDiamonds(player: Player, amount: number)
	local d = getStat(player, "Diamonds")
	if d and amount > 0 then
		d.Value = math.clamp(math.floor(d.Value + amount), 0, 1e12)
	end
end

local function addCoins(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local curAttr = player:GetAttribute("Currency_W1")
	local cur = typeof(curAttr) == "number" and curAttr or 0
	local nextVal = math.clamp(math.floor(cur + amount), 0, 1e12)
	player:SetAttribute("Currency_W1", nextVal)
	local c = getStat(player, "Cash")
	if c then
		c.Value = nextVal
	end
end

----------------------------------------------------------------------
-- 1. Artifact Museum / Collection Book
----------------------------------------------------------------------
local function recomputeArtifactBonuses(player: Player)
	local raw = player:GetAttribute("UnlockedArtifacts")
	local csv = typeof(raw) == "string" and raw or ""
	local sellB, digB, luckB = Config.ComputeArtifactBonuses(csv)
	player:SetAttribute("ArtifactSellBonus", sellB)
	player:SetAttribute("ArtifactDigBonus", digB)
	player:SetAttribute("ArtifactLuckBonus", luckB)
end

local function hasArtifact(player: Player, id: string): boolean
	local raw = player:GetAttribute("UnlockedArtifacts")
	if typeof(raw) ~= "string" or #raw == 0 then
		return false
	end
	for tok in string.gmatch(raw, "[^,]+") do
		if tok == id then
			return true
		end
	end
	return false
end

local function grantArtifact(player: Player, id: string)
	if hasArtifact(player, id) then
		return
	end
	local raw = player:GetAttribute("UnlockedArtifacts")
	local cur = typeof(raw) == "string" and raw or ""
	local nextCsv = #cur > 0 and (cur .. "," .. id) or id
	player:SetAttribute("UnlockedArtifacts", nextCsv)
	recomputeArtifactBonuses(player)
	ArtifactUnlocked:FireClient(player, id)
end

local DROP_CHANCES: { [string]: number } = {
	Vein = 0.10,
	Chest = 0.22,
	Boss = 0.35,
}

ArtifactDropHook.Event:Connect(function(player: Player, source: string)
	if not player or not player.Parent then
		return
	end
	local chance = DROP_CHANCES[source] or 0.10
	if math.random() > chance then
		return
	end
	local candidates: { Config.ArtifactDef } = {}
	for _, a in Config.Artifacts do
		if a.Source == source and not hasArtifact(player, a.Id) then
			table.insert(candidates, a)
		end
	end
	if #candidates == 0 then
		return
	end
	local pick = candidates[math.random(1, #candidates)]
	grantArtifact(player, pick.Id)
end)

local function hookPlayerArtifacts(player: Player)
	player:GetAttributeChangedSignal("UnlockedArtifacts"):Connect(function()
		recomputeArtifactBonuses(player)
	end)
	recomputeArtifactBonuses(player)
end

Players.PlayerAdded:Connect(hookPlayerArtifacts)
for _, p in Players:GetPlayers() do
	hookPlayerArtifacts(p)
end

----------------------------------------------------------------------
-- 2. Rescue Rope (Social Flood Save with Cooldowns & Anti-Abuse)
----------------------------------------------------------------------
type DistressEntry = {
	Player: Player,
	WorldId: number,
	ExpiresAt: number,
}

local activeDistress: { [number]: DistressEntry } = {} -- userId -> entry
local lastDistressSent: { [Player]: number } = {}
local lastRescueGiven: { [Player]: number } = {}
local pairRescueCooldown: { [string]: number } = {}

local function broadcastDistressList()
	local now = os.clock()
	local list: { { UserId: number, Name: string, WorldId: number } } = {}
	for uid, entry in activeDistress do
		if entry.Player.Parent and now < entry.ExpiresAt then
			table.insert(list, { UserId = uid, Name = entry.Player.DisplayName, WorldId = entry.WorldId })
		else
			activeDistress[uid] = nil
		end
	end
	DistressSync:FireAllClients(list)
end

SendDistress.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if now - (lastDistressSent[player] or 0) < Config.Rescue.DistressCooldown then
		return
	end
	local phase = ReplicatedStorage:GetAttribute("FloodPhase")
	if phase ~= "Warning" and phase ~= "Flood" then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	if root.Position.Y >= SURFACE - 6 then
		return
	end

	lastDistressSent[player] = now
	local wid = MineManager.GetNearestWorldId(root.Position)
	activeDistress[player.UserId] = {
		Player = player,
		WorldId = wid,
		ExpiresAt = now + Config.Rescue.DistressWindow,
	}
	broadcastDistressList()
	task.delay(Config.Rescue.DistressWindow + 0.2, function()
		if activeDistress[player.UserId] and os.clock() >= activeDistress[player.UserId].ExpiresAt then
			activeDistress[player.UserId] = nil
			broadcastDistressList()
		end
	end)
end)

RescuePlayer.OnServerEvent:Connect(function(rescuer: Player, targetUserId: any)
	if typeof(targetUserId) ~= "number" then
		return
	end
	local now = os.clock()
	if now - (lastRescueGiven[rescuer] or 0) < Config.Rescue.RescueCooldown then
		return
	end
	local entry = activeDistress[math.floor(targetUserId)]
	if not entry or now >= entry.ExpiresAt then
		return
	end
	local victim = entry.Player
	if not victim or not victim.Parent or victim == rescuer then
		return
	end

	-- Anti-abuse same-pair farming guard
	local pairKey = tostring(rescuer.UserId) .. "_" .. tostring(victim.UserId)
	if now - (pairRescueCooldown[pairKey] or 0) < Config.Rescue.PairCooldown then
		return
	end

	local rChar = rescuer.Character
	local rHum = rChar and rChar:FindFirstChildOfClass("Humanoid")
	local rRoot = rChar and rChar:FindFirstChild("HumanoidRootPart")
	local vChar = victim.Character
	local vHum = vChar and vChar:FindFirstChildOfClass("Humanoid")
	local vRoot = vChar and vChar:FindFirstChild("HumanoidRootPart")
	if not rHum or rHum.Health <= 0 or not vHum or vHum.Health <= 0 then
		return
	end
	if not rRoot or not rRoot:IsA("BasePart") or not vRoot or not vRoot:IsA("BasePart") then
		return
	end
	-- Verify victim is still trapped below the surface
	if vRoot.Position.Y >= SURFACE - 4 then
		activeDistress[victim.UserId] = nil
		broadcastDistressList()
		return
	end
	-- Rescuer must be on Safe Zone surface or within rescue range
	if rRoot.Position.Y < SURFACE - 2 and (rRoot.Position - vRoot.Position).Magnitude > Config.Rescue.MaxRescueDistance then
		return
	end

	-- Execute Rescue!
	activeDistress[victim.UserId] = nil
	lastRescueGiven[rescuer] = now
	pairRescueCooldown[pairKey] = now

	vRoot.AssemblyLinearVelocity = Vector3.zero
	vChar:PivotTo(MineManager.GetWorldSpawnCFrame(entry.WorldId))

	addDiamonds(rescuer, Config.Rescue.RescuerDiamonds)
	addCoins(rescuer, 250)
	addDiamonds(victim, Config.Rescue.RescuedDiamonds)

	ServerAnnouncement:FireAllClients(
		"🪢 HERO RESCUE!",
		string.format("%s pulled %s out of the rising flood! (+%d 💎 Hero Bonus)", rescuer.DisplayName, victim.DisplayName, Config.Rescue.RescuerDiamonds),
		Color3.fromRGB(65, 225, 115)
	)
	broadcastDistressList()
end)

Players.PlayerRemoving:Connect(function(p)
	activeDistress[p.UserId] = nil
	lastDistressSent[p] = nil
	lastRescueGiven[p] = nil
	local uidStr = tostring(p.UserId)
	for k in pairRescueCooldown do
		if string.find(k, uidStr, 1, true) then
			pairRescueCooldown[k] = nil
		end
	end
	broadcastDistressList()
end)

----------------------------------------------------------------------
-- 3. Server Drop Party (Celebratory Hub Bonus Pickups)
----------------------------------------------------------------------
local lastDropParty = 0

local function runDropParty(reason: string)
	local now = os.clock()
	if now - lastDropParty < Config.DropParty.Cooldown then
		return
	end
	lastDropParty = now

	local hubOrigin = Config.Worlds[1].Origin
	local folder = Instance.new("Folder")
	folder.Name = "ServerDropParty"
	folder.Parent = Workspace
	Debris:AddItem(folder, Config.DropParty.Lifetime + 1)

	ServerAnnouncement:FireAllClients(
		"🎉 SERVER DROP PARTY!",
		string.format("Celebrating %s Grab bonus 💎 & Coins crates around the Hub!", reason),
		Color3.fromRGB(255, 205, 55)
	)
	DropPartyFX:FireAllClients(hubOrigin + Vector3.new(0, SURFACE + 4, -84))

	for i = 1, Config.DropParty.CrateCount do
		local angle = (i / Config.DropParty.CrateCount) * math.pi * 2 + math.random() * 0.35
		local dist = 16 + math.random() * 34
		local pos = hubOrigin + Vector3.new(math.cos(angle) * dist, SURFACE + 2.2, -84 + math.sin(angle) * dist)
		local isDiamondCrate = (i % 2 == 0)

		local crate = Instance.new("Part")
		crate.Name = isDiamondCrate and "DropDiamondCrate" or "DropCoinCrate"
		crate.Anchored = true
		crate.CanCollide = false
		crate.CanTouch = true
		crate.Size = Vector3.new(3.2, 3.2, 3.2)
		crate.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(i * 30), 0)
		crate.Color = isDiamondCrate and Color3.fromRGB(70, 225, 255) or Color3.fromRGB(255, 205, 45)
		crate.Material = Enum.Material.Neon
		crate.Parent = folder

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(6, 0, 2, 0)
		bb.StudsOffset = Vector3.new(0, 3.2, 0)
		bb.MaxDistance = 85
		bb.Parent = crate

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = isDiamondCrate and "💎 BONUS!" or "🪙 COINS!"
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.TextStrokeTransparency = 0
		lbl.Parent = bb

		local claimed = false
		crate.Touched:Connect(function(hit: BasePart)
			if claimed or not crate.Parent then
				return
			end
			local char = hit:FindFirstAncestorOfClass("Model")
			local p = char and Players:GetPlayerFromCharacter(char)
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not p or not p.Parent or not hum or hum.Health <= 0 then
				return
			end
			claimed = true
			if isDiamondCrate then
				addDiamonds(p, math.random(2, 4))
			else
				addCoins(p, math.random(180, 360))
			end
			crate:Destroy()
		end)
	end
end

DropPartyHook.Event:Connect(function(reason: any)
	runDropParty(typeof(reason) == "string" and reason or "a Milestone!")
end)

-- Studio / Creator debug command /dropparty
local function hookDebugChat(player: Player)
	player.Chatted:Connect(function(msg: string)
		if not RunService:IsStudio() and player.UserId ~= game.CreatorId then
			return
		end
		if string.lower(msg) == "/dropparty" then
			lastDropParty = 0
			runDropParty(player.DisplayName .. "'s Studio Party!")
		end
	end)
end
Players.PlayerAdded:Connect(hookDebugChat)
for _, p in Players:GetPlayers() do
	hookDebugChat(p)
end

print("[Phase10Server] Artifact Museum, Rescue Rope & Server Drop Party ready")
