--!strict
-- B54-1 quick chat. QuickChat(index) from a client picks one of Config.QuickChat.Phrases; after a cooldown check
-- everyone gets ("QuickChat", userId, index) and shows it as a bubble over that player's head. Only fixed
-- phrases are sent, so there is nothing to filter.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.QuickChat

local QuickChatService = {}

local last: { [Player]: number } = {}

function QuickChatService.Start()
	local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("QuickChat") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player, index: any)
		if typeof(index) ~= "number" or index % 1 ~= 0 or not C.Phrases[index] then
			return
		end
		local now = os.clock()
		if last[player] and now - last[player] < C.Cooldown then
			return
		end
		last[player] = now
		events:FireAllClients("QuickChat", player.UserId, index)
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return QuickChatService
