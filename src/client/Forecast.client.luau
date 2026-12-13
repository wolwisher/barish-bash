--!strict
-- B37-1 ghost waterline. From the "Water rising!" warning until the rise finishes, the server sets
-- ReplicatedStorage.NextWater to the level the water is heading to. This draws a pulsing see-through sheet at
-- that height across the town, so you can see at a glance which roofs will stay dry. Local only.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Forecast

local sheet = Instance.new("Part")
sheet.Name = "GhostWaterline"
sheet.Anchored = true
sheet.CanCollide = false
sheet.CanQuery = false
sheet.CanTouch = false
sheet.CastShadow = false
sheet.Material = Enum.Material.Neon
sheet.Color = C.Color
sheet.Size = Vector3.new(Config.Flood.AreaSize, C.Thickness, Config.Flood.AreaSize)
sheet.Transparency = 1

local pulse: RBXScriptConnection? = nil

local function update()
	local target = ReplicatedStorage:GetAttribute("NextWater")
	if typeof(target) == "number" then
		sheet.CFrame = CFrame.new(0, target, 0)
		sheet.Parent = workspace.CurrentCamera -- local only, never saved or replicated
		if not pulse then
			pulse = RunService.RenderStepped:Connect(function()
				local still = Players.LocalPlayer:GetAttribute("Set_Shake") == false -- "Screen flashes" off
				local wave = if still then 0.5 else (math.sin(os.clock() * C.PulseSpeed) + 1) / 2
				sheet.Transparency = C.MaxTransparency - (C.MaxTransparency - C.MinTransparency) * wave
			end)
		end
	else
		if pulse then
			pulse:Disconnect()
			pulse = nil
		end
		sheet.Transparency = 1
		sheet.Parent = nil
	end
end

ReplicatedStorage:GetAttributeChangedSignal("NextWater"):Connect(update)
update()
