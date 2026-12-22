-- RewardsServer
-- Handles 7-Day Daily Login Streak (with Day 7 Royal Phoenix Mythic Pet),
-- One-Time Redeem Codes, and Live Friend Boost (+10% Cash per Roblox friend, max +50%).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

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

local ClaimDaily = getRemote(Config.Remotes.ClaimDaily)
local RedeemCode = getRemote(Config.Remotes.RedeemCode)
local RewardsSync = getRemote(Config.Remotes.RewardsSync)

local DAY_COOLDOWN = 20 * 3600 -- 20h forgiving daily window
local STREAK_RESET_WINDOW = 48 * 3600 -- 48h streak grace window
local lastRewardAction: { [Player]: number } = {}

local function getStat(player: Player, name: string): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local s = ls and ls:FindFirstChild(name)
	if s and (s:IsA("NumberValue") or s:IsA("IntValue")) then
		return s :: any
	end
	return nil
end

local function getHighestWorld(player: Player): number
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

local function addTempCashBoost(player: Player, seconds: number)
	if seconds <= 0 then
		return
	end
	local now = os.time()
	local cur = player:GetAttribute("TempBoostEnd")
	local base = typeof(cur) == "number" and math.max(now, cur) or now
	player:SetAttribute("TempBoostEnd", base + seconds)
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

local function getDailyStatus(player: Player): (number, boolean, number)
	local streakAttr = player:GetAttribute("DailyStreak")
	local streak = typeof(streakAttr) == "number" and math.clamp(math.floor(streakAttr), 0, 7) or 0
	local lastAttr = player:GetAttribute("LastDailyClaimTime")
	local lastTime = typeof(lastAttr) == "number" and math.max(0, math.floor(lastAttr)) or 0
	local now = os.time()

	if lastTime == 0 then
		return 0, true, 0
	end
	local elapsed = now - lastTime
	if elapsed < DAY_COOLDOWN then
		return streak, false, DAY_COOLDOWN - elapsed
	end
	if elapsed > STREAK_RESET_WINDOW or streak >= 7 then
		streak = 0
	end
	return streak, true, 0
end

local function syncDaily(player: Player, toast: string?, isSuccess: boolean?)
	local streak, canClaim, secsLeft = getDailyStatus(player)
	RewardsSync:FireClient(player, {
		Type = "Daily",
		Streak = streak,
		CanClaim = canClaim,
		SecsLeft = secsLeft,
		Toast = toast,
		Success = isSuccess,
	})
end

----------------------------------------------------------------------
-- 7-Day Daily Streak Claim
----------------------------------------------------------------------
ClaimDaily.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if now - (lastRewardAction[player] or 0) < 0.4 then
		return
	end
	lastRewardAction[player] = now
	local streak, canClaim, secsLeft = getDailyStatus(player)
	if not canClaim then
		local hrs = math.ceil(secsLeft / 3600)
		syncDaily(player, "Come back in ~" .. tostring(hrs) .. "h for your next Daily Reward!", false)
		return
	end

	local nextDay = (streak % 7) + 1
	local def = Config.DailyRewards[nextDay]
	if not def then
		return
	end

	player:SetAttribute("DailyStreak", nextDay)
	player:SetAttribute("LastDailyClaimTime", os.time())

	local parts: { string } = {}
	if def.Cash > 0 then
		local scaled = Config.GetScaledPlaytimeCash(def.Cash, getHighestWorld(player))
		local cash = getStat(player, "Cash")
		if cash then
			cash.Value += scaled
		end
		table.insert(parts, "+$" .. tostring(scaled))
	end
	if def.Diamonds > 0 then
		local diamonds = getStat(player, "Diamonds")
		if diamonds then
			diamonds.Value += def.Diamonds
		end
		table.insert(parts, "+" .. tostring(def.Diamonds) .. " 💎")
	end
	if def.BoostSeconds > 0 then
		addTempCashBoost(player, def.BoostSeconds)
		table.insert(parts, tostring(math.floor(def.BoostSeconds / 60)) .. "m 2x Payout")
	end
	if (def :: any).LuckBoostSeconds and (def :: any).LuckBoostSeconds > 0 then
		addTempLuckBoost(player, (def :: any).LuckBoostSeconds)
		table.insert(parts, tostring(math.floor((def :: any).LuckBoostSeconds / 60)) .. "m 2x Luck")
	end
	if def.PetId then
		local petHooks = ServerStorage:FindFirstChild("PetHooks")
		if petHooks and petHooks:IsA("BindableEvent") then
			petHooks:Fire(player, "AddPet", {
				uid = HttpService:GenerateGUID(false),
				petId = def.PetId,
			})
			table.insert(parts, "ROYAL PHOENIX MYTHIC PET!")
		end
	end

	local saveNow = ServerStorage:FindFirstChild("SavePlayerNow")
	if saveNow and saveNow:IsA("BindableEvent") then
		saveNow:Fire(player)
	end
	syncDaily(player, string.format("Day %d Claimed: %s", nextDay, table.concat(parts, " • ")), true)
