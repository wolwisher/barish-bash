--!strict
-- B59-1 Second Chance card: when you are knocked out mid-round, offer one revive for a few seconds.
-- Coins go through the SecondChance remote; Robux prompts the developer product (button hidden while
-- Config.SecondChance.ProductId is 0). The server checks everything again (window, once per round, safe roof).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.SecondChance

local player = Players.LocalPlayer
local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
local card = hud:WaitForChild("SecondChance") :: Frame
local title = card:WaitForChild("Title") :: TextLabel
local coinsButton = card:WaitForChild("Coins") :: TextButton
local robuxButton = card:WaitForChild("Robux") :: TextButton
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = remotes:WaitForChild("SecondChance") :: RemoteEvent
local events = remotes:WaitForChild("RoundEvents") :: RemoteEvent
local covers: { GuiObject } = {
	hud:WaitForChild("Quests") :: Frame,
	hud:WaitForChild("Settings") :: Frame,
	hud:WaitForChild("Stats") :: Frame,
	hud:WaitForChild("Summary") :: Frame,
}

local robux = C.ProductId ~= 0
robuxButton.Visible = robux
robuxButton.Text = "R$ " .. C.Robux
coinsButton.Text = "💰 " .. C.Coins
coinsButton.Size = if robux then UDim2.new(0.5, -12, 0, 46) else UDim2.new(1, -16, 0, 46)

local usedThisRound = false
local shownUntil = 0

local function hide()
	card.Visible = false
	shownUntil = 0
end

local function show()
	if usedThisRound or (C.NotInFinale and ReplicatedStorage:GetAttribute("Finale") == true) then
		return
	end
	shownUntil = os.clock() + C.WindowSeconds - 0.5 -- a little early, so a late tap isn't refused
	card.Visible = true
	task.spawn(function()
		while card.Visible and os.clock() < shownUntil do
			local coins = tonumber(player:GetAttribute("Coins")) or 0
			local affordable = coins >= C.Coins
			coinsButton.AutoButtonColor = affordable
			coinsButton.BackgroundColor3 = if affordable then Color3.fromRGB(255, 217, 77) else Color3.fromRGB(140, 140, 150)
			title.Text = string.format("Second chance? %d", math.ceil(shownUntil - os.clock()))
			task.wait(0.2)
		end
		hide()
	end)
end

coinsButton.Activated:Connect(function()
	if card.Visible and (tonumber(player:GetAttribute("Coins")) or 0) >= C.Coins then
		usedThisRound = true
		remote:FireServer()
		hide()
	end
end)
robuxButton.Activated:Connect(function()
	if card.Visible and robux then
		MarketplaceService:PromptProductPurchase(player, C.ProductId)
	end
end)
MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, purchased: boolean)
	if userId == player.UserId and productId == C.ProductId and purchased then
		usedThisRound = true
		hide()
	end
end)

events.OnClientEvent:Connect(function(kind: string, a: any)
	if kind == "Eliminated" and a == player.UserId and ReplicatedStorage:GetAttribute("Phase") == "Round" then
		show()
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
	if ReplicatedStorage:GetAttribute("Phase") ~= "Round" then
		usedThisRound = false
		hide()
	end
end)
ReplicatedStorage:GetAttributeChangedSignal("Finale"):Connect(function()
	if C.NotInFinale and ReplicatedStorage:GetAttribute("Finale") == true then
		hide()
	end
end)
for _, other in covers do
	other:GetPropertyChangedSignal("Visible"):Connect(function()
		if other.Visible then
			hide()
		end
	end)
end
