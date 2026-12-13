--!strict
-- B7-1 umbrella glide on the local character: while falling (and GLIDE is on), downward speed is capped to
-- the equipped umbrella's FallSpeed. Works the same on phone, PC and console because it needs no input.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer

RunService.Heartbeat:Connect(function()
	if player:GetAttribute("GlideOn") ~= true then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") or not character:FindFirstChild("Umbrella") then
		return
	end
	if humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
		return
	end
	local id = player:GetAttribute("Umbrella")
	local umbrella = if typeof(id) == "string" then Config.Shop.Umbrellas[id] else nil
	if not umbrella then
		return
	end
	local v = root.AssemblyLinearVelocity
	if v.Y < -umbrella.FallSpeed then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -umbrella.FallSpeed, v.Z)
	end
end)
