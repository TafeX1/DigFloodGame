-- TradeServer
-- 100% server-authoritative, anti-scam, anti-duping Pet Trading System.
-- Features: Trade toggle ON/OFF, up to 6 pets per side, instant Ready-reset on any offer change,
-- 3-second lock countdown with Cancel support, atomic swap via LandServer's PetTradeBridge,
-- immediate DataStore save for both players, and clean PlayerRemoving cancellation.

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

local TradeRequest = getOrCreateRemote(Config.Remotes.TradeRequest)
local TradeAction = getOrCreateRemote(Config.Remotes.TradeAction)
local TradeSync = getOrCreateRemote(Config.Remotes.TradeSync)

local PetTradeBridge = ServerStorage:WaitForChild("PetTradeBridge") :: BindableFunction
local SavePlayerNow = ServerStorage:WaitForChild("SavePlayerNow") :: BindableEvent

----------------------------------------------------------------------
-- State
----------------------------------------------------------------------
type TradeSession = {
	P1: Player,
	P2: Player,
	Offer1: { string },
	Offer2: { string },
	Ready1: boolean,
	Ready2: boolean,
	CountdownToken: number,
	CountdownLeft: number,
	Active: boolean,
	Executing: boolean,
}

local tradeEnabled: { [Player]: boolean } = {}
local pendingRequests: { [Player]: { From: Player, Time: number } } = {}
local activeSessions: { [Player]: TradeSession } = {}

local function getPlayerPets(player: Player): { any }
	local ok, result = pcall(function()
		return PetTradeBridge:Invoke("GetPets", player)
	end)
	if ok and type(result) == "table" then
		return result
	end
	return {}
end

local function findPetByUID(pets: { any }, uid: string): any?
	for _, pet in pets do
		if pet.uid == uid then
			return pet
		end
	end
	return nil
end

local function resolveOfferedPets(pets: { any }, offerUIDs: { string }): { any }
	local out: { any } = {}
	for _, uid in offerUIDs do
		local found = findPetByUID(pets, uid)
		if found then
			table.insert(out, found)
		end
	end
	return out
end

local function broadcastSession(session: TradeSession)
	if not session.Active then
		return
	end
	local pets1 = getPlayerPets(session.P1)
	local pets2 = getPlayerPets(session.P2)
	local resolved1 = resolveOfferedPets(pets1, session.Offer1)
	local resolved2 = resolveOfferedPets(pets2, session.Offer2)

	if session.P1.Parent == Players then
		TradeSync:FireClient(session.P1, {
			Type = "Update",
			PartnerName = session.P2.DisplayName,
			MyPets = pets1,
			MyOffer = resolved1,
			TheirOffer = resolved2,
			MyReady = session.Ready1,
			TheirReady = session.Ready2,
			Countdown = session.CountdownLeft,
		})
	end
	if session.P2.Parent == Players then
		TradeSync:FireClient(session.P2, {
			Type = "Update",
			PartnerName = session.P1.DisplayName,
			MyPets = pets2,
			MyOffer = resolved2,
			TheirOffer = resolved1,
			MyReady = session.Ready2,
			TheirReady = session.Ready1,
			Countdown = session.CountdownLeft,
		})
	end
end

local function closeSession(session: TradeSession, success: boolean, message: string)
	if not session.Active then
		return
	end
	session.Active = false
	session.CountdownToken += 1
	session.CountdownLeft = 0
	activeSessions[session.P1] = nil
	activeSessions[session.P2] = nil

	local payload = {
		Type = "Closed",
		Success = success,
		Message = message,
	}
	if session.P1.Parent == Players then
		TradeSync:FireClient(session.P1, payload)
	end
	if session.P2.Parent == Players then
		TradeSync:FireClient(session.P2, payload)
	end
end

