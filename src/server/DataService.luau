--!strict
-- B6-1 saved data with ProfileStore (vendored, Apache 2.0). Clients see data only as attributes:
-- Coins, Wins, Umbrellas (JSON), Trails (JSON), Umbrella, Trail, DataLoaded. leaderstats shows Wins and Coins.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ProfileStore = require(script.Parent:WaitForChild("Vendor"):WaitForChild("ProfileStore"))

local S = Config.Shop

local DataService = {}

export type Data = {
	Coins: number,
	Wins: number,
	RoundsPlayed: number,
	RoundsSurvived: number,
	Umbrellas: { [string]: boolean },
	Trails: { [string]: boolean },
	Umbrella: string,
	Trail: string,
	PurchaseIds: { string },
}

local TEMPLATE: Data = {
	Coins = Config.Data.StartingCoins,
	Wins = 0,
	RoundsPlayed = 0,
	RoundsSurvived = 0,
	Umbrellas = { [S.DefaultUmbrella] = true },
	Trails = { [S.DefaultTrail] = true },
	Umbrella = S.DefaultUmbrella,
	Trail = S.DefaultTrail,
	PurchaseIds = {},
}

local store: any
local profiles: { [Player]: any } = {}

local function dataOf(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data :: Data else nil
end

local function publish(player: Player)
	local data = dataOf(player)
	if not data or not player.Parent then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Wins", data.Wins)
	player:SetAttribute("Umbrellas", HttpService:JSONEncode(data.Umbrellas))
	player:SetAttribute("Trails", HttpService:JSONEncode(data.Trails))
	player:SetAttribute("Umbrella", data.Umbrella)
	player:SetAttribute("Trail", data.Trail)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local wins = stats:FindFirstChild("Wins")
		local coins = stats:FindFirstChild("Coins")
		if wins and wins:IsA("IntValue") then
			wins.Value = data.Wins
		end
		if coins and coins:IsA("IntValue") then
			coins.Value = data.Coins
		end
	end
end

local function sanitize(data: Data)
	if typeof(data.Coins) ~= "number" or data.Coins ~= data.Coins or data.Coins < 0 then
		data.Coins = 0
	end
	data.Coins = math.floor(data.Coins)
	for id in data.Umbrellas do
		if not S.Umbrellas[id] then
			data.Umbrellas[id] = nil
		end
	end
	for id in data.Trails do
		if not S.Trails[id] then
			data.Trails[id] = nil
		end
	end
	data.Umbrellas[S.DefaultUmbrella] = true
	data.Trails[S.DefaultTrail] = true
	if not data.Umbrellas[data.Umbrella] then
		data.Umbrella = S.DefaultUmbrella
	end
	if not data.Trails[data.Trail] then
		data.Trail = S.DefaultTrail
	end
end

function DataService.IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- reason "Round" coins are doubled by the 2x Coins pass; "Purchase" coins are not.
function DataService.AddCoins(player: Player, amount: number, reason: string?)
	local data = dataOf(player)
	if not data or amount == 0 then
		return
	end
	if amount > 0 and reason == "Round" and player:GetAttribute("Pass_DoubleCoins") == true then
		amount *= Config.Monetization.CoinMultiplier
	end
	data.Coins = math.max(0, data.Coins + math.floor(amount))
	publish(player)
end

function DataService.TrySpend(player: Player, amount: number): boolean
	local data = dataOf(player)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	publish(player)
	return true
end

-- kind: "Umbrella" or "Trail"
function DataService.Owns(player: Player, kind: string, id: string): boolean
	local data = dataOf(player)
	if not data then
		return false
	end
	local owned = if kind == "Umbrella" then data.Umbrellas else data.Trails
	return owned[id] == true
end

function DataService.Give(player: Player, kind: string, id: string)
	local data = dataOf(player)
	if not data then
		return
	end
	if kind == "Umbrella" then
		data.Umbrellas[id] = true
	else
		data.Trails[id] = true
	end
	publish(player)
end

function DataService.Equip(player: Player, kind: string, id: string): boolean
	local data = dataOf(player)
	if not data or not DataService.Owns(player, kind, id) then
		return false
	end
	if kind == "Umbrella" then
		data.Umbrella = id
	else
		data.Trail = id
	end
	publish(player)
	return true
end

-- Round results (B5-1): survived adds to RoundsSurvived; won adds a Win (last standing or solo survivor).
function DataService.RecordRound(player: Player, survived: boolean, won: boolean)
	local data = dataOf(player)
	if not data then
		return
	end
	data.RoundsPlayed += 1
	if survived then
		data.RoundsSurvived += 1
	end
	if won then
		data.Wins += 1
	end
	publish(player)
end

-- Grant a developer product once per purchase id, and confirm only after it is saved.
function DataService.HandlePurchase(player: Player, purchaseId: string, grant: () -> ()): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local data = profile.Data :: Data
	if not table.find(data.PurchaseIds, purchaseId) then
		grant()
		table.insert(data.PurchaseIds, purchaseId)
		while #data.PurchaseIds > Config.Monetization.ReceiptHistory do
			table.remove(data.PurchaseIds, 1)
		end
	end
	local function saved(): boolean
		local last = profile.LastSavedData
		return last ~= nil and typeof(last.PurchaseIds) == "table" and table.find(last.PurchaseIds, purchaseId) ~= nil
	end
	if saved() then
		return true
	end
	profile:Save()
	local deadline = os.clock() + Config.Monetization.SaveWaitSeconds
	while os.clock() < deadline and profile:IsActive() do
		if saved() then
			return true
		end
		task.wait(0.5)
	end
	return saved()
end

local function addLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	for _, name in { "Wins", "Coins" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = folder
	end
	folder.Parent = player
end

local function onPlayerAdded(player: Player)
	addLeaderstats(player)
	local profile = store:StartSessionAsync(Config.Data.KeyPrefix .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if not profile then
		if player.Parent == Players then
			player:Kick("Your data could not be loaded. Please rejoin.")
		end
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Your data was loaded on another server. Please rejoin.")
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	sanitize(profile.Data :: Data)
	profiles[player] = profile
	publish(player)
	player:SetAttribute("DataLoaded", true)
end

function DataService.Start()
	store = ProfileStore.New(Config.Data.StoreName, TEMPLATE)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession()
		end
	end)
end

return DataService
