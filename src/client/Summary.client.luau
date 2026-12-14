--!strict
-- B20-1 round summary panel. Filled from the server's ("Result", coins, survived, won, details) event and
-- shown while the Results phase lasts. Opening it closes the Quests panel so nothing is covered.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local panel = hud:WaitForChild("Summary") :: Frame
local title = panel:WaitForChild("Title") :: TextLabel
local mapLabel = panel:WaitForChild("Map") :: TextLabel
local questsPanel = hud:WaitForChild("Quests") :: Frame
local events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent

local lines: { TextLabel } = {}
for i = 1, 4 do
	lines[i] = panel:WaitForChild("Line" .. i) :: TextLabel
end

local scale = Instance.new("UIScale")
scale.Parent = panel

local function show()
	questsPanel.Visible = false
	panel.Visible = true
	scale.Scale = 0.7
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

events.OnClientEvent:Connect(function(kind: string, coins: any, survived: any, won: any, details: any)
	if kind ~= "Result" then
		return
	end
	local d = if typeof(details) == "table" then details else {}
	if won then
		title.Text = "LAST ONE DRY!"
		title.TextColor3 = Color3.fromRGB(255, 215, 60)
	elseif survived then
		title.Text = "You survived!"
		title.TextColor3 = Color3.fromRGB(140, 240, 140)
	else
		local cause = if typeof(d.cause) == "string" then Config.Causes.Kinds[d.cause] else nil -- B50-1
		title.Text = if cause then cause.Title else "Washed away"
		title.TextColor3 = Color3.fromRGB(150, 200, 255)
	end
	local round = if d.cyclone == true then "Cyclone round"
		elseif typeof(d.modifier) == "string" and Config.Modifiers.Kinds[d.modifier] then Config.Modifiers.Kinds[d.modifier].DisplayName
		else "Monsoon round"
	mapLabel.Text = (if typeof(d.map) == "string" then d.map .. "  |  " else "") .. round
	local stages, total = tonumber(d.stages) or 0, tonumber(d.totalStages) or 0
	lines[1].Text = string.format("Water rises survived: %d / %d", stages, total)
	lines[2].Text = string.format("Coins: +%d", tonumber(coins) or 0)
		.. (if (tonumber(d.bonus) or 0) > 0 then string.format("  (incl. +%d bonus)", d.bonus) else "")
		.. (if (tonumber(d.weekend) or 1) > 1 then string.format("  x%s weekend", tostring(d.weekend)) else "")
		.. (if (tonumber(d.golden) or 1) > 1 then string.format("  x%s golden", tostring(d.golden)) else "")
		.. (if d.friend == true then "  +friends" else "")
		.. (if d.buddy == true then string.format("  🤝+%d", Config.Buddies.Bonus) else "")
		.. (if d.lucky == true then "  🧿lucky" else "")
	lines[3].Text = string.format("XP: +%d", tonumber(d.xp) or 0)
		.. (if (tonumber(d.streak) or 0) >= 2 -- B43-1
			then string.format("   🔥 %d in a row (+%d)", tonumber(d.streak) or 0, tonumber(d.streakBonus) or 0)
			else "")
	lines[4].Text = if d.newBest == true then "NEW BEST! " .. stages .. " rises"
		elseif tonumber(d.best) then string.format("Your best: %d rises", tonumber(d.best) :: number)
		elseif survived then "Great climbing!"
		else "Tip: climb early, the water never waits."
	lines[4].TextColor3 = if d.newBest == true then Color3.fromRGB(255, 215, 80) else Color3.new(1, 1, 1)
	show()
end)

ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
	if ReplicatedStorage:GetAttribute("Phase") ~= "Results" then
		panel.Visible = false
	end
end)
