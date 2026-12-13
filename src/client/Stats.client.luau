--!strict
-- B34-1 Stats panel: lifetime numbers from the player's Stats attribute (JSON, published by DataService).
-- The 📊 button opens it; it is a modal, so opening it closes Quests, Settings and the Shop, and it closes
-- itself when one of those, the round Summary or the Welcome card opens.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local panel = hud:WaitForChild("Stats") :: Frame
local openButton = hud:WaitForChild("StatsButton") :: TextButton
local close = panel:WaitForChild("Close") :: TextButton
local shopGui = playerGui:WaitForChild("Shop") :: ScreenGui
local others: { GuiObject } = {
	hud:WaitForChild("Quests") :: Frame,
	hud:WaitForChild("Settings") :: Frame,
	hud:WaitForChild("Summary") :: Frame,
	hud:WaitForChild("Welcome") :: Frame,
}

local function stats(): { [string]: number }
	local raw = player:GetAttribute("Stats")
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if ok and typeof(decoded) == "table" then
		return decoded :: { [string]: number }
	end
	return {}
end

local function refresh()
	local current = stats()
	for i = 1, 10 do
		local row = panel:WaitForChild("Row" .. i) :: Frame
		local entry = Config.Stats.Rows[i]
		row.Visible = entry ~= nil
		if entry then
			(row:WaitForChild("Name") :: TextLabel).Text = entry.Label;
			(row:WaitForChild("Value") :: TextLabel).Text = Rules.StatText(entry.Key, current)
		end
	end
end

local function setOpen(open: boolean)
	panel.Visible = open
	if open then
		refresh()
		for _, other in others do
			if other.Name ~= "Summary" then -- the summary closes on its own timer
				other.Visible = false
			end
		end
		shopGui.Enabled = false
	end
end

openButton.Activated:Connect(function()
	setOpen(not panel.Visible)
end)
close.Activated:Connect(function()
	setOpen(false)
end)
for _, other in others do
	other:GetPropertyChangedSignal("Visible"):Connect(function()
		if other.Visible and panel.Visible then
			setOpen(false)
		end
	end)
end
shopGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if shopGui.Enabled and panel.Visible then
		setOpen(false)
	end
end)
player:GetAttributeChangedSignal("Stats"):Connect(function()
	if panel.Visible then
		refresh()
	end
end)
