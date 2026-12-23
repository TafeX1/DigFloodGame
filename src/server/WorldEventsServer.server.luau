-- WorldEventsServer
-- Phase 8 Server Events:
-- 1) Flood Leviathan Core Boss (layered breakable shield nodes, hit rewards, escape wave, top/last-hit Diamond + Aura rewards, Studio debug trigger /boss)
-- 2) Fault Lines / Quake Mechanic (crack warnings on exposed pit tiles -> collapse deeper + expose Rare Vein pocket, Studio debug trigger /quake)
-- 3) Server Flood Race Mini-Event (competitive timed ore-collection race ending before flood hits halfway, Top 3 Diamond rewards + live leaderboard, Studio trigger /floodrace)

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MineManager = require(script.Parent:WaitForChild("MineManager"))

MineManager.Init()

local EVT = Config.WorldEvents
local SURFACE = Config.Mine.SurfaceY

----------------------------------------------------------------------
-- Remotes & Hooks
----------------------------------------------------------------------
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

local BossState = getRemote(Config.Remotes.BossState)
local BossHit = getRemote(Config.Remotes.BossHit)
local FaultLineFX = getRemote(Config.Remotes.FaultLineFX)
local FloodRaceState = getRemote(Config.Remotes.FloodRaceState)
local ServerAnnouncement = getRemote(Config.Remotes.ServerAnnouncement)

local function getBindable(name: string): BindableEvent
	local b = ServerStorage:FindFirstChild(name)
	if not b then
		b = Instance.new("BindableEvent")
		b.Name = name
		b.Parent = ServerStorage
	end
	return b :: BindableEvent
end

local GameHooksEvent = getBindable("GameHooks")
local BossHitHookEvent = getBindable("BossHitHook")
local TriggerLeviathanBoss = getBindable("TriggerLeviathanBoss")
local TriggerFaultLine = getBindable("TriggerFaultLine")
local TriggerFloodRace = getBindable("TriggerFloodRace")

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function getStat(player: Player, name: string): NumberValue?
	local ls = player:FindFirstChild("leaderstats")
	local st = ls and ls:FindFirstChild(name)
	if st and (st:IsA("NumberValue") or st:IsA("IntValue")) then
		return st :: any
	end
	return nil
end

local function addDiamonds(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local dia = getStat(player, "Diamonds")
	if dia then
		dia.Value = math.clamp(math.floor(dia.Value + amount), 0, 1e12)
	end
end

local function addIslandCurrency(player: Player, worldId: number, amount: number)
	if amount <= 0 then
		return
	end
	local attr = Config.GetCurrencyAttr(worldId)
	local curAttr = player:GetAttribute(attr)
	local cur = typeof(curAttr) == "number" and curAttr or 0
	local nextVal = math.clamp(math.floor(cur + amount), 0, 1e12)
	player:SetAttribute(attr, nextVal)
	if worldId == 1 then
		local cash = getStat(player, "Cash")
		if cash then
			cash.Value = nextVal
		end
	end
end

local function getOccupiedWorlds(): { number }
	local set: { [number]: boolean } = {}
	local out: { number } = {}
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local wid = MineManager.GetNearestWorldId(root.Position)
			if not set[wid] then
				set[wid] = true
				table.insert(out, wid)
			end
		end
	end
	if #out == 0 then
		table.insert(out, 1)
	end
	return out
end

local function grantLeviathanAura(player: Player, seconds: number)
	local nowT = os.time()
	local curC = player:GetAttribute("TempBoostEnd")
	player:SetAttribute("TempBoostEnd", (typeof(curC) == "number" and math.max(nowT, curC) or nowT) + seconds)
	local curD = player:GetAttribute("TempDigBoostEnd")
	player:SetAttribute("TempDigBoostEnd", (typeof(curD) == "number" and math.max(nowT, curD) or nowT) + seconds)

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local old = root:FindFirstChild("LeviathanAura")
		if old then
			old:Destroy()
		end
		local aura = Instance.new("ParticleEmitter")
		aura.Name = "LeviathanAura"
		aura.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		aura.Color = ColorSequence.new(Color3.fromRGB(55, 225, 255), Color3.fromRGB(185, 80, 255))
		aura.LightEmission = 1
		aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0) })
		aura.Lifetime = NumberRange.new(0.5, 1.0)
		aura.Speed = NumberRange.new(3, 6)
		aura.SpreadAngle = Vector2.new(180, 180)
		aura.Rate = 22
		aura.Parent = root
		Debris:AddItem(aura, seconds)
	end
