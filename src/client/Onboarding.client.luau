--!strict
-- B26-1 new-player welcome card and the 3-2-1 countdown before each round.
-- The welcome card shows once a session for players who have not played a round yet (RoundsPlayed = 0).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local welcome = hud:WaitForChild("Welcome") :: Frame
local play = welcome:WaitForChild("Play") :: TextButton
local countdown = hud:WaitForChild("Countdown") :: TextLabel
local pop = countdown:WaitForChild("Pop") :: UIScale

-- Welcome
local function maybeWelcome()
	if player:GetAttribute("DataLoaded") ~= true then
		return
	end
	if (tonumber(player:GetAttribute("RoundsPlayed")) or 0) == 0 then
		welcome.Visible = true
		;(hud:WaitForChild("Quests") :: Frame).Visible = false
		;(hud:WaitForChild("Settings") :: Frame).Visible = false
	end
end
play.Activated:Connect(function()
	welcome.Visible = false
end)
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
	if ReplicatedStorage:GetAttribute("Phase") == "Round" then
		welcome.Visible = false -- never cover a round
	end
end)
if player:GetAttribute("DataLoaded") == true then
	maybeWelcome()
else
	player:GetAttributeChangedSignal("DataLoaded"):Once(maybeWelcome)
end

-- Countdown: the last 3 seconds of the lobby.
local shown = 0
task.spawn(function()
	while true do
		local phase = ReplicatedStorage:GetAttribute("Phase")
		local ends = ReplicatedStorage:GetAttribute("PhaseEnds")
		local n = 0
		if phase == "Lobby" and ReplicatedStorage:GetAttribute("Waiting") ~= true and typeof(ends) == "number" then
			local left = ends - workspace:GetServerTimeNow()
			if left > 0 and left <= 3 then
				n = math.ceil(left)
			end
		end
		if n ~= shown then
			shown = n
			countdown.Text = if n > 0 then tostring(n) else ""
			if n > 0 then
				pop.Scale = 1.6
				TweenService:Create(pop, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
		end
		task.wait(0.1)
	end
end)
