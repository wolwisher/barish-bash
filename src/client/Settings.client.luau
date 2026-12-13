--!strict
-- B21-1 settings panel. The gear button opens it; each row toggles a saved setting through SettingsRequest.
-- Current values come from player attributes Set_<Name> (published by DataService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Settings

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local panel = hud:WaitForChild("Settings") :: Frame
local openButton = hud:WaitForChild("SettingsButton") :: TextButton
local close = panel:WaitForChild("Close") :: TextButton
local questsPanel = hud:WaitForChild("Quests") :: Frame
local shopGui = playerGui:WaitForChild("Shop") :: ScreenGui
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SettingsRequest") :: RemoteEvent
local codeRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RedeemCode") :: RemoteFunction
local codes = panel:WaitForChild("Codes") :: Frame
local codeBox = codes:WaitForChild("Box") :: TextBox
local redeem = codes:WaitForChild("Redeem") :: TextButton

local function value(key: string): boolean
	local v = player:GetAttribute("Set_" .. key)
	if typeof(v) == "boolean" then
		return v
	end
	return C.Defaults[key] ~= false
end

local function refresh()
	for i = 1, 3 do
		local row = panel:WaitForChild("Row" .. i) :: Frame
		local key = C.Order[i]
		row.Visible = key ~= nil
		if key then
			(row:WaitForChild("Name") :: TextLabel).Text = C.Labels[key] or key
			local toggle = row:WaitForChild("Toggle") :: TextButton
			local on = value(key)
			toggle.Text = if on then "ON" else "OFF"
			toggle.BackgroundColor3 = if on then Color3.fromRGB(115, 230, 140) else Color3.fromRGB(150, 155, 170)
		end
	end
end

for i = 1, 3 do
	local row = panel:WaitForChild("Row" .. i) :: Frame
	local toggle = row:WaitForChild("Toggle") :: TextButton
	toggle.Activated:Connect(function()
		local key = C.Order[i]
		if key then
			local on = not value(key)
			player:SetAttribute("Set_" .. key, on) -- show it at once; the server saves and confirms
			remote:FireServer(key, on)
			refresh()
		end
	end)
end

-- B30-1 codes
local busy = false
local function submit()
	if busy or codeBox.Text == "" then
		return
	end
	busy = true
	redeem.Text = "..."
	local ok, result = pcall(codeRemote.InvokeServer, codeRemote, codeBox.Text)
	local good = ok and typeof(result) == "table" and result.ok == true
	codeBox.Text = ""
	codeBox.PlaceholderText = if ok and typeof(result) == "table" then tostring(result.message) else "Try again"
	codeBox.PlaceholderColor3 = if good then Color3.fromRGB(40, 150, 70) else Color3.fromRGB(190, 60, 50)
	redeem.Text = "REDEEM"
	task.delay(4, function()
		codeBox.PlaceholderText = "Enter code"
		codeBox.PlaceholderColor3 = Color3.fromRGB(140, 140, 150)
	end)
	busy = false
end
redeem.Activated:Connect(submit)
codeBox.FocusLost:Connect(function(enter)
	if enter then
		submit()
	end
end)

openButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		questsPanel.Visible = false
		shopGui.Enabled = false
		refresh()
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
for _, key in C.Order do
	player:GetAttributeChangedSignal("Set_" .. key):Connect(refresh)
end
refresh()
