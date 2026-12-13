--!strict
-- B24-1 cheers. A player who is out of the current round sends Cheer(targetUserId) for someone still dry.
-- The target gets Config.Cheer.Coins (up to MaxCoinsPerRound a round); everyone gets ("Cheer", from, to)
-- for the feed. Server checks: round running, sender out, target in, sender cooldown.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local C = Config.Cheer

local CheerService = {}

local lastCheer: { [Player]: number } = {}
local earned: { [Player]: number } = {}
local earnedRound = -1

function CheerService.Start()
	local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Cheer") :: RemoteEvent
	remote.OnServerEvent:Connect(function(sender: Player, targetId: any)
		if typeof(targetId) ~= "number" or ReplicatedStorage:GetAttribute("Phase") ~= "Round" then
			return
		end
		if sender:GetAttribute("InRound") == true then
			return
		end
		local target = Players:GetPlayerByUserId(targetId)
		if not target or target == sender or target:GetAttribute("InRound") ~= true then
			return
		end
		local now = os.clock()
		if lastCheer[sender] and now - lastCheer[sender] < C.Cooldown then
			return
		end
		lastCheer[sender] = now
		local round = tonumber(ReplicatedStorage:GetAttribute("RoundNumber")) or 0
		if round ~= earnedRound then
			earnedRound = round
			table.clear(earned)
		end
		local got = earned[target] or 0
		local coins = math.min(C.Coins, C.MaxCoinsPerRound - got)
		if coins > 0 then
			earned[target] = got + coins
			DataService.AddCoins(target, coins, "Cheer")
		end
		DataService.AddStat(sender, "Cheers", 1) -- B34-1 lifetime stat
		events:FireAllClients("Cheer", sender.DisplayName, target.DisplayName, target.UserId, coins)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastCheer[player] = nil
		earned[player] = nil
	end)
end

return CheerService
