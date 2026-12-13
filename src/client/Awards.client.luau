--!strict
-- B57-1 achievements view inside the Stats panel: 🏆 shows it, 📊 goes back. Rows come from Config.Achievements;
-- progress from the Stats attribute, unlocked ones from Achievements, the worn title from TitleId.
-- The server pays each achievement once, the moment it is reached; WEAR asks it to show one on your name tag.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local A = Config.Achievements

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local statsPanel = hud:WaitForChild("Stats") :: Frame
local openButton = statsPanel:WaitForChild("AwardsButton") :: TextButton
local view = statsPanel:WaitForChild("Awards") :: Frame
local back = view:WaitForChild("Back") :: TextButton
local close = view:WaitForChild("Close") :: TextButton
local message = view:WaitForChild("Message") :: TextLabel
local list = view:WaitForChild("List") :: ScrollingFrame
local template = view:WaitForChild("Template") :: Frame
local titleRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TitleRequest") :: RemoteEvent

local function decode(name: string): { [string]: any }
	local raw = player:GetAttribute(name)
	if typeof(raw) ~= "string" then
		return {}
	end
	local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(value) == "table" then value else {}
end

local rows: { [string]: Frame } = {}
for i, id in A.Order do
	local row = template:Clone()
	row.Name = "Row_" .. id
	row.LayoutOrder = i
	row.Visible = true
	row.Parent = list
	rows[id] = row
	local wear = row:WaitForChild("Wear") :: TextButton
	wear.Activated:Connect(function()
		titleRemote:FireServer(if player:GetAttribute("TitleId") == id then "" else id)
	end)
end

local function refresh()
	if not view.Visible then
		return
	end
	local stats: { [string]: number } = {}
	for key, v in decode("Stats") do
		if typeof(v) == "number" then
			stats[key] = v
		end
	end
	local claimed = decode("Achievements")
	local wornId = player:GetAttribute("TitleId")
	local done = 0
	for _, id in A.Order do
		local def = A.List[id]
		local row = rows[id]
		if def and row then
			local got = claimed[id] == true
			if got then
				done += 1
			end
			local nameLabel = row:WaitForChild("ItemName") :: TextLabel
			nameLabel.Text = def.Name
			local have = math.floor(math.min(stats[def.Stat] or 0, def.Goal))
			local detail = row:WaitForChild("Detail") :: TextLabel
			detail.Text = def.Text .. "  ·  " .. (if got then "Done!" else string.format("%d / %d", have, def.Goal))
			local fill = row:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
			fill.Size = UDim2.new(if got then 1 else Rules.AchievementProgress(stats, def.Goal, def.Stat), 0, 1, 0)
			local reward = row:WaitForChild("Reward") :: TextLabel
			reward.Text = "+" .. def.Coins
			reward.Visible = not got
			local wear = row:WaitForChild("Wear") :: TextButton
			local worn = wornId == id
			wear.Visible = got
			wear.Text = if worn then "WORN ✓" else "WEAR"
			wear.BackgroundColor3 = if worn then Color3.fromRGB(115, 230, 140) else Color3.fromRGB(255, 196, 0)
			row.BackgroundColor3 = if got then Color3.fromRGB(40, 70, 55) else Color3.fromRGB(41, 46, 66)
		end
	end
	message.Text = string.format("%d of %d unlocked · WEAR one to show it on your name tag", done, #A.Order)
end

local function show(on: boolean)
	view.Visible = on
	refresh()
end

openButton.Activated:Connect(function()
	show(true)
end)
back.Activated:Connect(function()
	show(false)
end)
close.Activated:Connect(function()
	show(false)
	statsPanel.Visible = false
end)
statsPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not statsPanel.Visible then
		view.Visible = false -- open on the stats list next time
	end
end)
for _, name in { "Stats", "Achievements", "TitleId" } do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
