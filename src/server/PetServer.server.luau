-- PetServer
-- Handles the 3 Physical Egg Pedestals on the Hub Plaza, server-side proximity checks,
-- weighted rarity rolling, unique pet UID generation, and hatch feedback.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

----------------------------------------------------------------------
-- Remotes & Internal PetHooks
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

local EggPrompt = getRemote(Config.Remotes.EggPrompt)
local HatchEgg = getRemote(Config.Remotes.HatchEgg)
local HatchResult = getRemote(Config.Remotes.HatchResult)
local ServerAnnouncement = getRemote(Config.Remotes.ServerAnnouncement)

local petHooks = ServerStorage:FindFirstChild("PetHooks")
if not petHooks then
	petHooks = Instance.new("BindableEvent")
	petHooks.Name = "PetHooks"
	petHooks.Parent = ServerStorage
end
local PetHooksEvent = petHooks :: BindableEvent

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local eggZones = MineManager.GetEggZones()
local standingEggPad: { [Player]: BasePart } = {}
local lastHatch: { [Player]: number } = {}

Players.PlayerRemoving:Connect(function(p)
	standingEggPad[p] = nil
	lastHatch[p] = nil
end)

local function getCash(player: Player): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Cash")
	if c and (c:IsA("NumberValue") or c:IsA("IntValue")) then
		return c :: any
	end
	return nil
end

local function getOwnedPetCount(player: Player): number
	local raw = player:GetAttribute("OwnedPetsJson")
	if typeof(raw) ~= "string" or #raw == 0 then
		return 0
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if ok and typeof(decoded) == "table" then
		return #decoded
	end
	return 0
end

local function rollEggPet(egg: Config.EggDef): string
	local total = 0
	for _, entry in egg.Pool do
		total += entry.Weight
	end
	local roll = math.random() * total
	local acc = 0
	for _, entry in egg.Pool do
		acc += entry.Weight
		if roll <= acc then
			return entry.PetId
		end
	end
	return egg.Pool[1].PetId
end

----------------------------------------------------------------------
-- Egg Pedestal Pads -> Step-Off Pad Tracking (supports on-demand 40 islands!)
----------------------------------------------------------------------
local hookedEggPads: { [BasePart]: boolean } = {}

local function hookAllEggPads()
	for eggId, pad in MineManager.GetEggZones() do
		if not hookedEggPads[pad] then
			hookedEggPads[pad] = true
			pad.Touched:Connect(function(hit: BasePart)
				local char = hit:FindFirstAncestorOfClass("Model")
				local player = char and Players:GetPlayerFromCharacter(char)
				if not player then
					return
				end
				local hum = char:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health <= 0 then
					return
				end
				if standingEggPad[player] == pad then
					return
				end
				standingEggPad[player] = pad
				EggPrompt:FireClient(player, true, eggId, pad.Position)
			end)
		end
	end
end

hookAllEggPads()
local worldBuiltEv = ServerStorage:FindFirstChild("WorldBuilt")
if worldBuiltEv and worldBuiltEv:IsA("BindableEvent") then
	worldBuiltEv.Event:Connect(hookAllEggPads)
end

task.spawn(function()
	while true do
		task.wait(0.25)
		for player, pad in standingEggPad do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				standingEggPad[player] = nil
			else
				local dx = math.abs(root.Position.X - pad.Position.X)
				local dz = math.abs(root.Position.Z - pad.Position.Z)
				if dx > pad.Size.X * 0.5 + 3.0 or dz > pad.Size.Z * 0.5 + 3.0 or root.Position.Y < Config.Mine.SurfaceY - 2 then
					standingEggPad[player] = nil
				end
			end
		end
	end
end)

----------------------------------------------------------------------
-- Physical-only HatchEgg request
----------------------------------------------------------------------
HatchEgg.OnServerEvent:Connect(function(player: Player, eggId: any)
	local now = os.clock()
	if now - (lastHatch[player] or 0) < 0.45 then
		return
	end
	lastHatch[player] = now

	if typeof(eggId) ~= "string" then
		return
	end
	local egg = Config.GetEgg(eggId)
	local pad = eggZones[eggId]
	if not egg or not pad then
		return
	end

	-- Strict physical proximity check on Safe Zone
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	if root.Position.Y < Config.Mine.SurfaceY - 2 or (root.Position - pad.Position).Magnitude > Config.Shop.ServerBuyDistance then
		HatchResult:FireClient(player, false, "Walk up to the Egg Pedestal to hatch!")
		return
	end

	if getOwnedPetCount(player) >= Config.PetSystem.MaxInventory then
		HatchResult:FireClient(player, false, "Pet Inventory full! Delete a pet first.")
		return
	end

	-- Charge Island Egg in that Island's currency!
	local eggWorld = egg.WorldId or 1
	local wDef = Config.GetWorld(eggWorld)
	local attr = Config.GetCurrencyAttr(eggWorld)
	local balAttr = player:GetAttribute(attr)
	local cashObj = getCash(player)
	local bal = typeof(balAttr) == "number" and math.max(0, math.floor(balAttr)) or (eggWorld == 1 and cashObj and cashObj.Value or 0)
	if bal < egg.Price then
		local need = egg.Price - bal
		HatchResult:FireClient(player, false, string.format("Need %d more %s!", need, wDef.CurrencyName))
		return
	end

	local nextBal = math.max(0, math.floor(bal - egg.Price))
	player:SetAttribute(attr, nextBal)
	if eggWorld == 1 then
		local cash = getCash(player)
		if cash then
			cash.Value = nextBal
		end
	end
	local petId = rollEggPet(egg)
	local uid = HttpService:GenerateGUID(false)

	PetHooksEvent:Fire(player, "AddPet", { uid = uid, petId = petId })
	HatchResult:FireClient(player, true, { uid = uid, petId = petId, eggId = eggId })

	-- Server-Wide Hype Announcement for Legendary & Mythic hatches!
	local hatchedPet = Config.GetPet(petId)
	if hatchedPet and (hatchedPet.Rarity == "Legendary" or hatchedPet.Rarity == "Mythic") then
		local col = Config.RarityColors[hatchedPet.Rarity] or Color3.fromRGB(255, 205, 45)
		ServerAnnouncement:FireAllClients(
			"✨ " .. hatchedPet.Rarity:upper() .. " PET HATCHED!",
			string.format("%s just hatched a %s %s!", player.DisplayName, hatchedPet.Rarity, hatchedPet.Name),
			col
		)
	end
end)

print("[PetServer] Egg Hatchery system ready")
