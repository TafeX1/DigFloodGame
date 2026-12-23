--!strict
-- Shared game configuration for Dig & Flood Simulator (Playtest Balance Overhaul).
-- 10 Sequential Cash-Only Islands with Unique Island Currencies (Scarce ~100M Peak Economy),
-- 20 Island-Locked Shovels, 10 Island-Locked Backpacks, Expensive Upgrades,
-- 10 Island Eggs & 30 Pets, Powerful Rebirths, Faster 8-Pet Race, Valid Gentle SFX only.

export type ShovelTier = {
	Level: number,
	WorldId: number,
	SubTier: number,
	Name: string,
	Price: number,
	Damage: number,
	SpeedMult: number,
	UnlocksLayer: number,
	Color: Color3,
}

export type BackpackTier = {
	Level: number,
	WorldId: number,
	SubTier: number,
	Name: string,
	Price: number,
	Capacity: number,
	Color: Color3,
}

export type DiamondItemDef = {
	Id: string,
	Name: string,
	Description: string,
	DiamondCost: number,
	Icon: string,
	Color: Color3,
}

export type JetpackTier = {
	Level: number,
	Name: string,
	Price: number,
	MaxFuel: number,
	UpwardSpeed: number,
	GroundRechargeRate: number,
	SafeZoneRechargeRate: number,
	FlameColor: Color3,
	CoreColor: Color3,
	FrameColor: Color3,
	Description: string,
}

export type MultiplierTier = { Level: number, Name: string, Price: number, Multiplier: number, Color: Color3 }
export type SpeedBootTier = { Level: number, Name: string, Price: number, WalkSpeed: number, Color: Color3 }
export type DigGloveTier = { Level: number, Name: string, Price: number, SpeedMult: number, Color: Color3 }
export type LuckyTier = { Level: number, Name: string, Price: number, BonusMult: number, Color: Color3 }

export type BoostItemDef = {
	Id: string,
	Name: string,
	Description: string,
	Price: number,
	Color: Color3,
}

export type MineLayer = {
	Index: number,
	Name: string,
	HP: number,
	Value: number,
	Weight: number,
	Color: Color3,
	Material: Enum.Material,
}

export type WorldDef = {
	Id: number,
	Name: string,
	ThemePrefix: string,
	CurrencyName: string,
	CurrencyIcon: string,
	Origin: Vector3,
	ValueMult: number,
	HPMult: number,
	CashCost: number, -- Paid in Island (Id - 1)'s currency!
	SafeZoneSize: number,
	GroundColor: Color3,
	GroundMaterial: Enum.Material,
	WalkwayColor: Color3,
	WallColor: Color3,
	AccentColor: Color3,
	DecorType: string,
}

export type RebirthPerkDef = {
	Id: string,
	Name: string,
	Description: string,
	MaxLevel: number,
	TokenCost: number,
	Color: Color3,
}

export type SpecialEventDef = {
	Key: string,
	Title: string,
	Subtitle: string,
	WaterColor: Color3,
	ValueMult: number,
	DigSpeedMult: number,
	RiseSpeedMult: number,
	DigDuration: number,
	LuckyChance: number,
}

export type ShovelSkinDef = {
	Id: string,
	Name: string,
	Price: number,
	RebirthReq: number,
	PrimaryColor: Color3,
	AccentColor: Color3,
	HandleColor: Color3,
	Material: Enum.Material,
	NeonAccent: boolean,
}

export type JetpackSkinDef = {
	Id: string,
	Name: string,
	Price: number,
	RebirthReq: number,
	FlameColor: Color3,
	CoreColor: Color3,
	FrameColor: Color3,
}

export type PlaytimeRewardDef = {
	Index: number,
	Seconds: number,
	Label: string,
	Summary: string,
	Diamonds: number,
	BoostSeconds: number,
	DigBoostSeconds: number,
	LuckBoostSeconds: number,
	RebirthTokens: number,
	FreeEggTier: number,
}

export type ChallengeTemplate = {
	Type: string,
	LabelFormat: string,
	BaseTarget: number,
	BaseDiamonds: number,
	BoostType: string,
	BoostSeconds: number,
}

export type PetDef = {
	Id: string,
	WorldId: number,
	Tier: number,
	TierLabel: string,
	Name: string,
	Species: string,
	Rarity: string,
	CashPerSec: number,
	BaseSellBonus: number,
	BaseSpeedBonus: number,
	BaseDigBonus: number,
	BodyColor: Color3,
	AccentColor: Color3,
	NeonGlow: boolean,
}

export type EggPoolEntry = { PetId: string, Weight: number }
export type EggDef = {
	Id: string,
	WorldId: number,
	Tier: number,
	TierLabel: string,
	Name: string,
	Price: number,
	EggColor: Color3,
	AccentColor: Color3,
	Pool: { EggPoolEntry },
}

local Config = {}

local function roundNice(n: number): number
	if n <= 0 then
		return 0
	elseif n < 100 then
		return math.max(1, math.round(n))
	elseif n < 1000 then
		return math.round(n / 10) * 10
	elseif n < 10000 then
		return math.round(n / 50) * 50
	elseif n < 100000 then
		return math.round(n / 500) * 500
	elseif n < 1000000 then
		return math.round(n / 5000) * 5000
	end
	return math.round(n / 50000) * 50000
end

----------------------------------------------------------------------
-- 10 Base Mine Layers (50 Rows Deep; Scarce Values, Scaling HP)
----------------------------------------------------------------------
Config.Layers = {
	{ Index = 1, Name = "Soil", HP = 3, Value = 1, Weight = 1, Color = Color3.fromRGB(120, 82, 48), Material = Enum.Material.Ground },
	{ Index = 2, Name = "Copper", HP = 9, Value = 4, Weight = 2, Color = Color3.fromRGB(200, 110, 60), Material = Enum.Material.CorrodedMetal },
	{ Index = 3, Name = "Silver", HP = 26, Value = 11, Weight = 3, Color = Color3.fromRGB(190, 195, 205), Material = Enum.Material.Metal },
	{ Index = 4, Name = "Gold", HP = 130, Value = 32, Weight = 5, Color = Color3.fromRGB(255, 195, 35), Material = Enum.Material.Foil },
	{ Index = 5, Name = "Diamond", HP = 240, Value = 80, Weight = 8, Color = Color3.fromRGB(90, 230, 255), Material = Enum.Material.Ice },
	{ Index = 6, Name = "Emerald", HP = 420, Value = 185, Weight = 12, Color = Color3.fromRGB(55, 220, 115), Material = Enum.Material.Glass },
	{ Index = 7, Name = "Ruby", HP = 720, Value = 420, Weight = 18, Color = Color3.fromRGB(235, 45, 75), Material = Enum.Material.Glass },
	{ Index = 8, Name = "Obsidian", HP = 1250, Value = 920, Weight = 26, Color = Color3.fromRGB(72, 42, 115), Material = Enum.Material.Basalt },
	{ Index = 9, Name = "Mythril", HP = 2200, Value = 2100, Weight = 38, Color = Color3.fromRGB(115, 165, 255), Material = Enum.Material.Neon },
	{ Index = 10, Name = "Omega Core", HP = 3800, Value = 4800, Weight = 55, Color = Color3.fromRGB(255, 65, 215), Material = Enum.Material.Neon },
} :: { MineLayer }

-- Smooth Backpack Space Weight multiplier across Islands 1..10
function Config.GetIslandWeightMult(worldId: number): number
	local w = math.clamp(math.floor(worldId), 1, 10)
	if w == 1 then
		return 1
	end
	return math.pow(1.38, w - 1)
end

