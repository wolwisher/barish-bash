--!strict
-- B42-1 daily streak calendar. When the daily bonus is paid (player attribute DailyPaid = streak) this card
-- shows the week of the streak: collected days ticked, today's reward lit up, the coming days' rewards.
-- It waits for the lobby and for the first-time Welcome card, keeps itself the only open panel, and closes
-- on X, after Config.Calendar.Seconds, or when a round is about to start.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local D = Config.Daily

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local card = hud:WaitForChild("Calendar") :: Frame
local title = card:WaitForChild("Title") :: TextLabel
local close = card:WaitForChild("Close") :: TextButton
local countdown = hud:WaitForChild("Countdown") :: TextLabel
local welcome = hud:WaitForChild("Welcome") :: Frame
local others: { GuiObject } = {
	hud:WaitForChild("Quests") :: Frame,
	hud:WaitForChild("Settings") :: Frame,
	hud:WaitForChild("Stats") :: Frame,
	hud:WaitForChild("Summary") :: Frame,
}

local COLORS = {
	done = Color3.fromRGB(45, 90, 60),
	today = Color3.fromRGB(230, 170, 40),
	next = Color3.fromRGB(40, 46, 66),
}

local shownToken = 0

local function lobbyCalm(): boolean
	local phase = ReplicatedStorage:GetAttribute("Phase")
	return phase ~= "Round" and phase ~= "Results" and not welcome.Visible and countdown.Text == ""
end

local function hide()
	shownToken += 1
	card.Visible = false
end

local function show(streak: number)
	local tiles = Rules.DailyCalendar(streak, D.Base, D.PerDay, D.MaxDays)
	title.Text = "Day " .. math.max(1, streak) .. " streak!"
	for i, tile in tiles do
		local box = card:WaitForChild("Day" .. i) :: Frame
		(box:WaitForChild("Day") :: TextLabel).Text = "Day " .. tile.day;
		(box:WaitForChild("Coins") :: TextLabel).Text = tostring(tile.coins);
		(box:WaitForChild("Mark") :: TextLabel).Text = if tile.state == "done" then "✓"
			elseif tile.state == "today" then "TODAY"
			else ""
		box.BackgroundColor3 = COLORS[tile.state] or COLORS.next
	end
	for _, other in others do
		other.Visible = false
	end
	card.Visible = true
	local today = card:FindFirstChild("Day" .. ((math.max(1, streak) - 1) % 7 + 1))
	if today and today:IsA("Frame") then -- a little pop on today's tile
		local scale = today:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		scale.Scale = 1.25
		scale.Parent = today
		TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	shownToken += 1
	local token = shownToken
	task.delay(Config.Calendar.Seconds, function()
		if shownToken == token then
			hide()
		end
	end)
end

local function onPaid()
	local streak = player:GetAttribute("DailyPaid")
	if typeof(streak) ~= "number" then
		return
	end
	task.spawn(function()
		local waited = 0
		while not lobbyCalm() and waited < Config.Calendar.MaxWait do
			waited += task.wait(0.5)
		end
		if lobbyCalm() then
			show(streak)
		end
	end)
end
player:GetAttributeChangedSignal("DailyPaid"):Connect(onPaid)
onPaid() -- already paid before this script started

close.Activated:Connect(hide)
for _, other in others do
	other:GetPropertyChangedSignal("Visible"):Connect(function()
		if other.Visible and card.Visible then
			hide()
		end
	end)
end
countdown:GetPropertyChangedSignal("Text"):Connect(function()
	if countdown.Text ~= "" and card.Visible then
		hide()
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
	if not lobbyCalm() and card.Visible then
		hide()
	end
end)
