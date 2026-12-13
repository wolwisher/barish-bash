--!strict
-- B61-1 Monsoon Pass view inside the Quests panel: PASS shows it, QUESTS goes back. Reads the Season attribute
-- ({ XP, Paid, Ends }, published by DataService). Rewards are paid by the server as tiers are reached.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local S = Config.Season
local plusPass = Config.Monetization.Passes.MonsoonPass

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local quests = hud:WaitForChild("Quests") :: Frame
local openButton = quests:WaitForChild("PassButton") :: TextButton
local view = quests:WaitForChild("Pass") :: Frame
local back = view:WaitForChild("Back") :: TextButton
local close = view:WaitForChild("Close") :: TextButton
local tierLabel = view:WaitForChild("Tier") :: TextLabel
local endsLabel = view:WaitForChild("Ends") :: TextLabel
local fill = view:WaitForChild("Bar"):WaitForChild("Fill") :: Frame
local nextLabel = view:WaitForChild("Next") :: TextLabel
local tiles = view:WaitForChild("Tiles") :: Frame
local plusLabel = view:WaitForChild("Plus") :: TextLabel
local plusButton = view:WaitForChild("PlusButton") :: TextButton

local function rewardText(index: number, short: boolean): string
	local tier = S.Tiers[index]
	if not tier then
		return ""
	end
	if tier.Kind and tier.Id then
		local catalogue: { [string]: { DisplayName: string } } = if tier.Kind == "Umbrella"
			then Config.Shop.Umbrellas :: any
			else Config.Shop.Trails :: any
		local item = catalogue[tier.Id]
		if short then
			return if tier.Kind == "Umbrella" then "☂ NEW" else "✨ NEW"
		end
		return (if item then item.DisplayName else tier.Id) .. " " .. string.lower(tier.Kind)
	end
	local plus = player:GetAttribute("Pass_MonsoonPass") == true
	local coins = (tier.Coins or 0) * (if plus then S.PlusCoins else 1)
	return if short then coins .. "🪙" else coins .. " coins"
end

local function state(): (number, number, number)
	local raw = player:GetAttribute("Season")
	if typeof(raw) == "string" then
		local ok, value = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(value) == "table" then
			return tonumber(value.XP) or 0, tonumber(value.Paid) or 0, tonumber(value.Ends) or 0
		end
	end
	return 0, 0, 0
end

local function refresh()
	if not view.Visible then
		return
	end
	local xp, _, ends = state()
	local reached, progress = Rules.SeasonTier(xp, S.TierXP, #S.Tiers)
	tierLabel.Text = string.format("Tier %d / %d", reached, #S.Tiers)
	fill.Size = UDim2.new(progress, 0, 1, 0)
	local left = ends - os.time()
	endsLabel.Text = if left > 86400 then string.format("Ends in %dd", math.floor(left / 86400))
		elseif left > 0 then string.format("Ends in %dh", math.ceil(left / 3600))
		else "New season soon"
	nextLabel.Text = if reached >= #S.Tiers then "All tiers done! See you next season."
		else string.format("Next: %s (%d XP to go)", rewardText(reached + 1, false), math.ceil((1 - progress) * S.TierXP))
	-- five tiles: the last one reached and the next four
	local first = math.clamp(reached, 1, math.max(1, #S.Tiers - 4))
	for i = 1, 5 do
		local index = first + i - 1
		local tile = tiles:FindFirstChild("Tile" .. i) :: Frame?
		if tile then
			tile.Visible = S.Tiers[index] ~= nil
			local number = tile:WaitForChild("Number") :: TextLabel
			number.Text = if index <= reached then index .. " ✓" else tostring(index)
			local reward = tile:WaitForChild("Reward") :: TextLabel
			reward.Text = rewardText(index, true)
			tile.BackgroundColor3 = if index <= reached then Color3.fromRGB(40, 70, 55)
				elseif index == reached + 1 then Color3.fromRGB(45, 70, 105)
				else Color3.fromRGB(41, 46, 66)
		end
	end
	local plus = player:GetAttribute("Pass_MonsoonPass") == true
	plusLabel.Text = if plus then "Pass+ active: 50% faster, 2x pass coins ✓" else "Pass+: 50% faster, 2x pass coins"
	plusButton.Visible = not plus and plusPass.Id ~= 0
	plusButton.Text = "GET PASS+  R$ " .. plusPass.Robux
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
	quests.Visible = false
end)
plusButton.Activated:Connect(function()
	if plusPass.Id ~= 0 then
		MarketplaceService:PromptGamePassPurchase(player, plusPass.Id)
	end
end)
quests:GetPropertyChangedSignal("Visible"):Connect(function()
	if not quests.Visible then
		view.Visible = false
	end
end)
for _, name in { "Season", "Pass_MonsoonPass" } do
	player:GetAttributeChangedSignal(name):Connect(refresh)
end
