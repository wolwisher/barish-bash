--!strict
-- B55-1 Golden Rain, a server-wide goal. Every player who survives a round adds 1 to this server's meter; at
-- Config.GoldenRain.Goal the meter empties and Golden Rain falls for Minutes: round coins are multiplied for
-- everyone and the rain turns gold. ReplicatedStorage attributes: GoldenMeter, GoldenRainEnds (unix time).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local C = Config.GoldenRain

local GoldenRainService = {}

local meter = 0
local endsAt = 0
local events: RemoteEvent? = nil

local function publish()
	ReplicatedStorage:SetAttribute("GoldenMeter", meter)
	ReplicatedStorage:SetAttribute("GoldenRainEnds", if endsAt > os.time() then endsAt else nil)
end

function GoldenRainService.Active(): boolean
	return endsAt > os.time()
end

-- The coin multiplier right now (1 when Golden Rain isn't falling).
function GoldenRainService.Multiplier(): number
	return if GoldenRainService.Active() then C.Multiplier else 1
end

-- Called with the number of survivors after each round. While Golden Rain falls the meter waits.
function GoldenRainService.Add(survivors: number)
	if survivors <= 0 or GoldenRainService.Active() then
		publish()
		return
	end
	meter += survivors
	if meter >= C.Goal then
		meter = 0
		endsAt = os.time() + C.Minutes * 60
		if events then
			events:FireAllClients("Banner", string.format("GOLDEN RAIN! x%d coins for %d minutes!", C.Multiplier, C.Minutes))
		end
	end
	publish()
end

function GoldenRainService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	publish()
	task.spawn(function() -- clear the attribute when it ends
		while true do
			task.wait(5)
			if endsAt > 0 and endsAt <= os.time() and ReplicatedStorage:GetAttribute("GoldenRainEnds") ~= nil then
				publish()
			end
		end
	end)
end

return GoldenRainService
