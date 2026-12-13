--!strict
-- Game passes (checked on join and when bought) and developer products (granted only in ProcessReceipt,
-- once per purchase id, confirmed after the save). Ids live in Config.Monetization; Id = 0 is ignored.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local SecondChanceService = require(script.Parent:WaitForChild("SecondChanceService"))

local M = Config.Monetization

local MonetizationService = {}

local passById: { [number]: string } = {}
local productById: { [number]: string } = {}
for name, pass in M.Passes do
	if pass.Id ~= 0 then
		passById[pass.Id] = name
	end
end
for name, product in M.Products do
	if product.Id ~= 0 then
		productById[product.Id] = name
	end
end

local function checkPasses(player: Player)
	for id, name in passById do
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		if ok and owns and player.Parent then
			player:SetAttribute("Pass_" .. name, true)
		end
	end
end

local function processReceipt(receipt): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	-- B59-1 Second Chance
	local chanceId = Config.SecondChance.ProductId
	if player and chanceId ~= 0 and receipt.ProductId == chanceId then
		local ok, granted = pcall(DataService.HandlePurchase, player, tostring(receipt.PurchaseId), function()
			SecondChanceService.GrantPurchase(player)
		end)
		return if ok and granted then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local name = productById[receipt.ProductId]
	if not player or not name then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local product = M.Products[name]
	local ok, granted = pcall(DataService.HandlePurchase, player, tostring(receipt.PurchaseId), function()
		DataService.AddCoins(player, product.Coins, "Purchase")
	end)
	if ok and granted then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function MonetizationService.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local name = passById[passId]
		if purchased and name then
			player:SetAttribute("Pass_" .. name, true)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkPasses, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPasses, player)
	end
end

return MonetizationService
