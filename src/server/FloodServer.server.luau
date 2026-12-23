-- FloodServer
-- Runs the continuous multi-world flood cycle cleanly across all 20 Islands:
-- ONLY animates & checks FloodWater for islands that currently have players in them!
-- Supports Flood Shield (protects 50% of Backpack cash & items when washed away once).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

local FLOOD = Config.Flood
local bounds = MineManager.GetPitBounds()
local PIT_WIDTH = bounds.Half * 2

----------------------------------------------------------------------
-- Remotes & GameHooks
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

local FloodState = getRemote(Config.Remotes.FloodState)
local FloodEvent = getRemote(Config.Remotes.FloodEvent)
local SpecialEventBanner = getRemote(Config.Remotes.SpecialEventBanner)

local gameHooks = ServerStorage:FindFirstChild("GameHooks")
if not gameHooks then
	gameHooks = Instance.new("BindableEvent")
	gameHooks.Name = "GameHooks"
	gameHooks.Parent = ServerStorage
end
local GameHooksEvent = gameHooks :: BindableEvent

----------------------------------------------------------------------
-- Lazy-Created Per-World FloodWater Volumes
----------------------------------------------------------------------
type FloodVolume = {
	WorldId: number,
	Origin: Vector3,
	Part: Part,
}

local floodVolumes: { [number]: FloodVolume } = {}
local activeColor = Config.SpecialEvents.Normal.WaterColor

local function getOrCreateVolume(worldId: number): FloodVolume
	local existing = floodVolumes[worldId]
	if existing then
		return existing
	end
	local worldDef = Config.GetWorld(worldId)
	local p = Instance.new("Part")
	p.Name = "FloodWater_W" .. tostring(worldId)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Color = activeColor
	p.Material = Enum.Material.Neon
	p.Transparency = 1
	p.Size = Vector3.new(PIT_WIDTH, 1, PIT_WIDTH)
	p.Position = worldDef.Origin + Vector3.new(0, bounds.BottomY - 2, 0)
	p.Parent = MineManager.GetMapFolder()

	local vol: FloodVolume = { WorldId = worldId, Origin = worldDef.Origin, Part = p }
	floodVolumes[worldId] = vol
	return vol
end

local lastWashed: { [Player]: number } = {}
local airPocketStart: { [Player]: number } = {}
local airPocketNotified: { [Player]: boolean } = {}
Players.PlayerRemoving:Connect(function(player)
	lastWashed[player] = nil
	airPocketStart[player] = nil
	airPocketNotified[player] = nil
end)