end)

----------------------------------------------------------------------
-- One-Time Redeem Codes
----------------------------------------------------------------------
RedeemCode.OnServerEvent:Connect(function(player: Player, rawCode: any)
	local now = os.clock()
	if now - (lastRewardAction[player] or 0) < 0.4 then
		return
	end
	lastRewardAction[player] = now
	if typeof(rawCode) ~= "string" then
		return
	end
	local code = string.upper((string.gsub(rawCode, "^%s*(.-)%s*$", "%1")))
	local def = (Config.Codes :: any)[code]
	if not def then
		RewardsSync:FireClient(player, { Type = "Code", Success = false, Toast = "Invalid code: " .. code })
		return
	end

	local redeemed: { [string]: boolean } = {}
	local rawJson = player:GetAttribute("RedeemedCodesJson")
	if typeof(rawJson) == "string" and #rawJson > 0 then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(rawJson)
		end)
		if ok and typeof(decoded) == "table" then
			redeemed = decoded
		end
	end

	if redeemed[code] then
		RewardsSync:FireClient(player, { Type = "Code", Success = false, Toast = "Code already redeemed!" })
		return
	end

	redeemed[code] = true
	local okEnc, encoded = pcall(function()
		return HttpService:JSONEncode(redeemed)
	end)
	if okEnc and typeof(encoded) == "string" then
		player:SetAttribute("RedeemedCodesJson", encoded)
	end

	if def.Cash > 0 then
		local cash = getStat(player, "Cash")
		if cash then
			cash.Value += def.Cash
		end
	end
	if def.Diamonds > 0 then
		local diamonds = getStat(player, "Diamonds")
		if diamonds then
			diamonds.Value += def.Diamonds
		end
	end
	if def.BoostSeconds > 0 then
		addTempCashBoost(player, def.BoostSeconds)
	end

	local saveNow = ServerStorage:FindFirstChild("SavePlayerNow")
	if saveNow and saveNow:IsA("BindableEvent") then
		saveNow:Fire(player)
	end
	RewardsSync:FireClient(player, { Type = "Code", Success = true, Toast = "Code Redeemed: " .. def.Label })
end)

----------------------------------------------------------------------
-- Live Friend Boost (+10% Cash per Roblox friend in server, cap +50%)
----------------------------------------------------------------------
local function refreshAllFriendBoosts()
	local list = Players:GetPlayers()
	for _, p in list do
		local friendCount = 0
		for _, other in list do
			if other ~= p and p.UserId > 0 and other.UserId > 0 then
				local ok, isFriend = pcall(function()
					return p:IsFriendsWith(other.UserId)
				end)
				if ok and isFriend then
					friendCount += 1
				end
			end
		end
		p:SetAttribute("FriendBoost", math.min(0.50, friendCount * 0.10))
	end
end

Players.PlayerAdded:Connect(function(player: Player)
	task.spawn(function()
		local deadline = os.clock() + 5
		while player.Parent and player:GetAttribute("DataLoaded") ~= true and os.clock() < deadline do
			task.wait(0.05)
		end
		if player.Parent then
			syncDaily(player, nil, nil)
		end
	end)
	task.spawn(refreshAllFriendBoosts)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	lastRewardAction[player] = nil
	task.defer(refreshAllFriendBoosts)
end)

for _, p in Players:GetPlayers() do
	task.spawn(function()
		syncDaily(p, nil, nil)
	end)
end
task.spawn(refreshAllFriendBoosts)

print("[RewardsServer] 7-Day Daily Streak, Codes & Friend Boost ready")
