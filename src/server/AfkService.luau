--!strict
-- B32-1 AFK filter. A player whose character has not moved (or turned the camera-facing) for
-- Config.Afk.Seconds is marked AFK (player attribute Afk = true) and is left out of the next round, so idle
-- players don't fill the roofs and drown at once. Any movement clears it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local A = Config.Afk

local AfkService = {}

type Track = { pos: Vector3, look: Vector3, since: number }
local tracks: { [Player]: Track } = {}

function AfkService.IsAfk(player: Player): boolean
	return player:GetAttribute("Afk") == true
end

local function step()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local t = tracks[player]
			local pos, look = root.Position, root.CFrame.LookVector
			if not t or (pos - t.pos).Magnitude > A.MoveStuds or look:Dot(t.look) < 0.98 then
				tracks[player] = { pos = pos, look = look, since = now }
				if player:GetAttribute("Afk") then
					player:SetAttribute("Afk", nil)
				end
			elseif now - t.since >= A.Seconds and player:GetAttribute("InRound") ~= true then
				player:SetAttribute("Afk", true)
			end
		end
	end
end

function AfkService.Start()
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
	task.spawn(function()
		while true do
			step()
			task.wait(2)
		end
	end)
end

return AfkService