local function getOccupiedWorlds(): { [number]: boolean }
	local occupied: { [number]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			occupied[MineManager.GetNearestWorldId(root.Position)] = true
		end
	end
	return occupied
end

local function setOccupiedFloodLevels(topY: number, visible: boolean)
	if not visible then
		for _, vol in floodVolumes do
			if vol.Part.Transparency < 1 then
				vol.Part.Transparency = 1
				vol.Part.Size = Vector3.new(PIT_WIDTH, 1, PIT_WIDTH)
				vol.Part.Position = vol.Origin + Vector3.new(0, bounds.BottomY - 2, 0)
			end
		end
		return
	end

	local occupied = getOccupiedWorlds()
	local height = math.max(0.5, topY - bounds.BottomY)
	for worldId in occupied do
		local vol = getOrCreateVolume(worldId)
		vol.Part.Color = activeColor
		vol.Part.Transparency = 0.35
		vol.Part.Size = Vector3.new(PIT_WIDTH, height, PIT_WIDTH)
		vol.Part.Position = vol.Origin + Vector3.new(0, bounds.BottomY + height * 0.5, 0)
	end
	-- Hide any volumes for worlds that are now empty
	for worldId, vol in floodVolumes do
		if not occupied[worldId] and vol.Part.Transparency < 1 then
			vol.Part.Transparency = 1
		end
	end
end

local triggerGoldRush = ServerStorage:FindFirstChild("TriggerGoldRush")
if not triggerGoldRush then
	triggerGoldRush = Instance.new("BindableEvent")
	triggerGoldRush.Name = "TriggerGoldRush"
	triggerGoldRush.Parent = ServerStorage
end
(triggerGoldRush :: BindableEvent).Event:Connect(function()
	local goldEvt = Config.SpecialEvents.GoldRush
	activeColor = goldEvt.WaterColor
	ReplicatedStorage:SetAttribute("ActiveEvent", goldEvt.Key)
	MineManager.SetLuckyChance(goldEvt.LuckyChance)
end)

local function broadcastState(phase: string, timeLeft: number, totalTime: number)
	local rounded = math.max(0, math.ceil(timeLeft))
	ReplicatedStorage:SetAttribute("FloodPhase", phase)
	ReplicatedStorage:SetAttribute("FloodTimeLeft", rounded)
	ReplicatedStorage:SetAttribute("FloodTotalTime", totalTime)
	FloodState:FireAllClients(phase, rounded, totalTime)

	local evtKey = ReplicatedStorage:GetAttribute("ActiveEvent")
	local evtName = (typeof(evtKey) == "string" and evtKey ~= "Normal") and (evtKey:upper() .. " EVENT") or "FLOOD WATCH"
	if phase == "Warning" then
		MineManager.UpdateWatchtowers("⚠️ FLOOD FEVER (2x)", string.format("FLOOD IN %ds!", rounded), Color3.fromRGB(255, 95, 65))
	elseif phase == "Flood" then
		MineManager.UpdateWatchtowers("🌊 FLOOD RISING!", string.format("2x RISK • %ds LEFT", rounded), Color3.fromRGB(255, 55, 75))
	elseif phase == "Resetting" then
		MineManager.UpdateWatchtowers("🔄 DRAINING PIT", string.format("NEXT ROUND: %ds", rounded), Color3.fromRGB(65, 200, 255))
	else
		MineManager.UpdateWatchtowers(evtName, string.format("DIGGING • %ds", rounded), Color3.fromRGB(70, 235, 130))
	end
end

local function getStat(player: Player, name: string): NumberValue?
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(name)
	if stat and (stat:IsA("NumberValue") or stat:IsA("IntValue")) then
		return stat :: any
	end
	return nil
end

local function washAwayPlayer(player: Player, worldId: number)
	local backpack = getStat(player, "Backpack")
	local hasDiamondShield = player:GetAttribute("DiamondFloodShield") == true
	local hasInsurance = player:GetAttribute("GP_FloodInsurance") == true
	local hasShield = player:GetAttribute("HasFloodShield") == true
	local lostAmount = 0

	if hasDiamondShield then
		player:SetAttribute("DiamondFloodShield", false)
		FloodEvent:FireClient(player, "DiamondShieldSaved", 0)
	elseif hasInsurance or hasShield then
		if not hasInsurance then
			player:SetAttribute("HasFloodShield", false)
		end
		if backpack and backpack.Value > 0 then
			local kept = math.floor(backpack.Value * 0.5)
			lostAmount = backpack.Value - kept
			backpack.Value = kept
		end
		local itemsAttr = player:GetAttribute("BackpackItems")
		local items = typeof(itemsAttr) == "number" and math.floor(itemsAttr) or 0
		player:SetAttribute("BackpackItems", math.floor(items * 0.5))
		FloodEvent:FireClient(player, "ShieldSaved", lostAmount)
	else
		if backpack and backpack.Value > 0 then
			lostAmount = backpack.Value
			backpack.Value = 0
		end
		player:SetAttribute("BackpackItems", 0)
		FloodEvent:FireClient(player, "WashedAway", lostAmount)
	end

	local character = player.Character
	if character then
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		character:PivotTo(MineManager.GetWorldSpawnCFrame(worldId))
	end
end

local function checkPlayersInFlood(topY: number, everWashed: { [Player]: boolean }?)
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		if now - (lastWashed[player] or 0) >= FLOOD.WashCooldown then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
				local pos = root.Position
				if pos.Y < bounds.SurfaceY - FLOOD.SafeSurfaceBuffer and pos.Y <= topY + 2.0 then
					local worldId = MineManager.GetNearestWorldId(pos)
					local origin = Config.GetWorld(worldId).Origin
					if math.abs(pos.X - origin.X) <= bounds.Half + 1.5 and math.abs(pos.Z - origin.Z) <= bounds.Half + 1.5 then
						-- Air Pocket brief breathing/safety grace inside deeper pit layers!
						if MineManager.IsInAirPocket(worldId, pos) then
							local startT = airPocketStart[player]
							if not startT then
								airPocketStart[player] = now
								startT = now
								if not airPocketNotified[player] then
									airPocketNotified[player] = true
									FloodEvent:FireClient(player, "AirPocketSafe", 0)
								end
							end
							if (now - startT) <= Config.AirPocket.SafeBonusSeconds then
								continue
							end
						end
						lastWashed[player] = now
						if everWashed then
							everWashed[player] = true
						end
						washAwayPlayer(player, worldId)
					end
				end
			end
		end
	end
end

local function runCountdown(phase: string, duration: number)
	local endTime = os.clock() + duration
	local lastSent = -1
	while true do
		local remaining = endTime - os.clock()
		local sec = math.max(0, math.ceil(remaining))
		if sec ~= lastSent then
			lastSent = sec
			broadcastState(phase, sec, duration)
		end
		if remaining <= 0 then
			break
		end
		task.wait(0.1)
	end
end

local function runFloodRise(evt: Config.SpecialEventDef)
	local duration = FLOOD.RiseDuration / evt.RiseSpeedMult
	local startTime = os.clock()
	local targetTopY = bounds.SurfaceY - 0.15
	local everWashedThisRound: { [Player]: boolean } = {}
	table.clear(airPocketStart)
	table.clear(airPocketNotified)
	local lastSent = -1

	while true do
		local elapsed = os.clock() - startTime
		local alpha = math.clamp(elapsed / duration, 0, 1)
		local topY = bounds.BottomY + (targetTopY - bounds.BottomY) * alpha

		setOccupiedFloodLevels(topY, true)

		local remaining = math.max(0, math.ceil(duration - elapsed))
		if remaining ~= lastSent then
			lastSent = remaining
			broadcastState("Flood", remaining, duration)
		end

		checkPlayersInFlood(topY, everWashedThisRound)

		if alpha >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end

	for _, player in Players:GetPlayers() do
		-- Overcharge Altar Risk Penalty: if Overcharged & failed to sell before flood surge peaked!
		local ocEnd = player:GetAttribute("OverchargeEnd")
		if typeof(ocEnd) == "number" and ocEnd > os.time() then
			local bpStat = getStat(player, "Backpack")
			if bpStat and bpStat.Value > 0 then
				if player:GetAttribute("DiamondFloodShield") == true then
					player:SetAttribute("DiamondFloodShield", false)
					FloodEvent:FireClient(player, "DiamondShieldSaved", 0)
				else
					local kept = math.floor(bpStat.Value * Config.Overcharge.PenaltyKeepFraction)
					local lost = bpStat.Value - kept
					bpStat.Value = kept
					local itemsAttr = player:GetAttribute("BackpackItems")
					local items = typeof(itemsAttr) == "number" and math.floor(itemsAttr) or 0
					player:SetAttribute("BackpackItems", math.floor(items * Config.Overcharge.PenaltyKeepFraction))
					player:SetAttribute("OverchargeEnd", 0)
					player:SetAttribute("OverchargeMult", 1)
					FloodEvent:FireClient(player, "OverchargePenalty", lost)
				end
			end
		end

		if not everWashedThisRound[player] then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
				if root.Position.Y >= bounds.SurfaceY - FLOOD.SafeSurfaceBuffer - 1 then
					local escapes = getStat(player, "Escapes")
					if escapes then
						escapes.Value += 1
					end
					-- Clutch Escape Bonus: surviving with unbanked ore grants +3 bonus Diamonds!
					local bp = getStat(player, "Backpack")
					local clutchBonus = 0
					if bp and bp.Value > 0 then
						local dia = getStat(player, "Diamonds")
						if dia then
							dia.Value += 3
							clutchBonus = 3
						end
					end
					GameHooksEvent:Fire(player, "SurviveFloods", 1)
					FloodEvent:FireClient(player, "Survived", clutchBonus)
				end
			end
		end
	end
end

local function runDrainAndReset(nextLuckyChance: number)
	local duration = FLOOD.ResetDuration
	local startTime = os.clock()
	local startTopY = bounds.SurfaceY - 0.15
	local drainTime = duration * 0.75
	local lastSent = -1
	local mineResetDone = false

	while true do
		local elapsed = os.clock() - startTime
		local remaining = math.max(0, math.ceil(duration - elapsed))
		if remaining ~= lastSent then
			lastSent = remaining
			broadcastState("Resetting", remaining, duration)
		end

		if elapsed < drainTime then
			local alpha = math.clamp(elapsed / drainTime, 0, 1)
			local topY = startTopY + (bounds.BottomY - startTopY) * alpha
			setOccupiedFloodLevels(topY, true)
			checkPlayersInFlood(topY, nil)
		else
			setOccupiedFloodLevels(bounds.BottomY, false)
			if not mineResetDone then
				mineResetDone = true
				MineManager.SetLuckyChance(nextLuckyChance)
				MineManager.ResetMine()
			end
		end

		if elapsed >= duration then
			break
		end
		RunService.Heartbeat:Wait()
	end

	setOccupiedFloodLevels(bounds.BottomY, false)
	if not mineResetDone then
		MineManager.SetLuckyChance(nextLuckyChance)
		MineManager.ResetMine()
	end
end

local function pickEventForRound(roundNum: number): Config.SpecialEventDef
	local cycle = Config.SpecialEventCycle
	if roundNum % 2 == 0 and typeof(cycle) == "table" and #cycle > 0 then
		local cycleIdx = ((math.floor(roundNum / 2) - 1) % #cycle) + 1
		local key = cycle[cycleIdx]
		return Config.GetSpecialEvent(typeof(key) == "string" and key or "Normal")
	end
	return Config.SpecialEvents.Normal
end

task.spawn(function()
	local roundNum = 1
	while true do
		local evt = pickEventForRound(roundNum)
		local nextEvt = pickEventForRound(roundNum + 1)

		activeColor = evt.WaterColor
		ReplicatedStorage:SetAttribute("ActiveEvent", evt.Key)
		setOccupiedFloodLevels(bounds.BottomY, false)

		if evt.Key ~= "Normal" then
			SpecialEventBanner:FireAllClients(evt.Key, evt.Title, evt.Subtitle)
		end

		runCountdown("Digging", evt.DigDuration)
		runCountdown("Warning", FLOOD.WarningDuration)
		runFloodRise(evt)
		runDrainAndReset(nextEvt.LuckyChance)

		roundNum += 1
	end
end)

print("[FloodServer] 20-Island Performance-Optimized Flood & Shield system started")
