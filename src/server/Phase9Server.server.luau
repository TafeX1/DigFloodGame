-- Phase9Server
-- Handles:
-- 1) Overcharge Altar (2x Cash / 3x Diamond ore multiplier with Flood Surge risk penalty)
-- 2) Collapsed Mine Shaft (breakable rubble entrance + cooldown Secret Crystal Vein per island)
-- 3) Fever Combo Bar (server-authoritative consecutive dig counter -> 12s Overdrive burst)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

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

local OverchargePrompt = getRemote(Config.Remotes.OverchargePrompt)
local ActivateOvercharge = getRemote(Config.Remotes.ActivateOvercharge)
local OverchargeFeedback = getRemote(Config.Remotes.OverchargeFeedback)
local FeverState = getRemote(Config.Remotes.FeverState)
local ShaftFeedback = getRemote(Config.Remotes.ShaftFeedback)

local function getBindable(name: string): BindableEvent
	local b = ServerStorage:FindFirstChild(name)
	if not b then
		b = Instance.new("BindableEvent")
		b.Name = name
		b.Parent = ServerStorage
	end
	return b :: BindableEvent
end

local GameHooksEvent = getBindable("GameHooks")
local ShaftHitHookEvent = getBindable("ShaftHitHook")

local function getStat(player: Player, name: string): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local st = ls and ls:FindFirstChild(name)
	if st and (st:IsA("NumberValue") or st:IsA("IntValue")) then
		return st :: any
	end
	return nil
end

local function getIslandBal(player: Player, worldId: number): number
	local attr = Config.GetCurrencyAttr(worldId)
	local v = player:GetAttribute(attr)
	if typeof(v) == "number" then
		return math.max(0, math.floor(v))
	end
	if worldId == 1 then
		local c = getStat(player, "Cash")
		return c and math.max(0, math.floor(c.Value)) or 0
	end
	return 0
end

local function addIslandBal(player: Player, worldId: number, delta: number)
	local nextVal = math.clamp(math.floor(getIslandBal(player, worldId) + delta), 0, 1e12)
	player:SetAttribute(Config.GetCurrencyAttr(worldId), nextVal)
	if worldId == 1 then
		local c = getStat(player, "Cash")
		if c then
			c.Value = nextVal
		end
	end
end

----------------------------------------------------------------------
-- 1. Overcharge Altar (Step-Off Pad Tracking + Activation)
----------------------------------------------------------------------
local standingOnAltar: { [Player]: BasePart } = {}
local hookedAltars: { [BasePart]: boolean } = {}
local lastAltarAction: { [Player]: number } = {}

local function hookAltarEntry(entry: { Pad: BasePart, WorldId: number })
	local pad = entry.Pad
	if hookedAltars[pad] then
		return
	end
	hookedAltars[pad] = true
	pad.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local player = char and Players:GetPlayerFromCharacter(char)
		if not player or standingOnAltar[player] == pad then
			return
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			return
		end
		standingOnAltar[player] = pad
		OverchargePrompt:FireClient(player, true, pad.Position, entry.WorldId)
	end)
end

local function hookAllAltars()
	for _, entry in MineManager.GetOverchargePads() do
		hookAltarEntry(entry)
	end
end

hookAllAltars()
local worldBuiltEv = ServerStorage:FindFirstChild("WorldBuilt")
if worldBuiltEv and worldBuiltEv:IsA("BindableEvent") then
	worldBuiltEv.Event:Connect(hookAllAltars)
end

task.spawn(function()
	while true do
		task.wait(0.25)
		for player, pad in standingOnAltar do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				standingOnAltar[player] = nil
			else
				local d = (root.Position - pad.Position).Magnitude
				if d > 10 or root.Position.Y < Config.Mine.SurfaceY - 2 then
					standingOnAltar[player] = nil
				end
			end
		end
	end
end)

