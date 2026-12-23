-- ShopServer
-- Handles all 6 physical Shop Booths across ALL 20 Islands with Step-Off Pad Tracking
-- (closing the Shop UI while standing on a pad will NOT reopen it until stepping off and back on).
-- Supports BuyItem (7 tracks), EquipTier (Shovel/Backpack switching + Downgrade Guard),
-- BuyBoost (2x Cash, 2x Dig Speed, Flood Shield), and SkinAction (10 Shovel + 10 Jetpack skins).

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

local BuyItem = getRemote(Config.Remotes.BuyItem)
local EquipTier = getRemote(Config.Remotes.EquipTier)
local BuyBoost = getRemote(Config.Remotes.BuyBoost)
local BuyDiamondItem = getRemote(Config.Remotes.BuyDiamondItem)
local SkinAction = getRemote(Config.Remotes.SkinAction)
local ShopFeedback = getRemote(Config.Remotes.ShopFeedback)
local ShopPrompt = getRemote(Config.Remotes.ShopPrompt)

----------------------------------------------------------------------
-- Category definitions
----------------------------------------------------------------------
type CategoryDef = {
	OwnedAttr: string,
	EquipAttr: string?,
	LegacyAttr: string?,
	MinVal: number?,
	Tiers: { { Level: number, Name: string, Price: number } },
}

local CATEGORIES: { [string]: CategoryDef } = {
	Shovel = { OwnedAttr = "OwnedShovelLevel", EquipAttr = "EquippedShovelLevel", LegacyAttr = "ShovelLevel", MinVal = 1, Tiers = Config.Shovels :: any },
	Backpack = { OwnedAttr = "OwnedBackpackLevel", EquipAttr = "EquippedBackpackLevel", LegacyAttr = "BackpackLevel", MinVal = 0, Tiers = Config.Backpacks :: any },
	Jetpack = { OwnedAttr = "JetpackLevel", MinVal = 1, Tiers = Config.Jetpacks :: any },
	Multiplier = { OwnedAttr = "MultiplierLevel", MinVal = 1, Tiers = Config.Multipliers :: any },
	Speed = { OwnedAttr = "SpeedLevel", MinVal = 1, Tiers = Config.SpeedBoots :: any },
	DigGloves = { OwnedAttr = "DigGlovesLevel", MinVal = 1, Tiers = Config.DigGloves :: any },
	Lucky = { OwnedAttr = "LuckyLevel", MinVal = 1, Tiers = Config.LuckyUpgrades :: any },
}

local allShopPads = MineManager.GetAllShopPads()
local standingOnPad: { [Player]: BasePart } = {}
local lastBuy: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(player)
	standingOnPad[player] = nil
	lastBuy[player] = nil
end)

local function getCash(player: Player): NumberValue?
	local leaderstats = player:FindFirstChild("leaderstats")
	local cash = leaderstats and leaderstats:FindFirstChild("Cash")
	if cash and (cash:IsA("NumberValue") or cash:IsA("IntValue")) then
		return cash :: any
	end
	return nil
end

local function hasWorldUnlocked(player: Player, worldId: number): boolean
	if worldId <= 1 then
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

local function getIslandBalance(player: Player, worldId: number): number
	local attr = Config.GetCurrencyAttr(worldId)
	local v = player:GetAttribute(attr)
	if typeof(v) == "number" then
		return math.max(0, math.floor(v))
	end
	if worldId == 1 then
		local c = getCash(player)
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
		local c = getCash(player)
		if c then
			c.Value = nextVal
		end
	end
	return true
end

local function getDiscountedPrice(player: Player, basePrice: number): number
	if basePrice <= 0 then
		return 0
	end
	local discAttr = player:GetAttribute("Perk_UpgradeDiscount")
	local discLvl = typeof(discAttr) == "number" and math.clamp(math.floor(discAttr), 0, 5) or 0
	return math.max(1, math.round(basePrice * (1 - discLvl * 0.08)))
end

local function getPlayerCurrentWorld(player: Player): number
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return MineManager.GetNearestWorldId(root.Position)
	end
	return 1
end

