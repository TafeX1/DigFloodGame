-- DataManager
-- Handles DataStore persistence (Cash, ShovelLevel, BackpackLevel, JetpackLevel,
-- MultiplierLevel, SpeedLevel, Escapes, Rebirths, UnlockedWorlds, Skins, ChallengeData)
-- with full backwards compatibility and graceful fallback when Studio API access is off.
-- Also drives the 3-column 3D Plaza Leaderboard (Top Cash | Top Rebirths | Top Escapes).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

local AUTO_SAVE_INTERVAL = 60
local LEADERBOARD_REFRESH = 10
local TOP_ROWS = 6
local SAVE_SCHEMA_VERSION = 2

----------------------------------------------------------------------
-- Safe DataStore initialization
----------------------------------------------------------------------
local dataStoreAvailable = true
local warnedOnce = false

local playerStore: DataStore? = nil
local cashOrderedStore: OrderedDataStore? = nil
local rebirthOrderedStore: OrderedDataStore? = nil
local escapesOrderedStore: OrderedDataStore? = nil

do
	local ok1, ds = pcall(function()
		return DataStoreService:GetDataStore("DigFlood_PlayerData_v1")
	end)
	local ok2, cashDS = pcall(function()
		return DataStoreService:GetOrderedDataStore("DigFlood_TopCash_v1")
	end)
	local ok3, rebDS = pcall(function()
		return DataStoreService:GetOrderedDataStore("DigFlood_TopRebirths_v1")
	end)
	local ok4, escDS = pcall(function()
		return DataStoreService:GetOrderedDataStore("DigFlood_TopEscapes_v1")
	end)

	if ok1 and ds then
		playerStore = ds
	else
		dataStoreAvailable = false
	end
	if ok2 and cashDS then
		cashOrderedStore = cashDS
	end
	if ok3 and rebDS then
		rebirthOrderedStore = rebDS
	end
	if ok4 and escDS then
		escapesOrderedStore = escDS
	end
end

local function warnDataStoreOnce(err: any)
	if not warnedOnce then
		warnedOnce = true
		warn("[DataManager] DataStore unavailable (Studio API access may be disabled) — using session-only mode. Details:", err)
	end
	dataStoreAvailable = false
end

----------------------------------------------------------------------
-- Player Data Save / Load
----------------------------------------------------------------------
type PlayerSaveData = {
	SchemaVersion: number,
	Cash: number,
	Diamonds: number,
	OwnedShovelLevel: number,
	EquippedShovelLevel: number,
	OwnedBackpackLevel: number,
	EquippedBackpackLevel: number,
	JetpackLevel: number,
	MultiplierLevel: number,
	SpeedLevel: number,
	DigGlovesLevel: number,
	LuckyLevel: number,
	HasFloodShield: boolean,
	Escapes: number,
	Rebirths: number,
	RebirthTokens: number,
	RebirthPerks: { [string]: number },
	TutorialCompleted: boolean,
	UnlockedWorlds: string,
	OwnedShovelSkins: string,
	EquippedShovelSkin: string,
	OwnedJetpackSkins: string,
	EquippedJetpackSkin: string,
	ChallengeData: any,
	OwnedPets: any,
	PlacedPetUIDs: any,
	LandSlots: number,
	LandStoredCash: number,
	LastLogoutTime: number,
	IslandCurrencies: { [string]: number },
	DailyStreak: number,
	LastDailyClaimTime: number,
	RedeemedCodes: { [string]: boolean },
	UnlockedArtifacts: string,
	Settings: {
		SfxMuted: boolean,
		HideOtherPets: boolean,
		HidePopups: boolean,
		TradeEnabled: boolean,
		AutoSellEnabled: boolean,
		LowVFX: boolean,
	},
}

local loadedPlayers: { [Player]: boolean } = {}
local savingPlayers: { [Player]: boolean } = {}
local nameCache: { [number]: string } = {}

local function getLeaderstat(player: Player, name: string): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local stat = ls and ls:FindFirstChild(name)
	if stat and (stat:IsA("NumberValue") or stat:IsA("IntValue")) then
		return stat :: any
	end
	return nil
end

