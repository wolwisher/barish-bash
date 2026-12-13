--!strict
-- B62-1 floating docks (Fishing Harbour): parts tagged FloatingDock ride Config.Docks.Offset above the flood,
-- never below where they were built and never above Config.Docks.RiseUntil (their ropes run out, and later
-- stages sink them). Anchored parts moved a little each frame: players standing on them are lifted with them.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local FloodService = require(script.Parent:WaitForChild("FloodService"))

local D = Config.Docks

local DockService = {}

local baseY: { [BasePart]: number } = {}

function DockService.Start()
	RunService.Heartbeat:Connect(function()
		local level = FloodService.Level()
		for _, dock in CollectionService:GetTagged("FloatingDock") do
			if dock:IsA("BasePart") and dock:IsDescendantOf(workspace) then
				local base = baseY[dock]
				if not base then
					base = dock.Position.Y
					baseY[dock] = base
					dock.Destroying:Once(function()
						baseY[dock] = nil
					end)
				end
				local target = math.clamp(level + D.Offset, base, math.max(base, D.RiseUntil))
				local pos = dock.Position
				if math.abs(pos.Y - target) > 0.02 then
					dock.CFrame = dock.CFrame + Vector3.new(0, target - pos.Y, 0)
				end
			end
		end
	end)
end

return DockService