function Config.GetBlockWeight(worldId: number, layerIndex: number): number
	local idx = math.clamp(math.floor(layerIndex), 1, #Config.Layers)
	local baseWeight = Config.Layers[idx].Weight
	return math.max(1, math.round(baseWeight * Config.GetIslandWeightMult(worldId)))
end

function Config.GetCurrencyAttr(worldId: number): string
	local w = math.clamp(math.floor(worldId), 1, 10)
	return "Currency_W" .. tostring(w)
end

----------------------------------------------------------------------
-- 10 Sequential Islands with Scarce Economy (~100M Peak) & Unique Currencies
-- Pacing: W1->2 ~10m, W2->3 ~20m, W3->4 ~30m, W4->5 ~40m, scaling up to ~95M peak
----------------------------------------------------------------------
local function worldOrigin(id: number): Vector3
	local idx = id - 1
	local col = idx % 5
	local row = math.floor(idx / 5)
	return Vector3.new(col * 760, 0, row * 760)
end

Config.Worlds = {
	{ Id = 1, Name = "Classic Mine", ThemePrefix = "Classic", CurrencyName = "Coins", CurrencyIcon = "🪙", Origin = worldOrigin(1), ValueMult = 1, HPMult = 1, CashCost = 0, SafeZoneSize = 360, GroundColor = Color3.fromRGB(92, 158, 72), GroundMaterial = Enum.Material.Grass, WalkwayColor = Color3.fromRGB(155, 160, 168), WallColor = Color3.fromRGB(78, 72, 66), AccentColor = Color3.fromRGB(65, 225, 115), DecorType = "Tree" },
	{ Id = 2, Name = "Mossy Caverns", ThemePrefix = "Moss", CurrencyName = "Moss Shards", CurrencyIcon = "🌿", Origin = worldOrigin(2), ValueMult = 2.8, HPMult = 2.4, CashCost = 4500, SafeZoneSize = 320, GroundColor = Color3.fromRGB(65, 118, 68), GroundMaterial = Enum.Material.LeafyGrass, WalkwayColor = Color3.fromRGB(115, 130, 115), WallColor = Color3.fromRGB(54, 72, 52), AccentColor = Color3.fromRGB(105, 235, 110), DecorType = "Tree" },
	{ Id = 3, Name = "Sandstone Quarry", ThemePrefix = "Sand", CurrencyName = "Sun Relics", CurrencyIcon = "☀️", Origin = worldOrigin(3), ValueMult = 7.5, HPMult = 5.5, CashCost = 28000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(215, 178, 115), GroundMaterial = Enum.Material.Sand, WalkwayColor = Color3.fromRGB(185, 155, 105), WallColor = Color3.fromRGB(145, 105, 62), AccentColor = Color3.fromRGB(255, 200, 70), DecorType = "Pillar" },
	{ Id = 4, Name = "Crystal Cavern", ThemePrefix = "Crystal", CurrencyName = "Crystals", CurrencyIcon = "🔷", Origin = worldOrigin(4), ValueMult = 20, HPMult = 13, CashCost = 140000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(48, 38, 86), GroundMaterial = Enum.Material.Slate, WalkwayColor = Color3.fromRGB(78, 65, 128), WallColor = Color3.fromRGB(52, 40, 95), AccentColor = Color3.fromRGB(80, 230, 255), DecorType = "Crystal" },
	{ Id = 5, Name = "Frozen Tundra", ThemePrefix = "Frost", CurrencyName = "Frost Gems", CurrencyIcon = "❄️", Origin = worldOrigin(5), ValueMult = 52, HPMult = 30, CashCost = 620000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(195, 228, 245), GroundMaterial = Enum.Material.Snow, WalkwayColor = Color3.fromRGB(150, 200, 230), WallColor = Color3.fromRGB(95, 145, 185), AccentColor = Color3.fromRGB(130, 240, 255), DecorType = "Crystal" },
	{ Id = 6, Name = "Magma Core", ThemePrefix = "Magma", CurrencyName = "Magma Cores", CurrencyIcon = "🔥", Origin = worldOrigin(6), ValueMult = 135, HPMult = 68, CashCost = 2400000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(36, 26, 30), GroundMaterial = Enum.Material.Basalt, WalkwayColor = Color3.fromRGB(62, 38, 36), WallColor = Color3.fromRGB(50, 24, 22), AccentColor = Color3.fromRGB(255, 95, 30), DecorType = "Magma" },
	{ Id = 7, Name = "Emerald Jungle", ThemePrefix = "Emerald", CurrencyName = "Ancient Coins", CurrencyIcon = "🗿", Origin = worldOrigin(7), ValueMult = 340, HPMult = 155, CashCost = 8500000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(35, 125, 68), GroundMaterial = Enum.Material.Grass, WalkwayColor = Color3.fromRGB(85, 125, 95), WallColor = Color3.fromRGB(35, 78, 48), AccentColor = Color3.fromRGB(55, 255, 140), DecorType = "Tree" },
	{ Id = 8, Name = "Neon Cyber", ThemePrefix = "Cyber", CurrencyName = "Cyber Credits", CurrencyIcon = "⚡", Origin = worldOrigin(8), ValueMult = 820, HPMult = 350, CashCost = 26000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(22, 26, 42), GroundMaterial = Enum.Material.Metal, WalkwayColor = Color3.fromRGB(35, 42, 68), WallColor = Color3.fromRGB(26, 30, 52), AccentColor = Color3.fromRGB(40, 235, 255), DecorType = "Crystal" },
	{ Id = 9, Name = "Void Rift", ThemePrefix = "Void", CurrencyName = "Void Essences", CurrencyIcon = "🌌", Origin = worldOrigin(9), ValueMult = 1900, HPMult = 780, CashCost = 62000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(18, 14, 30), GroundMaterial = Enum.Material.SmoothPlastic, WalkwayColor = Color3.fromRGB(36, 26, 62), WallColor = Color3.fromRGB(22, 16, 40), AccentColor = Color3.fromRGB(155, 55, 255), DecorType = "Crystal" },
	{ Id = 10, Name = "Omega Dimension", ThemePrefix = "Omega", CurrencyName = "Omega Orbs", CurrencyIcon = "👑", Origin = worldOrigin(10), ValueMult = 4200, HPMult = 1700, CashCost = 95000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(24, 14, 34), GroundMaterial = Enum.Material.Basalt, WalkwayColor = Color3.fromRGB(52, 24, 68), WallColor = Color3.fromRGB(32, 14, 48), AccentColor = Color3.fromRGB(255, 55, 195), DecorType = "Magma" },
} :: { WorldDef }

-- Returns themed Layer stats (unique HP, Value, Name & tinted Color) for a specific Island
function Config.GetWorldLayer(worldId: number, layerIndex: number): MineLayer
	local base = Config.Layers[math.clamp(math.floor(layerIndex), 1, #Config.Layers)]
	local w = Config.Worlds[math.clamp(math.floor(worldId), 1, #Config.Worlds)]
	if w.Id == 1 then
		return base
	end
	return {
		Index = base.Index,
		Name = w.ThemePrefix .. " " .. base.Name,
		HP = math.max(1, math.round(base.HP * w.HPMult)),
		Value = math.max(1, math.round(base.Value * w.ValueMult)),
		Weight = Config.GetBlockWeight(w.Id, base.Index),
		Color = base.Color:Lerp(w.AccentColor, 0.28),
		Material = base.Material,
	}
end

----------------------------------------------------------------------
-- 50 Island-Locked Shovels (5 per Island x 10 Islands, bought with Island's Currency!)
----------------------------------------------------------------------
Config.Shovels = {} :: { ShovelTier }
do
	local w1Names = { "Wood Shovel", "Stone Shovel", "Iron Shovel", "Gold Shovel", "Classic Laser Drill" }
	local w1Prices = { 0, 120, 420, 1100, 2600 }
	local w1Dmgs = { 1, 3, 7, 14, 26 }
	local w1Colors = {
		Color3.fromRGB(150, 105, 60),
		Color3.fromRGB(135, 140, 150),
		Color3.fromRGB(190, 200, 215),
		Color3.fromRGB(255, 200, 45),
		Color3.fromRGB(70, 235, 255),
	}
	local suffixes = { "Spade", "Pick-Shovel", "Excavator", "Auger", "Drill" }
	local subPriceBase = { 260, 650, 1450, 3000, 6000 }
	local subDmgMult = { 1.8, 3.6, 6.8, 12.0, 20.0 }
	local subUnlocks = { 2, 4, 6, 8, 10 }
	local subSpeeds = { 1.0, 1.05, 1.10, 1.16, 1.24 }

	local lvl = 0
	for _, w in Config.Worlds do
		for sub = 1, 5 do
			lvl += 1
			local name: string
			local basePrice: number
			local dmg: number
			local col: Color3
			if w.Id == 1 then
				name = w1Names[sub]
				basePrice = w1Prices[sub]
				dmg = w1Dmgs[sub]
				col = w1Colors[sub]
			else
				name = w.ThemePrefix .. " " .. suffixes[sub]
				basePrice = roundNice(subPriceBase[sub] * math.pow(2.35, w.Id - 1))
				dmg = math.max(4, math.round(subDmgMult[sub] * w.HPMult))
				local tint = (5 - sub) * 0.08
				col = w.AccentColor:Lerp(Color3.new(1, 1, 1), tint)
			end
			table.insert(Config.Shovels, {
				Level = lvl,
				WorldId = w.Id,
				SubTier = sub,
				Name = name,
				Price = basePrice,
				Damage = dmg,
				SpeedMult = subSpeeds[sub],
				UnlocksLayer = subUnlocks[sub],
				Color = col,
			})
		end
	end
end

----------------------------------------------------------------------
-- Starter Sack (100 Cap) + 30 Island-Locked Backpacks (3 per Island x 10 Islands)
----------------------------------------------------------------------
Config.StarterBackpack = {
	Level = 0,
	WorldId = 0,
	SubTier = 0,
	Name = "Starter Sack",
	Price = 0,
	Capacity = 100,
	Color = Color3.fromRGB(145, 115, 80),
} :: BackpackTier

Config.Backpacks = {} :: { BackpackTier }
do
	local capTable: { { number } } = {
		[1] = { 300, 500, 750 },
		[2] = { 1000, 2000, 3500 },
		[3] = { 5000, 8500, 14000 },
		[4] = { 20000, 32000, 50000 },
		[5] = { 70000, 110000, 165000 },
		[6] = { 230000, 350000, 520000 },
		[7] = { 720000, 1050000, 1500000 },
		[8] = { 2100000, 3000000, 4200000 },
		[9] = { 5800000, 8200000, 11500000 },
		[10] = { 16000000, 22500000, 32000000 },
	}
	local bpSuffixes = { "Satchel", "Pack", "Vault" }
	local bpPriceBase = { 150, 520, 1350 }

	local bpLvl = 0
	for _, w in Config.Worlds do
		local caps = capTable[w.Id]
		for sub = 1, 3 do
			bpLvl += 1
			local price = if w.Id == 1
				then bpPriceBase[sub]
				else roundNice(bpPriceBase[sub] * math.pow(2.38, w.Id - 1))
			local col = if w.Id == 1 and sub == 1
				then Color3.fromRGB(165, 128, 86)
				else w.AccentColor:Lerp(Color3.new(1, 1, 1), (3 - sub) * 0.14)
			table.insert(Config.Backpacks, {
				Level = bpLvl,
				WorldId = w.Id,
				SubTier = sub,
				Name = w.ThemePrefix .. " " .. bpSuffixes[sub],
				Price = price,
				Capacity = caps[sub],
				Color = col,
			})
		end
	end
end

----------------------------------------------------------------------
-- Diamond Shop Utility (Practical Diamond Sinks!)
----------------------------------------------------------------------
Config.DiamondShop = {
	{ Id = "DiamondDig2x", Name = "2x Dig Speed (90s)", Description = "Swing twice as fast for 90s (stacks duration!)", DiamondCost = 12, Icon = "⚡", Color = Color3.fromRGB(65, 210, 255) },
	{ Id = "DiamondLuck2x", Name = "2x Luck Boost (90s)", Description = "Double Lucky Block, Rare Vein & Chest rewards for 90s!", DiamondCost = 15, Icon = "🍀", Color = Color3.fromRGB(70, 235, 145) },
	{ Id = "DiamondFloodShield", Name = "Diamond Flood Shield", Description = "Saves 100% of carried ore once during Flood / Flood Fever!", DiamondCost = 10, Icon = "🛡️", Color = Color3.fromRGB(95, 225, 255) },
	{ Id = "DiamondPetSlot", Name = "+1 Pet Equip Slot", Description = "Permanently unlocks +1 active Land & Race Pet Slot (max 8)", DiamondCost = 35, Icon = "🐾", Color = Color3.fromRGB(185, 85, 255) },
	{ Id = "DiamondPetTrait", Name = "Pet Trait Reroll", Description = "Roll a random permanent bonus trait (+6% to +15% Sell/Speed/Dig)!", DiamondCost = 20, Icon = "✨", Color = Color3.fromRGB(255, 205, 45) },
} :: { DiamondItemDef }

Config.PetTraits = {
	{ Name = "Swift Paws", Desc = "+8% Walk Speed", Sell = 0, Speed = 0.08, Dig = 0 },
	{ Name = "Greedy Claws", Desc = "+12% Sell Payout", Sell = 0.12, Speed = 0, Dig = 0 },
	{ Name = "Stone Breaker", Desc = "+10% Dig Speed", Sell = 0, Speed = 0, Dig = 0.10 },
	{ Name = "Turbo Miner", Desc = "+6% Speed & +8% Dig", Sell = 0, Speed = 0.06, Dig = 0.08 },
	{ Name = "Golden Aura", Desc = "+10% Sell, +6% Speed, +8% Dig", Sell = 0.10, Speed = 0.06, Dig = 0.08 },
	{ Name = "Mythic Blessing", Desc = "+15% Sell, +10% Speed, +12% Dig", Sell = 0.15, Speed = 0.10, Dig = 0.12 },
}

----------------------------------------------------------------------
-- 8 Balanced Jetpacks (Expensive, Scarce Scaling)
----------------------------------------------------------------------
Config.Jetpacks = {
	{ Level = 1, Name = "Starter Pack", Price = 0, MaxFuel = 2.0, UpwardSpeed = 54, GroundRechargeRate = 1.2, SafeZoneRechargeRate = 2.0, FlameColor = Color3.fromRGB(255, 130, 30), CoreColor = Color3.fromRGB(255, 240, 140), FrameColor = Color3.fromRGB(95, 102, 118), Description = "2.0s Fuel  •  Standard Lift" },
	{ Level = 2, Name = "Turbo Pack", Price = 650, MaxFuel = 2.5, UpwardSpeed = 60, GroundRechargeRate = 1.5, SafeZoneRechargeRate = 2.5, FlameColor = Color3.fromRGB(45, 195, 255), CoreColor = Color3.fromRGB(205, 248, 255), FrameColor = Color3.fromRGB(58, 92, 135), Description = "2.5s Fuel  •  Faster Lift" },
	{ Level = 3, Name = "Ion Thruster", Price = 4200, MaxFuel = 3.0, UpwardSpeed = 66, GroundRechargeRate = 1.8, SafeZoneRechargeRate = 3.0, FlameColor = Color3.fromRGB(70, 235, 145), CoreColor = Color3.fromRGB(210, 255, 225), FrameColor = Color3.fromRGB(48, 95, 72), Description = "3.0s Fuel  •  Quick Charge" },
	{ Level = 4, Name = "Plasma Pack", Price = 26000, MaxFuel = 3.6, UpwardSpeed = 72, GroundRechargeRate = 2.2, SafeZoneRechargeRate = 3.6, FlameColor = Color3.fromRGB(185, 65, 255), CoreColor = Color3.fromRGB(245, 195, 255), FrameColor = Color3.fromRGB(72, 42, 105), Description = "3.6s Fuel  •  High Thrust" },
	{ Level = 5, Name = "Quantum Jets", Price = 160000, MaxFuel = 4.2, UpwardSpeed = 78, GroundRechargeRate = 2.6, SafeZoneRechargeRate = 4.2, FlameColor = Color3.fromRGB(255, 85, 30), CoreColor = Color3.fromRGB(255, 230, 115), FrameColor = Color3.fromRGB(95, 38, 28), Description = "4.2s Fuel  •  Rapid Lift" },
	{ Level = 6, Name = "Solar Wings", Price = 950000, MaxFuel = 4.8, UpwardSpeed = 85, GroundRechargeRate = 3.0, SafeZoneRechargeRate = 4.8, FlameColor = Color3.fromRGB(255, 210, 45), CoreColor = Color3.fromRGB(255, 252, 200), FrameColor = Color3.fromRGB(130, 102, 32), Description = "4.8s Fuel  •  Solar Boost" },
	{ Level = 7, Name = "Astral Drive", Price = 5500000, MaxFuel = 5.4, UpwardSpeed = 92, GroundRechargeRate = 3.5, SafeZoneRechargeRate = 5.5, FlameColor = Color3.fromRGB(115, 165, 255), CoreColor = Color3.fromRGB(235, 245, 255), FrameColor = Color3.fromRGB(42, 54, 105), Description = "5.4s Fuel  •  Astral Lift" },
	{ Level = 8, Name = "Omega Reactor", Price = 28000000, MaxFuel = 6.2, UpwardSpeed = 100, GroundRechargeRate = 4.2, SafeZoneRechargeRate = 6.5, FlameColor = Color3.fromRGB(255, 45, 130), CoreColor = Color3.fromRGB(255, 235, 150), FrameColor = Color3.fromRGB(32, 24, 42), Description = "6.2s Fuel  •  Max Lift" },
} :: { JetpackTier }

----------------------------------------------------------------------
-- Upgrades (More Expensive Per Tier for Scarce Economy!)
----------------------------------------------------------------------
Config.Multipliers = {
	{ Level = 1, Name = "1x Payout (Base)", Price = 0, Multiplier = 1.0, Color = Color3.fromRGB(115, 130, 150) },
	{ Level = 2, Name = "1.25x Payout", Price = 500, Multiplier = 1.25, Color = Color3.fromRGB(80, 210, 125) },
	{ Level = 3, Name = "1.55x Payout", Price = 2800, Multiplier = 1.55, Color = Color3.fromRGB(55, 195, 255) },
	{ Level = 4, Name = "1.9x Payout", Price = 14000, Multiplier = 1.9, Color = Color3.fromRGB(255, 200, 45) },
	{ Level = 5, Name = "2.35x Payout", Price = 68000, Multiplier = 2.35, Color = Color3.fromRGB(255, 120, 45) },
	{ Level = 6, Name = "2.9x Payout", Price = 320000, Multiplier = 2.9, Color = Color3.fromRGB(190, 75, 255) },
	{ Level = 7, Name = "3.6x Payout", Price = 1500000, Multiplier = 3.6, Color = Color3.fromRGB(70, 235, 210) },
	{ Level = 8, Name = "4.5x Payout", Price = 6500000, Multiplier = 4.5, Color = Color3.fromRGB(255, 75, 145) },
	{ Level = 9, Name = "5.8x Payout", Price = 24000000, Multiplier = 5.8, Color = Color3.fromRGB(125, 165, 255) },
	{ Level = 10, Name = "7.5x Payout", Price = 75000000, Multiplier = 7.5, Color = Color3.fromRGB(255, 220, 70) },
} :: { MultiplierTier }

Config.SpeedBoots = {
	{ Level = 1, Name = "Starter Boots", Price = 0, WalkSpeed = 16, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Sprint Boots", Price = 400, WalkSpeed = 19, Color = Color3.fromRGB(90, 220, 130) },
	{ Level = 3, Name = "Runner Boots", Price = 2400, WalkSpeed = 22, Color = Color3.fromRGB(60, 190, 255) },
	{ Level = 4, Name = "Turbo Boots", Price = 12000, WalkSpeed = 25, Color = Color3.fromRGB(255, 185, 40) },
	{ Level = 5, Name = "Plasma Boots", Price = 65000, WalkSpeed = 28, Color = Color3.fromRGB(185, 75, 255) },
	{ Level = 6, Name = "Solar Boots", Price = 350000, WalkSpeed = 31, Color = Color3.fromRGB(255, 105, 35) },
	{ Level = 7, Name = "Astral Boots", Price = 1800000, WalkSpeed = 34, Color = Color3.fromRGB(95, 235, 255) },
	{ Level = 8, Name = "Omega Boots", Price = 9500000, WalkSpeed = 38, Color = Color3.fromRGB(255, 65, 180) },
} :: { SpeedBootTier }

Config.DigGloves = {
	{ Level = 1, Name = "Bare Hands", Price = 0, SpeedMult = 1.0, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Leather Gloves", Price = 550, SpeedMult = 1.15, Color = Color3.fromRGB(165, 110, 65) },
	{ Level = 3, Name = "Iron Grips", Price = 3200, SpeedMult = 1.3, Color = Color3.fromRGB(190, 200, 215) },
	{ Level = 4, Name = "Hydraulic Gloves", Price = 18000, SpeedMult = 1.5, Color = Color3.fromRGB(65, 195, 255) },
	{ Level = 5, Name = "Crystal Gauntlets", Price = 95000, SpeedMult = 1.75, Color = Color3.fromRGB(95, 235, 255) },
	{ Level = 6, Name = "Magma Gauntlets", Price = 480000, SpeedMult = 2.0, Color = Color3.fromRGB(255, 95, 30) },
	{ Level = 7, Name = "Void Claws", Price = 2400000, SpeedMult = 2.3, Color = Color3.fromRGB(175, 65, 255) },
	{ Level = 8, Name = "Omega Cyberhands", Price = 12000000, SpeedMult = 2.7, Color = Color3.fromRGB(255, 65, 185) },
} :: { DigGloveTier }

Config.LuckyUpgrades = {
	{ Level = 1, Name = "Base Luck", Price = 0, BonusMult = 1.0, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Clover Charm (+25%)", Price = 900, BonusMult = 1.25, Color = Color3.fromRGB(75, 220, 120) },
	{ Level = 3, Name = "Golden Horseshoe (+55%)", Price = 7500, BonusMult = 1.55, Color = Color3.fromRGB(255, 205, 45) },
	{ Level = 4, Name = "Crystal Dice (+90%)", Price = 65000, BonusMult = 1.9, Color = Color3.fromRGB(75, 220, 255) },
	{ Level = 5, Name = "Astral Fortune (+135%)", Price = 550000, BonusMult = 2.35, Color = Color3.fromRGB(190, 80, 255) },
	{ Level = 6, Name = "Omega Jackpot (+200%)", Price = 4500000, BonusMult = 3.0, Color = Color3.fromRGB(255, 65, 165) },
} :: { LuckyTier }

Config.BoostItems = {
	{ Id = "Cash2x_3m", Name = "2x Cash Boost (3m)", Description = "Double sell payouts for 3 minutes", Price = 650, Color = Color3.fromRGB(255, 205, 45) },
	{ Id = "DigSpeed2x_3m", Name = "2x Dig Speed (3m)", Description = "Swing twice as fast for 3 minutes", Price = 500, Color = Color3.fromRGB(65, 210, 255) },
	{ Id = "FloodShield", Name = "Flood Shield (1 Round)", Description = "Saves 50% of Backpack if washed away", Price = 350, Color = Color3.fromRGB(70, 235, 145) },
} :: { BoostItemDef }

----------------------------------------------------------------------
-- Powerful Rebirth Overhaul & Rebirth Perks Shop (NO Island Locks!)
----------------------------------------------------------------------
Config.Rebirth = {
	MultiplierPerRebirth = 1.0,
	DamagePerRebirth = 0.35,
	LuckPerRebirth = 0.15,
	RaceDiamondsPerRebirth = 3,
	TokensPerRebirth = 1,
}

Config.RebirthPerks = {
	{ Id = "ExtraPetSlots", Name = "Extra Pet Slot", Description = "+1 Active Land & Race Pet Slot (up to 8!)", MaxLevel = 4, TokenCost = 1, Color = Color3.fromRGB(185, 85, 255) },
	{ Id = "AutoCollect", Name = "Auto-Collect Land", Description = "Automatically banks Land Pet Cash every 5s", MaxLevel = 1, TokenCost = 2, Color = Color3.fromRGB(65, 225, 115) },
	{ Id = "CritChance", Name = "Critical Mastery", Description = "+5% Critical Dig Chance per level (2x DMG)", MaxLevel = 5, TokenCost = 1, Color = Color3.fromRGB(255, 205, 45) },
	{ Id = "JetpackRecharge", Name = "Turbo Recharge", Description = "+25% Faster Jetpack Fuel Recharge per level", MaxLevel = 5, TokenCost = 1, Color = Color3.fromRGB(55, 195, 255) },
	{ Id = "UpgradeDiscount", Name = "Tycoon Discount", Description = "-8% Shop & Upgrade Cost per level (up to -40%!)", MaxLevel = 5, TokenCost = 1, Color = Color3.fromRGB(255, 115, 185) },
} :: { RebirthPerkDef }

function Config.GetRebirthPerk(perkId: string): RebirthPerkDef?
	for _, p in Config.RebirthPerks do
		if p.Id == perkId then
			return p
		end
	end
	return nil
end

function Config.GetRebirthCost(currentRebirths: number): number
	local r = math.max(0, math.floor(currentRebirths))
	if r == 0 then
		return 10000
	elseif r == 1 then
		return 55000
	elseif r == 2 then
		return 250000
	end
	return math.min(90000000, roundNice(250000 * math.pow(3.2, r - 2)))
end

----------------------------------------------------------------------
-- Special Flood Events
----------------------------------------------------------------------
Config.SpecialEvents = {
	Normal = { Key = "Normal", Title = "Normal Round", Subtitle = "", WaterColor = Color3.fromRGB(30, 145, 255), ValueMult = 1.0, DigSpeedMult = 1.0, RiseSpeedMult = 1.0, DigDuration = 60, LuckyChance = 0.025 },
	GoldRush = { Key = "GoldRush", Title = "GOLD RUSH FLOOD!", Subtitle = "2x Block Value + Extra Lucky Blocks!", WaterColor = Color3.fromRGB(255, 205, 35), ValueMult = 2.0, DigSpeedMult = 1.0, RiseSpeedMult = 1.0, DigDuration = 60, LuckyChance = 0.085 },
	LavaSurge = { Key = "LavaSurge", Title = "LAVA SURGE!", Subtitle = "2.5x Block Value — Faster Rising Lava!", WaterColor = Color3.fromRGB(255, 70, 20), ValueMult = 2.5, DigSpeedMult = 1.0, RiseSpeedMult = 1.25, DigDuration = 55, LuckyChance = 0.04 },
	MegaFrenzy = { Key = "MegaFrenzy", Title = "MEGA DIG FRENZY!", Subtitle = "1.5x Dig Speed + Longer Round + Lucky Blocks!", WaterColor = Color3.fromRGB(165, 65, 255), ValueMult = 1.25, DigSpeedMult = 1.5, RiseSpeedMult = 0.9, DigDuration = 75, LuckyChance = 0.075 },
} :: { [string]: SpecialEventDef }

Config.SpecialEventCycle = { "GoldRush", "LavaSurge", "MegaFrenzy" }

----------------------------------------------------------------------
-- 10 Shovel Skins & 10 Jetpack Skins
----------------------------------------------------------------------
Config.ShovelSkins = {
	{ Id = "Classic", Name = "Classic", Price = 0, RebirthReq = 0, PrimaryColor = Color3.fromRGB(170, 175, 185), AccentColor = Color3.fromRGB(220, 225, 235), HandleColor = Color3.fromRGB(115, 78, 45), Material = Enum.Material.Metal, NeonAccent = false },
	{ Id = "NeonCyber", Name = "Neon Cyber", Price = 1500, RebirthReq = 0, PrimaryColor = Color3.fromRGB(30, 235, 255), AccentColor = Color3.fromRGB(255, 45, 165), HandleColor = Color3.fromRGB(22, 26, 38), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Magma", Name = "Magma", Price = 6000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(255, 85, 20), AccentColor = Color3.fromRGB(255, 215, 50), HandleColor = Color3.fromRGB(40, 22, 22), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Frost", Name = "Frost", Price = 22000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(130, 235, 255), AccentColor = Color3.fromRGB(235, 250, 255), HandleColor = Color3.fromRGB(48, 88, 128), Material = Enum.Material.Ice, NeonAccent = true },
	{ Id = "Emerald", Name = "Emerald Edge", Price = 75000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(45, 245, 130), AccentColor = Color3.fromRGB(200, 255, 220), HandleColor = Color3.fromRGB(24, 58, 38), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Toxic", Name = "Toxic Acid", Price = 250000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(155, 255, 45), AccentColor = Color3.fromRGB(235, 255, 145), HandleColor = Color3.fromRGB(36, 48, 24), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "RoyalGold", Name = "Royal Gold", Price = 800000, RebirthReq = 1, PrimaryColor = Color3.fromRGB(255, 210, 45), AccentColor = Color3.fromRGB(255, 250, 195), HandleColor = Color3.fromRGB(68, 22, 32), Material = Enum.Material.Foil, NeonAccent = true },
	{ Id = "SolarFlare", Name = "Solar Flare", Price = 2500000, RebirthReq = 2, PrimaryColor = Color3.fromRGB(255, 165, 30), AccentColor = Color3.fromRGB(255, 245, 150), HandleColor = Color3.fromRGB(62, 28, 18), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Galaxy", Name = "Galaxy", Price = 9000000, RebirthReq = 3, PrimaryColor = Color3.fromRGB(155, 65, 255), AccentColor = Color3.fromRGB(70, 210, 255), HandleColor = Color3.fromRGB(20, 16, 42), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "OmegaPrism", Name = "Omega Prism", Price = 30000000, RebirthReq = 5, PrimaryColor = Color3.fromRGB(255, 60, 210), AccentColor = Color3.fromRGB(75, 245, 255), HandleColor = Color3.fromRGB(18, 14, 30), Material = Enum.Material.Neon, NeonAccent = true },
} :: { ShovelSkinDef }

Config.JetpackSkins = {
	{ Id = "Classic", Name = "Classic", Price = 0, RebirthReq = 0, FlameColor = Color3.fromRGB(255, 130, 30), CoreColor = Color3.fromRGB(255, 240, 140), FrameColor = Color3.fromRGB(95, 102, 118) },
	{ Id = "EmeraldFlame", Name = "Emerald Flame", Price = 1200, RebirthReq = 0, FlameColor = Color3.fromRGB(50, 235, 120), CoreColor = Color3.fromRGB(210, 255, 225), FrameColor = Color3.fromRGB(38, 86, 56) },
	{ Id = "PlasmaViolet", Name = "Plasma Violet", Price = 5000, RebirthReq = 0, FlameColor = Color3.fromRGB(185, 65, 255), CoreColor = Color3.fromRGB(245, 200, 255), FrameColor = Color3.fromRGB(68, 36, 102) },
	{ Id = "FrostNova", Name = "Frost Nova", Price = 18000, RebirthReq = 0, FlameColor = Color3.fromRGB(95, 225, 255), CoreColor = Color3.fromRGB(235, 250, 255), FrameColor = Color3.fromRGB(58, 105, 138) },
	{ Id = "CrimsonJet", Name = "Crimson Jet", Price = 65000, RebirthReq = 0, FlameColor = Color3.fromRGB(255, 45, 65), CoreColor = Color3.fromRGB(255, 195, 200), FrameColor = Color3.fromRGB(85, 22, 30) },
	{ Id = "CyberPulse", Name = "Cyber Pulse", Price = 220000, RebirthReq = 0, FlameColor = Color3.fromRGB(40, 240, 255), CoreColor = Color3.fromRGB(255, 70, 205), FrameColor = Color3.fromRGB(24, 30, 48) },
	{ Id = "ToxicThruster", Name = "Toxic Thruster", Price = 750000, RebirthReq = 1, FlameColor = Color3.fromRGB(145, 255, 45), CoreColor = Color3.fromRGB(235, 255, 165), FrameColor = Color3.fromRGB(38, 56, 28) },
	{ Id = "SolarNova", Name = "Solar Nova", Price = 2200000, RebirthReq = 2, FlameColor = Color3.fromRGB(255, 195, 35), CoreColor = Color3.fromRGB(255, 252, 200), FrameColor = Color3.fromRGB(115, 72, 22) },
	{ Id = "VoidGold", Name = "Void Gold", Price = 8000000, RebirthReq = 3, FlameColor = Color3.fromRGB(255, 210, 45), CoreColor = Color3.fromRGB(165, 70, 255), FrameColor = Color3.fromRGB(28, 20, 42) },
	{ Id = "OmegaHyper", Name = "Omega Hyper", Price = 26000000, RebirthReq = 5, FlameColor = Color3.fromRGB(255, 55, 195), CoreColor = Color3.fromRGB(70, 245, 255), FrameColor = Color3.fromRGB(22, 14, 34) },
} :: { JetpackSkinDef }

----------------------------------------------------------------------
-- 8 Reworked Playtime Rewards (Boosts, Diamonds, Free Egg Hatches & Rebirth Token!)
----------------------------------------------------------------------
Config.PlaytimeRewards = {
	{ Index = 1, Seconds = 120, Label = "2m", Summary = "2m 2x Currency\n+5 💎", Diamonds = 5, BoostSeconds = 120, DigBoostSeconds = 0, LuckBoostSeconds = 0, RebirthTokens = 0, FreeEggTier = 0 },
	{ Index = 2, Seconds = 300, Label = "5m", Summary = "3m 2x Luck\n+10 💎", Diamonds = 10, BoostSeconds = 0, DigBoostSeconds = 0, LuckBoostSeconds = 180, RebirthTokens = 0, FreeEggTier = 0 },
	{ Index = 3, Seconds = 600, Label = "10m", Summary = "3m 2x Dig\n+15 💎", Diamonds = 15, BoostSeconds = 0, DigBoostSeconds = 180, LuckBoostSeconds = 0, RebirthTokens = 0, FreeEggTier = 0 },
	{ Index = 4, Seconds = 900, Label = "15m", Summary = "FREE Island Egg\n+15 💎", Diamonds = 15, BoostSeconds = 0, DigBoostSeconds = 0, LuckBoostSeconds = 0, RebirthTokens = 0, FreeEggTier = 1 },
	{ Index = 5, Seconds = 1500, Label = "25m", Summary = "5m 2x Currency\n+25 💎", Diamonds = 25, BoostSeconds = 300, DigBoostSeconds = 0, LuckBoostSeconds = 0, RebirthTokens = 0, FreeEggTier = 0 },
	{ Index = 6, Seconds = 2100, Label = "35m", Summary = "5m 2x Luck\n+35 💎", Diamonds = 35, BoostSeconds = 0, DigBoostSeconds = 0, LuckBoostSeconds = 300, RebirthTokens = 0, FreeEggTier = 0 },
	{ Index = 7, Seconds = 2700, Label = "45m", Summary = "+1 Rebirth Token\n+40 💎", Diamonds = 40, BoostSeconds = 0, DigBoostSeconds = 0, LuckBoostSeconds = 0, RebirthTokens = 1, FreeEggTier = 0 },
	{ Index = 8, Seconds = 3600, Label = "60m", Summary = "FREE Mythic Egg!\n+60 💎", Diamonds = 60, BoostSeconds = 0, DigBoostSeconds = 0, LuckBoostSeconds = 0, RebirthTokens = 0, FreeEggTier = 3 },
} :: { PlaytimeRewardDef }

function Config.GetScaledPlaytimeCash(baseCash: number, highestWorldId: number): number
	local w = Config.Worlds[math.clamp(math.floor(highestWorldId), 1, #Config.Worlds)]
	return math.min(25000000, roundNice(baseCash * w.ValueMult))
end

Config.ChallengePool = {
	{ Type = "DigBlocks", LabelFormat = "Dig %d Blocks", BaseTarget = 40, BaseDiamonds = 8, BoostType = "Dig", BoostSeconds = 120 },
	{ Type = "SurviveFloods", LabelFormat = "Survive %d Floods", BaseTarget = 2, BaseDiamonds = 12, BoostType = "Cash", BoostSeconds = 180 },
	{ Type = "SellCash", LabelFormat = "Sell %d Worth of Ore", BaseTarget = 500, BaseDiamonds = 10, BoostType = "Luck", BoostSeconds = 180 },
	{ Type = "LuckyBlocks", LabelFormat = "Break %d Lucky Blocks", BaseTarget = 2, BaseDiamonds = 15, BoostType = "Cash", BoostSeconds = 240 },
} :: { ChallengeTemplate }

----------------------------------------------------------------------
-- 30 Multi-Tier Eggs (3 Tiers per Island x 10 Islands) & 30 Distinct Island Pets
----------------------------------------------------------------------
Config.RarityColors = {
	Common = Color3.fromRGB(185, 195, 210),
	Uncommon = Color3.fromRGB(75, 220, 125),
	Rare = Color3.fromRGB(65, 180, 255),
	Epic = Color3.fromRGB(185, 75, 255),
	Legendary = Color3.fromRGB(255, 205, 45),
	Mythic = Color3.fromRGB(255, 55, 115),
} :: { [string]: Color3 }

Config.Pets = {} :: { [string]: PetDef }
Config.Eggs = {} :: { EggDef }

do
	local speciesCycle = {
		{ "Mole", "Fox", "Dragon" },
		{ "Turtle", "Bird", "Golem" },
		{ "Crab", "Slime", "Dragon" },
		{ "Mole", "Bird", "Golem" },
	}
	local tierMeta = {
		{ Tier = 1, Label = "Budget", EggSuffix = "Basic Egg", PriceMult = 1, CpsMult = 1.0, SellB = 0.02, SpdB = 0.01, DigB = 0.02 },
		{ Tier = 2, Label = "Rare", EggSuffix = "Rare Egg", PriceMult = 3.8, CpsMult = 2.8, SellB = 0.05, SpdB = 0.025, DigB = 0.04 },
		{ Tier = 3, Label = "Mythic", EggSuffix = "Mythic Egg", PriceMult = 14.0, CpsMult = 7.5, SellB = 0.12, SpdB = 0.05, DigB = 0.08 },
	}

	for _, w in Config.Worlds do
		local id = w.Id
		local baseEggPrice = if id == 1 then 400 else roundNice(400 * math.pow(2.35, id - 1))
		local baseCps = if id == 1 then 2 else math.max(3, math.round(2 * math.pow(2.05, id - 1)))
		local spSet = speciesCycle[((id - 1) % #speciesCycle) + 1]
		local rarities = if id <= 3
			then { "Common", "Rare", "Legendary" }
			elseif id <= 7 then { "Uncommon", "Epic", "Mythic" }
			else { "Rare", "Legendary", "Mythic" }

		local worldPetIds: { string } = {}
		for tier = 1, 3 do
			local tm = tierMeta[tier]
			local petId = string.format("Pet_W%d_%d", id, tier)
			local petName = string.format(
				"%s %s",
				w.ThemePrefix,
				tier == 1 and spSet[1] or (tier == 2 and spSet[2] or (spSet[3] .. " Titan"))
			)
			local bodyCol = tier == 1 and w.GroundColor:Lerp(w.AccentColor, 0.35)
				or (tier == 2 and w.AccentColor or w.AccentColor:Lerp(Color3.new(1, 1, 1), 0.25))
			local accCol = tier == 3 and Color3.fromRGB(255, 235, 110) or w.AccentColor:Lerp(Color3.new(1, 1, 1), 0.4)
			local islandScale = 1 + (id - 1) * 0.25
			Config.Pets[petId] = {
				Id = petId,
				WorldId = id,
				Tier = tier,
				TierLabel = tm.Label,
				Name = petName,
				Species = spSet[tier],
				Rarity = rarities[tier],
				CashPerSec = math.max(1, math.round(baseCps * tm.CpsMult)),
				BaseSellBonus = math.round(tm.SellB * islandScale * 100) / 100,
				BaseSpeedBonus = math.round(tm.SpdB * (1 + (id - 1) * 0.1) * 1000) / 1000,
				BaseDigBonus = math.round(tm.DigB * islandScale * 100) / 100,
				BodyColor = bodyCol,
				AccentColor = accCol,
				NeonGlow = tier >= 2,
			}
			worldPetIds[tier] = petId
		end

		for tier = 1, 3 do
			local tm = tierMeta[tier]
			local eggId = string.format("Egg_W%d_T%d", id, tier)
			local pool: { EggPoolEntry } = if tier == 1
				then { { PetId = worldPetIds[1], Weight = 82 }, { PetId = worldPetIds[2], Weight = 18 } }
				elseif tier == 2 then { { PetId = worldPetIds[1], Weight = 25 }, { PetId = worldPetIds[2], Weight = 62 }, { PetId = worldPetIds[3], Weight = 13 } }
				else { { PetId = worldPetIds[2], Weight = 35 }, { PetId = worldPetIds[3], Weight = 65 } }

			local eggCol = if tier == 1
				then w.GroundColor:Lerp(Color3.new(1, 1, 1), 0.25)
				elseif tier == 2 then w.AccentColor
				else Color3.fromRGB(255, 205, 55):Lerp(w.AccentColor, 0.35)

			table.insert(Config.Eggs, {
				Id = eggId,
				WorldId = id,
				Tier = tier,
				TierLabel = tm.Label,
				Name = w.ThemePrefix .. " " .. tm.EggSuffix,
				Price = roundNice(baseEggPrice * tm.PriceMult),
				EggColor = eggCol,
				AccentColor = tier == 3 and Color3.fromRGB(255, 215, 55) or w.AccentColor,
				Pool = pool,
			})
		end
	end

	Config.Pets["RoyalPhoenix"] = {
		Id = "RoyalPhoenix",
		WorldId = 1,
		Tier = 3,
		TierLabel = "Mythic",
		Name = "Royal Phoenix",
		Species = "Dragon",
		Rarity = "Mythic",
		CashPerSec = 140,
		BaseSellBonus = 0.25,
		BaseSpeedBonus = 0.08,
		BaseDigBonus = 0.15,
		BodyColor = Color3.fromRGB(255, 195, 35),
		AccentColor = Color3.fromRGB(255, 65, 145),
		NeonGlow = true,
	}
end

----------------------------------------------------------------------
-- Robux Monetization (Placeholder IDs = 0; swap in real IDs anytime)
----------------------------------------------------------------------
Config.Monetization = {
	Gamepasses = {
		{ Key = "Cash2xForever", Id = 0, Attr = "GP_Cash2xForever", Name = "2x Cash Forever", Description = "Permanently doubles all Sell Zone payouts!", RobuxLabel = "399 R$", Color = Color3.fromRGB(65, 225, 115) },
		{ Key = "VIP", Id = 0, Attr = "GP_VIP", Name = "VIP Pass", Description = "[VIP] Tag + 20% WalkSpeed + 15% Luck!", RobuxLabel = "499 R$", Color = Color3.fromRGB(255, 205, 45) },
		{ Key = "AutoSell", Id = 0, Attr = "GP_AutoSell", Name = "Auto-Sell Pass", Description = "Auto-sells Backpack when full (toggle in Settings)", RobuxLabel = "299 R$", Color = Color3.fromRGB(55, 205, 255) },
		{ Key = "Diamonds2x", Id = 0, Attr = "GP_Diamonds2x", Name = "2x Diamonds", Description = "Double Diamonds from every Race!", RobuxLabel = "349 R$", Color = Color3.fromRGB(95, 235, 255) },
		{ Key = "FloodInsurance", Id = 0, Attr = "GP_FloodInsurance", Name = "Flood Insurance", Description = "Permanently saves 50% Backpack on Flood!", RobuxLabel = "249 R$", Color = Color3.fromRGB(185, 85, 255) },
	},
	DevProducts = {
		{ Key = "ServerGoldRush", Id = 0, Name = "Server Gold Rush", Description = "Triggers 2x Gold Rush Flood for the whole server!", RobuxLabel = "99 R$", Color = Color3.fromRGB(255, 210, 45) },
		{ Key = "ServerLuck2x", Id = 0, Name = "Server 2x Luck (10m)", Description = "2x Lucky Block rewards for everyone for 10 min!", RobuxLabel = "79 R$", Color = Color3.fromRGB(70, 235, 145) },
		{ Key = "Diamonds50", Id = 0, Name = "Starter Diamond Pack", Description = "Instant +50 Diamonds 💎", RobuxLabel = "49 R$", Color = Color3.fromRGB(55, 195, 255) },
		{ Key = "Diamonds250", Id = 0, Name = "Mega Diamond Pack", Description = "Instant +250 Diamonds 💎", RobuxLabel = "199 R$", Color = Color3.fromRGB(195, 75, 255) },
	},
}

Config.DailyRewards = {
	{ Day = 1, Label = "Day 1", Desc = "3m 2x Luck + 10 💎", Cash = 0, Diamonds = 10, BoostSeconds = 0, LuckBoostSeconds = 180, PetId = nil },
	{ Day = 2, Label = "Day 2", Desc = "+20 Diamonds", Cash = 0, Diamonds = 20, BoostSeconds = 0, LuckBoostSeconds = 0, PetId = nil },
	{ Day = 3, Label = "Day 3", Desc = "5m 2x Payout + 15 💎", Cash = 0, Diamonds = 15, BoostSeconds = 300, LuckBoostSeconds = 0, PetId = nil },
	{ Day = 4, Label = "Day 4", Desc = "+40 Diamonds", Cash = 0, Diamonds = 40, BoostSeconds = 0, LuckBoostSeconds = 0, PetId = nil },
	{ Day = 5, Label = "Day 5", Desc = "5m 2x Luck + 35 💎", Cash = 0, Diamonds = 35, BoostSeconds = 0, LuckBoostSeconds = 300, PetId = nil },
	{ Day = 6, Label = "Day 6", Desc = "+80 Diamonds", Cash = 0, Diamonds = 80, BoostSeconds = 0, LuckBoostSeconds = 0, PetId = nil },
	{ Day = 7, Label = "Day 7", Desc = "Royal Phoenix + 60 💎", Cash = 0, Diamonds = 60, BoostSeconds = 0, LuckBoostSeconds = 0, PetId = "RoyalPhoenix" },
}

Config.Codes = {
	RELEASE = { Cash = 250, Diamonds = 10, BoostSeconds = 0, Label = "+250 Coins & +10 Diamonds!" },
	DIGFLOOD = { Cash = 0, Diamonds = 0, BoostSeconds = 300, Label = "5m 2x Cash Boost!" },
	TAFEX = { Cash = 0, Diamonds = 25, BoostSeconds = 0, Label = "+25 Diamonds!" },
	SPEED = { Cash = 0, Diamonds = 15, BoostSeconds = 0, Label = "+15 Diamonds!" },
}

-- Celebrate every new island unlock (2..10) since each is a major 10-40+ min milestone!
Config.MilestoneWorlds = {
	[2] = true,
	[3] = true,
	[4] = true,
	[5] = true,
	[6] = true,
	[7] = true,
	[8] = true,
	[9] = true,
	[10] = true,
}

Config.PetSystem = {
	MaxInventory = 60,
	BaseLandSlots = 4,
	MaxLandSlots = 8,
	SlotUpgradeCosts = {
		[5] = 4500,
		[6] = 28000,
		[7] = 150000,
		[8] = 750000,
	} :: { [number]: number },
	OfflineMaxHours = 12,
	OfflineEfficiency = 0.25,
}

----------------------------------------------------------------------
-- Pet Diamond Upgrades, Faster 8-Pet Race & Secure Trading
----------------------------------------------------------------------
Config.PetUpgrades = {
	MaxLevel = 10,
	SellBonusPerLevel = 0.05,
	SpeedBonusPerLevel = 0.035,
	DigBonusPerLevel = 0.04,
	MaxTotalSellBonus = 4.0,
	MaxTotalSpeedBonus = 0.80,
	MaxRaceSpeedBonus = 1.60,
	MaxTotalDigBonus = 1.40,
}

function Config.GetPetUpgradeCost(currentLevel: number): number
	return 2 + math.max(0, math.floor(currentLevel)) * 2
end

Config.Race = {
	IntervalSeconds = 120,
	JoinDuration = 15,
	MaxRaceDuration = 40,
	Origin = Vector3.new(-1000, 20, 0),
	TrackLength = 600,
	TrackWidth = 48,
	BaseRaceSpeedBonus = 14,
	SpeedStripBoost = 16,
	Rewards = {
		First = 25,
		Second = 15,
		Third = 10,
		Participation = 5,
	},
}

Config.Trade = {
	MaxOfferPets = 6,
	CountdownSeconds = 3,
}

----------------------------------------------------------------------
-- Mine, Digging, Jetpack (Bounded Flight Peek), Shop, Flood, Safe Gentle SFX
----------------------------------------------------------------------
Config.Mine = {
	GridSize = 16,
	BlockSize = 6,
	RowsPerLayer = 5,
	SurfaceY = 0,
	WallThickness = 4,
	SafeZoneSize = 360,
	LuckyHPMultiplier = 5,
}

Config.Digging = {
	SwingCooldown = 0.25,
	ServerCooldown = 0.18,
	ClientReach = 18,
	ServerReach = 22,
	RequireTierForLayer = true,
	ToolName = "Shovel",
	SellDebounce = 0.5,
	CritChance = 0.14,
	CritMultiplier = 2,
}

Config.Jetpack = {
	MaxFuel = 2.0,
	GroundRechargeRate = 1.2,
	SafeZoneRechargeRate = 2.0,
	UpwardSpeed = 54,
	MaxForce = 55000,
	SpaceGraceTime = 0.14,
	MaxAltitude = 78, -- High enough to peek over the 56-stud solid wall toward the next island!
	MaxIslandRadiusBuffer = 6, -- Bounded horizontal flight radius around current island
}

Config.Shop = {
	MaxOpenDistance = 18,
	ServerBuyDistance = 26,
}

Config.Flood = {
	DigDuration = 60,
	WarningDuration = 10,
	RiseDuration = 15,
	ResetDuration = 3,
	SafeSurfaceBuffer = 1.5,
	WashCooldown = 1.5,
}

Config.WorldEvents = {
	BossInterval = 180, -- Every 3 minutes (or instant via /boss / ServerStorage.TriggerLeviathanBoss)
	BossDuration = 45,
	BossEscapeDuration = 10,
	BossNodeCount = 6,
	BossHitDiamondChance = 0.08,
	BossTopDiamonds = { 15, 10, 6 },
	BossLastHitDiamonds = 5,
	BossSafeBonusDiamonds = 4,
	BossAuraSeconds = 90,
	FaultLineInterval = 32,
	FaultLineCountdown = 3.5,
	FaultLineTiles = 5,
	FloodRaceInterval = 150,
	FloodRaceDuration = 45,
	FloodRaceRewards = { 15, 10, 6 },
}

Config.Overcharge = {
	Cash2xBaseCost = 350,
	Diamond3xCost = 14,
	Duration = 90,
	PenaltyKeepFraction = 0.25, -- Failing to sell before Flood Surge peaks loses 75% carried ore unless Diamond Shield active
}

Config.AirPocket = {
	SafeBonusSeconds = 4.5,
	Radius = 11.5,
}

Config.MineShaft = {
	CooldownSeconds = 300,
	RockHPBase = 16,
	DiamondMin = 10,
	DiamondMax = 18,
}

Config.PetFusion = {
	RequiredDuplicates = 3,
	TierMultipliers = { [0] = 1.0, [1] = 1.75, [2] = 3.0 } :: { [number]: number },
	TierLabels = { [0] = "Normal", [1] = "🌟 Golden", [2] = "🌈 Rainbow" } :: { [number]: string },
}

Config.Fever = {
	MaxCharge = 25,
	OverdriveDuration = 12,
	OverdriveSpeedMult = 1.45,
	DecaySeconds = 4.5,
}

export type ArtifactDef = {
	Id: string,
	Name: string,
	Icon: string,
	Source: string, -- "Vein" | "Chest" | "Boss"
	SourceLabel: string,
	BonusLabel: string,
	SellBonus: number,
	DigBonus: number,
	LuckBonus: number,
	Color: Color3,
}

Config.Artifacts = {
	{ Id = "AncientPickhead", Name = "Ancient Pickhead", Icon = "⛏", Source = "Vein", SourceLabel = "Rare Ore Veins", BonusLabel = "+5% Dig Speed", SellBonus = 0, DigBonus = 0.05, LuckBonus = 0, Color = Color3.fromRGB(190, 200, 215) },
	{ Id = "GildedCompass", Name = "Gilded Compass", Icon = "🧭", Source = "Chest", SourceLabel = "Treasure Chests", BonusLabel = "+6% Sell Value", SellBonus = 0.06, DigBonus = 0, LuckBonus = 0, Color = Color3.fromRGB(255, 205, 55) },
	{ Id = "CrystalLens", Name = "Crystal Lens", Icon = "🔮", Source = "Vein", SourceLabel = "Rare Ore Veins", BonusLabel = "+8% Luck", SellBonus = 0, DigBonus = 0, LuckBonus = 0.08, Color = Color3.fromRGB(80, 230, 255) },
	{ Id = "SunkenCrown", Name = "Sunken Crown", Icon = "👑", Source = "Chest", SourceLabel = "Treasure Chests", BonusLabel = "+8% Sell Value", SellBonus = 0.08, DigBonus = 0, LuckBonus = 0, Color = Color3.fromRGB(255, 195, 35) },
	{ Id = "MagmaHeart", Name = "Magma Heart", Icon = "🔥", Source = "Vein", SourceLabel = "Rare Ore Veins", BonusLabel = "+7% Dig Speed", SellBonus = 0, DigBonus = 0.07, LuckBonus = 0, Color = Color3.fromRGB(255, 95, 30) },
	{ Id = "VoidShard", Name = "Void Shard", Icon = "🌌", Source = "Chest", SourceLabel = "Treasure Chests", BonusLabel = "+10% Luck", SellBonus = 0, DigBonus = 0, LuckBonus = 0.10, Color = Color3.fromRGB(165, 75, 255) },
	{ Id = "LeviathanScale", Name = "Leviathan Scale", Icon = "🐉", Source = "Boss", SourceLabel = "Leviathan Core Boss", BonusLabel = "+10% Sell & +5% Dig", SellBonus = 0.10, DigBonus = 0.05, LuckBonus = 0, Color = Color3.fromRGB(55, 225, 255) },
	{ Id = "OmegaCoreRelic", Name = "Omega Core Relic", Icon = "✨", Source = "Boss", SourceLabel = "Leviathan Core Boss", BonusLabel = "+10% Sell & +12% Luck", SellBonus = 0.10, DigBonus = 0, LuckBonus = 0.12, Color = Color3.fromRGB(255, 65, 210) },
} :: { ArtifactDef }

function Config.GetArtifact(id: string): ArtifactDef?
	for _, a in Config.Artifacts do
		if a.Id == id then
			return a
		end
	end
	return nil
end

function Config.ComputeArtifactBonuses(ownedCsv: string): (number, number, number)
	local sellB, digB, luckB = 0, 0, 0
	if typeof(ownedCsv) ~= "string" or #ownedCsv == 0 then
		return 0, 0, 0
	end
	local seen: { [string]: boolean } = {}
	for tok in string.gmatch(ownedCsv, "[^,]+") do
		if not seen[tok] then
			seen[tok] = true
			local def = Config.GetArtifact(tok)
			if def then
				sellB += def.SellBonus
				digB += def.DigBonus
				luckB += def.LuckBonus
			end
		end
	end
	return sellB, digB, luckB
end

Config.Rescue = {
	DistressCooldown = 45,
	RescueCooldown = 30,
	PairCooldown = 90,
	DistressWindow = 10,
	RescuerDiamonds = 4,
	RescuedDiamonds = 2,
	MaxRescueDistance = 95,
}

Config.DropParty = {
	CrateCount = 12,
	Lifetime = 22,
	Cooldown = 60,
}

-- Guaranteed valid, gentle, ear-friendly built-in Studio SFX (NO impact_generic.mp3!)
Config.Sounds = {
	Hit = "rbxasset://sounds/action_jump_land.mp3",
	Break = "rbxasset://sounds/volume_slider.ogg",
	CashSound = "rbxasset://sounds/volume_slider.ogg",
	ShopBuy = "rbxasset://sounds/button.wav",
	Alarm = "rbxasset://sounds/volume_slider.ogg",
	Jetpack = "rbxasset://sounds/action_falling.ogg",
	FloodSplash = "rbxasset://sounds/impact_water.mp3",
	DirtHit = "rbxasset://sounds/action_footsteps_plastic.mp3",
	StoneTap = "rbxasset://sounds/action_jump_land.mp3",
	MetalClink = "rbxasset://sounds/button.wav",
	CrystalChime = "rbxasset://sounds/electronicpingshort.wav",
	DeepCrack = "rbxasset://sounds/action_jump_land.mp3",
	MythicImpact = "rbxasset://sounds/action_jump_land.mp3",
}

-- Gentle, ear-friendly ASMR Material SFX Profiles (soft volumes, smooth pitch)
Config.MaterialDigSFX = {
	[1] = { HitSound = "DirtHit", BreakSound = "StoneTap", HitPitch = 0.88, BreakPitch = 0.94, HitVol = 0.18, BreakVol = 0.28 },
	[2] = { HitSound = "StoneTap", BreakSound = "Break", HitPitch = 1.02, BreakPitch = 1.0, HitVol = 0.20, BreakVol = 0.30 },
	[3] = { HitSound = "StoneTap", BreakSound = "Break", HitPitch = 1.12, BreakPitch = 1.08, HitVol = 0.20, BreakVol = 0.32 },
	[4] = { HitSound = "MetalClink", BreakSound = "CrystalChime", HitPitch = 1.04, BreakPitch = 1.22, HitVol = 0.22, BreakVol = 0.34 },
	[5] = { HitSound = "CrystalChime", BreakSound = "CrystalChime", HitPitch = 1.38, BreakPitch = 1.55, HitVol = 0.20, BreakVol = 0.32 },
	[6] = { HitSound = "CrystalChime", BreakSound = "CrystalChime", HitPitch = 1.48, BreakPitch = 1.68, HitVol = 0.20, BreakVol = 0.32 },
	[7] = { HitSound = "CrystalChime", BreakSound = "CrystalChime", HitPitch = 1.30, BreakPitch = 1.48, HitVol = 0.22, BreakVol = 0.34 },
	[8] = { HitSound = "DeepCrack", BreakSound = "Break", HitPitch = 0.72, BreakPitch = 0.75, HitVol = 0.22, BreakVol = 0.35 },
	[9] = { HitSound = "DeepCrack", BreakSound = "CrystalChime", HitPitch = 0.80, BreakPitch = 1.35, HitVol = 0.22, BreakVol = 0.35 },
	[10] = { HitSound = "DeepCrack", BreakSound = "CrystalChime", HitPitch = 0.68, BreakPitch = 1.65, HitVol = 0.24, BreakVol = 0.36 },
}

Config.Remotes = {
	FolderName = "Remotes",
	DigRequest = "DigRequest",
	DigFeedback = "DigFeedback",
	SellFeedback = "SellFeedback",
	BuyItem = "BuyItem",
	EquipTier = "EquipTier",
	BuyBoost = "BuyBoost",
	BuyDiamondItem = "BuyDiamondItem",
	SkinAction = "SkinAction",
	ShopFeedback = "ShopFeedback",
	ShopPrompt = "ShopPrompt",
	RebirthRequest = "RebirthRequest",
	RebirthFeedback = "RebirthFeedback",
	RebirthPrompt = "RebirthPrompt",
	BuyRebirthPerk = "BuyRebirthPerk",
	WorldPrompt = "WorldPrompt",
	WorldTravel = "WorldTravel",
	PortalFeedback = "PortalFeedback",
	FloodState = "FloodState",
	FloodEvent = "FloodEvent",
	SpecialEventBanner = "SpecialEventBanner",
	JetpackFX = "JetpackFX",
	ClaimGift = "ClaimGift",
	ClaimQuest = "ClaimQuest",
	ProgressionSync = "ProgressionSync",
	EggPrompt = "EggPrompt",
	HatchEgg = "HatchEgg",
	HatchResult = "HatchResult",
	PetAction = "PetAction",
	PetSync = "PetSync",
	OfflineEarnings = "OfflineEarnings",
	LandCollectFX = "LandCollectFX",
	UpgradePet = "UpgradePet",
	RaceState = "RaceState",
	JoinRace = "JoinRace",
	TradeRequest = "TradeRequest",
	TradeAction = "TradeAction",
	TradeSync = "TradeSync",
	CompleteTutorial = "CompleteTutorial",
	PromptPurchase = "PromptPurchase",
	StoreFeedback = "StoreFeedback",
	ClaimDaily = "ClaimDaily",
	RedeemCode = "RedeemCode",
	RewardsSync = "RewardsSync",
	ServerAnnouncement = "ServerAnnouncement",
	UpdateSetting = "UpdateSetting",
	BossState = "BossState",
	BossHit = "BossHit",
	FaultLineFX = "FaultLineFX",
	FloodRaceState = "FloodRaceState",
	OverchargePrompt = "OverchargePrompt",
	ActivateOvercharge = "ActivateOvercharge",
	OverchargeFeedback = "OverchargeFeedback",
	FusePets = "FusePets",
	FeverState = "FeverState",
	ShaftFeedback = "ShaftFeedback",
	ArtifactUnlocked = "ArtifactUnlocked",
	SendDistress = "SendDistress",
	RescuePlayer = "RescuePlayer",
	DistressSync = "DistressSync",
	DropPartyFX = "DropPartyFX",
}

----------------------------------------------------------------------
-- Lookup helpers
----------------------------------------------------------------------
function Config.GetShovel(level: number): ShovelTier
	return Config.Shovels[math.clamp(math.floor(level), 1, #Config.Shovels)]
end
function Config.GetBackpack(level: number): BackpackTier
	local lv = math.floor(level)
	if lv <= 0 then
		return Config.StarterBackpack
	end
	return Config.Backpacks[math.clamp(lv, 1, #Config.Backpacks)]
end
function Config.GetDiamondItem(id: string): DiamondItemDef?
	for _, item in Config.DiamondShop do
		if item.Id == id then
			return item
		end
	end
	return nil
end
function Config.GetJetpack(level: number): JetpackTier
	return Config.Jetpacks[math.clamp(math.floor(level), 1, #Config.Jetpacks)]
end
function Config.GetMultiplier(level: number): MultiplierTier
	return Config.Multipliers[math.clamp(math.floor(level), 1, #Config.Multipliers)]
end
function Config.GetSpeedBoots(level: number): SpeedBootTier
	return Config.SpeedBoots[math.clamp(math.floor(level), 1, #Config.SpeedBoots)]
end
function Config.GetDigGloves(level: number): DigGloveTier
	return Config.DigGloves[math.clamp(math.floor(level), 1, #Config.DigGloves)]
end
function Config.GetLuckyUpgrade(level: number): LuckyTier
	return Config.LuckyUpgrades[math.clamp(math.floor(level), 1, #Config.LuckyUpgrades)]
end
function Config.GetBoostItem(id: string): BoostItemDef?
	for _, b in Config.BoostItems do
		if b.Id == id then
			return b
		end
	end
	return nil
end
function Config.GetWorld(worldId: number): WorldDef
	return Config.Worlds[math.clamp(math.floor(worldId), 1, #Config.Worlds)]
end
function Config.GetShovelSkin(skinId: string): ShovelSkinDef
	for _, skin in Config.ShovelSkins do
		if skin.Id == skinId then
			return skin
		end
	end
	return Config.ShovelSkins[1]
end
function Config.GetJetpackSkin(skinId: string): JetpackSkinDef
	for _, skin in Config.JetpackSkins do
		if skin.Id == skinId then
			return skin
		end
	end
	return Config.JetpackSkins[1]
end
function Config.GetSpecialEvent(key: string): SpecialEventDef
	return Config.SpecialEvents[key] or Config.SpecialEvents.Normal
end
function Config.GetPet(petId: string): PetDef?
	return Config.Pets[petId]
end
function Config.GetEgg(eggId: string): EggDef?
	for _, egg in Config.Eggs do
		if egg.Id == eggId then
			return egg
		end
	end
	return nil
end
function Config.GetEggsForWorld(worldId: number): { EggDef }
	local w = math.clamp(math.floor(worldId), 1, #Config.Worlds)
	local out: { EggDef } = {}
	for _, egg in Config.Eggs do
		if egg.WorldId == w then
			table.insert(out, egg)
		end
	end
	return out
end
function Config.GetEggForWorld(worldId: number): EggDef
	local list = Config.GetEggsForWorld(worldId)
	return list[1] or Config.Eggs[1]
end
function Config.GetLayerForRow(row: number): MineLayer
	local index = math.clamp(math.ceil(row / Config.Mine.RowsPerLayer), 1, #Config.Layers)
	return Config.Layers[index]
end
function Config.GetShovelForLayer(layerIndex: number, worldId: number?): ShovelTier?
	local w = worldId or 1
	for _, shovel in Config.Shovels do
		if shovel.WorldId == w and shovel.UnlocksLayer >= layerIndex then
			return shovel
		end
	end
	for _, shovel in Config.Shovels do
		if shovel.UnlocksLayer >= layerIndex then
			return shovel
		end
	end
	return nil
end
function Config.GetFirstShovelForWorld(worldId: number): ShovelTier
	local w = math.clamp(math.floor(worldId), 1, #Config.Worlds)
	for _, shovel in Config.Shovels do
		if shovel.WorldId == w then
			return shovel
		end
	end
	return Config.Shovels[1]
end

return Config
