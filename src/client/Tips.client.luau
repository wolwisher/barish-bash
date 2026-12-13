--!strict
-- B12-1 tips for new players: during their first few rounds, a short tip shows at the bottom of the screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local T = Config.Tips

local player = Players.LocalPlayer
local tip = player:WaitForChild("PlayerGui"):WaitForChild("HUD"):WaitForChild("Tip") :: TextLabel
tip.Visible = false

local index = 0
task.spawn(function()
	while true do
		local played = tonumber(player:GetAttribute("RoundsPlayed")) or 0
		local inRound = player:GetAttribute("InRound") == true
		if inRound and played < T.ForRounds then
			index = index % #T.Lines + 1
			tip.Text = T.Lines[index]
			tip.Visible = true
		else
			tip.Visible = false
		end
		task.wait(T.EverySeconds)
	end
end)
