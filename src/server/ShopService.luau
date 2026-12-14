--!strict
-- B7-1 shop. ShopRequest RemoteFunction: ("Buy" | "Equip", "Umbrella" | "Trail", id) -> { ok, message }.
-- B46-1 ("Buy", "Boost", powerUpId) queues a power-up for your next round (player attribute Boost).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local S = Config.Shop

local ShopService = {}

type Result = { ok: boolean, message: string }

local lastRequest: { [Player]: number } = {}

local function catalogue(kind: unknown): { [string]: { DisplayName: string, Price: number } }?
	if kind == "Umbrella" then
		return S.Umbrellas :: any
	elseif kind == "Trail" then
		return S.Trails :: any
	elseif kind == "Pet" then -- B63-1
		return S.Pets :: any
	end
	return nil
end

local function onRequest(player: Player, action: unknown, kind: unknown, id: unknown): Result
	local now = os.clock()
	if now - (lastRequest[player] or 0) < S.RequestCooldown then
		return { ok = false, message = "Slow down" }
	end
	lastRequest[player] = now
	if not DataService.IsLoaded(player) then
		return { ok = false, message = "Your data is still loading" }
	end
	if kind == "Boost" then -- B46-1
		local price = if typeof(id) == "string" then Config.Boosts.Prices[id] else nil
		if action ~= "Buy" or not price or not Config.PowerUps.Kinds[id :: string] then
			return { ok = false, message = "Unknown boost" }
		end
		if player:GetAttribute("Boost") ~= nil then
			return { ok = false, message = "You already have a boost for your next round" }
		end
		if not DataService.TrySpend(player, price) then
			return { ok = false, message = "Not enough coins" }
		end
		player:SetAttribute("Boost", id)
		return { ok = true, message = Config.PowerUps.Kinds[id :: string].DisplayName .. " ready for your next round!" }
	end
	local list = catalogue(kind)
	local item = if list and typeof(id) == "string" then list[id] else nil
	if not list or not item then
		return { ok = false, message = "Unknown item" }
	end
	local k, itemId = kind :: string, id :: string
	if action == "Buy" then
		if DataService.Owns(player, k, itemId) then
			return { ok = false, message = "You already have it" }
		end
		if (item :: any).Season == true then -- B61-1
			return { ok = false, message = "Earn it in the Monsoon Pass" }
		end
		local needLevel = (item :: any).Level
		if typeof(needLevel) == "number" and DataService.GetLevel(player) < needLevel then
			return { ok = false, message = "Reach level " .. needLevel .. " to unlock this" }
		end
		local price = item.Price
		if Rules.DealOf(Rules.UtcDay(os.time()), Config.DealKeys()) == k .. ":" .. itemId then
			price = Rules.SalePrice(price, S.DealDiscount) -- B67-1
		end
		if not DataService.TrySpend(player, price) then
			return { ok = false, message = "Not enough coins" }
		end
		DataService.Give(player, k, itemId)
		DataService.Equip(player, k, itemId)
		return { ok = true, message = item.DisplayName .. " is yours!" }
	elseif action == "Equip" then
		if DataService.Equip(player, k, itemId) then
			return { ok = true, message = item.DisplayName .. " equipped" }
		end
		return { ok = false, message = "You don't own that" }
	end
	return { ok = false, message = "Bad request" }
end

function ShopService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ShopRequest") :: RemoteFunction
	remote.OnServerInvoke = onRequest
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
end

return ShopService
