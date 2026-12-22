-- RaceServer
-- Runs a server-wide Speed Race Event every 2 minutes (Config.Race.IntervalSeconds).
-- Players join with one click, run with their Speed Boots + Pet Speed Bonus + floating Top Pet,
-- and win Diamonds (1st: 10, 2nd: 5, 3rd: 3, others: 1) before safely returning to their island.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(ServerScriptService:WaitForChild("Server"):WaitForChild("MineManager"))

MineManager.Init()
local raceArena = MineManager.GetRaceArena()

local remotesFolder = ReplicatedStorage:FindFirstChild(Config.Remotes.FolderName)
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = Config.Remotes.FolderName
	remotesFolder.Parent = ReplicatedStorage
end

local function getOrCreateRemote(name: string): RemoteEvent
	local existing = remotesFolder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = remotesFolder
	return re
end

local RaceState = getOrCreateRemote(Config.Remotes.RaceState)
local JoinRace = getOrCreateRemote(Config.Remotes.JoinRace)

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
type RacerEntry = {
	Player: Player,
	ReturnWorldId: number,
	Finished: boolean,
	FinishTime: number,
	Companion: Model?,
}

local currentPhase = "Idle"
local joinedRacers: { [Player]: RacerEntry } = {}

local function countJoined(): number
	local c = 0
	for p in joinedRacers do
		if p.Parent == Players then
			c += 1
		end
	end
	return c
end

local function setStartGateOpen(open: boolean)
	local gate = raceArena.StartGate
	if not gate or not gate.Parent then
		return
	end
	if open then
		gate.CanCollide = false
		gate.Transparency = 0.92
	else
		gate.CanCollide = true
		gate.Transparency = 0.35
	end
end

local function awardDiamonds(player: Player, amount: number)
	if amount <= 0 or player.Parent ~= Players then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	local diamonds = ls and ls:FindFirstChild("Diamonds")
	if diamonds and (diamonds:IsA("NumberValue") or diamonds:IsA("IntValue")) then
		(diamonds :: any).Value += amount
	end
end

----------------------------------------------------------------------
-- Floating Active Pet Squad (up to 8 Pets in V-Formation during Race!)
----------------------------------------------------------------------
local function spawnRaceCompanion(player: Player): Model?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end

	local existing = char:FindFirstChild("RacePetSquad")
	if existing then
		existing:Destroy()
	end

	local petIds: { string } = {}
	local placedStr = player:GetAttribute("PlacedPetIds")
	if typeof(placedStr) == "string" and #placedStr > 0 then
		for id in string.gmatch(placedStr, "[^,]+") do
			if Config.GetPet(id) and #petIds < 8 then
				table.insert(petIds, id)
			end
		end
	end
	if #petIds == 0 then
		local topPetId = player:GetAttribute("TopPetId")
		if typeof(topPetId) == "string" and Config.GetPet(topPetId) then
			table.insert(petIds, topPetId)
		end
	end
	if #petIds == 0 then
		return nil
	end

	local squad = Instance.new("Model")
	squad.Name = "RacePetSquad"

	for i, pid in petIds do
		local petDef = Config.GetPet(pid)
		if petDef then
			-- Clean V-formation behind & beside racer
			local side = (i % 2 == 1) and 1 or -1
			local rank = math.ceil(i / 2)
			local offset = Vector3.new(side * (2.4 + rank * 1.35), 1.35 + (rank % 2) * 0.55, 1.5 + rank * 2.1)

			local body = Instance.new("Part")
			body.Name = "Pet_" .. tostring(i)
			body.Shape = Enum.PartType.Ball
			body.Size = Vector3.new(1.5, 1.4, 1.5)
			body.Color = petDef.BodyColor
			body.Material = if petDef.NeonGlow then Enum.Material.Neon else Enum.Material.SmoothPlastic
			body.CanCollide = false
			body.CanQuery = false
			body.CanTouch = false
			body.Massless = true
			body.CFrame = root.CFrame * CFrame.new(offset)
			body.Parent = squad

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = body
			weld.Parent = body

			for _, ex in { -0.32, 0.32 } do
				local eye = Instance.new("Part")
				eye.Shape = Enum.PartType.Ball
				eye.Size = Vector3.new(0.26, 0.28, 0.16)
				eye.Color = Color3.fromRGB(18, 18, 22)
				eye.CanCollide = false
				eye.CanQuery = false
				eye.CanTouch = false
				eye.Massless = true
				eye.CFrame = body.CFrame * CFrame.new(ex, 0.16, -0.72)
				eye.Parent = squad
				local ew = Instance.new("WeldConstraint")
				ew.Part0 = body
				ew.Part1 = eye
				ew.Parent = eye
			end
		end
	end

	squad.Parent = char
	return squad
