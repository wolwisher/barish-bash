--!strict
-- B19-1 invite friends: the INVITE button opens Roblox's own invite prompt. Hidden where invites aren't
-- allowed (CanSendGameInviteAsync false) and during a round, so it never covers play.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local button = hud:WaitForChild("InviteButton") :: TextButton

local allowed = false

local function refresh()
	button.Visible = allowed and ReplicatedStorage:GetAttribute("Phase") ~= "Round"
end

button.Activated:Connect(function()
	local ok, err = pcall(SocialService.PromptGameInvite, SocialService, player)
	if not ok then
		warn("[Invite] " .. tostring(err))
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(refresh)

button.Visible = false
task.spawn(function()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	allowed = ok and can == true
	refresh()
end)
