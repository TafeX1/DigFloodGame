-- MonetizationServer
-- Full MarketplaceService integration with placeholder IDs (0 by default):
-- 5 Gamepasses (2x Cash Forever, VIP, Auto-Sell, 2x Diamonds, Flood Insurance)
-- 4 Dev Products (Server Gold Rush, Server 2x Luck 10m, +50 Diamonds, +250 Diamonds)
-- with duplicate-safe ProcessReceipt, [VIP] badge, and Server-Wide Announcements.

local MarketplaceService = game:GetService("MarketplaceService")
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

local PromptPurchase = getRemote(Config.Remotes.PromptPurchase)
local StoreFeedback = getRemote(Config.Remotes.StoreFeedback)
local ServerAnnouncement = getRemote(Config.Remotes.ServerAnnouncement)

local triggerGoldRush = ServerStorage:FindFirstChild("TriggerGoldRush")
if not triggerGoldRush then
	triggerGoldRush = Instance.new("BindableEvent")
	triggerGoldRush.Name = "TriggerGoldRush"
	triggerGoldRush.Parent = ServerStorage
end
local TriggerGoldRushEvent = triggerGoldRush :: BindableEvent

local processedReceipts: { [string]: boolean } = {}

----------------------------------------------------------------------
-- VIP Overhead Tag Helper
----------------------------------------------------------------------
local function applyVIPTag(player: Player, char: Model?)
	if player:GetAttribute("GP_VIP") ~= true then
		return
	end
	local c = char or player.Character
	local head = c and c:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	if head:FindFirstChild("VIPTag") then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "VIPTag"
	bb.Size = UDim2.new(4.2, 0, 1.1, 0)
	bb.StudsOffset = Vector3.new(0, 4.4, 0)
	bb.MaxDistance = 85
	bb.LightInfluence = 0
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = "👑 [VIP]"
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 215, 55)
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.TextStrokeTransparency = 0
	lbl.Parent = bb
end

----------------------------------------------------------------------
-- Check Gamepass Ownership on Join
----------------------------------------------------------------------
local function checkGamepasses(player: Player)
	for _, gp in Config.Monetization.Gamepasses do
		local owned = false
		if gp.Id > 0 then
			local ok, res = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gp.Id)
			end)
			if ok and res == true then
				owned = true
			end
		end
		if player:GetAttribute(gp.Attr) ~= true then
			player:SetAttribute(gp.Attr, owned)
		end
	end
	if player:GetAttribute("GP_VIP") == true then
		applyVIPTag(player, nil)
	end
end

Players.PlayerAdded:Connect(function(player)
	task.spawn(checkGamepasses, player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("Head", 5)
		task.wait(0.2)
		applyVIPTag(player, char)
	end)
end)
for _, p in Players:GetPlayers() do
	task.spawn(checkGamepasses, p)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, wasPurchased: boolean)
	if not wasPurchased then
		return
	end
	for _, gp in Config.Monetization.Gamepasses do
		if gp.Id == passId and gp.Id > 0 then
			player:SetAttribute(gp.Attr, true)
			if gp.Key == "VIP" then
				applyVIPTag(player, nil)
			end
			StoreFeedback:FireClient(player, true, "Unlocked " .. gp.Name .. "!")
			break
		end
	end
end)

----------------------------------------------------------------------
-- Client PromptPurchase Request
----------------------------------------------------------------------
PromptPurchase.OnServerEvent:Connect(function(player: Player, kind: any, key: any)
	if typeof(kind) ~= "string" or typeof(key) ~= "string" then
		return
	end

	if kind == "Gamepass" then
		for _, gp in Config.Monetization.Gamepasses do
			if gp.Key == key then
				if player:GetAttribute(gp.Attr) == true then
					StoreFeedback:FireClient(player, false, "You already own " .. gp.Name .. "!")
					return
				end
				if gp.Id <= 0 then
					StoreFeedback:FireClient(player, false, "Gamepass ID not set yet — swap ID in Config.luau!")
					return
				end
				pcall(function()
					MarketplaceService:PromptGamePassPurchase(player, gp.Id)
				end)
				return
			end
		end
	elseif kind == "Product" then
		for _, prod in Config.Monetization.DevProducts do
			if prod.Key == key then
				if prod.Id <= 0 then
					StoreFeedback:FireClient(player, false, "Dev Product ID not set yet — swap ID in Config.luau!")
					return
				end
				pcall(function()
					MarketplaceService:PromptProductPurchase(player, prod.Id)
				end)
				return
			end
		end
	end
end)

----------------------------------------------------------------------
-- Duplicate-Safe MarketplaceService.ProcessReceipt
----------------------------------------------------------------------
MarketplaceService.ProcessReceipt = function(receiptInfo)
	local purchaseId = tostring(receiptInfo.PurchaseId)
	if processedReceipts[purchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local prodKey: string? = nil
	for _, prod in Config.Monetization.DevProducts do
		if prod.Id > 0 and prod.Id == receiptInfo.ProductId then
			prodKey = prod.Key
			break
		end
	end
	if not prodKey then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local ls = player:FindFirstChild("leaderstats")
	local diamonds = ls and ls:FindFirstChild("Diamonds")

	if prodKey == "Diamonds50" then
		if diamonds and (diamonds:IsA("NumberValue") or diamonds:IsA("IntValue")) then
			(diamonds :: any).Value += 50
		end
		StoreFeedback:FireClient(player, true, "+50 Diamonds added!")
	elseif prodKey == "Diamonds250" then
		if diamonds and (diamonds:IsA("NumberValue") or diamonds:IsA("IntValue")) then
			(diamonds :: any).Value += 250
		end
		StoreFeedback:FireClient(player, true, "+250 Diamonds added!")
	elseif prodKey == "ServerGoldRush" then
		TriggerGoldRushEvent:Fire(player.DisplayName)
		local dpEv = ServerStorage:FindFirstChild("DropPartyHook")
		if dpEv and dpEv:IsA("BindableEvent") then
			dpEv:Fire(player.DisplayName .. "'s Server Gold Rush!")
		end
		ServerAnnouncement:FireAllClients(
			"🌟 SERVER GOLD RUSH!",
			player.DisplayName .. " activated a Server-Wide 2x Gold Rush Flood!",
			Color3.fromRGB(255, 210, 45)
		)
		StoreFeedback:FireClient(player, true, "Triggered Server Gold Rush!")
	elseif prodKey == "ServerLuck2x" then
		local now = os.time()
		local cur = ReplicatedStorage:GetAttribute("ServerLuckEnd")
		local base = typeof(cur) == "number" and math.max(now, cur) or now
		ReplicatedStorage:SetAttribute("ServerLuckEnd", base + 600)
		local dpEv = ServerStorage:FindFirstChild("DropPartyHook")
		if dpEv and dpEv:IsA("BindableEvent") then
			dpEv:Fire(player.DisplayName .. "'s Server 2x Luck!")
		end
		ServerAnnouncement:FireAllClients(
			"🍀 SERVER 2x LUCK (10 MIN)!",
			player.DisplayName .. " activated 2x Lucky Block Rewards for everyone!",
			Color3.fromRGB(70, 235, 145)
		)
		StoreFeedback:FireClient(player, true, "Activated Server 2x Luck for 10 min!")
	end

	processedReceipts[purchaseId] = true
	local saveNow = ServerStorage:FindFirstChild("SavePlayerNow")
	if saveNow and saveNow:IsA("BindableEvent") then
		saveNow:Fire(player)
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

print("[MonetizationServer] Robux Gamepasses & Dev Products ready")
