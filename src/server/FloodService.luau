--!strict
-- B3 flood water, made of Terrain water so players can swim to a ladder (a plain part can't be swum in).
-- The server raises it every frame from Rules.WaterLevel by filling the new slab of water; terrain replicates,
-- so everyone sees the same flood. ReplicatedStorage.WaterLevel mirrors the level for the HUD and hazards.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))

local F = Config.Flood

local FloodService = {}

local level = F.StartLevel
local filledTo = F.StartLevel
local stages: { Rules.Stage } = {}
local startedAt: number? = nil
local stepConnection: RBXScriptConnection? = nil

local function fillTo(target: number)
	if target <= filledTo + F.FillStep then
		return
	end
	-- Terrain stores water in 4-stud voxels; start at the bottom of the voxel we are in so a thin new slab never
	-- leaves that voxel only partly filled.
	local bottom = math.max(math.floor(filledTo / 4) * 4, F.FloorLevel)
	local height = target - bottom
	if height > 0 then
		workspace.Terrain:FillBlock(
			CFrame.new(0, bottom + height / 2, 0),
			Vector3.new(F.AreaSize, height, F.AreaSize),
			Enum.Material.Water
		)
	end
	filledTo = target
end

-- The HUD and hazards read WaterLevel; 10 updates a second is plenty and keeps network traffic low.
local lastPublish = 0
local function publish(force: boolean?)
	local now = os.clock()
	if force or now - lastPublish >= 0.1 then
		lastPublish = now
		ReplicatedStorage:SetAttribute("WaterLevel", math.floor(level * 10 + 0.5) / 10)
	end
end

function FloodService.Level(): number
	return level
end

-- Stages fully risen so far this round.
function FloodService.StagesDone(): number
	if not startedAt then
		return 0
	end
	local _, done = Rules.WaterLevel(os.clock() - startedAt, F.StartLevel, stages, F.RiseSeconds)
	return done
end

-- waterColor: a round's own water colour (B35-1 Flash Flood is muddy); the default otherwise.
function FloodService.Begin(roundStages: { Rules.Stage }, waterColor: Color3?)
	FloodService.Drain()
	workspace.Terrain.WaterColor = waterColor or F.WaterColor
	stages = roundStages
	startedAt = os.clock()
	stepConnection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - (startedAt or os.clock())
		level = Rules.WaterLevel(t, F.StartLevel, stages, F.RiseSeconds)
		fillTo(level)
		publish()
		-- B37-1 where the water is heading, for the clients' ghost waterline (nil while calm)
		local forecast = Rules.Forecast(t, stages, F.WarningSeconds, F.RiseSeconds)
		if ReplicatedStorage:GetAttribute("NextWater") ~= forecast then
			ReplicatedStorage:SetAttribute("NextWater", forecast)
		end
	end)
end

function FloodService.Drain()
	if stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
	startedAt = nil
	ReplicatedStorage:SetAttribute("NextWater", nil)
	workspace.Terrain:Clear()
	level = F.StartLevel
	filledTo = F.StartLevel
	publish(true)
end

function FloodService.Start()
	local terrain = workspace.Terrain
	terrain.WaterColor = F.WaterColor
	terrain.WaterTransparency = F.WaterTransparency
	terrain.WaterWaveSize = 0.3
	terrain.WaterWaveSpeed = 12
	terrain.WaterReflectance = 0.2
	FloodService.Drain()
end

return FloodService
