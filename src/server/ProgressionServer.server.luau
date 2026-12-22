-- ProgressionServer
-- Handles Playtime Rewards (6 timed milestones per session) and Repeatable Challenges (3 active quests).
-- Listens to ServerStorage.GameHooks for BlockBroken, FloodSurvived, SoldCash, LuckyBroken.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

----------------------------------------------------------------------
-- Remotes & Internal GameHooks BindableEvent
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

local ClaimGift = getRemote(Config.Remotes.ClaimGift)
local ClaimQuest = getRemote(Config.Remotes.ClaimQuest)
local ProgressionSync = getRemote(Config.Remotes.ProgressionSync)

local gameHooks = ServerStorage:FindFirstChild("GameHooks")
if not gameHooks then
	gameHooks = Instance.new("BindableEvent")
	gameHooks.Name = "GameHooks"
	gameHooks.Parent = ServerStorage
end
local GameHooksEvent = gameHooks :: BindableEvent

----------------------------------------------------------------------
-- State per player
----------------------------------------------------------------------
type ActiveQuest = {
	Type: string,
	Label: string,
	Progress: number,
	Target: number,
	RewardDiamonds: number,
	BoostType: string,
	BoostSeconds: number,
	RewardText: string,
	Tier: number,
}

type PlayerProgress = {
	JoinTime: number,
	ClaimedGifts: { [number]: boolean },
	Quests: { ActiveQuest },
	NextTemplateIdx: number,
}

local playerStates: { [Player]: PlayerProgress } = {}
local lastClaim: { [Player]: number } = {}

local function getCash(player: Player): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Cash")
	if c and (c:IsA("NumberValue") or c:IsA("IntValue")) then
		return c :: any
	end
	return nil
end

local function getDiamonds(player: Player): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local d = ls and ls:FindFirstChild("Diamonds")
	if d and (d:IsA("NumberValue") or d:IsA("IntValue")) then
		return d :: any
	end
	return nil
end