end

-- Speed Strip Boosts on the Race Track
local lastStripTouch: { [Player]: number } = {}
for _, strip in raceArena.SpeedStrips do
	strip.Touched:Connect(function(hit: BasePart)
		local char = hit:FindFirstAncestorOfClass("Model")
		local p = char and Players:GetPlayerFromCharacter(char)
		if not p or p:GetAttribute("InRace") ~= true then
			return
		end
		local now = os.clock()
		if now - (lastStripTouch[p] or 0) < 1.5 then
			return
		end
		lastStripTouch[p] = now
		p:SetAttribute("RaceStripBoost", true)
		task.delay(2.2, function()
			if p.Parent == Players then
				p:SetAttribute("RaceStripBoost", false)
			end
		end)
	end)
end

local function cleanupRacer(entry: RacerEntry, teleportBack: boolean)
	if entry.Companion and entry.Companion.Parent then
		entry.Companion:Destroy()
	end
	entry.Companion = nil
	local p = entry.Player
	if p.Parent ~= Players then
		return
	end
	p:SetAttribute("InRace", false)
	p:SetAttribute("RaceStripBoost", false)
	if teleportBack then
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = MineManager.GetWorldSpawnCFrame(entry.ReturnWorldId)
		end
	end
end

----------------------------------------------------------------------
-- JoinRace Remote Handler
----------------------------------------------------------------------
JoinRace.OnServerEvent:Connect(function(player: Player)
	if currentPhase ~= "Joining" then
		return
	end
	if joinedRacers[player] then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
		return
	end

	local returnWorldId = MineManager.GetNearestWorldId(root.Position)
	joinedRacers[player] = {
		Player = player,
		ReturnWorldId = returnWorldId,
		Finished = false,
		FinishTime = math.huge,
		Companion = nil,
	}

	RaceState:FireClient(player, {
		Phase = "JoinedAck",
		JoinedCount = countJoined(),
	})
end)

Players.PlayerRemoving:Connect(function(player: Player)
	lastStripTouch[player] = nil
	local entry = joinedRacers[player]
	if entry then
		cleanupRacer(entry, false)
		joinedRacers[player] = nil
	end
end)