ActivateOvercharge.OnServerEvent:Connect(function(player: Player, mode: any)
	local now = os.clock()
	if now - (lastAltarAction[player] or 0) < 0.35 then
		return
	end
	lastAltarAction[player] = now
	if mode ~= "Cash2x" and mode ~= "Diamond3x" then
		return
	end

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	local targetMult = mode == "Diamond3x" and 3.0 or 2.0
	local curEnd = player:GetAttribute("OverchargeEnd")
	local curMult = player:GetAttribute("OverchargeMult")
	if typeof(curEnd) == "number" and curEnd > os.time() and typeof(curMult) == "number" and curMult >= targetMult then
		OverchargeFeedback:FireClient(player, false, string.format("You already have %gx Overcharge active!", curMult))
		return
	end
	local nearWorld: number? = nil
	for _, entry in MineManager.GetOverchargePads() do
		if (root.Position - entry.Pad.Position).Magnitude <= Config.Shop.ServerBuyDistance then
			nearWorld = entry.WorldId
			break
		end
	end
	if not nearWorld then
		OverchargeFeedback:FireClient(player, false, "Stand near the Overcharge Altar!")
		return
	end

	local oc = Config.Overcharge
	local wDef = Config.GetWorld(nearWorld)
	if mode == "Cash2x" then
		local cost = math.max(oc.Cash2xBaseCost, math.round(oc.Cash2xBaseCost * wDef.ValueMult))
		local bal = getIslandBal(player, nearWorld)
		if bal < cost then
			OverchargeFeedback:FireClient(player, false, string.format("Need %d more %s!", cost - bal, wDef.CurrencyName))
			return
		end
		addIslandBal(player, nearWorld, -cost)
		player:SetAttribute("OverchargeMult", 2.0)
		player:SetAttribute("OverchargeEnd", os.time() + oc.Duration)
		OverchargeFeedback:FireClient(player, true, "⚡ 2x ORE OVERCHARGE ACTIVE (90s)! Sell before Flood peaks!")
	else
		local dia = getStat(player, "Diamonds")
		local curD = dia and math.floor(dia.Value) or 0
		if curD < oc.Diamond3xCost then
			OverchargeFeedback:FireClient(player, false, string.format("Need %d more 💎 Diamonds!", oc.Diamond3xCost - curD))
			return
		end
		if dia then
			dia.Value = math.max(0, math.floor(dia.Value - oc.Diamond3xCost))
		end
		player:SetAttribute("OverchargeMult", 3.0)
		player:SetAttribute("OverchargeEnd", os.time() + oc.Duration)
		OverchargeFeedback:FireClient(player, true, "🔥 3x ORE OVERCHARGE ACTIVE (90s)! Sell before Flood peaks!")
	end
end)

----------------------------------------------------------------------
-- 2. Collapsed Mine Shaft (Breakable Rubble + Cooldown Secret Crystal)
----------------------------------------------------------------------
local shaftHarvestCooldown: { [Player]: { [number]: number } } = {}
local lastShaftHit: { [Player]: number } = {}

