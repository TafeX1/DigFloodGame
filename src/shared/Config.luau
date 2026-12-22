--!strict
-- Shared game configuration for Dig & Flood Simulator (Update 6).
-- 40 Sequential Cash-Only Islands (data-driven), 80 Island-Tier Shovels, 40 Island-Tier Backpacks,
-- 8 Balanced Jetpacks, 40 Island Eggs & 120 Unique Pets, Powerful Rebirth Overhaul + Perks Shop,
-- Faster 8-Pet Speed Race with High Diamond Payouts, Logical Block Weight Scaling, SFX only.

export type ShovelTier = {
	Level: number,
	WorldId: number,
	Name: string,
	Price: number,
	Damage: number,
	UnlocksLayer: number,
	Color: Color3,
}

export type BackpackTier = {
	Level: number,
	WorldId: number,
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
	Weight: number,
	Color: Color3,
	Material: Enum.Material,
}

export type WorldDef = {
	Id: number,
	Name: string,
	ThemePrefix: string,
	Origin: Vector3,
	ValueMult: number,
	HPMult: number,
	CashCost: number,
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
	Cash: number,
	Diamonds: number,
	BoostSeconds: number,
	DigBoostSeconds: number,
	BonusPet: boolean,
}
export type ChallengeTemplate = { Type: string, LabelFormat: string, BaseTarget: number, BaseReward: number }

