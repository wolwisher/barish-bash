--!strict
-- B40-1 bouncy awnings. Landing on a part tagged Bouncer (the striped market awnings in Old Bazaar) launches the
-- local character straight up at Config.Bounce.Speed: enough to reach the roof above the awning. The client
-- owns its character's physics, so the launch is smooth and replicates to everyone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local C = Config.Bounce

local player = Players.LocalPlayer
local lastBounce = 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- Sounds.client makes SoundService.BB_<name> for every sound with an id (Config.Sounds).
local function bounceSound()
	local sound = SoundService:FindFirstChild("BB_Bounce")
	if sound and sound:IsA("Sound") and player:GetAttribute("Set_Sounds") ~= false then
		sound.TimePosition = 0
		sound:Play()
	end
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastBounce < C.Cooldown then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not (character and root and root:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
		return
	end
	if root.AssemblyLinearVelocity.Y > 2 then -- already going up
		return
	end
	params.FilterDescendantsInstances = { character }
	local reach = root.Size.Y / 2 + humanoid.HipHeight + 0.8
	local hit = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params)
	if hit and CollectionService:HasTag(hit.Instance, "Bouncer") then
		lastBounce = now
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, C.Speed, v.Z)
		bounceSound()
	end
end)
