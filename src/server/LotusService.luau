--!strict
-- B66-1 coin lotuses: a few seconds into a round, glowing lotus flowers bloom down in the streets beside random
-- buildings. The first player in the round to touch one gets Config.Lotus.Coins. They sit low, so grabbing them
-- means leaving the roofs while the water rises; a lotus the flood covers is gone.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local L = Config.Lotus

local LotusService = {}

export type Round = { active: () -> boolean, waterLevel: () -> number }

local folder: Folder? = nil
local events: RemoteEvent? = nil
local rng = Random.new()

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- A street spot beside a random roof's building, or nil if the ray finds nothing low enough.
local function streetSpot(roofs: { BasePart }, waterLevel: number): Vector3?
	local roof = roofs[rng:NextInteger(1, #roofs)]
	local side = rng:NextInteger(1, 4)
	local out = if side == 1 then Vector3.xAxis elseif side == 2 then -Vector3.xAxis elseif side == 3 then Vector3.zAxis else -Vector3.zAxis
	local half = if side <= 2 then roof.Size.X / 2 else roof.Size.Z / 2
	local origin = roof.Position + out * (half + L.StreetGap) + Vector3.new(0, 2, 0)
	local exclude: { Instance } = {}
	if folder then
		table.insert(exclude, folder)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(origin, Vector3.new(0, -200, 0), rayParams)
	if not hit or hit.Position.Y > roof.Position.Y - L.BelowRoof or hit.Position.Y < waterLevel + 1 then
		return nil
	end
	return hit.Position + Vector3.new(0, 1, 0)
end

local function bloom(at: Vector3, round: Round)
	local f = folder
	if not f then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Lotus"
	local pad = Instance.new("Part")
	pad.Name = "Pad"
	pad.Shape = Enum.PartType.Cylinder
	pad.Size = Vector3.new(0.4, 3.2, 3.2)
	pad.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90))
	pad.Color = Color3.fromRGB(70, 160, 80)
	pad.Material = Enum.Material.SmoothPlastic
	pad.Anchored = true
	pad.CanCollide = false
	pad.Parent = model
	local flower = Instance.new("Part")
	flower.Name = "Flower"
	flower.Shape = Enum.PartType.Ball
	flower.Size = Vector3.new(1.8, 1.8, 1.8)
	flower.CFrame = CFrame.new(at + Vector3.new(0, 1, 0))
	flower.Color = Color3.fromRGB(255, 140, 200)
	flower.Material = Enum.Material.Neon
	flower.Anchored = true
	flower.CanCollide = false
	flower.Parent = model
	local light = Instance.new("PointLight")
	light.Color = flower.Color
	light.Range = 10
	light.Brightness = 1.5
	light.Parent = flower
	model.Parent = f

	local taken = false
	local function touched(other: BasePart)
		if taken then
			return
		end
		local character = other:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or player:GetAttribute("InRound") ~= true then
			return
		end
		taken = true
		model:Destroy()
		DataService.AddCoins(player, L.Coins, "Lotus")
		DataService.AddStat(player, "Lotus", 1)
		if events then
			events:FireClient(player, "Lotus", L.Coins)
		end
	end
	pad.Touched:Connect(touched)
	flower.Touched:Connect(touched)
	-- Gone when the flood covers it or the round ends.
	task.spawn(function()
		while model.Parent and round.active() and round.waterLevel() < at.Y do
			task.wait(0.5)
		end
		if model.Parent then
			model:Destroy()
		end
	end)
end

function LotusService.Run(round: Round)
	task.wait(L.AfterSeconds)
	if not round.active() then
		return
	end
	local roofs: { BasePart } = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsA("BasePart") and roof:IsDescendantOf(workspace) then
			table.insert(roofs, roof)
		end
	end
	if #roofs == 0 then
		return
	end
	local placed, tries = 0, 0
	while placed < L.Count and tries < L.Count * 6 do
		tries += 1
		local spot = streetSpot(roofs, round.waterLevel())
		if spot then
			placed += 1
			bloom(spot, round)
		end
	end
end

function LotusService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
end

function LotusService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local f = Instance.new("Folder")
	f.Name = "Lotuses"
	f.Parent = workspace
	folder = f
end

return LotusService
