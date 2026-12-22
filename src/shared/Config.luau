--!strict
-- Shared game configuration for Dig & Flood Simulator (Update 4A).
-- 20 Cash-Unlockable Islands, 12 Shovels, 10 Backpacks, 8 Balanced Jetpacks,
-- Expanded Upgrades (Cash Mult, Speed Boots, Dig Gloves, Lucky Luck), Boosts Shop,
-- 10 Shovel & 10 Jetpack Skins, 6 Eggs, 21 Species Pets (nerfed AFK/offline), SFX only.

export type ShovelTier = {
	Level: number,
	Name: string,
	Price: number,
	Damage: number,
	UnlocksLayer: number,
	Color: Color3,
}

export type BackpackTier = {
	Level: number,
	Name: string,
	Price: number,
	Capacity: number,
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
	Weight: number, -- Base backpack space weight on Island 1
	Color: Color3,
	Material: Enum.Material,
}

export type WorldDef = {
	Id: number,
	Name: string,
	Origin: Vector3,
	ValueMult: number,
	CashCost: number,
	SafeZoneSize: number,
	GroundColor: Color3,
	GroundMaterial: Enum.Material,
	WalkwayColor: Color3,
	WallColor: Color3,
	AccentColor: Color3,
	DecorType: string,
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

export type PlaytimeRewardDef = { Index: number, Seconds: number, Label: string, Cash: number, BoostSeconds: number }
export type ChallengeTemplate = { Type: string, LabelFormat: string, BaseTarget: number, BaseReward: number }

export type PetDef = {
	Id: string,
	Name: string,
	Species: string,
	Rarity: string,
	CashPerSec: number,
	BodyColor: Color3,
	AccentColor: Color3,
	NeonGlow: boolean,
}

export type EggPoolEntry = { PetId: string, Weight: number }
export type EggDef = {
	Id: string,
	Name: string,
	Price: number,
	EggColor: Color3,
	AccentColor: Color3,
	Pool: { EggPoolEntry },
}

local Config = {}

----------------------------------------------------------------------
-- 12 Shovels
----------------------------------------------------------------------
Config.Shovels = {
	{ Level = 1, Name = "Wood Shovel", Price = 0, Damage = 1, UnlocksLayer = 1, Color = Color3.fromRGB(150, 105, 60) },
	{ Level = 2, Name = "Stone Shovel", Price = 15, Damage = 3, UnlocksLayer = 2, Color = Color3.fromRGB(130, 130, 138) },
	{ Level = 3, Name = "Iron Shovel", Price = 75, Damage = 8, UnlocksLayer = 3, Color = Color3.fromRGB(200, 205, 215) },
	{ Level = 4, Name = "Gold Shovel", Price = 250, Damage = 22, UnlocksLayer = 4, Color = Color3.fromRGB(255, 200, 40) },
	{ Level = 5, Name = "Laser Drill", Price = 900, Damage = 55, UnlocksLayer = 5, Color = Color3.fromRGB(255, 45, 95) },
	{ Level = 6, Name = "Crystal Breaker", Price = 3500, Damage = 115, UnlocksLayer = 6, Color = Color3.fromRGB(70, 225, 255) },
	{ Level = 7, Name = "Magma Auger", Price = 12000, Damage = 240, UnlocksLayer = 7, Color = Color3.fromRGB(255, 95, 25) },
	{ Level = 8, Name = "Void Excavator", Price = 45000, Damage = 520, UnlocksLayer = 8, Color = Color3.fromRGB(155, 55, 255) },
	{ Level = 9, Name = "Solar Cutter", Price = 160000, Damage = 1100, UnlocksLayer = 9, Color = Color3.fromRGB(255, 225, 70) },
	{ Level = 10, Name = "Plasma Bore", Price = 550000, Damage = 2400, UnlocksLayer = 10, Color = Color3.fromRGB(55, 245, 190) },
	{ Level = 11, Name = "Astral Lance", Price = 1800000, Damage = 5200, UnlocksLayer = 10, Color = Color3.fromRGB(130, 155, 255) },
	{ Level = 12, Name = "Omega Plasma Drill", Price = 6000000, Damage = 12000, UnlocksLayer = 10, Color = Color3.fromRGB(255, 65, 220) },
} :: { ShovelTier }

----------------------------------------------------------------------
-- 10 Backpacks (15 up to 4,000 capacity)
----------------------------------------------------------------------
Config.Backpacks = {
	{ Level = 1, Name = "Starter Sack", Price = 0, Capacity = 15, Color = Color3.fromRGB(145, 115, 80) },
	{ Level = 2, Name = "Mining Bag", Price = 35, Capacity = 35, Color = Color3.fromRGB(85, 195, 125) },
	{ Level = 3, Name = "Reinforced Pack", Price = 140, Capacity = 75, Color = Color3.fromRGB(65, 175, 255) },
	{ Level = 4, Name = "Titan Vault", Price = 450, Capacity = 150, Color = Color3.fromRGB(255, 190, 45) },
	{ Level = 5, Name = "Quantum Storage", Price = 1400, Capacity = 350, Color = Color3.fromRGB(195, 75, 255) },
	{ Level = 6, Name = "Crystal Container", Price = 4500, Capacity = 650, Color = Color3.fromRGB(70, 230, 255) },
	{ Level = 7, Name = "Magma Tank", Price = 16000, Capacity = 1100, Color = Color3.fromRGB(255, 95, 30) },
	{ Level = 8, Name = "Void Chamber", Price = 60000, Capacity = 1750, Color = Color3.fromRGB(125, 50, 220) },
	{ Level = 9, Name = "Astral Core", Price = 240000, Capacity = 2600, Color = Color3.fromRGB(120, 175, 255) },
	{ Level = 10, Name = "Omega Singularity", Price = 950000, Capacity = 4000, Color = Color3.fromRGB(255, 60, 180) },
} :: { BackpackTier }

----------------------------------------------------------------------
-- 8 Balanced Jetpacks (shortened tense flight durations: 1.6s .. 5.5s)
----------------------------------------------------------------------
Config.Jetpacks = {
	{ Level = 1, Name = "Starter Pack", Price = 0, MaxFuel = 1.6, UpwardSpeed = 52, GroundRechargeRate = 1.2, SafeZoneRechargeRate = 2.0, FlameColor = Color3.fromRGB(255, 130, 30), CoreColor = Color3.fromRGB(255, 240, 140), FrameColor = Color3.fromRGB(95, 102, 118), Description = "1.6s Fuel  •  Standard Lift" },
	{ Level = 2, Name = "Turbo Pack", Price = 60, MaxFuel = 2.1, UpwardSpeed = 58, GroundRechargeRate = 1.5, SafeZoneRechargeRate = 2.5, FlameColor = Color3.fromRGB(45, 195, 255), CoreColor = Color3.fromRGB(205, 248, 255), FrameColor = Color3.fromRGB(58, 92, 135), Description = "2.1s Fuel  •  Faster Lift" },
	{ Level = 3, Name = "Ion Thruster", Price = 240, MaxFuel = 2.6, UpwardSpeed = 64, GroundRechargeRate = 1.8, SafeZoneRechargeRate = 3.0, FlameColor = Color3.fromRGB(70, 235, 145), CoreColor = Color3.fromRGB(210, 255, 225), FrameColor = Color3.fromRGB(48, 95, 72), Description = "2.6s Fuel  •  Quick Charge" },
	{ Level = 4, Name = "Plasma Pack", Price = 950, MaxFuel = 3.1, UpwardSpeed = 70, GroundRechargeRate = 2.2, SafeZoneRechargeRate = 3.6, FlameColor = Color3.fromRGB(185, 65, 255), CoreColor = Color3.fromRGB(245, 195, 255), FrameColor = Color3.fromRGB(72, 42, 105), Description = "3.1s Fuel  •  High Thrust" },
	{ Level = 5, Name = "Quantum Jets", Price = 4000, MaxFuel = 3.7, UpwardSpeed = 76, GroundRechargeRate = 2.6, SafeZoneRechargeRate = 4.2, FlameColor = Color3.fromRGB(255, 85, 30), CoreColor = Color3.fromRGB(255, 230, 115), FrameColor = Color3.fromRGB(95, 38, 28), Description = "3.7s Fuel  •  Rapid Lift" },
	{ Level = 6, Name = "Solar Wings", Price = 18000, MaxFuel = 4.3, UpwardSpeed = 82, GroundRechargeRate = 3.0, SafeZoneRechargeRate = 4.8, FlameColor = Color3.fromRGB(255, 210, 45), CoreColor = Color3.fromRGB(255, 252, 200), FrameColor = Color3.fromRGB(130, 102, 32), Description = "4.3s Fuel  •  Solar Boost" },
	{ Level = 7, Name = "Astral Drive", Price = 80000, MaxFuel = 4.9, UpwardSpeed = 88, GroundRechargeRate = 3.5, SafeZoneRechargeRate = 5.5, FlameColor = Color3.fromRGB(115, 165, 255), CoreColor = Color3.fromRGB(235, 245, 255), FrameColor = Color3.fromRGB(42, 54, 105), Description = "4.9s Fuel  •  Astral Lift" },
	{ Level = 8, Name = "Omega Reactor", Price = 350000, MaxFuel = 5.5, UpwardSpeed = 96, GroundRechargeRate = 4.2, SafeZoneRechargeRate = 6.5, FlameColor = Color3.fromRGB(255, 45, 130), CoreColor = Color3.fromRGB(255, 235, 150), FrameColor = Color3.fromRGB(32, 24, 42), Description = "5.5s Fuel  •  Max Lift" },
} :: { JetpackTier }

----------------------------------------------------------------------
-- Expanded Upgrades (Cash Mult x10, Speed x8, Dig Gloves x8, Lucky Luck x6)
----------------------------------------------------------------------
Config.Multipliers = {
	{ Level = 1, Name = "1x Cash (Base)", Price = 0, Multiplier = 1.0, Color = Color3.fromRGB(115, 130, 150) },
	{ Level = 2, Name = "1.25x Cash", Price = 50, Multiplier = 1.25, Color = Color3.fromRGB(80, 210, 125) },
	{ Level = 3, Name = "1.6x Cash", Price = 180, Multiplier = 1.6, Color = Color3.fromRGB(55, 195, 255) },
	{ Level = 4, Name = "2.0x Cash", Price = 550, Multiplier = 2.0, Color = Color3.fromRGB(255, 200, 45) },
	{ Level = 5, Name = "2.5x Cash", Price = 1600, Multiplier = 2.5, Color = Color3.fromRGB(255, 120, 45) },
	{ Level = 6, Name = "3.2x Cash", Price = 5000, Multiplier = 3.2, Color = Color3.fromRGB(190, 75, 255) },
	{ Level = 7, Name = "4.0x Cash", Price = 18000, Multiplier = 4.0, Color = Color3.fromRGB(70, 235, 210) },
	{ Level = 8, Name = "5.0x Cash", Price = 65000, Multiplier = 5.0, Color = Color3.fromRGB(255, 75, 145) },
	{ Level = 9, Name = "6.5x Cash", Price = 240000, Multiplier = 6.5, Color = Color3.fromRGB(125, 165, 255) },
	{ Level = 10, Name = "8.0x Cash", Price = 900000, Multiplier = 8.0, Color = Color3.fromRGB(255, 220, 70) },
} :: { MultiplierTier }

Config.SpeedBoots = {
	{ Level = 1, Name = "Starter Boots", Price = 0, WalkSpeed = 16, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Sprint Boots", Price = 40, WalkSpeed = 19, Color = Color3.fromRGB(90, 220, 130) },
	{ Level = 3, Name = "Runner Boots", Price = 150, WalkSpeed = 22, Color = Color3.fromRGB(60, 190, 255) },
	{ Level = 4, Name = "Turbo Boots", Price = 500, WalkSpeed = 25, Color = Color3.fromRGB(255, 185, 40) },
	{ Level = 5, Name = "Plasma Boots", Price = 1800, WalkSpeed = 28, Color = Color3.fromRGB(185, 75, 255) },
	{ Level = 6, Name = "Solar Boots", Price = 6500, WalkSpeed = 31, Color = Color3.fromRGB(255, 105, 35) },
	{ Level = 7, Name = "Astral Boots", Price = 24000, WalkSpeed = 34, Color = Color3.fromRGB(95, 235, 255) },
	{ Level = 8, Name = "Omega Boots", Price = 90000, WalkSpeed = 38, Color = Color3.fromRGB(255, 65, 180) },
} :: { SpeedBootTier }

Config.DigGloves = {
	{ Level = 1, Name = "Bare Hands", Price = 0, SpeedMult = 1.0, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Leather Gloves", Price = 60, SpeedMult = 1.15, Color = Color3.fromRGB(165, 110, 65) },
	{ Level = 3, Name = "Iron Grips", Price = 220, SpeedMult = 1.3, Color = Color3.fromRGB(190, 200, 215) },
	{ Level = 4, Name = "Hydraulic Gloves", Price = 800, SpeedMult = 1.5, Color = Color3.fromRGB(65, 195, 255) },
	{ Level = 5, Name = "Crystal Gauntlets", Price = 3000, SpeedMult = 1.75, Color = Color3.fromRGB(95, 235, 255) },
	{ Level = 6, Name = "Magma Gauntlets", Price = 12000, SpeedMult = 2.0, Color = Color3.fromRGB(255, 95, 30) },
	{ Level = 7, Name = "Void Claws", Price = 48000, SpeedMult = 2.3, Color = Color3.fromRGB(175, 65, 255) },
	{ Level = 8, Name = "Omega Cyberhands", Price = 180000, SpeedMult = 2.7, Color = Color3.fromRGB(255, 65, 185) },
} :: { DigGloveTier }

Config.LuckyUpgrades = {
	{ Level = 1, Name = "Base Luck", Price = 0, BonusMult = 1.0, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Clover Charm (+25%)", Price = 120, BonusMult = 1.25, Color = Color3.fromRGB(75, 220, 120) },
	{ Level = 3, Name = "Golden Horseshoe (+55%)", Price = 600, BonusMult = 1.55, Color = Color3.fromRGB(255, 205, 45) },
	{ Level = 4, Name = "Crystal Dice (+90%)", Price = 2800, BonusMult = 1.9, Color = Color3.fromRGB(75, 220, 255) },
	{ Level = 5, Name = "Astral Fortune (+135%)", Price = 14000, BonusMult = 2.35, Color = Color3.fromRGB(190, 80, 255) },
	{ Level = 6, Name = "Omega Jackpot (+200%)", Price = 65000, BonusMult = 3.0, Color = Color3.fromRGB(255, 65, 165) },
} :: { LuckyTier }

----------------------------------------------------------------------
-- Boosts / Gear Shop (Consumable Buffs)
----------------------------------------------------------------------
Config.BoostItems = {
	{ Id = "Cash2x_3m", Name = "2x Cash Boost (3m)", Description = "Double sell payouts for 3 minutes", Price = 250, Color = Color3.fromRGB(255, 205, 45) },
	{ Id = "DigSpeed2x_3m", Name = "2x Dig Speed (3m)", Description = "Swing twice as fast for 3 minutes", Price = 200, Color = Color3.fromRGB(65, 210, 255) },
	{ Id = "FloodShield", Name = "Flood Shield (1 Round)", Description = "Saves 50% of Backpack if washed away", Price = 150, Color = Color3.fromRGB(70, 235, 145) },
} :: { BoostItemDef }

----------------------------------------------------------------------
-- 10 Deep Mine Layers (50 Rows Deep — Varied Ores & Tough Gold/Rare Layers)
----------------------------------------------------------------------
Config.Layers = {
	{ Index = 1, Name = "Dirt", HP = 2, Value = 2, Weight = 1, Color = Color3.fromRGB(120, 80, 45), Material = Enum.Material.Ground },
	{ Index = 2, Name = "Copper", HP = 6, Value = 8, Weight = 2, Color = Color3.fromRGB(200, 110, 60), Material = Enum.Material.CorrodedMetal },
	{ Index = 3, Name = "Silver", HP = 18, Value = 25, Weight = 3, Color = Color3.fromRGB(190, 195, 205), Material = Enum.Material.Metal },
	{ Index = 4, Name = "Gold", HP = 120, Value = 85, Weight = 5, Color = Color3.fromRGB(255, 195, 35), Material = Enum.Material.Foil },
	{ Index = 5, Name = "Diamond", HP = 175, Value = 230, Weight = 8, Color = Color3.fromRGB(90, 230, 255), Material = Enum.Material.Ice },
	{ Index = 6, Name = "Emerald", HP = 280, Value = 520, Weight = 12, Color = Color3.fromRGB(55, 220, 115), Material = Enum.Material.Glass },
	{ Index = 7, Name = "Ruby", HP = 450, Value = 1150, Weight = 18, Color = Color3.fromRGB(235, 45, 75), Material = Enum.Material.Glass },
	{ Index = 8, Name = "Obsidian", HP = 780, Value = 2500, Weight = 26, Color = Color3.fromRGB(72, 42, 115), Material = Enum.Material.Basalt },
	{ Index = 9, Name = "Mythril", HP = 1400, Value = 5400, Weight = 38, Color = Color3.fromRGB(115, 165, 255), Material = Enum.Material.Neon },
	{ Index = 10, Name = "Omega Core", HP = 2600, Value = 12000, Weight = 55, Color = Color3.fromRGB(255, 65, 215), Material = Enum.Material.Neon },
} :: { MineLayer }

-- Smooth Backpack Space Weight multiplier across Islands 1..40
function Config.GetIslandWeightMult(worldId: number): number
	local w = math.clamp(math.floor(worldId), 1, 40)
	if w == 1 then
		return 1
	end
	return math.pow(1.22, w - 1)
end

-- Logical Backpack Space Weight for a block given its Island (1..40) and Depth Layer (1..10)
function Config.GetBlockWeight(worldId: number, layerIndex: number): number
	local idx = math.clamp(math.floor(layerIndex), 1, #Config.Layers)
	local baseWeight = Config.Layers[idx].Weight
	return math.max(1, math.round(baseWeight * Config.GetIslandWeightMult(worldId)))
end

----------------------------------------------------------------------
-- 20 Distinct Large Enclosed Islands (Cash-Only Unlocks — NO Rebirth Required!)
----------------------------------------------------------------------
local function worldOrigin(id: number): Vector3
	local idx = id - 1
	local col = idx % 5
	local row = math.floor(idx / 5)
	return Vector3.new(col * 760, 0, row * 760)
end

Config.Worlds = {
	{ Id = 1, Name = "Classic Mine", Origin = worldOrigin(1), ValueMult = 1, CashCost = 0, SafeZoneSize = 360, GroundColor = Color3.fromRGB(92, 158, 72), GroundMaterial = Enum.Material.Grass, WalkwayColor = Color3.fromRGB(155, 160, 168), WallColor = Color3.fromRGB(78, 72, 66), AccentColor = Color3.fromRGB(65, 225, 115), DecorType = "Tree" },
	{ Id = 2, Name = "Mossy Caverns", Origin = worldOrigin(2), ValueMult = 2, CashCost = 400, SafeZoneSize = 320, GroundColor = Color3.fromRGB(65, 118, 68), GroundMaterial = Enum.Material.LeafyGrass, WalkwayColor = Color3.fromRGB(115, 130, 115), WallColor = Color3.fromRGB(54, 72, 52), AccentColor = Color3.fromRGB(105, 235, 110), DecorType = "Tree" },
	{ Id = 3, Name = "Sandstone Quarry", Origin = worldOrigin(3), ValueMult = 3.5, CashCost = 1200, SafeZoneSize = 320, GroundColor = Color3.fromRGB(215, 178, 115), GroundMaterial = Enum.Material.Sand, WalkwayColor = Color3.fromRGB(185, 155, 105), WallColor = Color3.fromRGB(145, 105, 62), AccentColor = Color3.fromRGB(255, 200, 70), DecorType = "Pillar" },
	{ Id = 4, Name = "Crystal Cavern", Origin = worldOrigin(4), ValueMult = 6, CashCost = 3500, SafeZoneSize = 320, GroundColor = Color3.fromRGB(48, 38, 86), GroundMaterial = Enum.Material.Slate, WalkwayColor = Color3.fromRGB(78, 65, 128), WallColor = Color3.fromRGB(52, 40, 95), AccentColor = Color3.fromRGB(80, 230, 255), DecorType = "Crystal" },
	{ Id = 5, Name = "Frozen Tundra", Origin = worldOrigin(5), ValueMult = 10, CashCost = 9000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(195, 228, 245), GroundMaterial = Enum.Material.Snow, WalkwayColor = Color3.fromRGB(150, 200, 230), WallColor = Color3.fromRGB(95, 145, 185), AccentColor = Color3.fromRGB(130, 240, 255), DecorType = "Crystal" },
	{ Id = 6, Name = "Magma Core", Origin = worldOrigin(6), ValueMult = 16, CashCost = 22000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(36, 26, 30), GroundMaterial = Enum.Material.Basalt, WalkwayColor = Color3.fromRGB(62, 38, 36), WallColor = Color3.fromRGB(50, 24, 22), AccentColor = Color3.fromRGB(255, 95, 30), DecorType = "Magma" },
	{ Id = 7, Name = "Emerald Jungle", Origin = worldOrigin(7), ValueMult = 24, CashCost = 50000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(35, 125, 68), GroundMaterial = Enum.Material.Grass, WalkwayColor = Color3.fromRGB(85, 125, 95), WallColor = Color3.fromRGB(35, 78, 48), AccentColor = Color3.fromRGB(55, 255, 140), DecorType = "Tree" },
	{ Id = 8, Name = "Neon Cyber", Origin = worldOrigin(8), ValueMult = 36, CashCost = 110000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(22, 26, 42), GroundMaterial = Enum.Material.Metal, WalkwayColor = Color3.fromRGB(35, 42, 68), WallColor = Color3.fromRGB(26, 30, 52), AccentColor = Color3.fromRGB(40, 235, 255), DecorType = "Crystal" },
	{ Id = 9, Name = "Toxic Swamp", Origin = worldOrigin(9), ValueMult = 55, CashCost = 240000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(56, 78, 44), GroundMaterial = Enum.Material.Mud, WalkwayColor = Color3.fromRGB(74, 92, 58), WallColor = Color3.fromRGB(42, 58, 34), AccentColor = Color3.fromRGB(145, 255, 45), DecorType = "Magma" },
	{ Id = 10, Name = "Obsidian Abyss", Origin = worldOrigin(10), ValueMult = 80, CashCost = 500000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(26, 20, 38), GroundMaterial = Enum.Material.Basalt, WalkwayColor = Color3.fromRGB(48, 36, 68), WallColor = Color3.fromRGB(32, 22, 48), AccentColor = Color3.fromRGB(175, 65, 255), DecorType = "Crystal" },
	{ Id = 11, Name = "Golden Temple", Origin = worldOrigin(11), ValueMult = 120, CashCost = 1000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(195, 165, 82), GroundMaterial = Enum.Material.Sandstone, WalkwayColor = Color3.fromRGB(225, 195, 105), WallColor = Color3.fromRGB(140, 112, 42), AccentColor = Color3.fromRGB(255, 215, 55), DecorType = "Pillar" },
	{ Id = 12, Name = "Coral Reef", Origin = worldOrigin(12), ValueMult = 180, CashCost = 2200000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(45, 138, 165), GroundMaterial = Enum.Material.Sand, WalkwayColor = Color3.fromRGB(75, 165, 185), WallColor = Color3.fromRGB(32, 95, 125), AccentColor = Color3.fromRGB(255, 115, 155), DecorType = "Crystal" },
	{ Id = 13, Name = "Amethyst Peaks", Origin = worldOrigin(13), ValueMult = 260, CashCost = 4800000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(72, 42, 110), GroundMaterial = Enum.Material.Slate, WalkwayColor = Color3.fromRGB(108, 68, 155), WallColor = Color3.fromRGB(58, 32, 92), AccentColor = Color3.fromRGB(215, 110, 255), DecorType = "Crystal" },
	{ Id = 14, Name = "Solar Forge", Origin = worldOrigin(14), ValueMult = 380, CashCost = 10000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(85, 42, 24), GroundMaterial = Enum.Material.Rock, WalkwayColor = Color3.fromRGB(130, 72, 35), WallColor = Color3.fromRGB(70, 32, 18), AccentColor = Color3.fromRGB(255, 190, 40), DecorType = "Magma" },
	{ Id = 15, Name = "Void Rift", Origin = worldOrigin(15), ValueMult = 550, CashCost = 22000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(18, 14, 30), GroundMaterial = Enum.Material.SmoothPlastic, WalkwayColor = Color3.fromRGB(36, 26, 62), WallColor = Color3.fromRGB(22, 16, 40), AccentColor = Color3.fromRGB(155, 55, 255), DecorType = "Crystal" },
	{ Id = 16, Name = "Candy Crater", Origin = worldOrigin(16), ValueMult = 800, CashCost = 50000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(240, 155, 200), GroundMaterial = Enum.Material.SmoothPlastic, WalkwayColor = Color3.fromRGB(255, 210, 230), WallColor = Color3.fromRGB(205, 105, 155), AccentColor = Color3.fromRGB(255, 95, 185), DecorType = "Pillar" },
	{ Id = 17, Name = "Ancient Ruins", Origin = worldOrigin(17), ValueMult = 1200, CashCost = 110000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(110, 108, 95), GroundMaterial = Enum.Material.Cobblestone, WalkwayColor = Color3.fromRGB(145, 140, 125), WallColor = Color3.fromRGB(85, 82, 72), AccentColor = Color3.fromRGB(85, 235, 195), DecorType = "Pillar" },
	{ Id = 18, Name = "Plasma Core", Origin = worldOrigin(18), ValueMult = 1800, CashCost = 250000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(24, 42, 62), GroundMaterial = Enum.Material.Metal, WalkwayColor = Color3.fromRGB(38, 68, 95), WallColor = Color3.fromRGB(20, 36, 56), AccentColor = Color3.fromRGB(55, 255, 215), DecorType = "Magma" },
	{ Id = 19, Name = "Astral Realm", Origin = worldOrigin(19), ValueMult = 2800, CashCost = 600000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(28, 34, 78), GroundMaterial = Enum.Material.Granite, WalkwayColor = Color3.fromRGB(48, 58, 118), WallColor = Color3.fromRGB(22, 28, 68), AccentColor = Color3.fromRGB(145, 185, 255), DecorType = "Crystal" },
	{ Id = 20, Name = "Omega Dimension", Origin = worldOrigin(20), ValueMult = 4500, CashCost = 1500000000, SafeZoneSize = 320, GroundColor = Color3.fromRGB(24, 14, 34), GroundMaterial = Enum.Material.Basalt, WalkwayColor = Color3.fromRGB(52, 24, 68), WallColor = Color3.fromRGB(32, 14, 48), AccentColor = Color3.fromRGB(255, 55, 195), DecorType = "Magma" },
} :: { WorldDef }

----------------------------------------------------------------------
-- Rebirth System
----------------------------------------------------------------------
Config.Rebirth = { MultiplierPerRebirth = 0.5 }

function Config.GetRebirthCost(currentRebirths: number): number
	local r = math.max(0, math.floor(currentRebirths))
	if r == 0 then
		return 2500
	elseif r == 1 then
		return 10000
	elseif r == 2 then
		return 35000
	end
	return math.round(35000 * (2.6 ^ (r - 2)))
end

----------------------------------------------------------------------
-- Periodic Special Flood Events
----------------------------------------------------------------------
Config.SpecialEvents = {
	Normal = { Key = "Normal", Title = "STANDARD ROUND", Subtitle = "Mine deep and escape the flood!", WaterColor = Color3.fromRGB(0, 175, 255), ValueMult = 1.0, DigSpeedMult = 1.0, RiseSpeedMult = 1.0, DigDuration = 60, LuckyChance = 0.03 },
	GoldRush = { Key = "GoldRush", Title = "GOLD RUSH FLOOD!", Subtitle = "2x Block Values & Extra Lucky Blocks!", WaterColor = Color3.fromRGB(255, 200, 35), ValueMult = 2.0, DigSpeedMult = 1.0, RiseSpeedMult = 1.0, DigDuration = 60, LuckyChance = 0.10 },
	LavaSurge = { Key = "LavaSurge", Title = "LAVA SURGE!", Subtitle = "2.5x Block Values — Lava Rises 25% Faster!", WaterColor = Color3.fromRGB(255, 60, 15), ValueMult = 2.5, DigSpeedMult = 1.0, RiseSpeedMult = 1.25, DigDuration = 60, LuckyChance = 0.05 },
	MegaFrenzy = { Key = "MegaFrenzy", Title = "MEGA DIG FRENZY!", Subtitle = "Longer Dig Phase, 1.5x Dig Speed & Bonus Lucky Blocks!", WaterColor = Color3.fromRGB(165, 70, 255), ValueMult = 1.25, DigSpeedMult = 1.5, RiseSpeedMult = 1.0, DigDuration = 80, LuckyChance = 0.10 },
} :: { [string]: SpecialEventDef }

Config.SpecialEventCycle = { "GoldRush", "LavaSurge", "MegaFrenzy" }

----------------------------------------------------------------------
-- 10 Shovel Skins & 10 Jetpack Skins
----------------------------------------------------------------------
Config.ShovelSkins = {
	{ Id = "Classic", Name = "Classic", Price = 0, RebirthReq = 0, PrimaryColor = Color3.fromRGB(180, 180, 185), AccentColor = Color3.fromRGB(220, 220, 225), HandleColor = Color3.fromRGB(110, 75, 45), Material = Enum.Material.Metal, NeonAccent = false },
	{ Id = "NeonCyber", Name = "Neon Cyber", Price = 200, RebirthReq = 0, PrimaryColor = Color3.fromRGB(30, 220, 255), AccentColor = Color3.fromRGB(140, 250, 255), HandleColor = Color3.fromRGB(22, 28, 42), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Emerald", Name = "Emerald Glow", Price = 450, RebirthReq = 0, PrimaryColor = Color3.fromRGB(45, 230, 120), AccentColor = Color3.fromRGB(170, 255, 195), HandleColor = Color3.fromRGB(26, 48, 34), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Magma", Name = "Magma Forge", Price = 900, RebirthReq = 0, PrimaryColor = Color3.fromRGB(255, 85, 20), AccentColor = Color3.fromRGB(255, 210, 50), HandleColor = Color3.fromRGB(36, 22, 22), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Frost", Name = "Frost Crystal", Price = 2000, RebirthReq = 1, PrimaryColor = Color3.fromRGB(130, 235, 255), AccentColor = Color3.fromRGB(230, 250, 255), HandleColor = Color3.fromRGB(60, 105, 145), Material = Enum.Material.Ice, NeonAccent = true },
	{ Id = "ToxicAcid", Name = "Toxic Acid", Price = 4000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(155, 255, 45), AccentColor = Color3.fromRGB(225, 255, 150), HandleColor = Color3.fromRGB(32, 42, 26), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "SakuraNeon", Name = "Sakura Neon", Price = 6500, RebirthReq = 0, PrimaryColor = Color3.fromRGB(255, 115, 195), AccentColor = Color3.fromRGB(255, 215, 240), HandleColor = Color3.fromRGB(68, 32, 56), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "SolarGold", Name = "Solar Gold", Price = 12000, RebirthReq = 2, PrimaryColor = Color3.fromRGB(255, 210, 45), AccentColor = Color3.fromRGB(255, 248, 175), HandleColor = Color3.fromRGB(68, 52, 20), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Galaxy", Name = "Galaxy Star", Price = 25000, RebirthReq = 3, PrimaryColor = Color3.fromRGB(165, 55, 255), AccentColor = Color3.fromRGB(255, 95, 215), HandleColor = Color3.fromRGB(20, 16, 38), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "OmegaVoid", Name = "Omega Void", Price = 75000, RebirthReq = 5, PrimaryColor = Color3.fromRGB(255, 45, 125), AccentColor = Color3.fromRGB(85, 245, 255), HandleColor = Color3.fromRGB(16, 12, 24), Material = Enum.Material.Neon, NeonAccent = true },
} :: { ShovelSkinDef }

Config.JetpackSkins = {
	{ Id = "Classic", Name = "Classic", Price = 0, RebirthReq = 0, FlameColor = Color3.fromRGB(255, 130, 30), CoreColor = Color3.fromRGB(255, 240, 140), FrameColor = Color3.fromRGB(95, 102, 118) },
	{ Id = "EmeraldFlame", Name = "Emerald Flame", Price = 250, RebirthReq = 0, FlameColor = Color3.fromRGB(40, 235, 115), CoreColor = Color3.fromRGB(190, 255, 210), FrameColor = Color3.fromRGB(32, 85, 52) },
	{ Id = "CyberBlue", Name = "Cyber Pulse", Price = 550, RebirthReq = 0, FlameColor = Color3.fromRGB(40, 205, 255), CoreColor = Color3.fromRGB(210, 250, 255), FrameColor = Color3.fromRGB(28, 52, 92) },
	{ Id = "PlasmaViolet", Name = "Plasma Violet", Price = 1000, RebirthReq = 0, FlameColor = Color3.fromRGB(185, 55, 255), CoreColor = Color3.fromRGB(250, 185, 255), FrameColor = Color3.fromRGB(62, 30, 95) },
	{ Id = "FrostNova", Name = "Frost Nova", Price = 2500, RebirthReq = 1, FlameColor = Color3.fromRGB(85, 225, 255), CoreColor = Color3.fromRGB(240, 252, 255), FrameColor = Color3.fromRGB(85, 135, 175) },
	{ Id = "ToxicJet", Name = "Toxic Flare", Price = 4800, RebirthReq = 0, FlameColor = Color3.fromRGB(150, 255, 45), CoreColor = Color3.fromRGB(230, 255, 165), FrameColor = Color3.fromRGB(48, 68, 32) },
	{ Id = "SakuraJet", Name = "Sakura Boost", Price = 7500, RebirthReq = 0, FlameColor = Color3.fromRGB(255, 105, 195), CoreColor = Color3.fromRGB(255, 225, 245), FrameColor = Color3.fromRGB(95, 42, 74) },
	{ Id = "InfernoJet", Name = "Inferno Core", Price = 14000, RebirthReq = 2, FlameColor = Color3.fromRGB(255, 65, 20), CoreColor = Color3.fromRGB(255, 220, 65), FrameColor = Color3.fromRGB(78, 26, 22) },
	{ Id = "VoidGold", Name = "Void Gold", Price = 30000, RebirthReq = 3, FlameColor = Color3.fromRGB(255, 200, 35), CoreColor = Color3.fromRGB(255, 250, 180), FrameColor = Color3.fromRGB(36, 30, 22) },
	{ Id = "OmegaPrism", Name = "Omega Prism", Price = 85000, RebirthReq = 5, FlameColor = Color3.fromRGB(255, 45, 155), CoreColor = Color3.fromRGB(100, 250, 255), FrameColor = Color3.fromRGB(22, 18, 36) },
} :: { JetpackSkinDef }

----------------------------------------------------------------------
-- Playtime Rewards & Challenges
----------------------------------------------------------------------
Config.PlaytimeRewards = {
	{ Index = 1, Seconds = 120, Label = "2m", Cash = 100, BoostSeconds = 0 },
	{ Index = 2, Seconds = 300, Label = "5m", Cash = 300, BoostSeconds = 0 },
	{ Index = 3, Seconds = 600, Label = "10m", Cash = 750, BoostSeconds = 60 },
	{ Index = 4, Seconds = 900, Label = "15m", Cash = 1800, BoostSeconds = 0 },
	{ Index = 5, Seconds = 1500, Label = "25m", Cash = 4500, BoostSeconds = 120 },
	{ Index = 6, Seconds = 2400, Label = "40m", Cash = 12000, BoostSeconds = 180 },
} :: { PlaytimeRewardDef }

Config.ChallengePool = {
	{ Type = "DigBlocks", LabelFormat = "Dig %d Blocks", BaseTarget = 40, BaseReward = 150 },
	{ Type = "SurviveFloods", LabelFormat = "Survive %d Floods", BaseTarget = 2, BaseReward = 250 },
	{ Type = "SellCash", LabelFormat = "Sell $%d Worth of Ore", BaseTarget = 500, BaseReward = 300 },
	{ Type = "LuckyBlocks", LabelFormat = "Break %d Lucky Blocks", BaseTarget = 2, BaseReward = 400 },
} :: { ChallengeTemplate }

----------------------------------------------------------------------
-- 6 Eggs & 21 Species Pets (Nerfed AFK/Offline Income for Active-Dig Balance)
----------------------------------------------------------------------
Config.RarityColors = {
	Common = Color3.fromRGB(185, 195, 210),
	Uncommon = Color3.fromRGB(75, 220, 125),
	Rare = Color3.fromRGB(65, 180, 255),
	Epic = Color3.fromRGB(185, 75, 255),
	Legendary = Color3.fromRGB(255, 205, 45),
	Mythic = Color3.fromRGB(255, 55, 115),
} :: { [string]: Color3 }

Config.Pets = {
	-- Basic Egg
	Mole = { Id = "Mole", Name = "Mole", Species = "Mole", Rarity = "Common", CashPerSec = 1, BodyColor = Color3.fromRGB(130, 92, 62), AccentColor = Color3.fromRGB(235, 185, 165), NeonGlow = false },
	Crab = { Id = "Crab", Name = "Crab", Species = "Crab", Rarity = "Common", CashPerSec = 2, BodyColor = Color3.fromRGB(230, 80, 60), AccentColor = Color3.fromRGB(255, 165, 120), NeonGlow = false },
	Fox = { Id = "Fox", Name = "Fox", Species = "Fox", Rarity = "Uncommon", CashPerSec = 3, BodyColor = Color3.fromRGB(240, 125, 40), AccentColor = Color3.fromRGB(250, 245, 235), NeonGlow = false },
	GoldenMole = { Id = "GoldenMole", Name = "Golden Mole", Species = "Mole", Rarity = "Rare", CashPerSec = 6, BodyColor = Color3.fromRGB(255, 205, 45), AccentColor = Color3.fromRGB(255, 245, 155), NeonGlow = true },
	-- Forest Egg
	MossTurtle = { Id = "MossTurtle", Name = "Moss Turtle", Species = "Turtle", Rarity = "Common", CashPerSec = 4, BodyColor = Color3.fromRGB(70, 165, 85), AccentColor = Color3.fromRGB(140, 220, 110), NeonGlow = false },
	JungleParrot = { Id = "JungleParrot", Name = "Jungle Parrot", Species = "Bird", Rarity = "Uncommon", CashPerSec = 7, BodyColor = Color3.fromRGB(245, 65, 75), AccentColor = Color3.fromRGB(255, 215, 50), NeonGlow = false },
	EmeraldBear = { Id = "EmeraldBear", Name = "Emerald Bear", Species = "Golem", Rarity = "Rare", CashPerSec = 12, BodyColor = Color3.fromRGB(45, 195, 110), AccentColor = Color3.fromRGB(145, 255, 180), NeonGlow = true },
	-- Crystal Egg
	CrystalGolem = { Id = "CrystalGolem", Name = "Crystal Golem", Species = "Golem", Rarity = "Rare", CashPerSec = 14, BodyColor = Color3.fromRGB(75, 215, 255), AccentColor = Color3.fromRGB(180, 110, 255), NeonGlow = true },
	FrostOwl = { Id = "FrostOwl", Name = "Frost Owl", Species = "Bird", Rarity = "Epic", CashPerSec = 24, BodyColor = Color3.fromRGB(165, 235, 255), AccentColor = Color3.fromRGB(240, 250, 255), NeonGlow = true },
	PrismDragon = { Id = "PrismDragon", Name = "Prism Dragon", Species = "Dragon", Rarity = "Legendary", CashPerSec = 42, BodyColor = Color3.fromRGB(95, 240, 255), AccentColor = Color3.fromRGB(255, 85, 220), NeonGlow = true },
	-- Magma Egg
	LavaSlime = { Id = "LavaSlime", Name = "Lava Slime", Species = "Slime", Rarity = "Epic", CashPerSec = 32, BodyColor = Color3.fromRGB(255, 95, 25), AccentColor = Color3.fromRGB(255, 225, 65), NeonGlow = true },
	MagmaHound = { Id = "MagmaHound", Name = "Magma Hound", Species = "Fox", Rarity = "Legendary", CashPerSec = 55, BodyColor = Color3.fromRGB(45, 24, 28), AccentColor = Color3.fromRGB(255, 70, 25), NeonGlow = true },
	InfernoPhoenix = { Id = "InfernoPhoenix", Name = "Inferno Phoenix", Species = "Dragon", Rarity = "Mythic", CashPerSec = 95, BodyColor = Color3.fromRGB(255, 50, 80), AccentColor = Color3.fromRGB(255, 225, 60), NeonGlow = true },
	-- Void Egg
	VoidBat = { Id = "VoidBat", Name = "Void Bat", Species = "Dragon", Rarity = "Epic", CashPerSec = 48, BodyColor = Color3.fromRGB(68, 38, 115), AccentColor = Color3.fromRGB(185, 95, 255), NeonGlow = true },
	ShadowPanther = { Id = "ShadowPanther", Name = "Shadow Panther", Species = "Fox", Rarity = "Legendary", CashPerSec = 78, BodyColor = Color3.fromRGB(28, 22, 42), AccentColor = Color3.fromRGB(155, 75, 255), NeonGlow = true },
	AbyssalKraken = { Id = "AbyssalKraken", Name = "Abyssal Kraken", Species = "Crab", Rarity = "Mythic", CashPerSec = 135, BodyColor = Color3.fromRGB(45, 25, 95), AccentColor = Color3.fromRGB(65, 235, 255), NeonGlow = true },
	-- Omega Egg
	StarJelly = { Id = "StarJelly", Name = "Star Jelly", Species = "Slime", Rarity = "Epic", CashPerSec = 75, BodyColor = Color3.fromRGB(125, 165, 255), AccentColor = Color3.fromRGB(235, 245, 255), NeonGlow = true },
	SolarHawk = { Id = "SolarHawk", Name = "Solar Hawk", Species = "Bird", Rarity = "Legendary", CashPerSec = 115, BodyColor = Color3.fromRGB(255, 195, 40), AccentColor = Color3.fromRGB(255, 245, 175), NeonGlow = true },
	CyberWolf = { Id = "CyberWolf", Name = "Cyber Wolf", Species = "Fox", Rarity = "Legendary", CashPerSec = 140, BodyColor = Color3.fromRGB(32, 42, 68), AccentColor = Color3.fromRGB(45, 235, 255), NeonGlow = true },
	AstralUnicorn = { Id = "AstralUnicorn", Name = "Astral Unicorn", Species = "Golem", Rarity = "Mythic", CashPerSec = 190, BodyColor = Color3.fromRGB(240, 235, 255), AccentColor = Color3.fromRGB(255, 95, 220), NeonGlow = true },
	OmegaTitan = { Id = "OmegaTitan", Name = "Omega Titan", Species = "Dragon", Rarity = "Mythic", CashPerSec = 260, BodyColor = Color3.fromRGB(255, 45, 140), AccentColor = Color3.fromRGB(80, 245, 255), NeonGlow = true },
} :: { [string]: PetDef }

Config.Eggs = {
	{ Id = "BasicEgg", Name = "Basic Egg", Price = 150, EggColor = Color3.fromRGB(235, 200, 130), AccentColor = Color3.fromRGB(145, 105, 60), Pool = { { PetId = "Mole", Weight = 45 }, { PetId = "Crab", Weight = 30 }, { PetId = "Fox", Weight = 18 }, { PetId = "GoldenMole", Weight = 7 } } },
	{ Id = "ForestEgg", Name = "Forest Egg", Price = 500, EggColor = Color3.fromRGB(85, 210, 115), AccentColor = Color3.fromRGB(40, 135, 70), Pool = { { PetId = "MossTurtle", Weight = 55 }, { PetId = "JungleParrot", Weight = 32 }, { PetId = "EmeraldBear", Weight = 13 } } },
	{ Id = "CrystalEgg", Name = "Crystal Egg", Price = 1800, EggColor = Color3.fromRGB(80, 225, 255), AccentColor = Color3.fromRGB(165, 90, 255), Pool = { { PetId = "CrystalGolem", Weight = 55 }, { PetId = "FrostOwl", Weight = 32 }, { PetId = "PrismDragon", Weight = 13 } } },
	{ Id = "MagmaEgg", Name = "Magma Egg", Price = 7500, EggColor = Color3.fromRGB(255, 85, 25), AccentColor = Color3.fromRGB(255, 215, 55), Pool = { { PetId = "LavaSlime", Weight = 58 }, { PetId = "MagmaHound", Weight = 30 }, { PetId = "InfernoPhoenix", Weight = 12 } } },
	{ Id = "VoidEgg", Name = "Void Egg", Price = 35000, EggColor = Color3.fromRGB(135, 55, 235), AccentColor = Color3.fromRGB(65, 225, 255), Pool = { { PetId = "VoidBat", Weight = 58 }, { PetId = "ShadowPanther", Weight = 30 }, { PetId = "AbyssalKraken", Weight = 12 } } },
	{ Id = "OmegaEgg", Name = "Omega Egg", Price = 180000, EggColor = Color3.fromRGB(255, 55, 175), AccentColor = Color3.fromRGB(255, 225, 85), Pool = { { PetId = "StarJelly", Weight = 42 }, { PetId = "SolarHawk", Weight = 26 }, { PetId = "CyberWolf", Weight = 18 }, { PetId = "AstralUnicorn", Weight = 10 }, { PetId = "OmegaTitan", Weight = 4 } } },
} :: { EggDef }

Config.PetSystem = {
	MaxInventory = 40,
	BaseLandSlots = 4,
	MaxLandSlots = 8,
	SlotUpgradeCosts = { [5] = 400, [6] = 1500, [7] = 5000, [8] = 18000 } :: { [number]: number },
	OfflineMaxHours = 12,
	OfflineEfficiency = 0.25, -- 25% offline efficiency so active digging stays primary
}

----------------------------------------------------------------------
-- Pet Diamond Upgrades, Speed Race Event & Secure Trading (Update 4B)
----------------------------------------------------------------------
Config.PetUpgrades = {
	MaxLevel = 10,
	SellBonusPerLevel = 0.05, -- +5% Sell Cash per level
	SpeedBonusPerLevel = 0.03, -- +3% WalkSpeed per level
	DigBonusPerLevel = 0.04, -- +4% Dig Speed per level
	MaxTotalSellBonus = 3.0, -- cap +300%
	MaxTotalSpeedBonus = 0.60, -- cap +60% so movement stays controllable
	MaxTotalDigBonus = 1.20, -- cap +120%
}

function Config.GetPetUpgradeCost(currentLevel: number): number
	return 2 + math.max(0, math.floor(currentLevel)) * 2 -- 2, 4, 6, ... 20 Diamonds
end

Config.Race = {
	IntervalSeconds = 120, -- every 2 minutes
	JoinDuration = 15,
	MaxRaceDuration = 75,
	Origin = Vector3.new(-1000, 20, 0),
	TrackLength = 1150, -- 2.75x longer track with 7 checkpoints & speed strips
	TrackWidth = 48,
	Rewards = {
		First = 10,
		Second = 5,
		Third = 3,
		Participation = 1,
	},
}

Config.Trade = {
	MaxOfferPets = 6,
	CountdownSeconds = 3,
}

----------------------------------------------------------------------
-- Mine, Digging, Jetpack, Shop, Flood, Sounds & Remotes
----------------------------------------------------------------------
Config.Mine = {
	GridSize = 16, -- Massive 16x16 pit (on-demand spawned for 60 FPS)
	BlockSize = 6,
	RowsPerLayer = 5, -- 5 rows x 10 layers = 50 rows (300 studs) deep!
	SurfaceY = 0,
	WallThickness = 4,
	SafeZoneSize = 360,
	LuckyHPMultiplier = 5, -- Lucky Blocks are 5x tougher than normal blocks in their layer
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
	MaxFuel = 1.6,
	GroundRechargeRate = 1.2,
	SafeZoneRechargeRate = 2.0,
	UpwardSpeed = 52,
	MaxForce = 55000,
	SpaceGraceTime = 0.14,
	MaxAltitude = 45,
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

Config.Sounds = {
	Hit = "rbxasset://sounds/action_jump_land.mp3",
	Break = "rbxasset://sounds/volume_slider.ogg",
	CashSound = "rbxasset://sounds/volume_slider.ogg",
	ShopBuy = "rbxasset://sounds/volume_slider.ogg",
	Alarm = "rbxasset://sounds/volume_slider.ogg",
	Jetpack = "rbxasset://sounds/action_falling.ogg",
	FloodSplash = "rbxasset://sounds/impact_water.mp3",
}

Config.Remotes = {
	FolderName = "Remotes",
	DigRequest = "DigRequest",
	DigFeedback = "DigFeedback",
	SellFeedback = "SellFeedback",
	BuyItem = "BuyItem",
	EquipTier = "EquipTier",
	BuyBoost = "BuyBoost",
	SkinAction = "SkinAction",
	ShopFeedback = "ShopFeedback",
	ShopPrompt = "ShopPrompt",
	RebirthRequest = "RebirthRequest",
	RebirthFeedback = "RebirthFeedback",
	RebirthPrompt = "RebirthPrompt",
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
	UpgradePet = "UpgradePet", -- client -> server : (uid: string, statType: string)
	RaceState = "RaceState", -- server -> clients: (payload: table)
	JoinRace = "JoinRace", -- client -> server
	TradeRequest = "TradeRequest", -- client -> server : (action: string, targetUserId: number?)
	TradeAction = "TradeAction", -- client -> server : (action: string, uid: string?)
	TradeSync = "TradeSync", -- server -> client : (payload: table)
}

----------------------------------------------------------------------
-- Lookup helpers
----------------------------------------------------------------------
function Config.GetShovel(level: number): ShovelTier
	return Config.Shovels[math.clamp(math.floor(level), 1, #Config.Shovels)]
end
function Config.GetBackpack(level: number): BackpackTier
	return Config.Backpacks[math.clamp(math.floor(level), 1, #Config.Backpacks)]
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
function Config.GetLayerForRow(row: number): MineLayer
	local index = math.clamp(math.ceil(row / Config.Mine.RowsPerLayer), 1, #Config.Layers)
	return Config.Layers[index]
end
function Config.GetShovelForLayer(layerIndex: number): ShovelTier?
	for _, shovel in Config.Shovels do
		if shovel.UnlocksLayer >= layerIndex then
			return shovel
		end
	end
	return nil
end

return Config