end

----------------------------------------------------------------------
-- 1. Flood Leviathan / Core Boss Event
----------------------------------------------------------------------
type BossNodeData = {
	Part: Part,
	WorldId: number,
	HP: number,
	MaxHP: number,
	Label: TextLabel,
}

local bossActive = false
local bossFolder: Folder? = nil
local bossNodes: { [BasePart]: BossNodeData } = {}
local bossTotalHP = 0
local bossMaxHP = 1
local bossRemainingNodes = 0
local bossContributors: { [Player]: number } = {}
local bossLastHitter: Player? = nil

local function clearBossModels()
	table.clear(bossNodes)
	if bossFolder then
		bossFolder:Destroy()
		bossFolder = nil
	end
end

local function spawnBossOnWorld(folder: Folder, worldId: number)
	local wDef = Config.GetWorld(worldId)
	local origin = wDef.Origin
	local centerPos = origin + Vector3.new(0, SURFACE + 5.5, 0)

	-- Sculpted Dramatic Leviathan Core Crystal + Dual Tilted Gyro Rings + Energy Spires
	local core = Instance.new("Part")
	core.Name = "LeviathanCore_W" .. tostring(worldId)
	core.Anchored = true
	core.CanCollide = false
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(11, 11, 11)
	core.Position = centerPos + Vector3.new(0, 4.5, 0)
	core.Color = wDef.AccentColor:Lerp(Color3.fromRGB(155, 50, 255), 0.5)
	core.Material = Enum.Material.Neon
	core.Parent = folder

	local coreAtt = Instance.new("Attachment")
	coreAtt.Parent = core

	local coreLight = Instance.new("PointLight")
	coreLight.Color = Color3.fromRGB(165, 85, 255)
	coreLight.Range = 45
	coreLight.Brightness = 3.0
	coreLight.Parent = core

	local coreSparks = Instance.new("ParticleEmitter")
	coreSparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	coreSparks.Color = ColorSequence.new(Color3.fromRGB(70, 235, 255), Color3.fromRGB(215, 75, 255))
	coreSparks.LightEmission = 1
	coreSparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	coreSparks.Lifetime = NumberRange.new(0.6, 1.2)
	coreSparks.Speed = NumberRange.new(6, 14)
	coreSparks.SpreadAngle = Vector2.new(180, 180)
	coreSparks.Rate = 26
	coreSparks.Parent = core

	-- Dual tilted glowing Gyro Rings & vertical crystal spires
	for rIdx = 1, 2 do
		local ring = Instance.new("Part")
		ring.Name = "CoreGyro_" .. tostring(rIdx)
		ring.Anchored = true
		ring.CanCollide = false
		ring.Size = Vector3.new(19, 1.1, 19)
		ring.CFrame = CFrame.new(core.Position) * CFrame.Angles(math.rad(rIdx == 1 and 28 or -28), math.rad(rIdx * 45), math.rad(rIdx == 1 and 18 or -18))
		ring.Color = rIdx == 1 and Color3.fromRGB(55, 225, 255) or Color3.fromRGB(255, 75, 210)
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.22
		ring.Parent = folder
	end
	for _, sy in { -8.5, 8.5 } do
		local spire = Instance.new("Part")
		spire.Name = "CoreSpire"
		spire.Anchored = true
		spire.CanCollide = false
		spire.Size = Vector3.new(3.2, 7.5, 3.2)
		spire.CFrame = CFrame.new(core.Position + Vector3.new(0, sy, 0)) * CFrame.Angles(0, math.rad(45), 0)
		spire.Color = Color3.fromRGB(40, 24, 68)
		spire.Material = Enum.Material.Basalt
		spire.Parent = folder
	end

	-- 6 Sculpted Crystal Shield Nodes linked to the Core via glowing Energy Beams!
	local nodeHP = math.max(18, math.round(24 * wDef.HPMult))
	local radius = 14.5
	for i = 1, EVT.BossNodeCount do
		local angle = (i / EVT.BossNodeCount) * math.pi * 2
		local nPos = centerPos + Vector3.new(math.cos(angle) * radius, (i % 2 == 0) and 3.0 or 1.2, math.sin(angle) * radius)

		local node = Instance.new("Part")
		node.Name = string.format("BossNode_W%d_%d", worldId, i)
		node.Anchored = true
		node.CanCollide = true
		node.Size = Vector3.new(4.6, 6.8, 4.6)
		node.CFrame = CFrame.new(nPos) * CFrame.Angles(0, angle + math.rad(45), math.rad(14))
		node.Color = Color3.fromRGB(65, 225, 255):Lerp(wDef.AccentColor, 0.35)
		node.Material = Enum.Material.Neon
		node:SetAttribute("BossNode", true)
		node:SetAttribute("WorldId", worldId)
		node.Parent = folder

		-- Top crystal cap & energy beam tether into the Leviathan Core
		local cap = Instance.new("Part")
		cap.Name = "NodeCap"
		cap.Anchored = true
		cap.CanCollide = false
		cap.Size = Vector3.new(2.8, 2.8, 2.8)
		cap.CFrame = node.CFrame * CFrame.new(0, 4.2, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45))
		cap.Color = Color3.new(1, 1, 1):Lerp(node.Color, 0.35)
		cap.Material = Enum.Material.Neon
		cap.Parent = node

		local nodeAtt = Instance.new("Attachment")
		nodeAtt.Parent = node
		local tether = Instance.new("Beam")
		tether.Attachment0 = nodeAtt
		tether.Attachment1 = coreAtt
		tether.Color = ColorSequence.new(node.Color, Color3.fromRGB(255, 75, 210))
		tether.Width0 = 0.75
		tether.Width1 = 1.25
		tether.LightEmission = 1
		tether.FaceCamera = true
		tether.Parent = node

		local hl = Instance.new("Highlight")
		hl.FillColor = Color3.fromRGB(120, 240, 255)
		hl.FillTransparency = 0.55
		hl.OutlineColor = Color3.new(1, 1, 1)
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Parent = node

		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(8, 0, 2.2, 0)
		bb.StudsOffset = Vector3.new(0, 4.5, 0)
		bb.MaxDistance = 95
		bb.LightInfluence = 0
		bb.Parent = node

		local lbl = Instance.new("TextLabel")
		lbl.BackgroundTransparency = 1
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = string.format("SHIELD %d/%d", nodeHP, nodeHP)
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(165, 245, 255)
		lbl.TextStrokeTransparency = 0
		lbl.Parent = bb

		bossNodes[node] = {
			Part = node,
			WorldId = worldId,
			HP = nodeHP,
			MaxHP = nodeHP,
			Label = lbl,
		}
		bossTotalHP += nodeHP
		bossRemainingNodes += 1
	end