local function getHighestUnlockedWorld(player: Player): number
	local raw = player:GetAttribute("UnlockedWorlds")
	local highest = 1
	if typeof(raw) == "string" then
		for token in string.gmatch(raw, "[^,]+") do
			local n = tonumber(token)
			if n and n > highest then
				highest = math.floor(n)
			end
		end
	end
	return math.clamp(highest, 1, #Config.Worlds)
end

local function addTempBoost(player: Player, seconds: number)
	if seconds <= 0 then
		return
	end
	local now = os.time()
	local cur = player:GetAttribute("TempBoostEnd")
	local base = typeof(cur) == "number" and math.max(now, cur) or now
	player:SetAttribute("TempBoostEnd", base + seconds)
end

local function addTempDigBoost(player: Player, seconds: number)
	if seconds <= 0 then
		return
	end
	local now = os.time()
	local cur = player:GetAttribute("TempDigBoostEnd")
	local base = typeof(cur) == "number" and math.max(now, cur) or now
	player:SetAttribute("TempDigBoostEnd", base + seconds)
end

local function addTempLuckBoost(player: Player, seconds: number)
	if seconds <= 0 then
		return
	end
	local now = os.time()
	local cur = player:GetAttribute("TempLuckBoostEnd")
	local base = typeof(cur) == "number" and math.max(now, cur) or now
	player:SetAttribute("TempLuckBoostEnd", base + seconds)
end

local function makeQuest(templateIdx: number, tier: number): ActiveQuest
	local pool = Config.ChallengePool
	local tmpl = pool[((templateIdx - 1) % #pool) + 1]
	local scale = 1 + (tier - 1) * 0.65
	local target = math.max(1, math.round(tmpl.BaseTarget * scale))
	local rewardDiamonds = tmpl.BaseDiamonds + (tier - 1) * 4
	local boostSecs = tmpl.BoostSeconds + math.min(180, (tier - 1) * 30)
	local boostName = if tmpl.BoostType == "Luck" then "2x Luck" elseif tmpl.BoostType == "Dig" then "2x Dig" else "2x Currency"
	return {
		Type = tmpl.Type,
		Label = string.format(tmpl.LabelFormat, target),
		Progress = 0,
		Target = target,
		RewardDiamonds = rewardDiamonds,
		BoostType = tmpl.BoostType,
		BoostSeconds = boostSecs,
		RewardText = string.format("+%d 💎 + %dm %s", rewardDiamonds, math.floor(boostSecs / 60), boostName),
		Tier = tier,
	}
end

local function saveChallengesToAttr(player: Player, state: PlayerProgress)
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(state.Quests)
	end)
	if ok and typeof(encoded) == "string" then
		player:SetAttribute("ChallengeDataJson", encoded)
	end
end

local function syncClient(player: Player, toast: string?)
	local state = playerStates[player]
	if not state then
		return
	end
	local claimedList: { number } = {}
	for idx, claimed in state.ClaimedGifts do
		if claimed then
			table.insert(claimedList, idx)
		end
	end
	ProgressionSync:FireClient(player, {
		Elapsed = math.max(0, math.floor(os.clock() - state.JoinTime)),
		ClaimedGifts = claimedList,
		Quests = state.Quests,
		Toast = toast,
	})
end

local function initPlayer(player: Player)
	-- Wait briefly for DataManager so saved ChallengeDataJson is available
	local deadline = os.clock() + 4
	while player.Parent and player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
		task.wait(0.05)
	end
	if not player.Parent then
		return
	end

	local quests: { ActiveQuest } = {}
	local raw = player:GetAttribute("ChallengeDataJson")
	if typeof(raw) == "string" and #raw > 0 then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and typeof(decoded) == "table" and #decoded >= 3 then
			for i = 1, 3 do
				local q = decoded[i]
				if typeof(q) == "table" and typeof(q.Type) == "string" and typeof(q.Target) == "number" then
					local qTier = typeof(q.Tier) == "number" and q.Tier or 1
					local rDia = typeof(q.RewardDiamonds) == "number" and q.RewardDiamonds or (8 + (qTier - 1) * 4)
					local bType = typeof(q.BoostType) == "string" and q.BoostType or "Cash"
					local bSecs = typeof(q.BoostSeconds) == "number" and q.BoostSeconds or 120
					local bName = if bType == "Luck" then "2x Luck" elseif bType == "Dig" then "2x Dig" else "2x Currency"
					table.insert(quests, {
						Type = q.Type,
						Label = typeof(q.Label) == "string" and q.Label or q.Type,
						Progress = typeof(q.Progress) == "number" and q.Progress or 0,
						Target = q.Target,
						RewardDiamonds = rDia,
						BoostType = bType,
						BoostSeconds = bSecs,
						RewardText = string.format("+%d 💎 + %dm %s", rDia, math.floor(bSecs / 60), bName),
						Tier = qTier,
					})
				end
			end
		end
	end

	if #quests < 3 then
		quests = {
			makeQuest(1, 1),
			makeQuest(2, 1),
			makeQuest(3, 1),
		}
	end

	local state: PlayerProgress = {
		JoinTime = os.clock(),
		ClaimedGifts = {},
		Quests = quests,
		NextTemplateIdx = 4,
	}
	playerStates[player] = state
	saveChallengesToAttr(player, state)
	syncClient(player, nil)
end

Players.PlayerAdded:Connect(function(p)
	task.spawn(initPlayer, p)
end)
for _, p in Players:GetPlayers() do
	task.spawn(initPlayer, p)
end
Players.PlayerRemoving:Connect(function(p)
	playerStates[p] = nil
	lastClaim[p] = nil
end)

----------------------------------------------------------------------
-- Progress hooks from DiggingServer / FloodServer
----------------------------------------------------------------------
GameHooksEvent.Event:Connect(function(player: Player, eventType: string, amount: number?)
	local state = playerStates[player]
	if not state then
		return
	end
	local delta = typeof(amount) == "number" and amount or 1
	local changed = false
	for _, q in state.Quests do
		if q.Type == eventType and q.Progress < q.Target then
			q.Progress = math.min(q.Target, q.Progress + delta)
			changed = true
		end
	end
	if changed then
		saveChallengesToAttr(player, state)
		syncClient(player, nil)
	end
end)

----------------------------------------------------------------------
-- Claim Playtime Reward (Single or "All" — Island-Scaled Cash, Diamonds, Boosts & Bonus Pet!)
----------------------------------------------------------------------
local function grantSingleGift(player: Player, state: PlayerProgress, idx: number): (boolean, string)
	local def = Config.PlaytimeRewards[idx]
	if not def or state.ClaimedGifts[idx] then
		return false, ""
	end
	if os.clock() - state.JoinTime < def.Seconds then
		return false, ""
	end

	state.ClaimedGifts[idx] = true
	local highestWorld = getHighestUnlockedWorld(player)
	local parts: { string } = {}

	if def.Diamonds > 0 then
		local diamonds = getDiamonds(player)
		if diamonds then
			diamonds.Value += def.Diamonds
		end
		table.insert(parts, "+" .. tostring(def.Diamonds) .. " 💎")
	end
	if def.BoostSeconds > 0 then
		addTempBoost(player, def.BoostSeconds)
		table.insert(parts, tostring(math.floor(def.BoostSeconds / 60)) .. "m 2x Currency")
	end
	if def.DigBoostSeconds > 0 then
		addTempDigBoost(player, def.DigBoostSeconds)
		table.insert(parts, tostring(math.floor(def.DigBoostSeconds / 60)) .. "m 2x Dig")
	end
	if def.LuckBoostSeconds > 0 then
		addTempLuckBoost(player, def.LuckBoostSeconds)
		table.insert(parts, tostring(math.floor(def.LuckBoostSeconds / 60)) .. "m 2x Luck")
	end
	if def.RebirthTokens > 0 then
		local curT = player:GetAttribute("RebirthTokens")
		player:SetAttribute("RebirthTokens", (typeof(curT) == "number" and math.floor(curT) or 0) + def.RebirthTokens)
		table.insert(parts, "+" .. tostring(def.RebirthTokens) .. " Rebirth Token")
	end
	if def.FreeEggTier > 0 then
		local petId = string.format("Pet_W%d_%d", highestWorld, math.clamp(def.FreeEggTier, 1, 3))
		local petDef = Config.GetPet(petId)
		local petHooks = ServerStorage:FindFirstChild("PetHooks")
		if petDef and petHooks and petHooks:IsA("BindableEvent") then
			petHooks:Fire(player, "AddPet", {
				uid = HttpService:GenerateGUID(false),
				petId = petId,
			})
			table.insert(parts, "FREE " .. petDef.Name .. "!")
		end
	end

	return true, "Claimed " .. table.concat(parts, " • ")
end

ClaimGift.OnServerEvent:Connect(function(player: Player, index: any)
	local now = os.clock()
	if now - (lastClaim[player] or 0) < 0.25 then
		return
	end
	lastClaim[player] = now
	local state = playerStates[player]
	if not state then
		return
	end

	if index == "All" then
		local count = 0
		local lastMsg = ""
		for i = 1, #Config.PlaytimeRewards do
			local ok, msg = grantSingleGift(player, state, i)
			if ok then
				count += 1
				lastMsg = msg
			end
		end
		if count > 0 then
			syncClient(player, count == 1 and lastMsg or string.format("Claimed %d Playtime Rewards!", count))
		end
		return
	end

	if typeof(index) ~= "number" then
		return
	end
	local ok, msg = grantSingleGift(player, state, math.floor(index))
	if ok then
		syncClient(player, msg)
	end
end)

----------------------------------------------------------------------
-- Claim Completed Quest & Cycle Next Scaled Quest
----------------------------------------------------------------------
ClaimQuest.OnServerEvent:Connect(function(player: Player, slot: any)
	local now = os.clock()
	if now - (lastClaim[player] or 0) < 0.25 then
		return
	end
	lastClaim[player] = now
	local state = playerStates[player]
	if not state or typeof(slot) ~= "number" then
		return
	end
	local i = math.floor(slot)
	local q = state.Quests[i]
	if not q or q.Progress < q.Target then
		return
	end

	local rewardDia = q.RewardDiamonds or 8
	local nextTier = q.Tier + 1
	local diamonds = getDiamonds(player)
	if diamonds then
		diamonds.Value += rewardDia
	end
	if q.BoostType == "Luck" then
		addTempLuckBoost(player, q.BoostSeconds or 120)
	elseif q.BoostType == "Dig" then
		addTempDigBoost(player, q.BoostSeconds or 120)
	else
		addTempBoost(player, q.BoostSeconds or 120)
	end

	local msg = "Quest Complete! " .. (q.RewardText or ("+" .. tostring(rewardDia) .. " 💎"))
	state.Quests[i] = makeQuest(state.NextTemplateIdx, nextTier)
	state.NextTemplateIdx += 1
	saveChallengesToAttr(player, state)
	syncClient(player, msg)
end)

print("[ProgressionServer] Playtime Rewards & Challenges ready")
