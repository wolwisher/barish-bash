--!strict
-- B54-1 quick chat for players who can't type easily (phones): 💬 opens four phrases; picking one sends it,
-- and every client shows it as a speech bubble over that player's head (TextChatService:DisplayBubble).
-- B58-1: the Mode button swaps the four buttons to emotes (Config.Emotes), played on your own character.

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
local emoteMode = false
local E = Config.Emotes
local modeButton = panel:WaitForChild("Mode") :: TextButton
local playing: AnimationTrack? = nil
local playingSince = 0

local function stopEmote()
	if playing then
		playing:Stop(0.2)
		playing = nil
	end
end

local function playEmote(index: number)
	local def = E.List[index]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not def or not humanoid or humanoid.Health <= 0 or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	stopEmote()
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://" .. def.Id
	local ok, track = pcall(function()
		return animator:LoadAnimation(animation)
	end)
	if not ok or not track then
		return
	end
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = def.Loop
	track:Play(0.2)
	playing = track
	local mine = os.clock()
	playingSince = mine
	if def.Loop then
		task.delay(E.LoopSeconds, function()
			if playingSince == mine then
				stopEmote()
			end
		end)
	end
end

local function refreshButtons()
	for i = 1, 4 do
		local b = panel:WaitForChild("Phrase" .. i) :: TextButton
		local text = if emoteMode then (if E.List[i] then E.List[i].Name else nil) else C.Phrases[i]
		b.Text = text or ""
		b.Visible = text ~= nil
	end
	modeButton.Text = if emoteMode then "💬 PHRASES" else "🕺 EMOTES"
end

for i = 1, 4 do
	local phrase = panel:WaitForChild("Phrase" .. i) :: TextButton
	phrase.Activated:Connect(function()
		panel.Visible = false
		if emoteMode then
			playEmote(i)
		elseif os.clock() >= ready then
			ready = os.clock() + C.Cooldown
			remote:FireServer(i)
		end
	end)
end
modeButton.Activated:Connect(function()
	emoteMode = not emoteMode
	refreshButtons()
end)
refreshButtons()

-- Walking or jumping cancels an emote.
local function watchCharacter(character: Model)
	stopEmote()
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.Running:Connect(function(speed: number)
		if speed > E.StopSpeed then
			stopEmote()
		end
	end)
	humanoid.Jumping:Connect(function(active: boolean)
		if active then
			stopEmote()
		end
	end)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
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
