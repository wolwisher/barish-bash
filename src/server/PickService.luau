--!strict
-- B65-1 spectator picks: while a round runs, anyone who is out (or waiting in the lobby) can PICK a player
-- who is still dry. Picks can change until fewer than Config.Picks.LockBelow players are left. When the
-- round ends, a pick that stayed dry pays Config.Picks.Coins. RoundService calls Clear at the start of a
-- round and Settle with the survivors at the end.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local P = Config.Picks

local PickService = {}

local picks: { [Player]: number } = {} -- picker → picked userId
local events: RemoteEvent? = nil

local function canPick(player: Player, targetId: unknown): Player?
	if ReplicatedStorage:GetAttribute("Phase") ~= "Round" or player:GetAttribute("InRound") == true then
		return nil
	end
	if (tonumber(ReplicatedStorage:GetAttribute("Alive")) or 0) < P.LockBelow then
		return nil
	end
	if typeof(targetId) ~= "number" then
		return nil
	end
	local target = Players:GetPlayerByUserId(targetId)
	if not target or target == player or target:GetAttribute("InRound") ~= true then
		return nil
	end
	return target
end

function PickService.Clear()
	for player in picks do
		if player.Parent then
			player:SetAttribute("PickedUserId", nil)
		end
	end
	table.clear(picks)
end

function PickService.Settle(survivors: { Player })
	local dry: { [number]: boolean } = {}
	for _, p in survivors do
		dry[p.UserId] = true
	end
	for player, targetId in picks do
		if player.Parent then
			local target = Players:GetPlayerByUserId(targetId)
			local name = if target then target.DisplayName else "Your pick"
			local won = dry[targetId] == true
			if won then
				DataService.AddCoins(player, P.Coins, "Pick")
				DataService.AddStat(player, "GoodPicks", 1)
			end
			if events then
				events:FireClient(player, "Pick", name, won, if won then P.Coins else 0)
			end
		end
	end
	PickService.Clear()
end

function PickService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Pick") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, targetId: unknown)
		local target = canPick(player, targetId)
		if target then
			picks[player] = target.UserId
			player:SetAttribute("PickedUserId", target.UserId)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		picks[player] = nil
	end)
end

return PickService