----------------------------------------------------------------------
-- TradeRequest Remote (ToggleEnabled / Send / Accept / Decline)
----------------------------------------------------------------------
TradeRequest.OnServerEvent:Connect(function(player: Player, action: any, targetUserId: any)
	if type(action) ~= "string" then
		return
	end

	if action == "ToggleEnabled" then
		local current = player:GetAttribute("TradeEnabled") ~= false
		local nextVal = not current
		tradeEnabled[player] = nextVal
		player:SetAttribute("TradeEnabled", nextVal)
		TradeSync:FireClient(player, {
			Type = "Settings",
			TradeEnabled = nextVal,
		})
		return
	end

	if type(targetUserId) ~= "number" then
		return
	end

	local target = Players:GetPlayerByUserId(targetUserId)

	if action == "Send" then
		if not target or target == player then
			TradeSync:FireClient(player, { Type = "Notice", Text = "Player not found." })
			return
		end
		if activeSessions[player] then
			TradeSync:FireClient(player, { Type = "Notice", Text = "You are already in a trade!" })
			return
		end
		if activeSessions[target] then
			TradeSync:FireClient(player, { Type = "Notice", Text = target.DisplayName .. " is busy in a trade." })
			return
		end
		local targetAllows = target:GetAttribute("TradeEnabled") ~= false
		if not targetAllows then
			TradeSync:FireClient(player, { Type = "Notice", Text = target.DisplayName .. " has trades turned OFF." })
			return
		end

		pendingRequests[target] = { From = player, Time = os.clock() }
		TradeSync:FireClient(target, {
			Type = "Incoming",
			FromUserId = player.UserId,
			FromName = player.DisplayName,
		})
		TradeSync:FireClient(player, {
			Type = "Notice",
			Text = "Trade request sent to " .. target.DisplayName .. "!",
		})
		return
	end

	if action == "Decline" then
		local req = pendingRequests[player]
		if req and req.From.UserId == targetUserId then
			pendingRequests[player] = nil
			if req.From.Parent == Players then
				TradeSync:FireClient(req.From, {
					Type = "Notice",
					Text = player.DisplayName .. " declined your trade request.",
				})
			end
		end
		return
	end

	if action == "Accept" then
		local req = pendingRequests[player]
		if not req or req.From.UserId ~= targetUserId then
			TradeSync:FireClient(player, { Type = "Notice", Text = "Trade request expired." })
			return
		end
		pendingRequests[player] = nil
		local requester = req.From
		if requester.Parent ~= Players then
			TradeSync:FireClient(player, { Type = "Notice", Text = "Player left the server." })
			return
		end
		if activeSessions[player] or activeSessions[requester] then
			TradeSync:FireClient(player, { Type = "Notice", Text = "One of you is already in a trade." })
			return
		end

		local session: TradeSession = {
			P1 = requester,
			P2 = player,
			Offer1 = {},
			Offer2 = {},
			Ready1 = false,
			Ready2 = false,
			CountdownToken = 0,
			CountdownLeft = 0,
			Active = true,
			Executing = false,
		}
		activeSessions[requester] = session
		activeSessions[player] = session
		broadcastSession(session)
	end
end)

----------------------------------------------------------------------
-- TradeAction Remote (AddPet / RemovePet / Ready / Cancel)
----------------------------------------------------------------------
TradeAction.OnServerEvent:Connect(function(player: Player, action: any, uid: any)
	if type(action) ~= "string" then
		return
	end
	local session = activeSessions[player]
	if not session or not session.Active or session.Executing then
		return
	end

	local isP1 = (player == session.P1)
	local myOffer = if isP1 then session.Offer1 else session.Offer2

	if action == "Cancel" then
		closeSession(session, false, player.DisplayName .. " cancelled the trade.")
		return
	end

	if action == "AddPet" then
		if type(uid) ~= "string" then
			return
		end
		if #myOffer >= Config.Trade.MaxOfferPets then
			return
		end
		if table.find(myOffer, uid) then
			return
		end
		-- Verify live ownership
		local pets = getPlayerPets(player)
		if not findPetByUID(pets, uid) then
			return
		end
		table.insert(myOffer, uid)
		-- Any offer change resets both players' READY state & cancels countdown
		session.Ready1 = false
		session.Ready2 = false
		session.CountdownToken += 1
		session.CountdownLeft = 0
		broadcastSession(session)
		return
	end

	if action == "RemovePet" then
		if type(uid) ~= "string" then
			return
		end
		local idx = table.find(myOffer, uid)
		if not idx then
			return
		end
		table.remove(myOffer, idx)
		session.Ready1 = false
		session.Ready2 = false
		session.CountdownToken += 1
		session.CountdownLeft = 0
		broadcastSession(session)
		return
	end

	if action == "Ready" then
		if isP1 then
			session.Ready1 = not session.Ready1
		else
			session.Ready2 = not session.Ready2
		end

		if not (session.Ready1 and session.Ready2) then
			session.CountdownToken += 1
			session.CountdownLeft = 0
			broadcastSession(session)
			return
		end

		-- Both ready -> start 3-second lock countdown
		session.CountdownToken += 1
		local myToken = session.CountdownToken
		local secs = Config.Trade.CountdownSeconds

		task.spawn(function()
			for t = secs, 1, -1 do
				if not session.Active or session.CountdownToken ~= myToken then
					return
				end
				session.CountdownLeft = t
				broadcastSession(session)
				task.wait(1)
			end

			if not session.Active or session.CountdownToken ~= myToken then
				return
			end

			session.Executing = true
			local ok, swapOk, swapMsg = pcall(function()
				return PetTradeBridge:Invoke("ExecuteSwap", session.P1, session.Offer1, session.P2, session.Offer2)
			end)

			if ok and swapOk then
				SavePlayerNow:Fire(session.P1)
				SavePlayerNow:Fire(session.P2)
				closeSession(session, true, "Trade completed! Pets swapped & saved.")
			else
				local reason = if ok and type(swapMsg) == "string" then swapMsg else "Trade verification failed."
				closeSession(session, false, reason)
			end
		end)
	end
end)

----------------------------------------------------------------------
-- Player Lifecycle Cleanup
----------------------------------------------------------------------
Players.PlayerAdded:Connect(function(player: Player)
	tradeEnabled[player] = true
end)

Players.PlayerRemoving:Connect(function(player: Player)
	tradeEnabled[player] = nil
	pendingRequests[player] = nil
	for target, req in pendingRequests do
		if req.From == player then
			pendingRequests[target] = nil
		end
	end
	local session = activeSessions[player]
	if session then
		closeSession(session, false, player.DisplayName .. " left the server.")
	end
end)