ShaftHitHookEvent.Event:Connect(function(player: Player, part: BasePart, dmg: number)
	if not player or not player.Parent or typeof(part) ~= "Instance" or not part:IsA("BasePart") or not part.Parent or typeof(dmg) ~= "number" then
		return
	end
	local nowHit = os.clock()
	if nowHit - (lastShaftHit[player] or 0) < 0.15 then
		return
	end
	lastShaftHit[player] = nowHit
	local widAttr = part:GetAttribute("WorldId")
	local wid = typeof(widAttr) == "number" and math.floor(widAttr) or 1

	if part:GetAttribute("ShaftRock") == true then
		local hpAttr = part:GetAttribute("HP")
		local maxAttr = part:GetAttribute("MaxHP")
		local hp = typeof(hpAttr) == "number" and hpAttr or 20
		local maxHP = typeof(maxAttr) == "number" and maxAttr or 20
		hp = math.max(0, hp - math.max(1, math.floor(dmg)))
		part:SetAttribute("HP", hp)

		if hp <= 0 then
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			ShaftFeedback:FireClient(player, "ShaftOpened", part.Position, "⛏ COLLAPSED SHAFT OPENED! Harvest the Secret Crystal!")
			task.delay(60, function()
				if part.Parent then
					part:SetAttribute("HP", maxHP)
					part.Transparency = 0
					part.CanCollide = true
					part.CanQuery = true
				end
			end)
		else
			ShaftFeedback:FireClient(player, "RockHit", part.Position, string.format("Rubble: %d / %d HP", hp, maxHP))
		end
	elseif part:GetAttribute("ShaftCrystal") == true then
		local nowT = os.time()
		local pMap = shaftHarvestCooldown[player]
		if not pMap then
			pMap = {}
			shaftHarvestCooldown[player] = pMap
		end
		local readyAt = pMap[wid] or 0
		if nowT < readyAt then
			local rem = readyAt - nowT
			ShaftFeedback:FireClient(player, "Cooldown", part.Position, string.format("Secret Vein recharges in %ds!", rem))
			return
		end
		pMap[wid] = nowT + Config.MineShaft.CooldownSeconds
		local diaGain = math.random(Config.MineShaft.DiamondMin, Config.MineShaft.DiamondMax)
		local dia = getStat(player, "Diamonds")
		if dia then
			dia.Value = math.clamp(math.floor(dia.Value + diaGain), 0, 1e12)
		end
		local wDef = Config.GetWorld(wid)
		local cashGain = math.max(100, math.round(350 * wDef.ValueMult))
		addIslandBal(player, wid, cashGain)
		ShaftFeedback:FireClient(
			player,
			"CrystalClaimed",
			part.Position,
			string.format("💎 SECRET VEIN! +%d 💎 & +%d %s!", diaGain, cashGain, wDef.CurrencyName)
		)
	end
end)

----------------------------------------------------------------------
-- 3. Server-Authoritative Fever Combo Bar
----------------------------------------------------------------------
type FeverTracker = {
	Charge: number,
	LastDig: number,
	OverdriveEnd: number,
}
local feverState: { [Player]: FeverTracker } = {}

GameHooksEvent.Event:Connect(function(player: Player, hookType: string)
	if hookType ~= "DigBlocks" then
		return
	end
	local now = os.clock()
	local nowT = os.time()
	local f = feverState[player]
	if not f then
		f = { Charge = 0, LastDig = now, OverdriveEnd = 0 }
		feverState[player] = f
	end

	if nowT < f.OverdriveEnd then
		f.LastDig = now
		return
	end

	if now - f.LastDig > Config.Fever.DecaySeconds then
		f.Charge = 0
	end
	f.LastDig = now
	f.Charge = math.min(Config.Fever.MaxCharge, f.Charge + 1)

	if f.Charge >= Config.Fever.MaxCharge then
		f.Charge = 0
		f.OverdriveEnd = nowT + Config.Fever.OverdriveDuration
		player:SetAttribute("FeverOverdriveEnd", f.OverdriveEnd)
		FeverState:FireClient(player, Config.Fever.MaxCharge, Config.Fever.MaxCharge, f.OverdriveEnd, true)
	else
		FeverState:FireClient(player, f.Charge, Config.Fever.MaxCharge, 0, false)
	end
end)

-- Decay Fever charge cleanly if player stops digging
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()
		local nowT = os.time()
		for player, f in feverState do
			if player.Parent and f.Charge > 0 and nowT >= f.OverdriveEnd and (now - f.LastDig) > Config.Fever.DecaySeconds then
				f.Charge = math.max(0, f.Charge - 3)
				FeverState:FireClient(player, f.Charge, Config.Fever.MaxCharge, 0, false)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	standingOnAltar[p] = nil
	lastAltarAction[p] = nil
	shaftHarvestCooldown[p] = nil
	lastShaftHit[p] = nil
	feverState[p] = nil
end)

print("[Phase9Server] Overcharge Altar, Collapsed Mine Shafts & Fever Combo Bar ready")
