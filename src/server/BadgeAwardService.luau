--!strict
-- B16-1 badges. BadgeAwardService.Award(player, key) gives the Config.Badges badge once; badges whose Id is 0
-- (not created yet) are skipped. Calls run in their own thread and never hold up the caller.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local BadgeAwardService = {}

local done: { [Player]: { [string]: boolean } } = {}

function BadgeAwardService.Award(player: Player, key: string)
	local badge = Config.Badges[key]
	if not badge or badge.Id == 0 then
		return
	end
	local mine = done[player]
	if not mine then
		mine = {}
		done[player] = mine
	end
	if mine[key] then
		return
	end
	mine[key] = true
	task.spawn(function()
		local okHas, has = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badge.Id)
		if okHas and has then
			return
		end
		local ok, err = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badge.Id)
		if not ok then
			mine[key] = nil -- try again next time
			warn("[Badges] could not award " .. key .. ": " .. tostring(err))
		end
	end)
end

function BadgeAwardService.Start()
	Players.PlayerRemoving:Connect(function(player)
		done[player] = nil
	end)
end

return BadgeAwardService
