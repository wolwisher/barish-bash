--!strict
-- B14-1 daily quests panel. The QUESTS button opens it; rows come from the player's Quests attribute (JSON list
-- of { Text, Goal, Progress, Coins, Done }). Opening the shop closes it and the other way round.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local panel = hud:WaitForChild("Quests") :: Frame
local button = hud:WaitForChild("QuestsButton") :: TextButton
local close = panel:WaitForChild("Close") :: TextButton
local shopGui = playerGui:WaitForChild("Shop") :: ScreenGui
local settingsPanel = hud:WaitForChild("Settings") :: Frame

type Quest = { Text: string, Goal: number, Progress: number, Coins: number, Done: boolean }

local function quests(): { Quest }
	local raw = player:GetAttribute("Quests")
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(list) == "table" then list :: { Quest } else {}
end

local function refresh()
	local list = quests()
	local done = 0
	for i = 1, 3 do
		local row = panel:WaitForChild("Row" .. i) :: Frame
		local q = list[i]
		row.Visible = q ~= nil
		if q then
			local text = row:WaitForChild("Text") :: TextLabel
			local reward = row:WaitForChild("Reward") :: TextLabel
			local fill = row:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
			local goal = math.max(1, tonumber(q.Goal) or 1)
			local progress = math.clamp(tonumber(q.Progress) or 0, 0, goal)
			text.Text = string.format("%s  %d/%d", tostring(q.Text), progress, goal)
			reward.Text = if q.Done then "DONE" else "+" .. tostring(q.Coins)
			reward.TextColor3 = if q.Done then Color3.fromRGB(120, 235, 140) else Color3.fromRGB(255, 215, 80)
			fill.Size = UDim2.new(progress / goal, 0, 1, 0)
			if q.Done then
				done += 1
			end
		end
	end
	button.Text = string.format("QUESTS %d/%d", done, #list)
	-- B53-1 weekly challenge
	local weeklyRow = panel:WaitForChild("Weekly") :: Frame
	local raw = player:GetAttribute("Weekly")
	local ok, w = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "null")
	weeklyRow.Visible = ok and typeof(w) == "table"
	if ok and typeof(w) == "table" then
		local goal = math.max(1, tonumber(w.Goal) or 1)
		local progress = math.clamp(tonumber(w.Progress) or 0, 0, goal)
		local days = math.max(0, math.ceil(((tonumber(w.Ends) or 0) - os.time()) / 86400))
		local text = weeklyRow:WaitForChild("Text") :: TextLabel
		text.Text = string.format("Weekly: %s  %d/%d  (%dd left)", tostring(w.Text), progress, goal, days)
		local reward = weeklyRow:WaitForChild("Reward") :: TextLabel
		reward.Text = if w.Done then "DONE" else "+" .. tostring(w.Coins)
		reward.TextColor3 = if w.Done then Color3.fromRGB(120, 235, 140) else Color3.fromRGB(255, 215, 80)
		local fill = weeklyRow:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
		fill.Size = UDim2.new(progress / goal, 0, 1, 0)
	end
end

button.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		shopGui.Enabled = false
		settingsPanel.Visible = false
	end
end)
close.Activated:Connect(function()
	panel.Visible = false
end)
shopGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if shopGui.Enabled then
		panel.Visible = false
	end
end)
player:GetAttributeChangedSignal("Quests"):Connect(refresh)
player:GetAttributeChangedSignal("Weekly"):Connect(refresh)
refresh()
