--!strict
-- B28-1 friends bonus. Remembers which players in this server are Roblox friends (IsFriendsWithAsync, checked
-- once per pair when someone joins). RoundService pays Config.Friends.Bonus extra round coins to a player who
-- had a friend in the same round.

local Players = game:GetService("Players")

local FriendService = {}

local friends: { [Player]: { [Player]: boolean } } = {}

local function link(a: Player, b: Player)
	friends[a] = friends[a] or {}
	friends[b] = friends[b] or {}
	;(friends[a] :: { [Player]: boolean })[b] = true
	;(friends[b] :: { [Player]: boolean })[a] = true
end

local function check(newcomer: Player)
	for _, other in Players:GetPlayers() do
		if other ~= newcomer then
			local ok, isFriend = pcall(newcomer.IsFriendsWithAsync, newcomer, other.UserId)
			if ok and isFriend and newcomer.Parent and other.Parent then
				link(newcomer, other)
			end
		end
	end
end

function FriendService.AreFriends(a: Player, b: Player): boolean
	local mine = friends[a]
	return mine ~= nil and mine[b] == true
end

-- True if any of `others` is a friend of `player`.
function FriendService.HasFriendAmong(player: Player, others: { Player }): boolean
	for _, other in others do
		if other ~= player and FriendService.AreFriends(player, other) then
			return true
		end
	end
	return false
end

function FriendService.Start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(check, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(check, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local mine = friends[player]
		if mine then
			for other in mine do
				local theirs = friends[other]
				if theirs then
					theirs[player] = nil
				end
			end
		end
		friends[player] = nil
	end)
end

return FriendService
