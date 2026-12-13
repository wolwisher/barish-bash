--!strict
-- B7-1 shop. ShopRequest RemoteFunction: ("Buy" | "Equip", "Umbrella" | "Trail", id) -> { ok, message }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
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
		local needLevel = (item :: any).Level
		if typeof(needLevel) == "number" and DataService.GetLevel(player) < needLevel then
			return { ok = false, message = "Reach level " .. needLevel .. " to unlock this" }
		end
		if not DataService.TrySpend(player, item.Price) then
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
