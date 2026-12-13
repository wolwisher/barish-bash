--!strict
-- B41-1 storm spirits. Players who are out of the round (spectating, or waiting in the lobby) send
-- Spirit() to charge a gust; every Config.Spirit.ChargeNeeded presses (from anyone) blow one across the arena.
-- A player can press once per Cooldown; gusts are capped per round and spaced out, so survivors get a
-- breather. ReplicatedStorage.SpiritCharge / SpiritLeft drive the button; everyone gets ("Spirit", names).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local HazardService = require(script.Parent:WaitForChild("HazardService"))
local BadgeAwardService = require(script.Parent:WaitForChild("BadgeAwardService"))

local C = Config.Spirit

local SpiritService = {}

local lastPress: { [Player]: number } = {}
local helpers: { string } = {} -- display names that charged the current gust
local helperPlayers: { Player } = {}
local charge = 0
local sent = 0
local lastGust = -math.huge
local round = -1

local function publish()
	ReplicatedStorage:SetAttribute("SpiritCharge", charge)
	ReplicatedStorage:SetAttribute("SpiritLeft", C.MaxPerRound - sent)
	ReplicatedStorage:SetAttribute("SpiritReadyAt", workspace:GetServerTimeNow() + math.max(0, C.GapSeconds - (os.clock() - lastGust)))
end

local function resetIfNewRound()
	local current = tonumber(ReplicatedStorage:GetAttribute("RoundNumber")) or 0
	if current ~= round then
		round = current
		charge, sent = 0, 0
		lastGust = -math.huge
		table.clear(helpers)
		table.clear(helperPlayers)
		table.clear(lastPress)
		publish()
	end
end

function SpiritService.Start()
	local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Spirit") :: RemoteEvent
	remote.OnServerEvent:Connect(function(sender: Player)
		if ReplicatedStorage:GetAttribute("Phase") ~= "Round" or sender:GetAttribute("InRound") == true then
			return
		end
		resetIfNewRound()
		local now = os.clock()
		if sent >= C.MaxPerRound or now - lastGust < C.GapSeconds then
			return
		end
		if lastPress[sender] and now - lastPress[sender] < C.Cooldown then
			return
		end
		lastPress[sender] = now
		charge += 1
		if not table.find(helperPlayers, sender) then
			table.insert(helperPlayers, sender)
			table.insert(helpers, sender.DisplayName)
		end
		if charge >= C.ChargeNeeded then
			charge = 0
			sent += 1
			lastGust = now
			HazardService.SpiritGust(C.GustScale)
			events:FireAllClients("Spirit", table.concat(helpers, ", "))
			for _, helper in helperPlayers do
				if helper.Parent then
					BadgeAwardService.Award(helper, "StormSpirit") -- B48-1
				end
			end
			table.clear(helpers)
			table.clear(helperPlayers)
		end
		publish()
	end)
	ReplicatedStorage:GetAttributeChangedSignal("RoundNumber"):Connect(resetIfNewRound)
	Players.PlayerRemoving:Connect(function(player)
		lastPress[player] = nil
		local i = table.find(helperPlayers, player)
		if i then
			table.remove(helperPlayers, i)
		end
	end)
	resetIfNewRound()
end

return SpiritService
