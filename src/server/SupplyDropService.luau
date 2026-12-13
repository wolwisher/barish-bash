--!strict
-- B27-1 supply drops. At Config.SupplyDrop.Times into a round, a crate floats down on a parachute onto a random
-- roof that is still dry, under a tall light beam. The first player in the round to touch it gets coins, a random
-- power-up and quest progress. Everyone gets ("Drop", "Coming") and ("Drop", "Taken", name).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local PowerUpService = require(script.Parent:WaitForChild("PowerUpService"))
local QuestService = require(script.Parent:WaitForChild("QuestService"))

local D = Config.SupplyDrop

local SupplyDropService = {}

export type Round = { active: () -> boolean, waterLevel: () -> number }

local folder: Folder? = nil
local events: RemoteEvent? = nil
local rng = Random.new()

local function fire(...: any)
	if events then
		events:FireAllClients(...)
	end
end

local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.Parent = parent
	return p
end

local function dropOne(waterLevel: number)
	local f = folder
	if not f then
		return
	end
	local dry = {}
	for _, roof in CollectionService:GetTagged("Roof") do
		if roof:IsA("BasePart") and roof:IsDescendantOf(workspace) and roof.Position.Y > waterLevel + D.MinHeightAboveWater then
			table.insert(dry, roof)
		end
	end
	if #dry == 0 then
		return
	end
	local roof = dry[rng:NextInteger(1, #dry)] :: BasePart
	local landing = roof.Position + Vector3.new(0, roof.Size.Y / 2 + 1.5, 0)
	local model = Instance.new("Model")
	model.Name = "SupplyDrop"
	local crate = part("Crate", Vector3.new(3, 3, 3), CFrame.new(landing + Vector3.new(0, D.FallHeight, 0)),
		Color3.fromRGB(200, 150, 70), Enum.Material.WoodPlanks, model)
	local chute = part("Parachute", Vector3.new(1, 7, 7), crate.CFrame * CFrame.new(0, 6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(240, 80, 70), Enum.Material.Fabric, model)
	chute.Shape = Enum.PartType.Cylinder
	local beam = part("Beam", Vector3.new(2, 200, 2), CFrame.new(landing + Vector3.new(0, 100, 0)),
		Color3.fromRGB(255, 225, 90), Enum.Material.Neon, model)
	beam.Transparency = 0.55
	beam.CanQuery = false
	model.Parent = f
	fire("Drop", "Coming")

	local info = TweenInfo.new(D.FallSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(crate, info, { CFrame = CFrame.new(landing) }):Play()
	TweenService:Create(chute, info, { CFrame = CFrame.new(landing) * CFrame.new(0, 6, 0) * CFrame.Angles(0, 0, math.rad(90)) }):Play()
	task.delay(D.FallSeconds, function()
		if chute.Parent then
			chute:Destroy()
		end
	end)

	local taken = false
	crate.Touched:Connect(function(other: BasePart)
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
		DataService.AddCoins(player, D.Coins, "Drop")
		PowerUpService.Give(player, Rules.WeightedPick(Config.PowerUps.Weights, Config.PowerUps.Order, rng:NextNumber()))
		QuestService.Add(player, "Drops", 1)
		fire("Drop", "Taken", player.DisplayName, D.Coins)
	end)
	task.delay(D.FallSeconds + D.Lifetime, function()
		if model.Parent then
			model:Destroy()
		end
	end)
end

function SupplyDropService.Run(round: Round)
	local started = os.clock()
	for _, at in D.Times do
		while round.active() and os.clock() - started < at do
			task.wait(0.5)
		end
		if not round.active() then
			return
		end
		xpcall(dropOne, function(err)
			warn("[SupplyDrop] " .. tostring(err) .. "\n" .. debug.traceback())
		end, round.waterLevel())
	end
end

function SupplyDropService.Clear()
	if folder then
		folder:ClearAllChildren()
	end
end

function SupplyDropService.Start()
	events = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RoundEvents") :: RemoteEvent
	local f = Instance.new("Folder")
	f.Name = "SupplyDrops"
	f.Parent = workspace
	folder = f
end

return SupplyDropService