local function getAttrLevel(player: Player, attr: string, maxVal: number, minVal: number?): number
	local lo = minVal or 1
	local level = player:GetAttribute(attr)
	if typeof(level) ~= "number" then
		return lo
	end
	return math.clamp(math.floor(level), lo, maxVal)
end

local function isNearAnyShopBooth(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	if root.Position.Y < Config.Mine.SurfaceY - 2 then
		return false
	end
	local pos = root.Position
	for _, entry in allShopPads do
		if (pos - entry.Pad.Position).Magnitude <= Config.Shop.ServerBuyDistance then
			return true
		end
	end
	return false
end

----------------------------------------------------------------------
-- Step-Off Pad Tracking (supports on-demand built islands!)
----------------------------------------------------------------------
local hookedPads: { [BasePart]: boolean } = {}

local function hookShopPad(entry: MineManager.ShopPadEntry)
	local pad = entry.Pad
	if hookedPads[pad] then
		return
	end
	hookedPads[pad] = true
	local tabName = entry.Tab
	local worldId = entry.WorldId
	pad.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		if standingOnPad[player] == pad then
			return
		end
		standingOnPad[player] = pad
		ShopPrompt:FireClient(player, true, tabName, pad.Position, worldId)
	end)
end

local function hookAllShopPads()
	for _, entry in MineManager.GetAllShopPads() do
		hookShopPad(entry)
	end
end

hookAllShopPads()
local worldBuiltEv = ServerStorage:FindFirstChild("WorldBuilt")
if worldBuiltEv and worldBuiltEv:IsA("BindableEvent") then
	worldBuiltEv.Event:Connect(hookAllShopPads)
end

task.spawn(function()
	while true do
		task.wait(0.25)
		for player, pad in standingOnPad do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				standingOnPad[player] = nil
			else
				local dx = math.abs(root.Position.X - pad.Position.X)
				local dz = math.abs(root.Position.Z - pad.Position.Z)
				if dx > pad.Size.X * 0.5 + 3.0 or dz > pad.Size.Z * 0.5 + 3.0 or root.Position.Y < Config.Mine.SurfaceY - 2 then
					standingOnPad[player] = nil
				end
			end
		end
	end
end)

