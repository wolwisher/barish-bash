--!strict
-- B44-1 hill mist. On the maps in Config.Mist.Maps, during a round, an Atmosphere hangs thick over the low
-- terraces and clears as your camera climbs: the view from the top is the reward. Local only; the
-- Atmosphere is removed again between rounds.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Rules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Rules"))
local C = Config.Mist

local atmosphere = Instance.new("Atmosphere")
atmosphere.Name = "HillMist"
atmosphere.Color = C.Color
atmosphere.Decay = C.Color
atmosphere.Glare = 0
atmosphere.Haze = 2
atmosphere.Offset = 0

local step: RBXScriptConnection? = nil

local function active(): boolean
	local map = ReplicatedStorage:GetAttribute("MapId")
	return ReplicatedStorage:GetAttribute("Phase") == "Round" and typeof(map) == "string" and table.find(C.Maps, map) ~= nil
end

local function update()
	if active() then
		if not Lighting:FindFirstChildOfClass("Atmosphere") or atmosphere.Parent == Lighting then
			atmosphere.Parent = Lighting
		end
		if not step then
			step = RunService.RenderStepped:Connect(function()
				local camera = workspace.CurrentCamera
				local y = if camera then camera.CFrame.Position.Y else 0
				atmosphere.Density = Rules.MistDensity(y, C.LowY, C.HighY, C.LowDensity, C.HighDensity)
			end)
		end
	else
		if step then
			step:Disconnect()
			step = nil
		end
		atmosphere.Parent = nil
	end
end

ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(update)
ReplicatedStorage:GetAttributeChangedSignal("MapId"):Connect(update)
update()
