--!strict
-- B24-1 cheer button (shown while you spectate) and the event feed at the top right: who was washed away
-- and who cheered for whom. Lines fade after Config.Cheer.FeedSeconds.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Cheer

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local button = hud:WaitForChild("CheerButton") :: TextButton
local feed = hud:WaitForChild("Feed") :: Frame
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("Cheer") :: RemoteEvent
local spiritRemote = remotes:WaitForChild("Spirit") :: RemoteEvent -- B41-1
local spiritButton = hud:WaitForChild("SpiritButton") :: TextButton
local S = Config.Spirit
local events = remotes:WaitForChild("RoundEvents") :: RemoteEvent

local lines: { TextLabel } = {}
for i = 1, 3 do
	lines[i] = feed:WaitForChild("Line" .. i) :: TextLabel
end

-- Feed: newest at the top.
type Entry = { text: string, color: Color3, at: number }
local entries: { Entry } = {}
local function redraw()
	local now = os.clock()
	for i = #entries, 1, -1 do
		if now - entries[i].at > C.FeedSeconds then
			table.remove(entries, i)
		end
	end
	for i, label in lines do
		local e = entries[i]
		label.Text = if e then e.text else ""
		label.TextColor3 = if e then e.color else Color3.new(1, 1, 1)
	end
end
local function push(text: string, color: Color3)
	table.insert(entries, 1, { text = text, color = color, at = os.clock() })
	while #entries > C.FeedLines do
		table.remove(entries)
	end
	redraw()
end

events.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any, d: any)
	if kind == "Eliminated" then
		local who = Players:GetPlayerByUserId(tonumber(a) or 0)
		local cause = if typeof(b) == "string" then Config.Causes.Kinds[b] else nil -- B50-1
		push((if who then who.DisplayName else "Someone") .. " " .. (if cause then cause.Feed else "was washed away"), Color3.fromRGB(150, 200, 255))
	elseif kind == "Cheer" then
		push(tostring(a) .. " cheered for " .. tostring(b) .. "!", Color3.fromRGB(255, 200, 90))
		if c == player.UserId and (tonumber(d) or 0) > 0 then
			push("+" .. tostring(d) .. " coins from cheers", Color3.fromRGB(255, 225, 120))
		end
	elseif kind == "Highlights" and typeof(a) == "string" then -- B52-1 one feed line each, top line first
		local list = string.split(a, "\n")
		for i = #list, 1, -1 do
			push(list[i], Color3.fromRGB(255, 230, 150))
		end
	elseif kind == "Rescue" then -- B45-1
		push(tostring(a) .. " pulled " .. tostring(b) .. " out of the water!", Color3.fromRGB(130, 230, 255))
		if c == player.UserId and (tonumber(d) or 0) > 0 then
			push("+" .. tostring(d) .. " coins for the rescue", Color3.fromRGB(255, 225, 120))
		end
	elseif kind == "Revived" then -- B59-1
		push("💫 " .. tostring(b) .. " got a second chance!", Color3.fromRGB(150, 230, 255))
	elseif kind == "Streak" then -- B43-1
		push("🔥 " .. tostring(a) .. ": " .. tostring(b) .. " rounds dry in a row!", Color3.fromRGB(255, 160, 80))
	elseif kind == "Spirit" then -- B41-1
		push("Storm spirits (" .. tostring(a) .. ") sent a gust!", Color3.fromRGB(200, 180, 255))
	end
end)

-- Cheer button: visible while you watch someone; short local cooldown matching the server's.
local ready = 0
local function refreshButton()
	local watching = player:GetAttribute("WatchingUserId")
	button.Visible = typeof(watching) == "number" and ReplicatedStorage:GetAttribute("Phase") == "Round"
	local wait = math.ceil(ready - os.clock())
	button.Text = if wait > 0 then "CHEER (" .. wait .. ")" else "CHEER!"
	button.AutoButtonColor = wait <= 0
end
button.Activated:Connect(function()
	local watching = player:GetAttribute("WatchingUserId")
	if typeof(watching) == "number" and os.clock() >= ready then
		ready = os.clock() + C.Cooldown
		remote:FireServer(watching)
		refreshButton()
	end
end)
player:GetAttributeChangedSignal("WatchingUserId"):Connect(refreshButton)

-- B41-1 storm spirit button: for anyone out of the round while it runs.
local spiritReady = 0
local function refreshSpirit()
	local left = tonumber(ReplicatedStorage:GetAttribute("SpiritLeft")) or S.MaxPerRound
	local out = ReplicatedStorage:GetAttribute("Phase") == "Round" and player:GetAttribute("InRound") ~= true
	spiritButton.Visible = out and left > 0
	local gap = (tonumber(ReplicatedStorage:GetAttribute("SpiritReadyAt")) or 0) - workspace:GetServerTimeNow()
	local wait = math.ceil(math.max(spiritReady - os.clock(), gap))
	local charge = tonumber(ReplicatedStorage:GetAttribute("SpiritCharge")) or 0
	spiritButton.Text = if wait > 0 then "SPIRIT (" .. wait .. ")" else "SPIRIT " .. charge .. "/" .. S.ChargeNeeded
	spiritButton.AutoButtonColor = wait <= 0
end
spiritButton.Activated:Connect(function()
	local gap = (tonumber(ReplicatedStorage:GetAttribute("SpiritReadyAt")) or 0) - workspace:GetServerTimeNow()
	if os.clock() >= spiritReady and gap <= 0 then
		spiritReady = os.clock() + S.Cooldown
		spiritRemote:FireServer()
		refreshSpirit()
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("SpiritCharge"):Connect(refreshSpirit)
ReplicatedStorage:GetAttributeChangedSignal("SpiritLeft"):Connect(refreshSpirit)

task.spawn(function()
	while true do
		redraw()
		refreshButton()
		refreshSpirit()
		task.wait(0.5)
	end
end)