end

local function broadcastBossHUD(phase: string, timeLeft: number)
	local frac = bossMaxHP > 0 and math.clamp(bossTotalHP / bossMaxHP, 0, 1) or 0
	BossState:FireAllClients({
		Active = phase ~= "Idle",
		Phase = phase,
		TimeLeft = math.max(0, math.ceil(timeLeft)),
		NodesLeft = bossRemainingNodes,
		HPFraction = frac,
	})
	if phase == "Shield" then
		MineManager.SetWatchtowerOverride(
			true,
			"🐉 LEVIATHAN CORE BOSS!",
			string.format("SHIELD: %d NODES • %ds", bossRemainingNodes, math.max(0, math.ceil(timeLeft))),
			Color3.fromRGB(165, 95, 255)
		)
	elseif phase == "Escape" then
		MineManager.SetWatchtowerOverride(
			true,
			"🌊 LEVIATHAN SURGE!",
			string.format("REACH SAFETY • %ds!", math.max(0, math.ceil(timeLeft))),
			Color3.fromRGB(255, 80, 95)
		)
	else
		MineManager.SetWatchtowerOverride(false, nil, nil, nil)
	end
end

BossHitHookEvent.Event:Connect(function(player: Player, nodePart: BasePart, dmg: number)
	if not bossActive then
		return
	end
	local nd = bossNodes[nodePart]
	if not nd or nd.HP <= 0 then
		return
	end

	local dealt = math.min(nd.HP, math.max(1, math.floor(dmg)))
	nd.HP -= dealt
	bossTotalHP = math.max(0, bossTotalHP - dealt)
	bossContributors[player] = (bossContributors[player] or 0) + dealt
	bossLastHitter = player

	local wDef = Config.GetWorld(nd.WorldId)
	local hitCash = math.max(15, math.round(25 * wDef.ValueMult))
	addIslandCurrency(player, nd.WorldId, hitCash)

	local gotDiamond = math.random() < EVT.BossHitDiamondChance
	if gotDiamond then
		addDiamonds(player, 1)
	end

	local shattered = nd.HP <= 0
	if shattered then
		bossRemainingNodes = math.max(0, bossRemainingNodes - 1)
		bossNodes[nodePart] = nil
		nodePart:Destroy()
	else
		nd.Label.Text = string.format("SHIELD %d/%d", nd.HP, nd.MaxHP)
	end

	BossHit:FireAllClients({
		Position = nodePart.Position,
		DiggerId = player.UserId,
		Cash = hitCash,
		CurrencyIcon = wDef.CurrencyIcon,
		GotDiamond = gotDiamond,
		Shattered = shattered,
	})
end)

