--!strict
-- B14-1 daily quests. Other services report what players do with QuestService.Add(player, stat, amount);
-- finished quests pay coins at once (DataService.AddQuestStat) and the player gets ("Quest", text, coins).
-- The HUD reads today's quests from the player's Quests attribute (JSON list).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent:WaitForChild("DataService"))

local QuestService = {}

local events: RemoteEvent? = nil

function QuestService.Add(player: Player, stat: string, amount: number?)
	if not player.Parent then
		return
	end
	for _, quest in DataService.AddQuestStat(player, stat, amount or 1) do
		if events then
			events:FireClient(player, "Quest", quest.Text, quest.Coins)
		end
	end
end

function QuestService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
end

return QuestService
