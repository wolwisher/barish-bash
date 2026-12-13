--!strict
-- B5-2 spectating: while a round runs and you are not in it, the camera follows a player who is still dry.
-- < and > switch between them. Your own character waits in the lobby.
-- B65-1: PICK backs the player you are watching to stay dry (coins at the end if they do).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local frame = hud:WaitForChild("Spectate") :: Frame
local nameLabel = frame:WaitForChild("Name") :: TextLabel
local prev = frame:WaitForChild("Prev") :: TextButton
local nextButton = frame:WaitForChild("Next") :: TextButton
local pickButton = frame:WaitForChild("Pick") :: TextButton
local pickRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Pick") :: RemoteEvent
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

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
	local pickedId = player:GetAttribute("PickedUserId")
	local picked = if typeof(pickedId) == "number" then Players:GetPlayerByUserId(pickedId) else nil
	nameLabel.Text = "Watching " .. target.DisplayName
		.. (if picked and picked ~= target then "\nYour pick: " .. picked.DisplayName else "")
	local open = (tonumber(ReplicatedStorage:GetAttribute("Alive")) or 0) >= Config.Picks.LockBelow
	pickButton.Visible = open or picked ~= nil
	pickButton.Text = if picked == target then "✔ PICKED" elseif open then "PICK" else "LOCKED"
	pickButton.AutoButtonColor = open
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
pickButton.Activated:Connect(function()
	if watching and (tonumber(ReplicatedStorage:GetAttribute("Alive")) or 0) >= Config.Picks.LockBelow then
		pickRemote:FireServer(watching.UserId)
	end
end)
player:GetAttributeChangedSignal("PickedUserId"):Connect(update)

task.spawn(function()
	while true do
		update()
		task.wait(1)
	end
end)