local function runLeviathanBoss()
	if bossActive then
		return
	end
	bossActive = true
	clearBossModels()
	table.clear(bossContributors)
	bossLastHitter = nil
	bossTotalHP = 0
	bossRemainingNodes = 0

	local folder = Instance.new("Folder")
	folder.Name = "LeviathanCoreBoss"
	folder.Parent = Workspace
	bossFolder = folder

	local occupied = getOccupiedWorlds()
	for _, wid in occupied do
		MineManager.EnsureWorldBuilt(wid)
		spawnBossOnWorld(folder, wid)
	end
	bossMaxHP = math.max(1, bossTotalHP)

	ServerAnnouncement:FireAllClients(
		"🐉 FLOOD LEVIATHAN AWAKENS!",
		"Dig the glowing Crystal Shield Nodes at the pit center for Cash & 💎!",
		Color3.fromRGB(165, 95, 255)
	)

	-- Phase A: Shield Destruction
	local endTime = os.clock() + EVT.BossDuration
	while bossActive and bossRemainingNodes > 0 do
		local rem = endTime - os.clock()
		broadcastBossHUD("Shield", rem)
		if rem <= 0 then
			break
		end
		task.wait(0.5)
	end

	local shieldBroken = (bossRemainingNodes <= 0)
	clearBossModels()

	-- Phase B: Escape Surge Wave
	ServerAnnouncement:FireAllClients(
		shieldBroken and "💥 CORE SHATTERED — ESCAPE SURGE!" or "🌊 LEVIATHAN SURGE — ESCAPE NOW!",
		"Reach the Safe Zone surface in 10s for a Safe Bonus (+4 💎)!",
		Color3.fromRGB(255, 95, 85)
	)

	local escEnd = os.clock() + EVT.BossEscapeDuration
	while true do
		local rem = escEnd - os.clock()
		broadcastBossHUD("Escape", rem)
		if rem <= 0 then
			break
		end
		task.wait(0.5)
	end

	-- Tally Top Contributors, Last Hit & Safe Bonus
	local ranked: { { Player: Player, Damage: number } } = {}
	for p, dmg in bossContributors do
		if p.Parent and dmg > 0 then
			table.insert(ranked, { Player = p, Damage = dmg })
		end
	end
	table.sort(ranked, function(a, b)
		return a.Damage > b.Damage
	end)

	local artDropHook = ServerStorage:FindFirstChild("ArtifactDropHook")
	local topRewarded: { [Player]: number } = {}
	for i = 1, math.min(3, #ranked) do
		local p = ranked[i].Player
		local bonus = EVT.BossTopDiamonds[i] or 5
		addDiamonds(p, bonus)
		grantLeviathanAura(p, EVT.BossAuraSeconds)
		topRewarded[p] = (topRewarded[p] or 0) + bonus
		if artDropHook and artDropHook:IsA("BindableEvent") then
			artDropHook:Fire(p, "Boss")
		end
	end
	if shieldBroken and bossLastHitter and bossLastHitter.Parent then
		addDiamonds(bossLastHitter, EVT.BossLastHitDiamonds)
		grantLeviathanAura(bossLastHitter, EVT.BossAuraSeconds)
		topRewarded[bossLastHitter] = (topRewarded[bossLastHitter] or 0) + EVT.BossLastHitDiamonds
	end

	-- Safe Bonus for anyone who reached the surface Safe Zone
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and root.Position.Y >= SURFACE - 2 then
			if bossContributors[p] or #ranked == 0 then
				addDiamonds(p, EVT.BossSafeBonusDiamonds)
				local wid = MineManager.GetNearestWorldId(root.Position)
				addIslandCurrency(p, wid, math.max(50, math.round(120 * Config.GetWorld(wid).ValueMult)))
			end
		end
	end

	if #ranked > 0 then
		local winnerName = ranked[1].Player.DisplayName
		ServerAnnouncement:FireAllClients(
			"🏆 LEVIATHAN BOSS DEFEATED!",
			string.format("Top Striker: %s (+%d 💎 + 90s Leviathan Aura!)", winnerName, topRewarded[ranked[1].Player] or 15),
			Color3.fromRGB(65, 225, 115)
		)
	end

	bossActive = false
	broadcastBossHUD("Idle", 0)
end

----------------------------------------------------------------------
-- 2. Fault Lines / Quake Mechanic
----------------------------------------------------------------------
local faultBusy = false

local function runFaultLineQuake()
	if faultBusy then
		return
	end
	faultBusy = true

	local occupied = getOccupiedWorlds()
	local targetParts: { BasePart } = {}
	local warnPositions: { Vector3 } = {}
	local warningFXParts: { Instance } = {}

	for _, wid in occupied do
		local blocks = MineManager.GetActivePitBlocks(wid)
		if #blocks > 0 then
			local picks = math.min(EVT.FaultLineTiles, #blocks)
			local chosen: { [number]: boolean } = {}
			for _ = 1, picks do
				local idx = math.random(1, #blocks)
				if not chosen[idx] then
					chosen[idx] = true
					local part = blocks[idx]
					table.insert(targetParts, part)
					table.insert(warnPositions, part.Position)

					-- Glowing red-orange crack warning plate + outline
					local hl = Instance.new("Highlight")
					hl.Name = "FaultWarningHL"
					hl.FillColor = Color3.fromRGB(255, 75, 30)
					hl.FillTransparency = 0.45
					hl.OutlineColor = Color3.fromRGB(255, 215, 55)
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Parent = part
					table.insert(warningFXParts, hl)
				end
			end
		end
	end

	if #targetParts == 0 then
		faultBusy = false
		return
	end

	FaultLineFX:FireAllClients("Warning", warnPositions)
	task.wait(EVT.FaultLineCountdown)

	local collapsePositions: { Vector3 } = {}
	for _, fx in warningFXParts do
		if fx.Parent then
			fx:Destroy()
		end
	end
	for _, part in targetParts do
		if part.Parent then
			local pos = MineManager.CollapseFaultTile(part)
			if pos then
				table.insert(collapsePositions, pos)
			end
		end
	end

	if #collapsePositions > 0 then
		FaultLineFX:FireAllClients("Collapse", collapsePositions)
	end
	faultBusy = false
end

----------------------------------------------------------------------
-- 3. Server Flood Race Mini-Event (Ore Value Race Before Halfway Flood)
----------------------------------------------------------------------
local floodRaceActive = false
local raceScores: { [Player]: number } = {}

GameHooksEvent.Event:Connect(function(player: Player, hookType: string, amount: number)
	if floodRaceActive and hookType == "BlockValue" and typeof(amount) == "number" and amount > 0 then
		raceScores[player] = (raceScores[player] or 0) + math.floor(amount)
	end
end)

local function buildTopRaceRows(): { { Name: string, Score: number } }
	local list: { { Name: string, Score: number, Player: Player } } = {}
	for p, sc in raceScores do
		if p.Parent and sc > 0 then
			table.insert(list, { Name = p.DisplayName, Score = sc, Player = p })
		end
	end
	table.sort(list, function(a, b)
		return a.Score > b.Score
	end)
	local out: { { Name: string, Score: number } } = {}
	for i = 1, math.min(5, #list) do
		table.insert(out, { Name = list[i].Name, Score = list[i].Score })
	end
	return out
end

local function runServerFloodRace()
	if floodRaceActive then
		return
	end
	floodRaceActive = true
	table.clear(raceScores)

	ServerAnnouncement:FireAllClients(
		"🏁 SERVER FLOOD ORE RACE!",
		"Mine the highest ore value before the flood hits halfway! Top 3 win 💎!",
		Color3.fromRGB(55, 205, 255)
	)

	local endTime = os.clock() + EVT.FloodRaceDuration
	while floodRaceActive do
		local rem = endTime - os.clock()
		local floodPhase = ReplicatedStorage:GetAttribute("FloodPhase")
		local floodLeft = ReplicatedStorage:GetAttribute("FloodTimeLeft")
		local hitHalfway = (floodPhase == "Flood") and typeof(floodLeft) == "number" and floodLeft <= (Config.Flood.RiseDuration * 0.5)

		FloodRaceState:FireAllClients({
			Active = true,
			TimeLeft = math.max(0, math.ceil(rem)),
			Board = buildTopRaceRows(),
		})

		if rem <= 0 or hitHalfway then
			break
		end
		task.wait(1)
	end

	-- Award Top 3 Diamonds
	local ranked: { { Player: Player, Score: number } } = {}
	for p, sc in raceScores do
		if p.Parent and sc > 0 then
			table.insert(ranked, { Player = p, Score = sc })
		end
	end
	table.sort(ranked, function(a, b)
		return a.Score > b.Score
	end)

	local winnersSummary = {}
	for i = 1, math.min(3, #ranked) do
		local p = ranked[i].Player
		local reward = EVT.FloodRaceRewards[i] or 5
		addDiamonds(p, reward)
		table.insert(winnersSummary, string.format("#%d %s (+%d 💎)", i, p.DisplayName, reward))
	end

	local summaryText = #winnersSummary > 0 and table.concat(winnersSummary, "  •  ") or "No ore mined this race!"
	FloodRaceState:FireAllClients({
		Active = false,
		TimeLeft = 0,
		Board = buildTopRaceRows(),
		Summary = summaryText,
	})
	if #winnersSummary > 0 then
		ServerAnnouncement:FireAllClients("🏆 FLOOD ORE RACE WINNERS!", summaryText, Color3.fromRGB(255, 205, 55))
	end

	floodRaceActive = false
end

----------------------------------------------------------------------
-- Debug / Admin Triggers (Studio & Game Creator)
----------------------------------------------------------------------
TriggerLeviathanBoss.Event:Connect(function()
	task.spawn(runLeviathanBoss)
end)
TriggerFaultLine.Event:Connect(function()
	task.spawn(runFaultLineQuake)
end)
TriggerFloodRace.Event:Connect(function()
	task.spawn(runServerFloodRace)
end)

local function hookAdminChat(player: Player)
	player.Chatted:Connect(function(msg: string)
		if not RunService:IsStudio() and player.UserId ~= game.CreatorId then
			return
		end
		local cmd = string.lower(msg)
		if cmd == "/boss" then
			task.spawn(runLeviathanBoss)
		elseif cmd == "/quake" then
			task.spawn(runFaultLineQuake)
		elseif cmd == "/floodrace" then
			task.spawn(runServerFloodRace)
		end
	end)
end

Players.PlayerAdded:Connect(hookAdminChat)
for _, p in Players:GetPlayers() do
	hookAdminChat(p)
end
Players.PlayerRemoving:Connect(function(p)
	bossContributors[p] = nil
	raceScores[p] = nil
	if bossLastHitter == p then
		bossLastHitter = nil
	end
end)

----------------------------------------------------------------------
-- Periodic Schedulers
----------------------------------------------------------------------
task.spawn(function()
	while true do
		task.wait(EVT.BossInterval)
		if #Players:GetPlayers() > 0 then
			runLeviathanBoss()
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(EVT.FaultLineInterval)
		if #Players:GetPlayers() > 0 and ReplicatedStorage:GetAttribute("FloodPhase") == "Digging" then
			runFaultLineQuake()
		end
	end
end)

task.spawn(function()
	task.wait(60) -- offset from Boss interval so events interleave nicely
	while true do
		task.wait(EVT.FloodRaceInterval)
		if #Players:GetPlayers() > 0 then
			runServerFloodRace()
		end
	end
end)

print("[WorldEventsServer] Phase 8 Leviathan Core Boss, Fault Lines & Flood Race ready (Studio cmds: /boss, /quake, /floodrace)")