local function safeNum(v: any): number
	if typeof(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return 0
	end
	return math.clamp(math.floor(v), 0, 1e12)
end

local function clampAttrMin(player: Player, name: string, minVal: number, maxVal: number): number
	local v = player:GetAttribute(name)
	if typeof(v) ~= "number" then
		return minVal
	end
	return math.clamp(math.floor(v), minVal, maxVal)
end

local function clampAttr(player: Player, name: string, maxVal: number): number
	return clampAttrMin(player, name, 1, maxVal)
end

local function strAttr(player: Player, name: string, fallback: string): string
	local v = player:GetAttribute(name)
	if typeof(v) == "string" and #v > 0 then
		return v
	end
	return fallback
end

local function decodeJsonAttr(player: Player, name: string): any
	local raw = player:GetAttribute(name)
	if typeof(raw) == "string" and #raw > 0 then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if ok and typeof(decoded) == "table" then
			return decoded
		end
	end
	return nil
end

local function gatherPlayerData(player: Player): PlayerSaveData
	local cash = getLeaderstat(player, "Cash")
	local diamonds = getLeaderstat(player, "Diamonds")
	local escapes = getLeaderstat(player, "Escapes")
	local rebirths = getLeaderstat(player, "Rebirths")

	local landSlotsAttr = player:GetAttribute("LandSlots")
	local landSlots = typeof(landSlotsAttr) == "number"
		and math.clamp(math.floor(landSlotsAttr), Config.PetSystem.BaseLandSlots, Config.PetSystem.MaxLandSlots)
		or Config.PetSystem.BaseLandSlots

	local storedAttr = player:GetAttribute("LandStoredCash")
	local storedCash = typeof(storedAttr) == "number" and math.max(0, math.floor(storedAttr)) or 0

	local ownedShovel = clampAttr(player, "OwnedShovelLevel", #Config.Shovels)
	local eqShovel = math.min(ownedShovel, clampAttr(player, "EquippedShovelLevel", #Config.Shovels))
	local ownedBP = clampAttrMin(player, "OwnedBackpackLevel", 0, #Config.Backpacks)
	local eqBP = math.min(ownedBP, clampAttrMin(player, "EquippedBackpackLevel", 0, #Config.Backpacks))

	local currencies: { [string]: number } = {}
	for _, w in Config.Worlds do
		local attr = Config.GetCurrencyAttr(w.Id)
		local val = player:GetAttribute(attr)
		currencies[tostring(w.Id)] = safeNum(val)
	end
	local cashVal = cash and safeNum(cash.Value) or 0
	currencies["1"] = math.max(currencies["1"] or 0, cashVal)

	return {
		SchemaVersion = SAVE_SCHEMA_VERSION,
		Cash = cashVal,
		Diamonds = diamonds and safeNum(diamonds.Value) or 0,
		OwnedShovelLevel = ownedShovel,
		EquippedShovelLevel = eqShovel,
		OwnedBackpackLevel = ownedBP,
		EquippedBackpackLevel = eqBP,
		JetpackLevel = clampAttr(player, "JetpackLevel", #Config.Jetpacks),
		MultiplierLevel = clampAttr(player, "MultiplierLevel", #Config.Multipliers),
		SpeedLevel = clampAttr(player, "SpeedLevel", #Config.SpeedBoots),
		DigGlovesLevel = clampAttr(player, "DigGlovesLevel", #Config.DigGloves),
		LuckyLevel = clampAttr(player, "LuckyLevel", #Config.LuckyUpgrades),
		HasFloodShield = player:GetAttribute("HasFloodShield") == true,
		Escapes = escapes and math.max(0, math.floor(escapes.Value)) or 0,
		Rebirths = rebirths and math.max(0, math.floor(rebirths.Value)) or 0,
		RebirthTokens = math.max(0, math.floor(typeof(player:GetAttribute("RebirthTokens")) == "number" and (player:GetAttribute("RebirthTokens") :: number) or 0)),
		RebirthPerks = {
			ExtraPetSlots = math.max(0, math.floor(typeof(player:GetAttribute("Perk_ExtraPetSlots")) == "number" and (player:GetAttribute("Perk_ExtraPetSlots") :: number) or 0)),
			AutoCollect = math.max(0, math.floor(typeof(player:GetAttribute("Perk_AutoCollect")) == "number" and (player:GetAttribute("Perk_AutoCollect") :: number) or 0)),
			CritChance = math.max(0, math.floor(typeof(player:GetAttribute("Perk_CritChance")) == "number" and (player:GetAttribute("Perk_CritChance") :: number) or 0)),
			JetpackRecharge = math.max(0, math.floor(typeof(player:GetAttribute("Perk_JetpackRecharge")) == "number" and (player:GetAttribute("Perk_JetpackRecharge") :: number) or 0)),
			UpgradeDiscount = math.max(0, math.floor(typeof(player:GetAttribute("Perk_UpgradeDiscount")) == "number" and (player:GetAttribute("Perk_UpgradeDiscount") :: number) or 0)),
		},
		TutorialCompleted = player:GetAttribute("TutorialCompleted") == true,
		UnlockedWorlds = strAttr(player, "UnlockedWorlds", "1"),
		OwnedShovelSkins = strAttr(player, "OwnedShovelSkins", "Classic"),
		EquippedShovelSkin = strAttr(player, "EquippedShovelSkin", "Classic"),
		OwnedJetpackSkins = strAttr(player, "OwnedJetpackSkins", "Classic"),
		EquippedJetpackSkin = strAttr(player, "EquippedJetpackSkin", "Classic"),
		ChallengeData = decodeJsonAttr(player, "ChallengeDataJson"),
		OwnedPets = decodeJsonAttr(player, "OwnedPetsJson") or {},
		PlacedPetUIDs = decodeJsonAttr(player, "PlacedPetsJson") or {},
		LandSlots = landSlots,
		LandStoredCash = storedCash,
		LastLogoutTime = os.time(),
		IslandCurrencies = currencies,
		DailyStreak = math.max(0, math.floor(typeof(player:GetAttribute("DailyStreak")) == "number" and (player:GetAttribute("DailyStreak") :: number) or 0)),
		LastDailyClaimTime = math.max(0, math.floor(typeof(player:GetAttribute("LastDailyClaimTime")) == "number" and (player:GetAttribute("LastDailyClaimTime") :: number) or 0)),
		RedeemedCodes = decodeJsonAttr(player, "RedeemedCodesJson") or {},
		UnlockedArtifacts = strAttr(player, "UnlockedArtifacts", ""),
		Settings = {
			SfxMuted = player:GetAttribute("SfxMuted") == true,
			HideOtherPets = player:GetAttribute("HideOtherPets") == true,
			HidePopups = player:GetAttribute("HidePopups") == true,
			TradeEnabled = player:GetAttribute("TradeEnabled") ~= false,
			AutoSellEnabled = player:GetAttribute("AutoSellEnabled") == true,
			LowVFX = player:GetAttribute("LowVFX") == true,
		},
	}
end

local function savePlayer(player: Player)
	if not loadedPlayers[player] or not dataStoreAvailable or not playerStore then
		return
	end
	if player.UserId <= 0 or savingPlayers[player] then
		return
	end
	savingPlayers[player] = true

	local payload = gatherPlayerData(player)
	local key = "p_" .. tostring(player.UserId)

	local ok = false
	local err: any = nil
	for attempt = 1, 2 do
		ok, err = pcall(function()
			playerStore:SetAsync(key, payload)
		end)
		if ok then
			break
		end
		task.wait(0.4 * attempt)
	end
	savingPlayers[player] = nil
	if not ok then
		warnDataStoreOnce(err)
		return
	end

	local uidStr = tostring(player.UserId)
	if cashOrderedStore then
		pcall(function()
			cashOrderedStore:SetAsync(uidStr, payload.Cash)
		end)
	end
	if rebirthOrderedStore then
		pcall(function()
			rebirthOrderedStore:SetAsync(uidStr, payload.Rebirths)
		end)
	end
	if escapesOrderedStore then
		pcall(function()
			escapesOrderedStore:SetAsync(uidStr, payload.Escapes)
		end)
	end
end

local function loadPlayer(player: Player)
	nameCache[player.UserId] = player.Name

	local data: PlayerSaveData = {
		SchemaVersion = SAVE_SCHEMA_VERSION,
		Cash = 0,
		Diamonds = 0,
		OwnedShovelLevel = 1,
		EquippedShovelLevel = 1,
		OwnedBackpackLevel = 0,
		EquippedBackpackLevel = 0,
		JetpackLevel = 1,
		MultiplierLevel = 1,
		SpeedLevel = 1,
		DigGlovesLevel = 1,
		LuckyLevel = 1,
		HasFloodShield = false,
		Escapes = 0,
		Rebirths = 0,
		RebirthTokens = 0,
		RebirthPerks = { ExtraPetSlots = 0, AutoCollect = 0, CritChance = 0, JetpackRecharge = 0, UpgradeDiscount = 0 },
		TutorialCompleted = false,
		UnlockedWorlds = "1",
		OwnedShovelSkins = "Classic",
		EquippedShovelSkin = "Classic",
		OwnedJetpackSkins = "Classic",
		EquippedJetpackSkin = "Classic",
		ChallengeData = nil,
		OwnedPets = {},
		PlacedPetUIDs = {},
		LandSlots = Config.PetSystem.BaseLandSlots,
		LandStoredCash = 0,
		LastLogoutTime = 0,
		IslandCurrencies = {},
		DailyStreak = 0,
		LastDailyClaimTime = 0,
		RedeemedCodes = {},
		UnlockedArtifacts = "",
		Settings = {
			SfxMuted = false,
			HideOtherPets = false,
			HidePopups = false,
			TradeEnabled = true,
			AutoSellEnabled = false,
			LowVFX = false,
		},
	}

	if dataStoreAvailable and playerStore and player.UserId > 0 then
		local key = "p_" .. tostring(player.UserId)
		local ok, saved = pcall(function()
			return playerStore:GetAsync(key)
		end)
		if ok and typeof(saved) == "table" then
			if typeof(saved.Cash) == "number" then
				data.Cash = math.max(0, math.floor(saved.Cash))
			end
			if typeof(saved.Diamonds) == "number" then
				data.Diamonds = math.max(0, math.floor(saved.Diamonds))
			end
			if typeof(saved.OwnedShovelLevel) == "number" then
				data.OwnedShovelLevel = math.clamp(math.floor(saved.OwnedShovelLevel), 1, #Config.Shovels)
			elseif typeof(saved.ShovelLevel) == "number" then
				data.OwnedShovelLevel = math.clamp(math.floor(saved.ShovelLevel), 1, #Config.Shovels)
			end
			if typeof(saved.EquippedShovelLevel) == "number" then
				data.EquippedShovelLevel = math.clamp(math.floor(saved.EquippedShovelLevel), 1, data.OwnedShovelLevel)
			else
				data.EquippedShovelLevel = data.OwnedShovelLevel
			end
			if typeof(saved.OwnedBackpackLevel) == "number" then
				data.OwnedBackpackLevel = math.clamp(math.floor(saved.OwnedBackpackLevel), 0, #Config.Backpacks)
			elseif typeof(saved.BackpackLevel) == "number" then
				data.OwnedBackpackLevel = math.clamp(math.floor(saved.BackpackLevel), 0, #Config.Backpacks)
			end
			if typeof(saved.EquippedBackpackLevel) == "number" then
				data.EquippedBackpackLevel = math.clamp(math.floor(saved.EquippedBackpackLevel), 0, data.OwnedBackpackLevel)
			else
				data.EquippedBackpackLevel = data.OwnedBackpackLevel
			end
			if typeof(saved.DigGlovesLevel) == "number" then
				data.DigGlovesLevel = math.clamp(math.floor(saved.DigGlovesLevel), 1, #Config.DigGloves)
			end
			if typeof(saved.LuckyLevel) == "number" then
				data.LuckyLevel = math.clamp(math.floor(saved.LuckyLevel), 1, #Config.LuckyUpgrades)
			end
			if typeof(saved.HasFloodShield) == "boolean" then
				data.HasFloodShield = saved.HasFloodShield
			end
			if typeof(saved.JetpackLevel) == "number" then
				data.JetpackLevel = math.clamp(math.floor(saved.JetpackLevel), 1, #Config.Jetpacks)
			end
			if typeof(saved.MultiplierLevel) == "number" then
				data.MultiplierLevel = math.clamp(math.floor(saved.MultiplierLevel), 1, #Config.Multipliers)
			end
			if typeof(saved.SpeedLevel) == "number" then
				data.SpeedLevel = math.clamp(math.floor(saved.SpeedLevel), 1, #Config.SpeedBoots)
			end
			if typeof(saved.Escapes) == "number" then
				data.Escapes = math.max(0, math.floor(saved.Escapes))
			end
			if typeof(saved.Rebirths) == "number" then
				data.Rebirths = math.max(0, math.floor(saved.Rebirths))
			end
			if typeof(saved.RebirthTokens) == "number" then
				data.RebirthTokens = math.max(0, math.floor(saved.RebirthTokens))
			end
			if typeof(saved.RebirthPerks) == "table" then
				for _, perkDef in Config.RebirthPerks do
					local v = saved.RebirthPerks[perkDef.Id]
					if typeof(v) == "number" then
						data.RebirthPerks[perkDef.Id] = math.clamp(math.floor(v), 0, perkDef.MaxLevel)
					end
				end
			end
			if typeof(saved.TutorialCompleted) == "boolean" then
				data.TutorialCompleted = saved.TutorialCompleted
			end
			if typeof(saved.UnlockedWorlds) == "string" and #saved.UnlockedWorlds > 0 then
				-- Sanitize older save profiles (e.g., 40-island saves) cleanly to valid 1..#Config.Worlds IDs
				local validIds: { string } = { "1" }
				local seen: { [number]: boolean } = { [1] = true }
				for token in string.gmatch(saved.UnlockedWorlds, "[^,]+") do
					local n = tonumber(token)
					if n then
						local id = math.floor(n)
						if id >= 1 and id <= #Config.Worlds and not seen[id] then
							seen[id] = true
							table.insert(validIds, tostring(id))
						end
					end
				end
				data.UnlockedWorlds = table.concat(validIds, ",")
			end
			if typeof(saved.OwnedShovelSkins) == "string" and #saved.OwnedShovelSkins > 0 then
				data.OwnedShovelSkins = saved.OwnedShovelSkins
			end
			if typeof(saved.EquippedShovelSkin) == "string" and #saved.EquippedShovelSkin > 0 then
				data.EquippedShovelSkin = saved.EquippedShovelSkin
			end
			if typeof(saved.OwnedJetpackSkins) == "string" and #saved.OwnedJetpackSkins > 0 then
				data.OwnedJetpackSkins = saved.OwnedJetpackSkins
			end
			if typeof(saved.EquippedJetpackSkin) == "string" and #saved.EquippedJetpackSkin > 0 then
				data.EquippedJetpackSkin = saved.EquippedJetpackSkin
			end
			if typeof(saved.ChallengeData) == "table" then
				data.ChallengeData = saved.ChallengeData
			end
			if typeof(saved.OwnedPets) == "table" then
				data.OwnedPets = saved.OwnedPets
			end
			if typeof(saved.PlacedPetUIDs) == "table" then
				data.PlacedPetUIDs = saved.PlacedPetUIDs
			end
			if typeof(saved.LandSlots) == "number" then
				data.LandSlots = math.clamp(math.floor(saved.LandSlots), Config.PetSystem.BaseLandSlots, Config.PetSystem.MaxLandSlots)
			end
			if typeof(saved.LandStoredCash) == "number" then
				data.LandStoredCash = math.max(0, math.floor(saved.LandStoredCash))
			end
			if typeof(saved.LastLogoutTime) == "number" then
				data.LastLogoutTime = math.max(0, math.floor(saved.LastLogoutTime))
			end
			if typeof(saved.IslandCurrencies) == "table" then
				for k, v in saved.IslandCurrencies do
					data.IslandCurrencies[tostring(k)] = safeNum(v)
				end
			end
			if typeof(saved.DailyStreak) == "number" then
				data.DailyStreak = math.clamp(math.floor(saved.DailyStreak), 0, 7)
			end
			if typeof(saved.LastDailyClaimTime) == "number" then
				data.LastDailyClaimTime = math.max(0, math.floor(saved.LastDailyClaimTime))
			end
			if typeof(saved.RedeemedCodes) == "table" then
				data.RedeemedCodes = saved.RedeemedCodes
			end
			if typeof(saved.UnlockedArtifacts) == "string" then
				data.UnlockedArtifacts = saved.UnlockedArtifacts
			end
			if typeof(saved.Settings) == "table" then
				data.Settings.SfxMuted = saved.Settings.SfxMuted == true
				data.Settings.HideOtherPets = saved.Settings.HideOtherPets == true
				data.Settings.HidePopups = saved.Settings.HidePopups == true
				data.Settings.TradeEnabled = saved.Settings.TradeEnabled ~= false
				data.Settings.AutoSellEnabled = saved.Settings.AutoSellEnabled == true
				data.Settings.LowVFX = saved.Settings.LowVFX == true
			end
		elseif not ok then
			warnDataStoreOnce(saved)
		end
	end

	if not player.Parent then
		return
	end

	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end

	local function ensureStat(name: string, initial: number): NumberValue
		local s = leaderstats:FindFirstChild(name)
		if s and not s:IsA("NumberValue") then
			s:Destroy()
			s = nil
		end
		if not s then
			local nv = Instance.new("NumberValue")
			nv.Name = name
			nv.Parent = leaderstats
			s = nv
		end
		(s :: NumberValue).Value = safeNum(initial)
		return s :: NumberValue
	end

	local cashStat = ensureStat("Cash", data.Cash)
	ensureStat("Diamonds", data.Diamonds)
	ensureStat("Backpack", 0)
	ensureStat("Rebirths", data.Rebirths)
	ensureStat("Escapes", data.Escapes)

	-- Sync all 10 Island Currencies (Currency_W1 stays bidirectionally synced with leaderstats.Cash)
	for _, w in Config.Worlds do
		local attr = Config.GetCurrencyAttr(w.Id)
		local val = if w.Id == 1 then math.max(data.Cash, data.IslandCurrencies["1"] or 0) else (data.IslandCurrencies[tostring(w.Id)] or 0)
		player:SetAttribute(attr, safeNum(val))
	end
	cashStat.Value = safeNum(player:GetAttribute("Currency_W1"))
	local syncingW1 = false
	cashStat.Changed:Connect(function(newVal)
		if syncingW1 then
			return
		end
		syncingW1 = true
		local clamped = safeNum(newVal)
		if clamped ~= newVal then
			cashStat.Value = clamped
		end
		player:SetAttribute("Currency_W1", clamped)
		syncingW1 = false
	end)
	player:GetAttributeChangedSignal("Currency_W1"):Connect(function()
		if syncingW1 then
			return
		end
		syncingW1 = true
		local clamped = safeNum(player:GetAttribute("Currency_W1"))
		if cashStat.Value ~= clamped then
			cashStat.Value = clamped
		end
		syncingW1 = false
	end)

	player:SetAttribute("OwnedShovelLevel", data.OwnedShovelLevel)
	player:SetAttribute("EquippedShovelLevel", data.EquippedShovelLevel)
	player:SetAttribute("ShovelLevel", data.EquippedShovelLevel)
	player:SetAttribute("OwnedBackpackLevel", data.OwnedBackpackLevel)
	player:SetAttribute("EquippedBackpackLevel", data.EquippedBackpackLevel)
	player:SetAttribute("BackpackLevel", data.EquippedBackpackLevel)
	player:SetAttribute("BackpackItems", 0)
	player:SetAttribute("JetpackLevel", data.JetpackLevel)
	player:SetAttribute("MultiplierLevel", data.MultiplierLevel)
	player:SetAttribute("SpeedLevel", data.SpeedLevel)
	player:SetAttribute("DigGlovesLevel", data.DigGlovesLevel)
	player:SetAttribute("LuckyLevel", data.LuckyLevel)
	player:SetAttribute("HasFloodShield", data.HasFloodShield)
	player:SetAttribute("TempDigBoostEnd", 0)
	player:SetAttribute("UnlockedWorlds", data.UnlockedWorlds)
	player:SetAttribute("OwnedShovelSkins", data.OwnedShovelSkins)
	player:SetAttribute("EquippedShovelSkin", data.EquippedShovelSkin)
	player:SetAttribute("OwnedJetpackSkins", data.OwnedJetpackSkins)
	player:SetAttribute("EquippedJetpackSkin", data.EquippedJetpackSkin)
	player:SetAttribute("TempBoostEnd", 0)

	if data.ChallengeData then
		local okJson, encoded = pcall(function()
			return HttpService:JSONEncode(data.ChallengeData)
		end)
		if okJson and typeof(encoded) == "string" then
			player:SetAttribute("ChallengeDataJson", encoded)
		end
	end

	local okPets, petsJson = pcall(function()
		return HttpService:JSONEncode(data.OwnedPets)
	end)
	player:SetAttribute("OwnedPetsJson", okPets and petsJson or "[]")

	local okPlaced, placedJson = pcall(function()
		return HttpService:JSONEncode(data.PlacedPetUIDs)
	end)
	player:SetAttribute("PlacedPetsJson", okPlaced and placedJson or "[]")

	player:SetAttribute("LandSlots", data.LandSlots)
	player:SetAttribute("LandStoredCash", data.LandStoredCash)
	player:SetAttribute("LastLogoutTime", data.LastLogoutTime)
	player:SetAttribute("RebirthTokens", data.RebirthTokens)
	player:SetAttribute("Perk_ExtraPetSlots", data.RebirthPerks.ExtraPetSlots or 0)
	player:SetAttribute("Perk_AutoCollect", data.RebirthPerks.AutoCollect or 0)
	player:SetAttribute("Perk_CritChance", data.RebirthPerks.CritChance or 0)
	player:SetAttribute("Perk_JetpackRecharge", data.RebirthPerks.JetpackRecharge or 0)
	player:SetAttribute("Perk_UpgradeDiscount", data.RebirthPerks.UpgradeDiscount or 0)
	player:SetAttribute("TempLuckBoostEnd", 0)
	player:SetAttribute("TutorialCompleted", data.TutorialCompleted)
	player:SetAttribute("DailyStreak", data.DailyStreak)
	player:SetAttribute("LastDailyClaimTime", data.LastDailyClaimTime)
	local okCodes, codesJson = pcall(function()
		return HttpService:JSONEncode(data.RedeemedCodes)
	end)
	player:SetAttribute("RedeemedCodesJson", okCodes and codesJson or "{}")
	player:SetAttribute("UnlockedArtifacts", data.UnlockedArtifacts)
	player:SetAttribute("SfxMuted", data.Settings.SfxMuted)
	player:SetAttribute("HideOtherPets", data.Settings.HideOtherPets)
	player:SetAttribute("HidePopups", data.Settings.HidePopups)
	player:SetAttribute("TradeEnabled", data.Settings.TradeEnabled)
	player:SetAttribute("AutoSellEnabled", data.Settings.AutoSellEnabled)
	player:SetAttribute("LowVFX", data.Settings.LowVFX)

	loadedPlayers[player] = true
	player:SetAttribute("DataLoaded", true)
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(loadPlayer, player)
end)
for _, player in Players:GetPlayers() do
	if not loadedPlayers[player] then
		task.spawn(loadPlayer, player)
	end
end

Players.PlayerRemoving:Connect(function(player)
	savePlayer(player)
	loadedPlayers[player] = nil
end)

-- Instant save hook for atomic post-trade persistence
local saveNowEvent = ServerStorage:FindFirstChild("SavePlayerNow")
if not saveNowEvent then
	saveNowEvent = Instance.new("BindableEvent")
	saveNowEvent.Name = "SavePlayerNow"
	saveNowEvent.Parent = ServerStorage
end
(saveNowEvent :: BindableEvent).Event:Connect(function(player: Player)
	task.spawn(savePlayer, player)
end)

task.spawn(function()
	while true do
		task.wait(AUTO_SAVE_INTERVAL)
		for _, player in Players:GetPlayers() do
			task.spawn(savePlayer, player)
		end
	end
end)

game:BindToClose(function()
	local remaining = 0
	for _, player in Players:GetPlayers() do
		if loadedPlayers[player] then
			remaining += 1
			task.spawn(function()
				savePlayer(player)
				remaining -= 1
			end)
		end
	end
	local deadline = os.clock() + 5
	while remaining > 0 and os.clock() < deadline do
		task.wait(0.05)
	end
end)

----------------------------------------------------------------------
-- 3-Column 3D Plaza Leaderboard (Cash | Rebirths | Escapes)
----------------------------------------------------------------------
local surface = MineManager.GetLeaderboardSurface()
surface:ClearAllChildren()

local rootFrame = Instance.new("Frame")
rootFrame.Size = UDim2.fromScale(1, 1)
rootFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
rootFrame.BorderSizePixel = 0
rootFrame.Parent = surface

local header = Instance.new("TextLabel")
header.Size = UDim2.new(1, 0, 0, 68)
header.BackgroundColor3 = Color3.fromRGB(26, 32, 48)
header.BorderSizePixel = 0
header.Font = Enum.Font.FredokaOne
header.Text = "PLAZA LEADERBOARD"
header.TextSize = 40
header.TextColor3 = Color3.fromRGB(255, 215, 70)
header.Parent = rootFrame

type RowLabels = { NameLbl: TextLabel, ValLbl: TextLabel }

local function buildColumn(title: string, accent: Color3, colIndex: number): { RowLabels }
	local col = Instance.new("Frame")
	col.Position = UDim2.new(colIndex / 3, 10, 0, 78)
	col.Size = UDim2.new(1 / 3, -20, 1, -90)
	col.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
	col.BorderSizePixel = 0
	col.Parent = rootFrame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = col

	local colTitle = Instance.new("TextLabel")
	colTitle.Size = UDim2.new(1, 0, 0, 48)
	colTitle.BackgroundTransparency = 1
	colTitle.Font = Enum.Font.FredokaOne
	colTitle.Text = title
	colTitle.TextSize = 24
	colTitle.TextColor3 = accent
	colTitle.Parent = col

	local rows: { RowLabels } = {}
	for i = 1, TOP_ROWS do
		local row = Instance.new("Frame")
		row.Position = UDim2.new(0, 8, 0, 52 + (i - 1) * 58)
		row.Size = UDim2.new(1, -16, 0, 50)
		row.BackgroundColor3 = i == 1 and Color3.fromRGB(40, 48, 68) or Color3.fromRGB(30, 36, 52)
		row.BorderSizePixel = 0
		row.Parent = col

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 8)
		rc.Parent = row

		local rankLbl = Instance.new("TextLabel")
		rankLbl.BackgroundTransparency = 1
		rankLbl.Position = UDim2.fromOffset(8, 0)
		rankLbl.Size = UDim2.new(0, 36, 1, 0)
		rankLbl.Font = Enum.Font.FredokaOne
		rankLbl.Text = "#" .. tostring(i)
		rankLbl.TextSize = 20
		rankLbl.TextXAlignment = Enum.TextXAlignment.Left
		rankLbl.TextColor3 = i == 1 and Color3.fromRGB(255, 215, 70) or Color3.fromRGB(165, 175, 195)
		rankLbl.Parent = row

		local nameLbl = Instance.new("TextLabel")
		nameLbl.BackgroundTransparency = 1
		nameLbl.Position = UDim2.fromOffset(44, 0)
		nameLbl.Size = UDim2.new(0.55, -44, 1, 0)
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.Text = "---"
		nameLbl.TextSize = 18
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextColor3 = Color3.fromRGB(240, 244, 255)
		nameLbl.Parent = row

		local valLbl = Instance.new("TextLabel")
		valLbl.BackgroundTransparency = 1
		valLbl.Position = UDim2.new(0.55, 0, 0, 0)
		valLbl.Size = UDim2.new(0.45, -8, 1, 0)
		valLbl.Font = Enum.Font.FredokaOne
		valLbl.Text = ""
		valLbl.TextSize = 20
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.TextColor3 = accent
		valLbl.Parent = row

		table.insert(rows, { NameLbl = nameLbl, ValLbl = valLbl })
	end

	return rows
end

local cashRows = buildColumn("TOP CASH ($)", Color3.fromRGB(80, 235, 130), 0)
local rebirthRows = buildColumn("TOP REBIRTHS", Color3.fromRGB(255, 205, 55), 1)
local escapeRows = buildColumn("TOP ESCAPES", Color3.fromRGB(65, 195, 255), 2)

local function formatCash(n: number): string
	local str = tostring(math.floor(n))
	local formatted = str:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return "$" .. formatted
end

local function resolveUserName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(name) == "string" then
		nameCache[userId] = name
		return name
	end
	return "Player_" .. tostring(userId)
end

type RankEntry = { Name: string, Value: number }

local function buildTopList(statName: string, orderedStore: OrderedDataStore?): { RankEntry }
	local byName: { [string]: number } = {}

	if dataStoreAvailable and orderedStore then
		local ok, pages = pcall(function()
			return orderedStore:GetSortedAsync(false, TOP_ROWS)
		end)
		if ok and pages then
			local okPage, entries = pcall(function()
				return pages:GetCurrentPage()
			end)
			if okPage and typeof(entries) == "table" then
				for _, entry in entries do
					local uid = tonumber(entry.key)
					local val = tonumber(entry.value) or 0
					if uid and uid > 0 then
						local uname = resolveUserName(uid)
						byName[uname] = math.max(byName[uname] or 0, val)
					end
				end
			end
		end
	end

	for _, player in Players:GetPlayers() do
		local stat = getLeaderstat(player, statName)
		if stat then
			byName[player.Name] = math.max(byName[player.Name] or 0, stat.Value)
		end
	end

	local list: { RankEntry } = {}
	for name, val in byName do
		table.insert(list, { Name = name, Value = val })
	end
	table.sort(list, function(a, b)
		if a.Value ~= b.Value then
			return a.Value > b.Value
		end
		return a.Name < b.Name
	end)
	return list
end

local function populateRows(rows: { RowLabels }, list: { RankEntry }, isCash: boolean)
	for i = 1, TOP_ROWS do
		local entry = list[i]
		if entry then
			rows[i].NameLbl.Text = entry.Name
			rows[i].ValLbl.Text = isCash and formatCash(entry.Value) or tostring(entry.Value)
		else
			rows[i].NameLbl.Text = "---"
			rows[i].ValLbl.Text = ""
		end
	end
end

local function refreshLeaderboard()
	populateRows(cashRows, buildTopList("Cash", cashOrderedStore), true)
	populateRows(rebirthRows, buildTopList("Rebirths", rebirthOrderedStore), false)
	populateRows(escapeRows, buildTopList("Escapes", escapesOrderedStore), false)
end

task.spawn(function()
	task.wait(2)
	while true do
		refreshLeaderboard()
		task.wait(LEADERBOARD_REFRESH)
	end
end)

-- Interactive Tutorial completion / skip handler
local remotesFolder = ReplicatedStorage:FindFirstChild(Config.Remotes.FolderName)
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = Config.Remotes.FolderName
	remotesFolder.Parent = ReplicatedStorage
end
local completeTutRemote = remotesFolder:FindFirstChild(Config.Remotes.CompleteTutorial)
if not completeTutRemote then
	completeTutRemote = Instance.new("RemoteEvent")
	completeTutRemote.Name = Config.Remotes.CompleteTutorial
	completeTutRemote.Parent = remotesFolder
end
(completeTutRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player, wasSkipped: any)
	if player:GetAttribute("TutorialCompleted") == true then
		return
	end
	player:SetAttribute("TutorialCompleted", true)
	if wasSkipped ~= true then
		local cash = getLeaderstat(player, "Cash")
		local diamonds = getLeaderstat(player, "Diamonds")
		if cash then
			cash.Value += 150
		end
		if diamonds then
			diamonds.Value += 5
		end
	end
	savePlayer(player)
end)

-- Persistent Settings toggle handler
local updateSettingRemote = remotesFolder:FindFirstChild(Config.Remotes.UpdateSetting)
if not updateSettingRemote then
	updateSettingRemote = Instance.new("RemoteEvent")
	updateSettingRemote.Name = Config.Remotes.UpdateSetting
	updateSettingRemote.Parent = remotesFolder
end
local ALLOWED_SETTINGS = {
	SfxMuted = true,
	HideOtherPets = true,
	HidePopups = true,
	TradeEnabled = true,
	AutoSellEnabled = true,
	LowVFX = true,
}
(updateSettingRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player, key: any, value: any)
	if typeof(key) ~= "string" or not ALLOWED_SETTINGS[key] or typeof(value) ~= "boolean" then
		return
	end
	player:SetAttribute(key, value)
end)

print("[DataManager] DataStore & 3-Column Leaderboard ready")
