--!strict
-- B54-1 quick chat for players who can't type easily (phones): 💬 opens four phrases; picking one sends it,
-- and every client shows it as a speech bubble over that player's head (TextChatService:DisplayBubble).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.QuickChat

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("HUD")
local button = hud:WaitForChild("ChatButton") :: TextButton
local panel = hud:WaitForChild("QuickChat") :: Frame
local shopGui = playerGui:WaitForChild("Shop") :: ScreenGui
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("QuickChat") :: RemoteEvent
local events = remotes:WaitForChild("RoundEvents") :: RemoteEvent
local others: { GuiObject } = {
	hud:WaitForChild("Quests") :: Frame,
	hud:WaitForChild("Settings") :: Frame,
	hud:WaitForChild("Stats") :: Frame,
	hud:WaitForChild("Calendar") :: Frame,
	hud:WaitForChild("Welcome") :: Frame,
	hud:WaitForChild("Summary") :: Frame,
}

local ready = 0

for i = 1, 4 do
	local phrase = panel:WaitForChild("Phrase" .. i) :: TextButton
	phrase.Text = C.Phrases[i] or ""
	phrase.Visible = C.Phrases[i] ~= nil
	phrase.Activated:Connect(function()
		panel.Visible = false
		if os.clock() >= ready then
			ready = os.clock() + C.Cooldown
			remote:FireServer(i)
		end
	end)
end

button.Activated:Connect(function()
	panel.Visible = not panel.Visible
end)
for _, other in others do
	other:GetPropertyChangedSignal("Visible"):Connect(function()
		if other.Visible then
			panel.Visible = false
		end
	end)
end
shopGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if shopGui.Enabled then
		panel.Visible = false
	end
end)

events.OnClientEvent:Connect(function(kind: string, userId: any, index: any)
	if kind ~= "QuickChat" then
		return
	end
	local who = Players:GetPlayerByUserId(tonumber(userId) or 0)
	local text = C.Phrases[tonumber(index) or 0]
	local head = who and who.Character and who.Character:FindFirstChild("Head")
	if text and head and head:IsA("BasePart") then
		pcall(function()
			TextChatService:DisplayBubble(head, text)
		end)
	end
end)
