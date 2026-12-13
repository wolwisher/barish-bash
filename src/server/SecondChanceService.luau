--!strict
-- B59-1 Second Chance: a knocked-out player can jump back into the round once, within a few seconds, for coins
-- (SecondChance remote) or Robux (developer product Config.SecondChance.ProductId, granted in ProcessReceipt).
-- RoundService owns the round, so it registers canRevive/revive here; this module stays a leaf that
-- MonetizationService can require without a loop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local C = Config.SecondChance

local SecondChanceService = {}

-- Set by RoundService.Start.
SecondChanceService.canRevive = nil :: ((Player) -> boolean)?
SecondChanceService.revive = nil :: ((Player) -> boolean)?

function SecondChanceService.CanRevive(player: Player): boolean
	local can = SecondChanceService.canRevive
	return can ~= nil and can(player)
end

-- Revives if allowed. Returns false (and changes nothing) otherwise.
function SecondChanceService.Revive(player: Player): boolean
	local revive = SecondChanceService.revive
	return revive ~= nil and revive(player)
end

-- A Robux purchase: revive, or if the window closed meanwhile, give coins so nothing is lost.
function SecondChanceService.GrantPurchase(player: Player)
	if not SecondChanceService.Revive(player) then
		DataService.AddCoins(player, C.RefundCoins, "Purchase")
	end
end

function SecondChanceService.Start()
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SecondChance") :: RemoteEvent
	remote.OnServerEvent:Connect(function(player: Player)
		if SecondChanceService.CanRevive(player) and DataService.TrySpend(player, C.Coins) then
			if not SecondChanceService.Revive(player) then
				DataService.AddCoins(player, C.Coins, "Purchase") -- give the coins back (not counted as earned)
			end
		end
	end)
end

return SecondChanceService