----------------------------------------------------------------------
-- BuyItem (sequential per category)
----------------------------------------------------------------------
BuyItem.OnServerEvent:Connect(function(player: Player, category: any, targetLevel: any)
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.2 then
		return
	end
	lastBuy[player] = now

	if not isNearAnyShopBooth(player) then
		ShopFeedback:FireClient(player, false, "Walk up to a shop booth to buy!")
		return
	end
	if typeof(category) ~= "string" or typeof(targetLevel) ~= "number" then
		return
	end
	local def = CATEGORIES[category]
	if not def then
		return
	end

	local level = math.floor(targetLevel)
	if level < 1 or level > #def.Tiers then
		return
	end

	local currentOwned = getAttrLevel(player, def.OwnedAttr, #def.Tiers, def.MinVal)
	if level <= currentOwned then
		ShopFeedback:FireClient(player, false, "Already owned!")
		return
	end
	local item = def.Tiers[level] :: any
	local isFirstOfUnlockedIsland = (category == "Shovel" or category == "Backpack")
		and item.SubTier == 1
		and typeof(item.WorldId) == "number"
		and hasWorldUnlocked(player, item.WorldId)
	if level ~= currentOwned + 1 and not isFirstOfUnlockedIsland then
		local prevItem = def.Tiers[level - 1]
		ShopFeedback:FireClient(player, false, "Buy " .. prevItem.Name .. " first!")
		return
	end

	local payWorldId = getPlayerCurrentWorld(player)
	if (category == "Shovel" or category == "Backpack") and typeof(item.WorldId) == "number" then
		if not hasWorldUnlocked(player, item.WorldId) then
			local wDef = Config.GetWorld(item.WorldId)
			ShopFeedback:FireClient(player, false, "Unlock " .. wDef.Name .. " (Island " .. tostring(item.WorldId) .. ") first!")
			return
		end
		payWorldId = item.WorldId
	end

	local wDef = Config.GetWorld(payWorldId)
	local finalPrice = getDiscountedPrice(player, item.Price)
	local bal = getIslandBalance(player, payWorldId)
	if bal < finalPrice then
		local need = finalPrice - bal
		ShopFeedback:FireClient(player, false, string.format("Need %d more %s!", need, wDef.CurrencyName))
		return
	end

	spendIslandBalance(player, payWorldId, finalPrice)
	player:SetAttribute(def.OwnedAttr, level)
	if def.EquipAttr then
		player:SetAttribute(def.EquipAttr, level)
	end
	if def.LegacyAttr then
		player:SetAttribute(def.LegacyAttr, level)
	end
	ShopFeedback:FireClient(player, true, "Equipped " .. item.Name .. "!")
end)

----------------------------------------------------------------------
-- EquipTier (switch between owned Shovels & Backpacks + Downgrade Guard)
----------------------------------------------------------------------
EquipTier.OnServerEvent:Connect(function(player: Player, category: any, targetLevel: any)
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.18 then
		return
	end
	lastBuy[player] = now
	if not isNearAnyShopBooth(player) then
		ShopFeedback:FireClient(player, false, "Walk up to a shop booth to switch gear!")
		return
	end
	if typeof(category) ~= "string" or typeof(targetLevel) ~= "number" then
		return
	end
	if category ~= "Shovel" and category ~= "Backpack" then
		return
	end
	local def = CATEGORIES[category]
	local level = math.floor(targetLevel)
	local minLv = def.MinVal or 1
	local owned = getAttrLevel(player, def.OwnedAttr, #def.Tiers, minLv)
	if level < minLv or level > owned then
		ShopFeedback:FireClient(player, false, "You don't own that tier yet!")
		return
	end

	-- Backpack Downgrade Guard: cannot equip a smaller backpack than current held blocks!
	if category == "Backpack" then
		local targetPack = Config.GetBackpack(level)
		local heldAttr = player:GetAttribute("BackpackItems")
		local held = typeof(heldAttr) == "number" and math.max(0, math.floor(heldAttr)) or 0
		if held > targetPack.Capacity then
			ShopFeedback:FireClient(player, false, "Sell or empty your backpack first!")
			return
		end
	end

	if def.EquipAttr then
		player:SetAttribute(def.EquipAttr, level)
	end
	if def.LegacyAttr then
		player:SetAttribute(def.LegacyAttr, level)
	end
	local eqName = if category == "Backpack" and level == 0 then Config.StarterBackpack.Name else def.Tiers[level].Name
	ShopFeedback:FireClient(player, true, "Equipped " .. eqName .. "!")
end)

----------------------------------------------------------------------
-- BuyBoost (Consumable Buffs: 2x Cash 3m, 2x Dig Speed 3m, Flood Shield)
----------------------------------------------------------------------
BuyBoost.OnServerEvent:Connect(function(player: Player, boostId: any)
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.25 then
		return
	end
	lastBuy[player] = now
	if not isNearAnyShopBooth(player) then
		ShopFeedback:FireClient(player, false, "Walk up to the Boosts booth to buy!")
		return
	end
	if typeof(boostId) ~= "string" then
		return
	end
	local item = Config.GetBoostItem(boostId)
	if not item then
		return
	end

	if boostId == "FloodShield" and player:GetAttribute("HasFloodShield") == true then
		ShopFeedback:FireClient(player, false, "You already have an active Flood Shield!")
		return
	end

	local payWorld = getPlayerCurrentWorld(player)
	local wDef = Config.GetWorld(payWorld)
	local finalPrice = getDiscountedPrice(player, item.Price)
	local bal = getIslandBalance(player, payWorld)
	if bal < finalPrice then
		local need = finalPrice - bal
		ShopFeedback:FireClient(player, false, string.format("Need %d more %s!", need, wDef.CurrencyName))
		return
	end

	spendIslandBalance(player, payWorld, finalPrice)
	local now = os.time()
	if boostId == "Cash2x_3m" then
		local cur = player:GetAttribute("TempBoostEnd")
		local base = typeof(cur) == "number" and math.max(now, cur) or now
		player:SetAttribute("TempBoostEnd", base + 180)
		ShopFeedback:FireClient(player, true, "Activated 2x Cash Boost (3m)!")
	elseif boostId == "DigSpeed2x_3m" then
		local cur = player:GetAttribute("TempDigBoostEnd")
		local base = typeof(cur) == "number" and math.max(now, cur) or now
		player:SetAttribute("TempDigBoostEnd", base + 180)
		ShopFeedback:FireClient(player, true, "Activated 2x Dig Speed (3m)!")
	elseif boostId == "FloodShield" then
		player:SetAttribute("HasFloodShield", true)
		ShopFeedback:FireClient(player, true, "Flood Shield active! (Saves 50% loot)")
	end
end)

----------------------------------------------------------------------
-- BuyDiamondItem (Practical Diamond Utility Sinks)
----------------------------------------------------------------------
local function getDiamonds(player: Player): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local d = ls and ls:FindFirstChild("Diamonds")
	if d and (d:IsA("NumberValue") or d:IsA("IntValue")) then
		return d :: any
	end
	return nil
end

BuyDiamondItem.OnServerEvent:Connect(function(player: Player, itemId: any)
	local now = os.clock()
	if now - (lastBuy[player] or 0) < 0.25 then
		return
	end
	lastBuy[player] = now
	if not isNearAnyShopBooth(player) then
		ShopFeedback:FireClient(player, false, "Walk up to the Diamond Shop booth to buy!")
		return
	end
	if typeof(itemId) ~= "string" then
		return
	end
	local item = Config.GetDiamondItem(itemId)
	if not item then
		return
	end

	if itemId == "DiamondFloodShield" and player:GetAttribute("DiamondFloodShield") == true then
		ShopFeedback:FireClient(player, false, "You already have an active Diamond Flood Shield!")
		return
	end

	local diamonds = getDiamonds(player)
	local curDiamonds = diamonds and math.max(0, math.floor(diamonds.Value)) or 0
	if curDiamonds < item.DiamondCost then
		ShopFeedback:FireClient(player, false, string.format("Need %d more 💎 Diamonds! (Win Races / Chests / Quests)", item.DiamondCost - curDiamonds))
		return
	end

	if itemId == "DiamondPetSlot" then
		local bridge = ServerStorage:FindFirstChild("PetTradeBridge")
		if not bridge or not bridge:IsA("BindableFunction") then
			ShopFeedback:FireClient(player, false, "Land system unavailable right now.")
			return
		end
		local ok, msg = bridge:Invoke("AddSlot", player)
		if not ok then
			ShopFeedback:FireClient(player, false, typeof(msg) == "string" and msg or "Pet slots already maxed!")
			return
		end
		if diamonds then
			diamonds.Value = math.max(0, math.floor(diamonds.Value - item.DiamondCost))
		end
		local saveNow = ServerStorage:FindFirstChild("SavePlayerNow")
		if saveNow and saveNow:IsA("BindableEvent") then
			saveNow:Fire(player)
		end
		ShopFeedback:FireClient(player, true, "Unlocked +1 Pet Equip Slot!")
		return
	end

	if diamonds then
		diamonds.Value = math.max(0, math.floor(diamonds.Value - item.DiamondCost))
	end

	local nowT = os.time()
	if itemId == "DiamondDig2x" then
		local cur = player:GetAttribute("TempDigBoostEnd")
		local base = typeof(cur) == "number" and math.max(nowT, cur) or nowT
		player:SetAttribute("TempDigBoostEnd", base + 90)
		ShopFeedback:FireClient(player, true, "Activated 2x Dig Speed (90s)!")
	elseif itemId == "DiamondLuck2x" then
		local cur = player:GetAttribute("TempLuckBoostEnd")
		local base = typeof(cur) == "number" and math.max(nowT, cur) or nowT
		player:SetAttribute("TempLuckBoostEnd", base + 90)
		ShopFeedback:FireClient(player, true, "Activated 2x Luck Boost (90s)!")
	elseif itemId == "DiamondFloodShield" then
		player:SetAttribute("DiamondFloodShield", true)
		ShopFeedback:FireClient(player, true, "Diamond Flood Shield active! (Saves 100% loot once)")
	elseif itemId == "DiamondPetTrait" then
		local traits = Config.PetTraits
		local pick = traits[math.random(1, #traits)]
		player:SetAttribute("PetTraitName", pick.Name .. " (" .. pick.Desc .. ")")
		player:SetAttribute("PetTraitSell", pick.Sell)
		player:SetAttribute("PetTraitSpeed", pick.Speed)
		player:SetAttribute("PetTraitDig", pick.Dig)
		local saveNow = ServerStorage:FindFirstChild("SavePlayerNow")
		if saveNow and saveNow:IsA("BindableEvent") then
			saveNow:Fire(player)
		end
		ShopFeedback:FireClient(player, true, "Unlocked Pet Trait: " .. pick.Name .. " (" .. pick.Desc .. ")!")
	end
end)

----------------------------------------------------------------------
-- Cosmetic Skin Buy / Equip (10 Shovel + 10 Jetpack skins)
----------------------------------------------------------------------
local function ownsSkin(player: Player, attr: string, skinId: string): boolean
	if skinId == "Classic" then
		return true
	end
	local raw = player:GetAttribute(attr)
	if typeof(raw) ~= "string" then
		return false
	end
	for token in string.gmatch(raw, "[^,]+") do
		if token == skinId then
			return true
		end
	end
	return false
end

local function grantSkin(player: Player, attr: string, skinId: string)
	if ownsSkin(player, attr, skinId) then
		return
	end
	local raw = player:GetAttribute(attr)
	local base = typeof(raw) == "string" and #raw > 0 and raw or "Classic"
	player:SetAttribute(attr, base .. "," .. skinId)
end

local function getRebirths(player: Player): number
	local ls = player:FindFirstChild("leaderstats")
	local r = ls and ls:FindFirstChild("Rebirths")
	return (r and r:IsA("IntValue")) and r.Value or 0
end

SkinAction.OnServerEvent:Connect(function(player: Player, kind: any, skinId: any)
	if typeof(kind) ~= "string" or typeof(skinId) ~= "string" then
		return
	end
	if not isNearAnyShopBooth(player) then
		ShopFeedback:FireClient(player, false, "Walk up to a shop booth first!")
		return
	end

	local ownedAttr, equippedAttr, skinDef
	if kind == "ShovelSkin" then
		ownedAttr = "OwnedShovelSkins"
		equippedAttr = "EquippedShovelSkin"
		skinDef = Config.GetShovelSkin(skinId)
	elseif kind == "JetpackSkin" then
		ownedAttr = "OwnedJetpackSkins"
		equippedAttr = "EquippedJetpackSkin"
		skinDef = Config.GetJetpackSkin(skinId)
	else
		return
	end

	if skinDef.Id ~= skinId then
		return
	end

	if ownsSkin(player, ownedAttr, skinId) then
		player:SetAttribute(equippedAttr, skinId)
		ShopFeedback:FireClient(player, true, "Equipped " .. skinDef.Name .. " skin!")
		return
	end

	if skinDef.RebirthReq > 0 and getRebirths(player) >= skinDef.RebirthReq then
		grantSkin(player, ownedAttr, skinId)
		player:SetAttribute(equippedAttr, skinId)
		ShopFeedback:FireClient(player, true, "Unlocked & equipped " .. skinDef.Name .. "!")
		return
	end

	local payWorld = getPlayerCurrentWorld(player)
	local wDef = Config.GetWorld(payWorld)
	local finalPrice = getDiscountedPrice(player, skinDef.Price)
	local bal = getIslandBalance(player, payWorld)
	if bal < finalPrice then
		local need = finalPrice - bal
		ShopFeedback:FireClient(player, false, string.format("Need %d more %s!", need, wDef.CurrencyName))
		return
	end

	spendIslandBalance(player, payWorld, finalPrice)
	grantSkin(player, ownedAttr, skinId)
	player:SetAttribute(equippedAttr, skinId)
	ShopFeedback:FireClient(player, true, "Purchased & equipped " .. skinDef.Name .. "!")
end)

print("[ShopServer] Multi-Island 6-Booth Shop, Gear Switching & Boosts ready")
