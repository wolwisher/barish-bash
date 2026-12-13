--!strict
-- B13-1 map vote panel. Shown while ReplicatedStorage.VoteOpen is true; each button sends ("Vote", mapId).
-- Vote counts come from ReplicatedStorage attributes Votes_<MapId>; the local choice from player.VotedMap.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local M = Config.Maps

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local panel = hud:WaitForChild("Vote") :: Frame
local title = panel:WaitForChild("Title") :: TextLabel
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("MapVote") :: RemoteEvent

local buttons: { TextButton } = {}
for i = 1, 3 do
	buttons[i] = panel:WaitForChild("Map" .. i) :: TextButton
end

local options: { string } = M.Order

local function refresh()
	local open = ReplicatedStorage:GetAttribute("VoteOpen") == true
	panel.Visible = open
	if not open then
		return
	end
	local mine = player:GetAttribute("VotedMap")
	local raw = ReplicatedStorage:GetAttribute("VoteOptions")
	options = if typeof(raw) == "string" and raw ~= "" then string.split(raw, ",") else M.Order
	title.Text = if mine then "VOTED!" else "VOTE FOR A MAP"
	for i, button in buttons do
		local id = options[i]
		button.Visible = id ~= nil
		if id then
			local count = ReplicatedStorage:GetAttribute("Votes_" .. id)
			button.Text = string.format("%s  (%d)", M.Display[id] or id, if typeof(count) == "number" then count else 0)
			button.BackgroundColor3 = if mine == id then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(215, 228, 255)
		end
	end
end

for i, button in buttons do
	button.Activated:Connect(function()
		local id = options[i]
		if id then
			remote:FireServer("Vote", id)
		end
	end)
end

ReplicatedStorage.AttributeChanged:Connect(function(name)
	if name == "VoteOpen" or name == "VoteOptions" or string.sub(name, 1, 6) == "Votes_" then
		refresh()
	end
end)
player:GetAttributeChangedSignal("VotedMap"):Connect(refresh)
refresh()