----------------------------------------------------------------------
-- Main Race Loop (Every 2 Minutes)
----------------------------------------------------------------------
task.spawn(function()
	setStartGateOpen(false)

	while true do
		-- 1. Idle wait (2 minutes between races)
		currentPhase = "Idle"
		table.clear(joinedRacers)
		RaceState:FireAllClients({ Phase = "Idle" })

		local waitLeft = Config.Race.IntervalSeconds
		while waitLeft > 0 do
			task.wait(1)
			waitLeft -= 1
		end

		-- 2. Joining Phase (15s)
		currentPhase = "Joining"
		table.clear(joinedRacers)
		for t = Config.Race.JoinDuration, 1, -1 do
			RaceState:FireAllClients({
				Phase = "Joining",
				TimeLeft = t,
				JoinedCount = countJoined(),
			})
			task.wait(1)
		end

		-- Filter active valid racers
		local activeList: { RacerEntry } = {}
		for p, entry in joinedRacers do
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if p.Parent == Players and root and root:IsA("BasePart") and hum and hum.Health > 0 then
				table.insert(activeList, entry)
			end
		end

		if #activeList == 0 then
			RaceState:FireAllClients({ Phase = "Idle" })
			continue
		end

		-- 3. Countdown Phase (3s)
		currentPhase = "Countdown"
		setStartGateOpen(false)

		local startPositions = raceArena.StartPositions
		for i, entry in activeList do
			local p = entry.Player
			p:SetAttribute("InRace", true)
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local laneCF = startPositions[((i - 1) % #startPositions) + 1]
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = laneCF
			end
			entry.Companion = spawnRaceCompanion(p)
		end

		for c = 3, 1, -1 do
			RaceState:FireAllClients({
				Phase = "Countdown",
				TimeLeft = c,
				RacerCount = #activeList,
			})
			task.wait(1)
		end

		-- 4. Racing Phase (up to 45s)
		currentPhase = "Racing"
		setStartGateOpen(true)
		local raceStart = os.clock()
		local finishedOrder: { RacerEntry } = {}

		local hbConn = RunService.Heartbeat:Connect(function()
			for _, entry in activeList do
				if entry.Finished or entry.Player.Parent ~= Players then
					continue
				end
				local char = entry.Player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					if root.Position.Z >= raceArena.FinishZ then
						entry.Finished = true
						entry.FinishTime = os.clock() - raceStart
						table.insert(finishedOrder, entry)
					end
				end
			end
		end)

		local remaining = Config.Race.MaxRaceDuration
		while remaining > 0 do
			local allDone = true
			for _, entry in activeList do
				if entry.Player.Parent == Players and not entry.Finished then
					allDone = false
					break
				end
			end
			if allDone then
				break
			end
			RaceState:FireAllClients({
				Phase = "Racing",
				TimeLeft = remaining,
				FinishedCount = #finishedOrder,
				RacerCount = #activeList,
			})
			task.wait(0.5)
			remaining -= 0.5
		end

		hbConn:Disconnect()
		setStartGateOpen(false)

		-- 5. Results & Diamond Rewards
		currentPhase = "Results"

		-- Append unfinished racers ordered by farthest Z progress
		local unfinished: { { Entry: RacerEntry, Z: number } } = {}
		for _, entry in activeList do
			if not entry.Finished and entry.Player.Parent == Players then
				local char = entry.Player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				local z = if root and root:IsA("BasePart") then root.Position.Z else -99999
				table.insert(unfinished, { Entry = entry, Z = z })
			end
		end
		table.sort(unfinished, function(a, b)
			return a.Z > b.Z
		end)
		for _, item in unfinished do
			table.insert(finishedOrder, item.Entry)
		end

		local resultsPayload: { { Name: string, Place: number, Diamonds: number, Finished: boolean } } = {}
		for place, entry in finishedOrder do
			local baseReward = Config.Race.Rewards.Participation
			if place == 1 then
				baseReward = Config.Race.Rewards.First
			elseif place == 2 then
				baseReward = Config.Race.Rewards.Second
			elseif place == 3 then
				baseReward = Config.Race.Rewards.Third
			end

			-- Add Rebirth bonus Diamonds (+3 per Rebirth)
			local ls = entry.Player:FindFirstChild("leaderstats")
			local reb = ls and ls:FindFirstChild("Rebirths")
			local rebBonus = (reb and (reb:IsA("NumberValue") or reb:IsA("IntValue"))) and ((reb :: any).Value * Config.Rebirth.RaceDiamondsPerRebirth) or 0
			local gpMult = entry.Player:GetAttribute("GP_Diamonds2x") == true and 2 or 1
			local reward = (baseReward + rebBonus) * gpMult

			awardDiamonds(entry.Player, reward)
			table.insert(resultsPayload, {
				Name = entry.Player.DisplayName,
				Place = place,
				Diamonds = reward,
				Finished = entry.Finished,
			})
		end

		RaceState:FireAllClients({
			Phase = "Results",
			Results = resultsPayload,
		})

		task.wait(3.2)

		-- Teleport all racers safely back to their islands
		for _, entry in activeList do
			cleanupRacer(entry, true)
		end
		table.clear(joinedRacers)
	end
end)