export type PetDef = {
	Id: string,
	WorldId: number,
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
	WorldId: number,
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
		return math.round(n / 5) * 5
	elseif n < 10000 then
		return math.round(n / 50) * 50
	elseif n < 100000 then
		return math.round(n / 500) * 500
	elseif n < 1000000 then
		return math.round(n / 5000) * 5000
	elseif n < 1000000000 then
		return math.round(n / 50000) * 50000
	end
	return math.round(n / 1000000) * 1000000
end

----------------------------------------------------------------------
-- 10 Base Mine Layers (50 Rows Deep; HP & Value scale per Island!)
----------------------------------------------------------------------
Config.Layers = {
	{ Index = 1, Name = "Soil", HP = 3, Value = 2, Weight = 1, Color = Color3.fromRGB(120, 82, 48), Material = Enum.Material.Ground },
	{ Index = 2, Name = "Copper", HP = 8, Value = 7, Weight = 2, Color = Color3.fromRGB(200, 110, 60), Material = Enum.Material.CorrodedMetal },
	{ Index = 3, Name = "Silver", HP = 22, Value = 20, Weight = 3, Color = Color3.fromRGB(190, 195, 205), Material = Enum.Material.Metal },
	{ Index = 4, Name = "Gold", HP = 135, Value = 70, Weight = 5, Color = Color3.fromRGB(255, 195, 35), Material = Enum.Material.Foil },
	{ Index = 5, Name = "Diamond", HP = 210, Value = 190, Weight = 8, Color = Color3.fromRGB(90, 230, 255), Material = Enum.Material.Ice },
	{ Index = 6, Name = "Emerald", HP = 340, Value = 420, Weight = 12, Color = Color3.fromRGB(55, 220, 115), Material = Enum.Material.Glass },
	{ Index = 7, Name = "Ruby", HP = 560, Value = 920, Weight = 18, Color = Color3.fromRGB(235, 45, 75), Material = Enum.Material.Glass },
	{ Index = 8, Name = "Obsidian", HP = 920, Value = 2000, Weight = 26, Color = Color3.fromRGB(72, 42, 115), Material = Enum.Material.Basalt },
	{ Index = 9, Name = "Mythril", HP = 1600, Value = 4400, Weight = 38, Color = Color3.fromRGB(115, 165, 255), Material = Enum.Material.Neon },
	{ Index = 10, Name = "Omega Core", HP = 3000, Value = 9800, Weight = 55, Color = Color3.fromRGB(255, 65, 215), Material = Enum.Material.Neon },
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
-- 40 Sequential Cash-Only Islands (Data-Driven, Unique Themes & Scaling)
----------------------------------------------------------------------
local ISLAND_THEMES = {
	{ "Classic Mine", "Classic", Color3.fromRGB(92, 158, 72), Enum.Material.Grass, Color3.fromRGB(155, 160, 168), Color3.fromRGB(78, 72, 66), Color3.fromRGB(65, 225, 115), "Tree" },
	{ "Mossy Caverns", "Moss", Color3.fromRGB(65, 118, 68), Enum.Material.LeafyGrass, Color3.fromRGB(115, 130, 115), Color3.fromRGB(54, 72, 52), Color3.fromRGB(105, 235, 110), "Tree" },
	{ "Sandstone Quarry", "Sand", Color3.fromRGB(215, 178, 115), Enum.Material.Sand, Color3.fromRGB(185, 155, 105), Color3.fromRGB(145, 105, 62), Color3.fromRGB(255, 200, 70), "Pillar" },
	{ "Crystal Cavern", "Crystal", Color3.fromRGB(48, 38, 86), Enum.Material.Slate, Color3.fromRGB(78, 65, 128), Color3.fromRGB(52, 40, 95), Color3.fromRGB(80, 230, 255), "Crystal" },
	{ "Frozen Tundra", "Frost", Color3.fromRGB(195, 228, 245), Enum.Material.Snow, Color3.fromRGB(150, 200, 230), Color3.fromRGB(95, 145, 185), Color3.fromRGB(130, 240, 255), "Crystal" },
	{ "Magma Core", "Magma", Color3.fromRGB(36, 26, 30), Enum.Material.Basalt, Color3.fromRGB(62, 38, 36), Color3.fromRGB(50, 24, 22), Color3.fromRGB(255, 95, 30), "Magma" },
	{ "Emerald Jungle", "Emerald", Color3.fromRGB(35, 125, 68), Enum.Material.Grass, Color3.fromRGB(85, 125, 95), Color3.fromRGB(35, 78, 48), Color3.fromRGB(55, 255, 140), "Tree" },
	{ "Neon Cyber", "Cyber", Color3.fromRGB(22, 26, 42), Enum.Material.Metal, Color3.fromRGB(35, 42, 68), Color3.fromRGB(26, 30, 52), Color3.fromRGB(40, 235, 255), "Crystal" },
	{ "Toxic Swamp", "Toxic", Color3.fromRGB(56, 78, 44), Enum.Material.Mud, Color3.fromRGB(74, 92, 58), Color3.fromRGB(42, 58, 34), Color3.fromRGB(145, 255, 45), "Magma" },
	{ "Obsidian Abyss", "Obsidian", Color3.fromRGB(26, 20, 38), Enum.Material.Basalt, Color3.fromRGB(48, 36, 68), Color3.fromRGB(32, 22, 48), Color3.fromRGB(175, 65, 255), "Crystal" },
	{ "Golden Temple", "Golden", Color3.fromRGB(195, 165, 82), Enum.Material.Sandstone, Color3.fromRGB(225, 195, 105), Color3.fromRGB(140, 112, 42), Color3.fromRGB(255, 215, 55), "Pillar" },
	{ "Coral Reef", "Coral", Color3.fromRGB(45, 138, 165), Enum.Material.Sand, Color3.fromRGB(75, 165, 185), Color3.fromRGB(32, 95, 125), Color3.fromRGB(255, 115, 155), "Crystal" },
	{ "Amethyst Peaks", "Amethyst", Color3.fromRGB(72, 42, 110), Enum.Material.Slate, Color3.fromRGB(108, 68, 155), Color3.fromRGB(58, 32, 92), Color3.fromRGB(215, 110, 255), "Crystal" },
	{ "Solar Forge", "Solar", Color3.fromRGB(85, 42, 24), Enum.Material.Rock, Color3.fromRGB(130, 72, 35), Color3.fromRGB(70, 32, 18), Color3.fromRGB(255, 190, 40), "Magma" },
	{ "Void Rift", "Void", Color3.fromRGB(18, 14, 30), Enum.Material.SmoothPlastic, Color3.fromRGB(36, 26, 62), Color3.fromRGB(22, 16, 40), Color3.fromRGB(155, 55, 255), "Crystal" },
	{ "Candy Crater", "Candy", Color3.fromRGB(240, 155, 200), Enum.Material.SmoothPlastic, Color3.fromRGB(255, 210, 230), Color3.fromRGB(205, 105, 155), Color3.fromRGB(255, 95, 185), "Pillar" },
	{ "Ancient Ruins", "Relic", Color3.fromRGB(110, 108, 95), Enum.Material.Cobblestone, Color3.fromRGB(145, 140, 125), Color3.fromRGB(85, 82, 72), Color3.fromRGB(85, 235, 195), "Pillar" },
	{ "Plasma Core", "Plasma", Color3.fromRGB(24, 42, 62), Enum.Material.Metal, Color3.fromRGB(38, 68, 95), Color3.fromRGB(20, 36, 56), Color3.fromRGB(55, 255, 215), "Magma" },
	{ "Astral Realm", "Astral", Color3.fromRGB(28, 34, 78), Enum.Material.Granite, Color3.fromRGB(48, 58, 118), Color3.fromRGB(22, 28, 68), Color3.fromRGB(145, 185, 255), "Crystal" },
	{ "Crimson Hollow", "Crimson", Color3.fromRGB(82, 24, 32), Enum.Material.Basalt, Color3.fromRGB(122, 38, 48), Color3.fromRGB(64, 18, 24), Color3.fromRGB(255, 65, 85), "Magma" },
	{ "Jade Sanctuary", "Jade", Color3.fromRGB(32, 105, 82), Enum.Material.Marble, Color3.fromRGB(68, 155, 125), Color3.fromRGB(26, 78, 62), Color3.fromRGB(70, 255, 195), "Pillar" },
	{ "Glacier Vault", "Glacier", Color3.fromRGB(140, 205, 240), Enum.Material.Ice, Color3.fromRGB(185, 230, 250), Color3.fromRGB(75, 130, 175), Color3.fromRGB(110, 245, 255), "Crystal" },
	{ "Amber Desert", "Amber", Color3.fromRGB(195, 125, 48), Enum.Material.Sandstone, Color3.fromRGB(225, 155, 68), Color3.fromRGB(140, 82, 28), Color3.fromRGB(255, 185, 45), "Pillar" },
	{ "Shadow Spire", "Shadow", Color3.fromRGB(24, 22, 32), Enum.Material.Slate, Color3.fromRGB(46, 42, 62), Color3.fromRGB(18, 16, 24), Color3.fromRGB(145, 95, 255), "Crystal" },
	{ "Voltaic Grid", "Volt", Color3.fromRGB(28, 38, 52), Enum.Material.DiamondPlate, Color3.fromRGB(48, 62, 84), Color3.fromRGB(22, 30, 44), Color3.fromRGB(255, 235, 55), "Magma" },
	{ "Sakura Grove", "Sakura", Color3.fromRGB(195, 130, 165), Enum.Material.Grass, Color3.fromRGB(235, 185, 210), Color3.fromRGB(135, 78, 110), Color3.fromRGB(255, 145, 215), "Tree" },
	{ "Cobalt Trench", "Cobalt", Color3.fromRGB(24, 52, 112), Enum.Material.Slate, Color3.fromRGB(44, 82, 155), Color3.fromRGB(18, 38, 86), Color3.fromRGB(65, 175, 255), "Crystal" },
	{ "Brimstone Caldera", "Brimstone", Color3.fromRGB(62, 32, 20), Enum.Material.Basalt, Color3.fromRGB(98, 52, 30), Color3.fromRGB(46, 22, 14), Color3.fromRGB(255, 135, 35), "Magma" },
	{ "Ivory Citadel", "Ivory", Color3.fromRGB(220, 215, 205), Enum.Material.Marble, Color3.fromRGB(242, 238, 228), Color3.fromRGB(165, 160, 148), Color3.fromRGB(255, 220, 95), "Pillar" },
	{ "Nebula Expanse", "Nebula", Color3.fromRGB(42, 22, 74), Enum.Material.Granite, Color3.fromRGB(72, 38, 118), Color3.fromRGB(32, 16, 58), Color3.fromRGB(225, 85, 255), "Crystal" },
	{ "Quantum Foundry", "Quantum", Color3.fromRGB(24, 48, 56), Enum.Material.Metal, Color3.fromRGB(42, 82, 94), Color3.fromRGB(18, 36, 44), Color3.fromRGB(55, 255, 235), "Crystal" },
	{ "Sunburst Mesa", "Sunburst", Color3.fromRGB(185, 88, 42), Enum.Material.Rock, Color3.fromRGB(225, 120, 62), Color3.fromRGB(132, 58, 24), Color3.fromRGB(255, 215, 65), "Pillar" },
	{ "Phantom Marsh", "Phantom", Color3.fromRGB(36, 62, 58), Enum.Material.Mud, Color3.fromRGB(58, 94, 88), Color3.fromRGB(26, 46, 42), Color3.fromRGB(95, 255, 205), "Tree" },
	{ "Titan Quarry", "Titan", Color3.fromRGB(68, 72, 82), Enum.Material.Concrete, Color3.fromRGB(102, 108, 122), Color3.fromRGB(48, 52, 62), Color3.fromRGB(255, 165, 55), "Pillar" },
	{ "Starlight Basin", "Starlight", Color3.fromRGB(22, 28, 66), Enum.Material.SmoothPlastic, Color3.fromRGB(42, 52, 108), Color3.fromRGB(16, 20, 52), Color3.fromRGB(155, 210, 255), "Crystal" },
	{ "Hypernova Rift", "Hypernova", Color3.fromRGB(72, 20, 58), Enum.Material.Basalt, Color3.fromRGB(115, 34, 92), Color3.fromRGB(52, 14, 42), Color3.fromRGB(255, 75, 175), "Magma" },
	{ "Aether Spire", "Aether", Color3.fromRGB(145, 185, 225), Enum.Material.Marble, Color3.fromRGB(195, 222, 248), Color3.fromRGB(95, 135, 180), Color3.fromRGB(110, 235, 255), "Pillar" },
	{ "Eclipse Bastion", "Eclipse", Color3.fromRGB(20, 16, 28), Enum.Material.Basalt, Color3.fromRGB(44, 34, 58), Color3.fromRGB(14, 10, 20), Color3.fromRGB(255, 145, 45), "Magma" },
	{ "Celestial Crown", "Celestial", Color3.fromRGB(52, 42, 98), Enum.Material.Marble, Color3.fromRGB(88, 72, 148), Color3.fromRGB(38, 30, 76), Color3.fromRGB(255, 225, 95), "Crystal" },
	{ "Omega Dimension", "Omega", Color3.fromRGB(24, 14, 34), Enum.Material.Basalt, Color3.fromRGB(52, 24, 68), Color3.fromRGB(32, 14, 48), Color3.fromRGB(255, 55, 195), "Magma" },
}

local function worldOrigin(id: number): Vector3
	local idx = id - 1
	local col = idx % 8
	local row = math.floor(idx / 8)
	return Vector3.new(col * 760, 0, row * 760)
end

Config.Worlds = {} :: { WorldDef }
for id, t in ISLAND_THEMES do
	-- Rebalanced progression: Island 2 costs $1,800 (~5-7x Island 1 runs), scaling cleanly across 40 islands
	local cost = if id == 1 then 0 else roundNice(1800 * math.pow(2.45, id - 2))
	local valMult = if id == 1 then 1 else math.round(math.pow(2.25, id - 1) * 10) / 10
	local hpMult = if id == 1 then 1 else math.round(math.pow(1.95, id - 1) * 10) / 10
	table.insert(Config.Worlds, {
		Id = id,
		Name = t[1],
		ThemePrefix = t[2],
		Origin = worldOrigin(id),
		ValueMult = valMult,
		HPMult = hpMult,
		CashCost = cost,
		SafeZoneSize = if id == 1 then 360 else 320,
		GroundColor = t[3],
		GroundMaterial = t[4],
		WalkwayColor = t[5],
		WallColor = t[6],
		AccentColor = t[7],
		DecorType = t[8],
	})
end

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
-- 80 Island-Specific Shovels (2 per Island x 40 Islands)
----------------------------------------------------------------------
Config.Shovels = {} :: { ShovelTier }
do
	local lvl = 0
	for _, w in Config.Worlds do
		for sub = 1, 2 do
			lvl += 1
			local name: string
			if lvl == 1 then
				name = "Wood Shovel"
			elseif lvl == 2 then
				name = "Stone Shovel"
			elseif sub == 1 then
				name = w.ThemePrefix .. " Spade"
			else
				name = w.ThemePrefix .. (w.Id >= 4 and " Drill" or " Excavator")
			end
			local price = if lvl == 1
				then 0
				elseif lvl == 2 then 85
				else roundNice(120 * math.pow(1.62, lvl - 2))
			local dmg = if lvl == 1
				then 1
				elseif lvl == 2 then 3
				else math.max(4, math.round(2.5 * math.pow(1.44, lvl - 1)))
			local unlocks = math.clamp(math.ceil(lvl * 0.85), 1, #Config.Layers)
			local col = if lvl == 1
				then Color3.fromRGB(150, 105, 60)
				elseif lvl == 2 then Color3.fromRGB(135, 140, 150)
				elseif sub == 1 then w.AccentColor:Lerp(Color3.new(1, 1, 1), 0.15)
				else w.AccentColor
			table.insert(Config.Shovels, {
				Level = lvl,
				WorldId = w.Id,
				Name = name,
				Price = price,
				Damage = dmg,
				UnlocksLayer = unlocks,
				Color = col,
			})
		end
	end
end

----------------------------------------------------------------------
-- 40 Island-Specific Backpacks (1 per Island x 40 Islands, scaled to Weight!)
----------------------------------------------------------------------
Config.Backpacks = {} :: { BackpackTier }
for _, w in Config.Worlds do
	local id = w.Id
	local name = if id == 1 then "Starter Sack" else (w.ThemePrefix .. " Vault")
	local price = if id == 1 then 0 else roundNice(220 * math.pow(2.35, id - 2))
	local cap = if id == 1 then 24 else roundNice(24 * math.pow(1.32, id - 1))
	table.insert(Config.Backpacks, {
		Level = id,
		WorldId = id,
		Name = name,
		Price = price,
		Capacity = cap,
		Color = id == 1 and Color3.fromRGB(145, 115, 80) or w.AccentColor,
	})
end

----------------------------------------------------------------------
-- 8 Balanced Jetpacks
----------------------------------------------------------------------
Config.Jetpacks = {
	{ Level = 1, Name = "Starter Pack", Price = 0, MaxFuel = 1.8, UpwardSpeed = 54, GroundRechargeRate = 1.2, SafeZoneRechargeRate = 2.0, FlameColor = Color3.fromRGB(255, 130, 30), CoreColor = Color3.fromRGB(255, 240, 140), FrameColor = Color3.fromRGB(95, 102, 118), Description = "1.8s Fuel  •  Standard Lift" },
	{ Level = 2, Name = "Turbo Pack", Price = 180, MaxFuel = 2.3, UpwardSpeed = 60, GroundRechargeRate = 1.5, SafeZoneRechargeRate = 2.5, FlameColor = Color3.fromRGB(45, 195, 255), CoreColor = Color3.fromRGB(205, 248, 255), FrameColor = Color3.fromRGB(58, 92, 135), Description = "2.3s Fuel  •  Faster Lift" },
	{ Level = 3, Name = "Ion Thruster", Price = 1200, MaxFuel = 2.8, UpwardSpeed = 66, GroundRechargeRate = 1.8, SafeZoneRechargeRate = 3.0, FlameColor = Color3.fromRGB(70, 235, 145), CoreColor = Color3.fromRGB(210, 255, 225), FrameColor = Color3.fromRGB(48, 95, 72), Description = "2.8s Fuel  •  Quick Charge" },
	{ Level = 4, Name = "Plasma Pack", Price = 7500, MaxFuel = 3.4, UpwardSpeed = 72, GroundRechargeRate = 2.2, SafeZoneRechargeRate = 3.6, FlameColor = Color3.fromRGB(185, 65, 255), CoreColor = Color3.fromRGB(245, 195, 255), FrameColor = Color3.fromRGB(72, 42, 105), Description = "3.4s Fuel  •  High Thrust" },
	{ Level = 5, Name = "Quantum Jets", Price = 42000, MaxFuel = 4.0, UpwardSpeed = 78, GroundRechargeRate = 2.6, SafeZoneRechargeRate = 4.2, FlameColor = Color3.fromRGB(255, 85, 30), CoreColor = Color3.fromRGB(255, 230, 115), FrameColor = Color3.fromRGB(95, 38, 28), Description = "4.0s Fuel  •  Rapid Lift" },
	{ Level = 6, Name = "Solar Wings", Price = 240000, MaxFuel = 4.6, UpwardSpeed = 85, GroundRechargeRate = 3.0, SafeZoneRechargeRate = 4.8, FlameColor = Color3.fromRGB(255, 210, 45), CoreColor = Color3.fromRGB(255, 252, 200), FrameColor = Color3.fromRGB(130, 102, 32), Description = "4.6s Fuel  •  Solar Boost" },
	{ Level = 7, Name = "Astral Drive", Price = 1500000, MaxFuel = 5.2, UpwardSpeed = 92, GroundRechargeRate = 3.5, SafeZoneRechargeRate = 5.5, FlameColor = Color3.fromRGB(115, 165, 255), CoreColor = Color3.fromRGB(235, 245, 255), FrameColor = Color3.fromRGB(42, 54, 105), Description = "5.2s Fuel  •  Astral Lift" },
	{ Level = 8, Name = "Omega Reactor", Price = 9500000, MaxFuel = 6.0, UpwardSpeed = 100, GroundRechargeRate = 4.2, SafeZoneRechargeRate = 6.5, FlameColor = Color3.fromRGB(255, 45, 130), CoreColor = Color3.fromRGB(255, 235, 150), FrameColor = Color3.fromRGB(32, 24, 42), Description = "6.0s Fuel  •  Max Lift" },
} :: { JetpackTier }

----------------------------------------------------------------------
-- Upgrades (Cash Mult x10, Speed x8, Dig Gloves x8, Lucky Luck x6)
----------------------------------------------------------------------
Config.Multipliers = {
	{ Level = 1, Name = "1x Cash (Base)", Price = 0, Multiplier = 1.0, Color = Color3.fromRGB(115, 130, 150) },
	{ Level = 2, Name = "1.25x Cash", Price = 150, Multiplier = 1.25, Color = Color3.fromRGB(80, 210, 125) },
	{ Level = 3, Name = "1.6x Cash", Price = 750, Multiplier = 1.6, Color = Color3.fromRGB(55, 195, 255) },
	{ Level = 4, Name = "2.0x Cash", Price = 3500, Multiplier = 2.0, Color = Color3.fromRGB(255, 200, 45) },
	{ Level = 5, Name = "2.6x Cash", Price = 16000, Multiplier = 2.6, Color = Color3.fromRGB(255, 120, 45) },
	{ Level = 6, Name = "3.4x Cash", Price = 75000, Multiplier = 3.4, Color = Color3.fromRGB(190, 75, 255) },
	{ Level = 7, Name = "4.5x Cash", Price = 350000, Multiplier = 4.5, Color = Color3.fromRGB(70, 235, 210) },
	{ Level = 8, Name = "6.0x Cash", Price = 1600000, Multiplier = 6.0, Color = Color3.fromRGB(255, 75, 145) },
	{ Level = 9, Name = "8.0x Cash", Price = 7500000, Multiplier = 8.0, Color = Color3.fromRGB(125, 165, 255) },
	{ Level = 10, Name = "10.0x Cash", Price = 35000000, Multiplier = 10.0, Color = Color3.fromRGB(255, 220, 70) },
} :: { MultiplierTier }

Config.SpeedBoots = {
	{ Level = 1, Name = "Starter Boots", Price = 0, WalkSpeed = 16, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Sprint Boots", Price = 120, WalkSpeed = 19, Color = Color3.fromRGB(90, 220, 130) },
	{ Level = 3, Name = "Runner Boots", Price = 600, WalkSpeed = 22, Color = Color3.fromRGB(60, 190, 255) },
	{ Level = 4, Name = "Turbo Boots", Price = 3000, WalkSpeed = 25, Color = Color3.fromRGB(255, 185, 40) },
	{ Level = 5, Name = "Plasma Boots", Price = 15000, WalkSpeed = 28, Color = Color3.fromRGB(185, 75, 255) },
	{ Level = 6, Name = "Solar Boots", Price = 75000, WalkSpeed = 31, Color = Color3.fromRGB(255, 105, 35) },
	{ Level = 7, Name = "Astral Boots", Price = 380000, WalkSpeed = 34, Color = Color3.fromRGB(95, 235, 255) },
	{ Level = 8, Name = "Omega Boots", Price = 1800000, WalkSpeed = 38, Color = Color3.fromRGB(255, 65, 180) },
} :: { SpeedBootTier }

Config.DigGloves = {
	{ Level = 1, Name = "Bare Hands", Price = 0, SpeedMult = 1.0, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Leather Gloves", Price = 160, SpeedMult = 1.15, Color = Color3.fromRGB(165, 110, 65) },
	{ Level = 3, Name = "Iron Grips", Price = 800, SpeedMult = 1.3, Color = Color3.fromRGB(190, 200, 215) },
	{ Level = 4, Name = "Hydraulic Gloves", Price = 4000, SpeedMult = 1.5, Color = Color3.fromRGB(65, 195, 255) },
	{ Level = 5, Name = "Crystal Gauntlets", Price = 20000, SpeedMult = 1.75, Color = Color3.fromRGB(95, 235, 255) },
	{ Level = 6, Name = "Magma Gauntlets", Price = 100000, SpeedMult = 2.0, Color = Color3.fromRGB(255, 95, 30) },
	{ Level = 7, Name = "Void Claws", Price = 500000, SpeedMult = 2.3, Color = Color3.fromRGB(175, 65, 255) },
	{ Level = 8, Name = "Omega Cyberhands", Price = 2500000, SpeedMult = 2.7, Color = Color3.fromRGB(255, 65, 185) },
} :: { DigGloveTier }

Config.LuckyUpgrades = {
	{ Level = 1, Name = "Base Luck", Price = 0, BonusMult = 1.0, Color = Color3.fromRGB(120, 130, 145) },
	{ Level = 2, Name = "Clover Charm (+25%)", Price = 300, BonusMult = 1.25, Color = Color3.fromRGB(75, 220, 120) },
	{ Level = 3, Name = "Golden Horseshoe (+55%)", Price = 2200, BonusMult = 1.55, Color = Color3.fromRGB(255, 205, 45) },
	{ Level = 4, Name = "Crystal Dice (+90%)", Price = 18000, BonusMult = 1.9, Color = Color3.fromRGB(75, 220, 255) },
	{ Level = 5, Name = "Astral Fortune (+135%)", Price = 140000, BonusMult = 2.35, Color = Color3.fromRGB(190, 80, 255) },
	{ Level = 6, Name = "Omega Jackpot (+200%)", Price = 1200000, BonusMult = 3.0, Color = Color3.fromRGB(255, 65, 165) },
} :: { LuckyTier }

Config.BoostItems = {
	{ Id = "Cash2x_3m", Name = "2x Cash Boost (3m)", Description = "Double sell payouts for 3 minutes", Price = 350, Color = Color3.fromRGB(255, 205, 45) },
	{ Id = "DigSpeed2x_3m", Name = "2x Dig Speed (3m)", Description = "Swing twice as fast for 3 minutes", Price = 280, Color = Color3.fromRGB(65, 210, 255) },
	{ Id = "FloodShield", Name = "Flood Shield (1 Round)", Description = "Saves 50% of Backpack if washed away", Price = 200, Color = Color3.fromRGB(70, 235, 145) },
} :: { BoostItemDef }

----------------------------------------------------------------------
-- Powerful Rebirth Overhaul & Rebirth Perks Shop (NO Island Locks!)
----------------------------------------------------------------------
Config.Rebirth = {
	MultiplierPerRebirth = 1.0, -- +100% permanent Cash Multiplier per Rebirth!
	DamagePerRebirth = 0.35, -- +35% permanent Dig Damage per Rebirth!
	RaceDiamondsPerRebirth = 3, -- +3 bonus Diamonds on every Race finish!
	TokensPerRebirth = 1,
}

Config.RebirthPerks = {
	{ Id = "ExtraPetSlots", Name = "Extra Pet Slot", Description = "+1 Active Land & Race Pet Slot (up to 8!)", MaxLevel = 4, TokenCost = 1, Color = Color3.fromRGB(185, 85, 255) },
	{ Id = "AutoCollect", Name = "Auto-Collect Land", Description = "Automatically banks Land Pet Cash every 5s", MaxLevel = 1, TokenCost = 2, Color = Color3.fromRGB(65, 225, 115) },
	{ Id = "CritChance", Name = "Critical Mastery", Description = "+5% Critical Dig Chance per level (2x DMG)", MaxLevel = 5, TokenCost = 1, Color = Color3.fromRGB(255, 205, 45) },
	{ Id = "JetpackRecharge", Name = "Turbo Recharge", Description = "+25% Faster Jetpack Fuel Recharge per level", MaxLevel = 5, TokenCost = 1, Color = Color3.fromRGB(55, 195, 255) },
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
		return 5000
	elseif r == 1 then
		return 25000
	elseif r == 2 then
		return 120000
	end
	return roundNice(120000 * math.pow(3.5, r - 2))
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
	{ Id = "NeonCyber", Name = "Neon Cyber", Price = 800, RebirthReq = 0, PrimaryColor = Color3.fromRGB(30, 235, 255), AccentColor = Color3.fromRGB(255, 45, 165), HandleColor = Color3.fromRGB(22, 26, 38), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Magma", Name = "Magma", Price = 2500, RebirthReq = 0, PrimaryColor = Color3.fromRGB(255, 85, 20), AccentColor = Color3.fromRGB(255, 215, 50), HandleColor = Color3.fromRGB(40, 22, 22), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Frost", Name = "Frost", Price = 8000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(130, 235, 255), AccentColor = Color3.fromRGB(235, 250, 255), HandleColor = Color3.fromRGB(48, 88, 128), Material = Enum.Material.Ice, NeonAccent = true },
	{ Id = "Emerald", Name = "Emerald Edge", Price = 25000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(45, 245, 130), AccentColor = Color3.fromRGB(200, 255, 220), HandleColor = Color3.fromRGB(24, 58, 38), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Toxic", Name = "Toxic Acid", Price = 75000, RebirthReq = 0, PrimaryColor = Color3.fromRGB(155, 255, 45), AccentColor = Color3.fromRGB(235, 255, 145), HandleColor = Color3.fromRGB(36, 48, 24), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "RoyalGold", Name = "Royal Gold", Price = 220000, RebirthReq = 1, PrimaryColor = Color3.fromRGB(255, 210, 45), AccentColor = Color3.fromRGB(255, 250, 195), HandleColor = Color3.fromRGB(68, 22, 32), Material = Enum.Material.Foil, NeonAccent = true },
	{ Id = "SolarFlare", Name = "Solar Flare", Price = 650000, RebirthReq = 2, PrimaryColor = Color3.fromRGB(255, 165, 30), AccentColor = Color3.fromRGB(255, 245, 150), HandleColor = Color3.fromRGB(62, 28, 18), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "Galaxy", Name = "Galaxy", Price = 2000000, RebirthReq = 3, PrimaryColor = Color3.fromRGB(155, 65, 255), AccentColor = Color3.fromRGB(70, 210, 255), HandleColor = Color3.fromRGB(20, 16, 42), Material = Enum.Material.Neon, NeonAccent = true },
	{ Id = "OmegaPrism", Name = "Omega Prism", Price = 8000000, RebirthReq = 5, PrimaryColor = Color3.fromRGB(255, 60, 210), AccentColor = Color3.fromRGB(75, 245, 255), HandleColor = Color3.fromRGB(18, 14, 30), Material = Enum.Material.Neon, NeonAccent = true },
} :: { ShovelSkinDef }

Config.JetpackSkins = {
	{ Id = "Classic", Name = "Classic", Price = 0, RebirthReq = 0, FlameColor = Color3.fromRGB(255, 130, 30), CoreColor = Color3.fromRGB(255, 240, 140), FrameColor = Color3.fromRGB(95, 102, 118) },
	{ Id = "EmeraldFlame", Name = "Emerald Flame", Price = 700, RebirthReq = 0, FlameColor = Color3.fromRGB(50, 235, 120), CoreColor = Color3.fromRGB(210, 255, 225), FrameColor = Color3.fromRGB(38, 86, 56) },
	{ Id = "PlasmaViolet", Name = "Plasma Violet", Price = 2200, RebirthReq = 0, FlameColor = Color3.fromRGB(185, 65, 255), CoreColor = Color3.fromRGB(245, 200, 255), FrameColor = Color3.fromRGB(68, 36, 102) },
	{ Id = "FrostNova", Name = "Frost Nova", Price = 7000, RebirthReq = 0, FlameColor = Color3.fromRGB(95, 225, 255), CoreColor = Color3.fromRGB(235, 250, 255), FrameColor = Color3.fromRGB(58, 105, 138) },
	{ Id = "CrimsonJet", Name = "Crimson Jet", Price = 22000, RebirthReq = 0, FlameColor = Color3.fromRGB(255, 45, 65), CoreColor = Color3.fromRGB(255, 195, 200), FrameColor = Color3.fromRGB(85, 22, 30) },
	{ Id = "CyberPulse", Name = "Cyber Pulse", Price = 70000, RebirthReq = 0, FlameColor = Color3.fromRGB(40, 240, 255), CoreColor = Color3.fromRGB(255, 70, 205), FrameColor = Color3.fromRGB(24, 30, 48) },
	{ Id = "ToxicThruster", Name = "Toxic Thruster", Price = 200000, RebirthReq = 1, FlameColor = Color3.fromRGB(145, 255, 45), CoreColor = Color3.fromRGB(235, 255, 165), FrameColor = Color3.fromRGB(38, 56, 28) },
	{ Id = "SolarNova", Name = "Solar Nova", Price = 600000, RebirthReq = 2, FlameColor = Color3.fromRGB(255, 195, 35), CoreColor = Color3.fromRGB(255, 252, 200), FrameColor = Color3.fromRGB(115, 72, 22) },
	{ Id = "VoidGold", Name = "Void Gold", Price = 1800000, RebirthReq = 3, FlameColor = Color3.fromRGB(255, 210, 45), CoreColor = Color3.fromRGB(165, 70, 255), FrameColor = Color3.fromRGB(28, 20, 42) },
	{ Id = "OmegaHyper", Name = "Omega Hyper", Price = 7000000, RebirthReq = 5, FlameColor = Color3.fromRGB(255, 55, 195), CoreColor = Color3.fromRGB(70, 245, 255), FrameColor = Color3.fromRGB(22, 14, 34) },
} :: { JetpackSkinDef }

----------------------------------------------------------------------
-- 8 Upgraded Playtime Rewards (Island-Scaled Cash, Diamonds, Boosts & Bonus Pet!)
----------------------------------------------------------------------
Config.PlaytimeRewards = {
	{ Index = 1, Seconds = 120, Label = "2m", Cash = 150, Diamonds = 0, BoostSeconds = 0, DigBoostSeconds = 0, BonusPet = false },
	{ Index = 2, Seconds = 300, Label = "5m", Cash = 350, Diamonds = 5, BoostSeconds = 0, DigBoostSeconds = 0, BonusPet = false },
	{ Index = 3, Seconds = 600, Label = "10m", Cash = 650, Diamonds = 0, BoostSeconds = 120, DigBoostSeconds = 0, BonusPet = false },
	{ Index = 4, Seconds = 900, Label = "15m", Cash = 1200, Diamonds = 10, BoostSeconds = 0, DigBoostSeconds = 0, BonusPet = false },
	{ Index = 5, Seconds = 1500, Label = "25m", Cash = 2200, Diamonds = 0, BoostSeconds = 0, DigBoostSeconds = 180, BonusPet = false },
	{ Index = 6, Seconds = 2100, Label = "35m", Cash = 3800, Diamonds = 18, BoostSeconds = 0, DigBoostSeconds = 0, BonusPet = false },
	{ Index = 7, Seconds = 2700, Label = "45m", Cash = 6500, Diamonds = 25, BoostSeconds = 240, DigBoostSeconds = 0, BonusPet = false },
	{ Index = 8, Seconds = 3600, Label = "60m", Cash = 12000, Diamonds = 40, BoostSeconds = 0, DigBoostSeconds = 0, BonusPet = true },
} :: { PlaytimeRewardDef }

function Config.GetScaledPlaytimeCash(baseCash: number, highestWorldId: number): number
	local w = Config.Worlds[math.clamp(math.floor(highestWorldId), 1, #Config.Worlds)]
	return roundNice(baseCash * w.ValueMult)
end

Config.ChallengePool = {
	{ Type = "DigBlocks", LabelFormat = "Dig %d Blocks", BaseTarget = 40, BaseReward = 200 },
	{ Type = "SurviveFloods", LabelFormat = "Survive %d Floods", BaseTarget = 2, BaseReward = 350 },
	{ Type = "SellCash", LabelFormat = "Sell $%d Worth of Ore", BaseTarget = 600, BaseReward = 400 },
	{ Type = "LuckyBlocks", LabelFormat = "Break %d Lucky Blocks", BaseTarget = 2, BaseReward = 550 },
} :: { ChallengeTemplate }

----------------------------------------------------------------------
-- 40 Island-Specific Eggs & 120 Unique Island-Tier Pets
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
	local tierSuffix = { "Cub", "Guardian", "Titan" }
	for _, w in Config.Worlds do
		local id = w.Id
		local eggId = "Egg_W" .. tostring(id)
		local eggPrice = if id == 1 then 350 else roundNice(350 * math.pow(2.35, id - 1))
		local baseCps = if id == 1 then 2 else math.max(3, math.round(2 * math.pow(1.65, id - 1)))
		local spSet = speciesCycle[((id - 1) % #speciesCycle) + 1]
		local rarities = if id <= 3
			then { "Common", "Rare", "Epic" }
			elseif id <= 12 then { "Uncommon", "Epic", "Legendary" }
			else { "Rare", "Legendary", "Mythic" }

		local pool: { EggPoolEntry } = {}
		local weights = { 62, 28, 10 }
		local cpsMults = { 1, 2.2, 5.0 }

		for tier = 1, 3 do
			local petId = string.format("Pet_W%d_%d", id, tier)
			local petName = string.format("%s %s", w.ThemePrefix, tier == 1 and spSet[1] or (tier == 2 and spSet[2] or (spSet[3] .. " " .. tierSuffix[3])))
			local bodyCol = tier == 1 and w.GroundColor:Lerp(w.AccentColor, 0.35)
				or (tier == 2 and w.AccentColor or w.AccentColor:Lerp(Color3.new(1, 1, 1), 0.25))
			local accCol = tier == 3 and Color3.fromRGB(255, 235, 110) or w.AccentColor:Lerp(Color3.new(1, 1, 1), 0.4)
			Config.Pets[petId] = {
				Id = petId,
				WorldId = id,
				Name = petName,
				Species = spSet[tier],
				Rarity = rarities[tier],
				CashPerSec = math.max(1, math.round(baseCps * cpsMults[tier])),
				BodyColor = bodyCol,
				AccentColor = accCol,
				NeonGlow = tier >= 2,
			}
			table.insert(pool, { PetId = petId, Weight = weights[tier] })
		end

		table.insert(Config.Eggs, {
			Id = eggId,
			WorldId = id,
			Name = w.ThemePrefix .. " Egg",
			Price = eggPrice,
			EggColor = w.GroundColor:Lerp(w.AccentColor, 0.45),
			AccentColor = w.AccentColor,
			Pool = pool,
		})
	end
	-- Exclusive Day-7 Daily Login Mythic Pet!
	Config.Pets["RoyalPhoenix"] = {
		Id = "RoyalPhoenix",
		WorldId = 1,
		Name = "Royal Phoenix",
		Species = "Dragon",
		Rarity = "Mythic",
		CashPerSec = 120,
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
		{ Key = "Cash2xForever", Id = 0, Attr = "GP_Cash2xForever", Name = "2x Cash Forever", Description = "Permanently doubles all Sell Zone Cash!", RobuxLabel = "399 R$", Color = Color3.fromRGB(65, 225, 115) },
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

----------------------------------------------------------------------
-- 7-Day Daily Login Streak & Starter Redeem Codes
----------------------------------------------------------------------
Config.DailyRewards = {
	{ Day = 1, Label = "Day 1", Desc = "Scaling Cash", Cash = 500, Diamonds = 0, BoostSeconds = 0, PetId = nil },
	{ Day = 2, Label = "Day 2", Desc = "+15 Diamonds", Cash = 0, Diamonds = 15, BoostSeconds = 0, PetId = nil },
	{ Day = 3, Label = "Day 3", Desc = "2x Cash (5m)", Cash = 0, Diamonds = 0, BoostSeconds = 300, PetId = nil },
	{ Day = 4, Label = "Day 4", Desc = "+35 Diamonds", Cash = 0, Diamonds = 35, BoostSeconds = 0, PetId = nil },
	{ Day = 5, Label = "Day 5", Desc = "Big Cash", Cash = 3500, Diamonds = 0, BoostSeconds = 0, PetId = nil },
	{ Day = 6, Label = "Day 6", Desc = "+75 Diamonds", Cash = 0, Diamonds = 75, BoostSeconds = 0, PetId = nil },
	{ Day = 7, Label = "Day 7", Desc = "Royal Phoenix!", Cash = 0, Diamonds = 50, BoostSeconds = 0, PetId = "RoyalPhoenix" },
}

Config.Codes = {
	RELEASE = { Cash = 250, Diamonds = 10, BoostSeconds = 0, Label = "+$250 Cash & +10 Diamonds!" },
	DIGFLOOD = { Cash = 0, Diamonds = 0, BoostSeconds = 300, Label = "5m 2x Cash Boost!" },
	TAFEX = { Cash = 0, Diamonds = 25, BoostSeconds = 0, Label = "+25 Diamonds!" },
	SPEED = { Cash = 0, Diamonds = 15, BoostSeconds = 0, Label = "+15 Diamonds!" },
}

Config.MilestoneWorlds = {
	[5] = true,
	[10] = true,
	[15] = true,
	[20] = true,
	[25] = true,
	[30] = true,
	[35] = true,
	[40] = true,
}

Config.PetSystem = {
	MaxInventory = 60,
	BaseLandSlots = 4,
	MaxLandSlots = 8,
	SlotUpgradeCosts = {
		[5] = 2500,
		[6] = 15000,
		[7] = 85000,
		[8] = 450000,
	} :: { [number]: number },
	OfflineMaxHours = 12,
	OfflineEfficiency = 0.25,
}

----------------------------------------------------------------------
-- Pet Diamond Upgrades, Faster 8-Pet Race & Secure Trading
----------------------------------------------------------------------
Config.PetUpgrades = {
	MaxLevel = 10,
	SellBonusPerLevel = 0.05, -- +5% Sell Cash per level
	SpeedBonusPerLevel = 0.035, -- +3.5% WalkSpeed per level
	DigBonusPerLevel = 0.04, -- +4% Dig Speed per level
	MaxTotalSellBonus = 4.0, -- cap +400%
	MaxTotalSpeedBonus = 0.80, -- normal plaza cap +80%
	MaxRaceSpeedBonus = 1.60, -- race track cap +160% with 8 pets flying!
	MaxTotalDigBonus = 1.40, -- cap +140%
}

function Config.GetPetUpgradeCost(currentLevel: number): number
	return 2 + math.max(0, math.floor(currentLevel)) * 2
end

Config.Race = {
	IntervalSeconds = 120,
	JoinDuration = 15,
	MaxRaceDuration = 40, -- Punchy, exciting 20-35s sprint!
	Origin = Vector3.new(-1000, 20, 0),
	TrackLength = 600,
	TrackWidth = 48,
	BaseRaceSpeedBonus = 14, -- Extra sprint speed during races!
	SpeedStripBoost = 16, -- Temporary burst on green neon speed strips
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
-- Mine, Digging, Jetpack, Shop, Flood, Sounds & Remotes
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
	MaxFuel = 1.8,
	GroundRechargeRate = 1.2,
	SafeZoneRechargeRate = 2.0,
	UpwardSpeed = 54,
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
	-- Ear-friendly ASMR material dig sounds
	DirtHit = "rbxasset://sounds/action_footsteps_plastic.mp3",
	StoneTap = "rbxasset://sounds/action_jump_land.mp3",
	MetalClink = "rbxasset://sounds/button.wav",
	CrystalChime = "rbxasset://sounds/electronicpingshort.wav",
	DeepCrack = "rbxasset://sounds/impact_generic.mp3",
	MythicImpact = "rbxasset://sounds/impact_explosion_03.mp3",
}

-- Ear-friendly ASMR Material SFX Profiles mapped by Layer Index (1..10)
Config.MaterialDigSFX = {
	-- Layer 1: Soil/Dirt (soft earthy thud/crunch)
	[1] = { HitSound = "DirtHit", BreakSound = "StoneTap", HitPitch = 0.85, BreakPitch = 0.92, HitVol = 0.28, BreakVol = 0.42 },
	-- Layer 2-3: Copper/Silver (clean rocky tap)
	[2] = { HitSound = "StoneTap", BreakSound = "Break", HitPitch = 1.05, BreakPitch = 1.0, HitVol = 0.30, BreakVol = 0.45 },
	[3] = { HitSound = "StoneTap", BreakSound = "Break", HitPitch = 1.18, BreakPitch = 1.12, HitVol = 0.30, BreakVol = 0.46 },
	-- Layer 4: Gold (warm resonant metallic clink)
	[4] = { HitSound = "MetalClink", BreakSound = "CrystalChime", HitPitch = 1.05, BreakPitch = 1.25, HitVol = 0.32, BreakVol = 0.48 },
	-- Layer 5-7: Diamond/Emerald/Ruby (crisp crystalline glass chime)
	[5] = { HitSound = "CrystalChime", BreakSound = "CrystalChime", HitPitch = 1.45, BreakPitch = 1.65, HitVol = 0.30, BreakVol = 0.48 },
	[6] = { HitSound = "CrystalChime", BreakSound = "CrystalChime", HitPitch = 1.55, BreakPitch = 1.78, HitVol = 0.30, BreakVol = 0.48 },
	[7] = { HitSound = "CrystalChime", BreakSound = "CrystalChime", HitPitch = 1.35, BreakPitch = 1.55, HitVol = 0.32, BreakVol = 0.50 },
	-- Layer 8-10: Obsidian/Mythril/Omega Core (deep smooth resonant crack)
	[8] = { HitSound = "DeepCrack", BreakSound = "DeepCrack", HitPitch = 0.72, BreakPitch = 0.65, HitVol = 0.32, BreakVol = 0.52 },
	[9] = { HitSound = "DeepCrack", BreakSound = "CrystalChime", HitPitch = 0.82, BreakPitch = 1.45, HitVol = 0.32, BreakVol = 0.52 },
	[10] = { HitSound = "DeepCrack", BreakSound = "CrystalChime", HitPitch = 0.68, BreakPitch = 1.85, HitVol = 0.35, BreakVol = 0.55 },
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
function Config.GetEggForWorld(worldId: number): EggDef
	return Config.Eggs[math.clamp(math.floor(worldId), 1, #Config.Eggs)]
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
