--!strict
-- B5-2 spectating: while a round runs and you are not in it, the camera follows a player who is still dry.
-- < and > switch between them. Your own character waits in the lobby.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local frame = hud:WaitForChild("Spectate") :: Frame
local nameLabel = frame:WaitForChild("Name") :: TextLabel
local prev = frame:WaitForChild("Prev") :: TextButton
local nextButton = frame:WaitForChild("Next") :: TextButton

local index = 1
local watching: Player? = nil

local function candidates(): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("InRound") == true and other.Character then
			table.insert(list, other)
		end
	end
	return list
end

local function resetCamera()
	local camera = workspace.CurrentCamera
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if camera and humanoid then
		camera.CameraSubject = humanoid
	end
	watching = nil
	player:SetAttribute("WatchingUserId", nil)
end

local function update()
	local roundOn = ReplicatedStorage:GetAttribute("Phase") == "Round"
	local list = candidates()
	if not roundOn or player:GetAttribute("InRound") == true or #list == 0 then
		frame.Visible = false
		if watching then
			resetCamera()
		end
		return
	end
	index = ((index - 1) % #list) + 1
	local target = list[index]
	local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if humanoid and camera then
		camera.CameraSubject = humanoid
		watching = target
		player:SetAttribute("WatchingUserId", target.UserId) -- local only; Cheer.client reads it
	end
	frame.Visible = true
	nameLabel.Text = "Watching " .. target.DisplayName
end

prev.Activated:Connect(function()
	index -= 1
	if index < 1 then
		index = #candidates()
	end
	update()
end)
nextButton.Activated:Connect(function()
	index += 1
	update()
end)

task.spawn(function()
	while true do
		update()
		task.wait(1)
	end
end)
